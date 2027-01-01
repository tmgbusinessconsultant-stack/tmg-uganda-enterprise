import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_retention_legal_hold_card.dart';
import 'package:tmg_app/services/compliance/enterprise_retention_legal_hold_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p116_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseRetentionLegalHoldEngine.resetForTesting();
  });
  group('Phase 11.6 (v3.86.0): Data Retention, Legal Hold & Destruction Certificates', () {
    test('1. Blocks premature deletion & enforces Legal Hold override before issuing SHA-256 Destruction Certificate', () async {
      const bizId = 'biz_phase116_ret';
      final now = DateTime.utc(2026, 12, 1);
      final twoYearsAgo = now.subtract(const Duration(days: 730));
      final eightYearsAgo = now.subtract(const Duration(days: 2920));
      // Premature deletion (2 years < 7 years statutory GL retention) -> blocked
      expect(
        () => EnterpriseRetentionLegalHoldEngine.purgeExpiredRecord(
          businessId: bizId,
          domain: RetentionDomain.financialLedgers,
          recordReference: 'JE-2024-001',
          recordCreatedAtUtc: twoYearsAgo,
          authorizedBy: 'Compliance Officer',
          nowOverride: now,
        ),
        throwsA(isA()),
      );
      // Place Legal Hold -> blocks even 8-year-old record
      final hold = await EnterpriseRetentionLegalHoldEngine.placeLegalHold(
        businessId: bizId,
        caseReference: 'TAX-AUDIT-2026',
        reason: 'Ministry of Finance Review',
        placedBy: 'Compliance Officer',
      );
      expect(
        () => EnterpriseRetentionLegalHoldEngine.purgeExpiredRecord(
          businessId: bizId,
          domain: RetentionDomain.financialLedgers,
          recordReference: 'JE-2018-099',
          recordCreatedAtUtc: eightYearsAgo,
          authorizedBy: 'Compliance Officer',
          nowOverride: now,
        ),
        throwsA(isA()),
      );
      // Release Legal Hold -> 8-year-old record purges cleanly with SHA-256 Destruction Certificate
      await EnterpriseRetentionLegalHoldEngine.releaseLegalHold(
        businessId: bizId,
        holdId: hold.holdId,
        releasedBy: 'Compliance Officer',
      );
      final cert = await EnterpriseRetentionLegalHoldEngine.purgeExpiredRecord(
        businessId: bizId,
        domain: RetentionDomain.financialLedgers,
        recordReference: 'JE-2018-099',
        recordCreatedAtUtc: eightYearsAgo,
        authorizedBy: 'Compliance Officer',
        nowOverride: now,
      );
      expect(cert.certificateId, startsWith('DEST-'));
      expect(cert.certificateHash.length, 64);
    });
    testWidgets(
      '2. EnterpriseRetentionLegalHoldCard renders Legal Hold controls & status badge',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseRetentionLegalHoldCard(
                  businessId: 'biz_phase116_ui',
                  bossName: 'Boss Tariq',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_retention_legal_hold_card')),
          findsOneWidget,
        );
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('place_legal_hold_btn')));
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pumpAndSettle();
        expect(find.text('1 LEGAL HOLD'), findsOneWidget);
      },
    );
  });
}
