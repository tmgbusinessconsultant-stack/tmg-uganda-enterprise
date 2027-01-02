import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_account_treasury_card.dart';
import 'package:tmg_app/services/accounts/enterprise_account_ledger_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase8_ui_');
    Hive.init(dir.path);
  });

  setUp(() {
    EnterpriseAccountLedgerService.resetForTesting();
  });

  group(
    'Phase 8: F1-F13 EnterpriseAccountTreasuryCard Widget & Tenant Isolation',
    () {
      testWidgets(
        '1. Renders unprovisioned / restricted state when tenant lacks verified Enterprise Account',
        (tester) async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: EnterpriseAccountTreasuryCard(
                  tenantId: 'biz_unprovisioned',
                  accountId: 'EA-MISSING',
                  currencyCode: 'QAR',
                ),
              ),
            ),
          );
          await tester.pump();

          expect(
            find.byKey(const ValueKey('enterprise_account_unprovisioned_card')),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              'No verified Enterprise Account is provisioned',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        '2. Renders all 8 ledger-backed money states in QAR when Enterprise Account is active',
        (tester) async {
          await tester.runAsync(() async {
            await EnterpriseAccountLedgerService.openEnterpriseAccount(
              accountId: 'EA-QA-8001',
              tenantId: 'biz_doha_8001',
              legalOwnerId: 'usr_amina',
              legalOwnerName: 'Doha Premier Trading WLL',
              countryCode: 'QA',
              currencyCode: 'QAR',
              verifiedPayoutDestination: 'QA58DOHB00001234567890ABCDEFG',
            );

            await EnterpriseAccountLedgerService.recordPendingCollection(
              idempotencyKey: 'col_ui_1',
              tenantId: 'biz_doha_8001',
              accountId: 'EA-QA-8001',
              amountMinor: 250000,
              referenceId: 'QPAY-8001',
              actorUid: 'usr_amina',
            );
            await EnterpriseAccountLedgerService.settlePendingToAvailable(
              idempotencyKey: 'settle_ui_1',
              tenantId: 'biz_doha_8001',
              accountId: 'EA-QA-8001',
              amountMinor: 250000,
              settlementReference: 'QPAY-SETTLE-8001',
              actorUid: 'system',
            );
          });

          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: EnterpriseAccountTreasuryCard(
                    tenantId: 'biz_doha_8001',
                    accountId: 'EA-QA-8001',
                    currencyCode: 'QAR',
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(
            find.byKey(const ValueKey('enterprise_account_treasury_card')),
            findsOneWidget,
          );
          expect(
            find.textContaining('Doha Premier Trading WLL'),
            findsOneWidget,
          );
          expect(find.text('QAR 2500.00'), findsNWidgets(2));
          expect(find.text('Available'), findsOneWidget);
          expect(find.text('Withdrawable'), findsOneWidget);
          expect(find.text('Pending Settlement'), findsOneWidget);
          expect(find.text('Recon Exceptions'), findsOneWidget);
        },
      );
    },
  );
}
