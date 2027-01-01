import 'dart:io';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';
import 'package:tmg_app/services/monitoring/app_telemetry_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_p2_hive_');
    Hive.init(dir.path);
  });
  group('Phase 9.3 AI Customer Communications Assistant — All BusinessTypes, Human Approval Gate & Telemetry', () {
    test('1. Live CurrencyService.convert & TmgStore.recordSale emit real telemetry traces & audit logs', () async {
      final beforeFxCount =
          AppTelemetryService.traces['currency_convert']?.count ?? 0;
      final usd = CurrencyService.convert(3700, 'UGX', 'USD');
      expect(usd, greaterThan(0));
      expect(
        AppTelemetryService.traces['currency_convert']!.count,
        greaterThan(beforeFxCount),
      );
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;
      store.recordSale(
        branchId: branchId,
        salesUGX: 50000,
        expensesUGX: 10000,
        workerName: 'Cashier Alice',
      );
      expect(
        AppTelemetryService.traces.containsKey('checkout_transaction'),
        isTrue,
      );
      store.adminUpdatePrice(
        75000,
        '01 Jan 2027',
        businessId: store.activeBusiness.id,
      );
      store.toggleBlockShop(businessId: store.activeBusiness.id);
      await Future<void>.delayed(const Duration(milliseconds: 800));
      final logs = await AuditLogService.recentLogs(limit: 20);
      expect(logs.any((l) => l.action == AuditEvents.saleCreated), isTrue);
      expect(logs.any((l) => l.action == AuditEvents.priceChanged), isTrue);
      expect(logs.any((l) => l.action == 'USER_SUSPENDED'), isTrue);
    });
    test('2. Phase 9.3 AI Reply, Complaint, Refund Guidance, Follow-Up & VIP Drafters adapt to ALL BusinessTypes & Currencies', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final qatarBiz = store.activeBusiness.copyWith(
        currencyCode: 'QAR',
        businessType: BusinessType.retail,
      );
      CustomerServiceHubEngine.updatePolicyForBusiness(
        biz: qatarBiz,
        brandDisplayName: 'Doha Fresh Market',
      );
      final replyDraft = AiCustomerCommunicationAssistant.draftCustomerReply(
        biz: qatarBiz,
        customerName: 'Ahmed',
        customerPhone: '55123456',
        customerInquiry: 'Where is my order?',
      );
      expect(replyDraft.generatedBy, 'AI');
      expect(replyDraft.deliveryStatus, 'DRAFT_PENDING_APPROVAL');
      expect(replyDraft.draftBody, contains('As-salamu alaykum Ahmed'));
      expect(replyDraft.draftBody, contains('Doha Fresh Market'));
      for (final sector in BusinessType.values) {
        final sectorBiz = store.activeBusiness.copyWith(
          businessType: sector,
          currencyCode: 'UGX',
        );
        final d = AiCustomerCommunicationAssistant.draftCustomerReply(
          biz: sectorBiz,
          customerName: 'Sarah',
          customerInquiry: 'Where is my order?',
        );
        expect(d.draftBody, contains('Sarah'));
      }
      final complaint =
          AiCustomerCommunicationAssistant.draftComplaintResolution(
            biz: qatarBiz,
            customerName: 'Ahmed',
            complaintCategory: 'Damaged Goods',
          );
      expect(complaint.draftBody, contains('sincerely apologize'));
      final refundGuide = AiCustomerCommunicationAssistant.draftRefundGuidance(
        biz: qatarBiz,
        customerName: 'Ahmed',
        referenceCode: 'QAR-1001',
      );
      expect(refundGuide.draftBody, contains('store policy'));
      expect(refundGuide.deliveryStatus, 'DRAFT_PENDING_APPROVAL');
      final followup = AiCustomerCommunicationAssistant.draftRetentionFollowUp(
        biz: qatarBiz,
        customerName: 'Ahmed',
        segment: 'First Purchase',
      );
      expect(followup.draftBody, contains('Doha Fresh Market'));
      final vip = AiCustomerCommunicationAssistant.draftVipAppreciation(
        biz: qatarBiz,
        customerName: 'Ahmed',
      );
      expect(vip.draftBody, contains('VIP'));
      final ledgerEntry =
          AiCustomerCommunicationAssistant.approveAndDispatchDraft(
            draft: replyDraft,
            finalApprovedText: '${replyDraft.draftBody} (Confirmed)',
            approvedByName: 'Manager Tariq',
            approvedByRole: 'BOSS',
          );
      expect(replyDraft.deliveryStatus, 'APPROVED_AND_SENT');
      expect(replyDraft.editedByHuman, isTrue);
      expect(replyDraft.approvedBy, 'Manager Tariq (BOSS)');
      expect(ledgerEntry.actorRole, 'BOSS');
      expect(
        AppTelemetryService.traces.containsKey('ai_customer_reply_generated'),
        isTrue,
      );
      expect(
        AppTelemetryService.traces.containsKey('ai_complaint_draft_generated'),
        isTrue,
      );
      expect(
        AppTelemetryService.traces.containsKey('ai_followup_generated'),
        isTrue,
      );
      expect(
        AppTelemetryService.traces.containsKey('ai_vip_message_generated'),
        isTrue,
      );
      final eff =
          AiCustomerCommunicationAssistant.communicationEffectivenessMetrics(
            qatarBiz.id,
          );
      expect(eff['effectivenessScore'], inInclusiveRange(65, 99));
    });
    testWidgets(
      '3. BOSS sees AI Reply Copilot & Delivery Center inside Receipts & Customers Sheet',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final branchId = store.activeBusiness.branches.first.id;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PosReceiptsAndCustomersSheet(
                store: store,
                branchId: branchId,
                initialTab: 0,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text('AI Reply'), findsOneWidget);
        expect(find.text('Brand Wording'), findsOneWidget);
        expect(find.text('Delivery Center'), findsOneWidget);
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        await tester.ensureVisible(find.text('Delivery Center'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delivery Center'));
        await tester.pumpAndSettle();
        await tester.binding.setSurfaceSize(null);
        expect(
          find.text('CUSTOMER ACTION LOG - DELIVERY NOT CONFIRMED'),
          findsOneWidget,
        );
      },
    );
    testWidgets(
      '4. WORKER can draft & review AI Reply (Human-in-the-Loop) while Boss Delivery Center & Policy stay hidden',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'WORKER');
        final branchId = store.activeBusiness.branches.first.id;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PosReceiptsAndCustomersSheet(
                store: store,
                branchId: branchId,
                initialTab: 0,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text('AI Reply'), findsOneWidget);
        expect(find.text('Delivery Center'), findsNothing);
        expect(find.text('Brand Wording'), findsNothing);
      },
    );
  });
}
