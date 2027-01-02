import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/services/auth/supplier_auth_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_supplier_auth_');
    Hive.init(dir.path);
  });
  group('Phase 1: Supplier Identity, Hashed PIN Auth, Lockout & Session', () {
    test('1. PIN hash != PIN plaintext & verifies salted SHA-256 hash', () {
      const rawPin = '839204';
      final salt = SupplierAuthService.generateSalt();
      final hash = SupplierAuthService.hashPin(rawPin, salt);
      expect(hash, isNot(equals(rawPin)));
      expect(hash.contains(rawPin), isFalse);
      expect(
        SupplierAuthService.verifyPin(
          plainPin: rawPin,
          storedHash: hash,
          storedSalt: salt,
        ),
        isTrue,
      );
      expect(
        SupplierAuthService.verifyPin(
          plainPin: '999999',
          storedHash: hash,
          storedSalt: salt,
        ),
        isFalse,
      );
    });
    test('2. 3 wrong attempts lock account for 15 mins; 4th attempt blocked even with correct PIN; unlocks after 15 mins', () {
      final auth = SupplierAuthService();
      final salt = SupplierAuthService.generateSalt();
      final hash = SupplierAuthService.hashPin('741852', salt);
      var sup = SupplierModel(
        id: 'sup_lock_1',
        supplierCode: 'SUP-001',
        name: 'Kampala Agro Depot',
        phone: '+256772111222',
        pinHash: hash,
        pinSalt: salt,
        mustChangePin: false,
      );
      final t0 = DateTime(2026, 11, 23, 10, 0);
      // 3 wrong attempts
      for (var i = 0; i < 3; i++) {
        final res = auth.login(
          supplier: sup,
          plainPin: '112233',
          deviceId: 'dev_1',
          now: t0.add(Duration(seconds: i * 5)),
          onUpdateSupplier: (u) => sup = u,
        );
        expect(res.success, isFalse);
      }
      expect(
        SupplierAuthService.isLocked(sup, t0.add(const Duration(minutes: 1))),
        isTrue,
      );
      // 4th attempt at +2 mins MUST be blocked even with the CORRECT PIN
      final blockedRes = auth.login(
        supplier: sup,
        plainPin: '741852',
        deviceId: 'dev_2',
        now: t0.add(const Duration(minutes: 2)),
        onUpdateSupplier: (u) => sup = u,
      );
      expect(blockedRes.success, isFalse);
      expect(blockedRes.error, contains('locked'));
      // After 15 mins expiry, correct PIN succeeds
      final unlockedRes = auth.login(
        supplier: sup,
        plainPin: '741852',
        deviceId: 'dev_2',
        now: t0.add(const Duration(minutes: 16)),
        onUpdateSupplier: (u) => sup = u,
      );
      expect(unlockedRes.success, isTrue);
      expect(unlockedRes.session, isNotNull);
    });
    test('3. Suspended supplier cannot log in & mustChangePin forces PIN update on first login', () {
      final store = TmgStore();
      store.addSupplier(
        name: 'Doha Fresh Supply',
        phone: '+97470454450',
        initialPin: '592837',
      );
      final created = store.suppliers.first;
      expect(created.supplierCode, startsWith('SUP-'));
      expect(created.mustChangePin, isTrue);
      expect(
        created.toMap().containsKey('pin'),
        isFalse,
      ); // No plaintext PIN field
      // First login succeeds with requiresPinChange == true
      var currentSup = created;
      final firstLogin = store.supplierAuth.login(
        supplier: currentSup,
        plainPin: '592837',
        deviceId: 'dev_qatar',
        onUpdateSupplier: (u) => currentSup = u,
      );
      expect(firstLogin.success, isTrue);
      expect(firstLogin.requiresPinChange, isTrue);
      // Change PIN clears mustChangePin
      final changed = store.supplierAuth.changePin(
        supplier: currentSup,
        currentPlainPin: '592837',
        newPlainPin: '649182',
        onUpdateSupplier: (u) => currentSup = u,
      );
      expect(changed.success, isTrue);
      expect(currentSup.mustChangePin, isFalse);
      // Suspended supplier cannot log in
      final suspended = currentSup.copyWith(
        status: SupplierAccountStatus.suspended,
      );
      final suspRes = store.supplierAuth.login(
        supplier: suspended,
        plainPin: '649182',
        deviceId: 'dev_qatar_2',
        onUpdateSupplier: (_) {},
      );
      expect(suspRes.success, isFalse);
      expect(suspRes.error, contains('Suspended'));
    });
  });
}
