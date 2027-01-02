import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_accounting_ledger_card.dart';
import 'package:tmg_app/models/domain_event_model.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase2_ledger_');
    Hive.init(dir.path);
  });

  setUp(() {
    EnterpriseAccountingEngine.resetForTesting();
  });

  group('Phase 2 (P0-005 to P0-008 & P0-015): Ledger Durability, Event Ack & Accounting RBAC', () {
    test('P0-005 & P0-006: Storage failure aborts posting before memory mutation; hydrateFromDisk restores persisted journals', () async {
      const bizId = 'biz_p2_ledger_qar';

      EnterpriseAccountingEngine.persistOverride = (_, _) async {
        throw StateError('Disk write unavailable');
      };

      await expectLater(
        () => EnterpriseAccountingEngine.postJournalEntry(
          businessId: bizId,
          reference: 'JE-FAIL-1',
          description: 'Must not remain in memory',
          postedBy: 'Accountant Sara',
          lines: const [
            JournalLine(accountCode: '1000', debit: 500),
            JournalLine(accountCode: '4000', credit: 500),
          ],
        ),
        throwsStateError,
      );
      expect(EnterpriseAccountingEngine.entriesForBusiness(bizId), isEmpty);

      EnterpriseAccountingEngine.persistOverride = null;
      final first = await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'JE-OK-1',
        description: 'Durable QAR Sale',
        postedBy: 'Accountant Sara',
        idempotencyKey: 'idem_je_001',
        lines: const [
          JournalLine(accountCode: '1000', debit: 1200),
          JournalLine(accountCode: '4000', credit: 1200),
        ],
      );

      final retry = await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'JE-OK-1',
        description: 'Durable QAR Sale',
        postedBy: 'Accountant Sara',
        idempotencyKey: 'idem_je_001',
        lines: const [
          JournalLine(accountCode: '1000', debit: 1200),
          JournalLine(accountCode: '4000', credit: 1200),
        ],
      );
      expect(retry.id, first.id);
      expect(EnterpriseAccountingEngine.entriesForBusiness(bizId).length, 1);

      EnterpriseAccountingEngine.resetForTesting();
      expect(EnterpriseAccountingEngine.entriesForBusiness(bizId), isEmpty);

      final restored = await EnterpriseAccountingEngine.hydrateFromDisk(
        businessId: bizId,
      );
      expect(restored, 1);
      expect(
        EnterpriseAccountingEngine.entriesForBusiness(bizId).single.id,
        first.id,
      );
    });

    test('P0-007 & P0-008: Exact event acknowledgment and unsynced event retention above 500 entries', () {
      const bizId = 'biz_p2_events';
      final events = <DomainEvent>[];

      for (int i = 0; i < 510; i++) {
        events.add(
          DomainEvent(
            eventId: 'ev_unsynced_$i',
            businessId: bizId,
            branchId: 'MAIN',
            actorUid: 'usr_1',
            actorRole: 'BOSS',
            deviceId: 'dev_1',
            eventType: 'POS_SALE',
            currencyCode: 'QAR',
            totalAmountMinor: 1000,
            journalLines: const [
              LedgerJournalLine(
                accountCode: '1000',
                accountName: 'Cash',
                debitMinor: 1000,
                creditMinor: 0,
              ),
              LedgerJournalLine(
                accountCode: '4000',
                accountName: 'Sales Revenue',
                debitMinor: 0,
                creditMinor: 1000,
              ),
            ],
            occurredAtUtc: DateTime.now().toUtc(),
            syncedToCloud: false,
          ),
        );
      }

      TmgStore.retainDurableDomainEvents(events, maxSyncedHistory: 500);
      expect(events.where((e) => !e.syncedToCloud).length, 510);

      final marked = TmgStore.applyAcknowledgedDomainEvents(
        events: events,
        businessId: bizId,
        acknowledgedIds: const {'ev_unsynced_0', 'ev_unsynced_1'},
      );
      expect(marked, 2);
      expect(
        events.firstWhere((e) => e.eventId == 'ev_unsynced_0').syncedToCloud,
        isTrue,
      );
      expect(
        events.firstWhere((e) => e.eventId == 'ev_unsynced_2').syncedToCloud,
        isFalse,
      );
    });

    testWidgets(
      'P0-015: Accounting card hides sample GL posting in production and requires accounting permission for fiscal close',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseAccountingLedgerCard(
                  businessId: 'biz_prod_1',
                  bossName: 'Director Amina',
                  currencyCode: 'QAR',
                  isDemo: false,
                  canManageAccounting: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('post_sample_gl_sale_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('close_fiscal_period_btn')),
          findsNothing,
        );
      },
    );
  });
}
