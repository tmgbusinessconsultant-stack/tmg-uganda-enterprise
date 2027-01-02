import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() async {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync('tmg_phase1a_role_pres_');
    Hive.init(dir.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => dir.path,
        );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  Future<TmgStore> seedTenantWithStaff({bool persistToDisk = false}) async {
    final store = TmgStore();
    if (persistToDisk) {
      await store.initOfflineStorage();
    }
    store.registerNewClient(
      businessName: 'Doha Central Medical Clinic',
      bossName: 'Dr. Khalid Al-Mansoori',
      bossPin: '8492',
      phone: '+9745550911',
      type: BusinessType.pharmacy,
      planName: 'Starter',
      feeUGX: 0,
      branchName: 'Al Sadd Branch',
      openTime: '08:00',
      closeTime: '22:00',
      managerPin: '4829',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    final branch = biz.branches.first;

    branch.workers.addAll([
      WorkerModel.withSaltedPin(
        id: 'sup_01',
        name: 'Amina Supervisor',
        branchId: branch.id,
        plainPin: '6174',
        role: 'SUPERVISOR',
      ),
      WorkerModel.withSaltedPin(
        id: 'mgr_01',
        name: 'Yusuf Manager',
        branchId: branch.id,
        plainPin: '7285',
        role: 'MANAGER',
      ),
      WorkerModel.withSaltedPin(
        id: 'wrk_01',
        name: 'Salma Dispenser',
        branchId: branch.id,
        plainPin: '9341',
        role: 'WORKER',
      ),
    ]);
    return store;
  }

  group('Phase 1A: Worker Role Preservation & Credential Security', () {
    test('1. Failed PIN update (weak PIN or empty name) does not modify existing worker', () async {
      final store = await seedTenantWithStaff();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;

      final weakOk = store.updateWorkerCredentialsByBoss(
        branchId: branch.id,
        workerId: 'sup_01',
        newWorkerName: 'Amina Renamed',
        newPin: '1234',
      );
      expect(weakOk, isFalse);

      final emptyNameOk = store.updateWorkerCredentialsByBoss(
        branchId: branch.id,
        workerId: 'sup_01',
        newWorkerName: '   ',
        newPin: '8392',
      );
      expect(emptyNameOk, isFalse);

      final unchanged = branch.workers.firstWhere((w) => w.id == 'sup_01');
      expect(unchanged.name, 'Amina Supervisor');
      expect(unchanged.branchId, branch.id);
      expect(unchanged.role, 'SUPERVISOR');
      expect(unchanged.verifyPin('6174'), isTrue);
    });

    test('2. Supervisor credential update preserves ID, branchId, and SUPERVISOR role across disk reload', () async {
      final store = await seedTenantWithStaff(persistToDisk: true);
      final biz = store.activeBusiness;
      final branch = biz.branches.first;

      final updated = store.updateWorkerCredentialsByBoss(
        branchId: branch.id,
        workerId: 'sup_01',
        newWorkerName: 'Amina Lead Supervisor',
        newPin: '8537',
      );
      expect(updated, isTrue);

      final updatedWorker = branch.workers.firstWhere((w) => w.id == 'sup_01');
      expect(updatedWorker.id, 'sup_01');
      expect(updatedWorker.branchId, branch.id);
      expect(updatedWorker.role, 'SUPERVISOR');
      expect(updatedWorker.pin, isEmpty);
      expect(updatedWorker.pinHash, isNotEmpty);
      expect(updatedWorker.pinSalt, isNotEmpty);

      // Allow Hive async disk write to complete, flush the active TmgStore box, then reload a fresh store
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (Hive.isBoxOpen('tmg_enterprise_offline_v1')) {
        await Hive.box('tmg_enterprise_offline_v1').flush();
      }
      await Hive.close();
      final reloadedStore = TmgStore();
      await reloadedStore.initOfflineStorage();
      final reloadedBiz = reloadedStore.businesses.firstWhere(
        (b) => b.id == biz.id,
      );
      final reloadedBranch = reloadedBiz.branches.firstWhere(
        (br) => br.id == branch.id,
      );
      final reloadedWorker = reloadedBranch.workers.firstWhere(
        (w) => w.id == 'sup_01',
      );

      expect(reloadedWorker.id, 'sup_01');
      expect(reloadedWorker.name, 'Amina Lead Supervisor');
      expect(reloadedWorker.branchId, branch.id);
      expect(reloadedWorker.role, 'SUPERVISOR');

      // Old PIN must fail; new PIN must succeed and resolve SUPERVISOR
      expect(
        reloadedStore.loginAsWorker(
          businessId: biz.id,
          branchId: branch.id,
          pin: '6174',
          workerId: 'sup_01',
        ),
        isFalse,
      );
      expect(
        reloadedStore.loginAsWorker(
          businessId: biz.id,
          branchId: branch.id,
          pin: '8537',
          workerId: 'sup_01',
        ),
        isTrue,
      );
      expect(reloadedStore.currentUserRole, 'SUPERVISOR');
    });

    test(
      '3. Manager credential update preserves MANAGER role and login behavior',
      () async {
        final store = await seedTenantWithStaff();
        final biz = store.activeBusiness;
        final branch = biz.branches.first;

        final updated = store.updateWorkerCredentialsByBoss(
          branchId: branch.id,
          workerId: 'mgr_01',
          newWorkerName: 'Yusuf Branch Manager',
          newPin: '5926',
        );
        expect(updated, isTrue);

        final mgr = branch.workers.firstWhere((w) => w.id == 'mgr_01');
        expect(mgr.id, 'mgr_01');
        expect(mgr.branchId, branch.id);
        expect(mgr.role, 'MANAGER');

        expect(
          store.loginAsWorker(
            businessId: biz.id,
            branchId: branch.id,
            pin: '5926',
            workerId: 'mgr_01',
          ),
          isTrue,
        );
        expect(store.currentUserRole, 'MANAGER');
      },
    );

    test('4. Frontline WORKER credential update preserves WORKER role and login behavior', () async {
      final store = await seedTenantWithStaff();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;

      final updated = store.updateWorkerCredentialsByBoss(
        branchId: branch.id,
        workerId: 'wrk_01',
        newWorkerName: 'Salma Senior Dispenser',
        newPin: '4719',
      );
      expect(updated, isTrue);

      final wrk = branch.workers.firstWhere((w) => w.id == 'wrk_01');
      expect(wrk.id, 'wrk_01');
      expect(wrk.branchId, branch.id);
      expect(wrk.role, 'WORKER');

      expect(
        store.loginAsWorker(
          businessId: biz.id,
          branchId: branch.id,
          pin: '4719',
          workerId: 'wrk_01',
        ),
        isTrue,
      );
      expect(store.currentUserRole, 'WORKER');
    });

    test('5. No plaintext PIN appears in serialized business JSON or audit records', () async {
      final store = await seedTenantWithStaff();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;
      const secretPin = '8642';

      final updated = store.updateWorkerCredentialsByBoss(
        branchId: branch.id,
        workerId: 'sup_01',
        newWorkerName: 'Amina Audited',
        newPin: secretPin,
      );
      expect(updated, isTrue);

      final serializedBiz = jsonEncode(biz.toJson());
      expect(serializedBiz.contains(secretPin), isFalse);

      final logs = await AuditLogService.recentLogs(businessId: biz.id);
      for (final log in logs) {
        expect(log.details.contains(secretPin), isFalse);
      }
    });
  });
}
