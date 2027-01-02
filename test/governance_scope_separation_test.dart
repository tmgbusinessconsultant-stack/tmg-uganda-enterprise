import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/enterprise/executive_governance_center_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/analytics/p3_ai_governance_rag_engine.dart';
import 'package:tmg_app/services/governance/executive_governance_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_gov_sep_');
    Hive.init(dir.path);
    await Hive.openBox('tmg_audit_logs_v1');
  });

  TmgStore createMultiTenantStore({String? role = 'BOSS'}) {
    final store = TmgStore();
    final bizA = BusinessModel(
      id: 'biz_gov_a',
      businessName: 'Alpha Logistics',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      bossName: 'Owner A',
      phone: '+97470000001',
      currencyCode: 'QAR',
      monthlyFeeUGX: 150000,
      amountPaidUGX: 150000,
      branches: [
        BranchModel(
          id: 'br_a1',
          name: 'Main Hub',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ],
    );
    final bizB = BusinessModel(
      id: 'biz_gov_b',
      businessName: 'Beta Trading',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      bossName: 'Owner B',
      phone: '+97470000002',
      currencyCode: 'QAR',
      monthlyFeeUGX: 150000,
      amountPaidUGX: 150000,
      branches: [
        BranchModel(
          id: 'br_b1',
          name: 'Beta Branch',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ],
    );
    store.businesses
      ..clear()
      ..addAll([bizA, bizB]);
    store.activeBusinessId = bizA.id;
    store.currentUserRole = role;
    store.loggedInUserName = 'Owner A';
    return store;
  }

  test('1. GOV-001 & GOV-003: Supplier delays & audit feed isolate active tenant and exclude AI_GATEWAY_SYSTEM noise', () async {
    final store = createMultiTenantStore(role: 'BOSS');
    final overdueDate = DateTime.now().subtract(const Duration(days: 3));

    store.allSupplierOrders.addAll([
      SupplierOrder(
        id: 'ORD-A1',
        companyId: 'biz_gov_a',
        supplierId: 'sup_1',
        supplierName: 'Supplier One',
        branchId: 'br_a1',
        branchName: 'Main Hub',
        currencyCode: 'QAR',
        currencySymbol: 'QAR',
        items: const [],
        bossPhotoUrls: const [],
        supplierPhotoUrls: const [],
        note: '',
        neededBy: overdueDate,
        paymentMethod: 'COD',
        totalAmount: 1000,
        createdAt: overdueDate,
        updatedAt: overdueDate,
        status: 'PENDING',
      ),
      SupplierOrder(
        id: 'ORD-B1',
        companyId: 'biz_gov_b',
        supplierId: 'sup_2',
        supplierName: 'Supplier Two',
        branchId: 'br_b1',
        branchName: 'Beta Branch',
        currencyCode: 'QAR',
        currencySymbol: 'QAR',
        items: const [],
        bossPhotoUrls: const [],
        supplierPhotoUrls: const [],
        note: '',
        neededBy: overdueDate,
        paymentMethod: 'COD',
        totalAmount: 1000,
        createdAt: overdueDate,
        updatedAt: overdueDate,
        status: 'PENDING',
      ),
    ]);

    await AuditLogService.record(
      actorRole: 'SYSTEM',
      actorName: 'AI Gateway',
      businessId: 'biz_gov_a',
      action: 'AI_GATEWAY_BLOCKED',
      details: 'Blocked model gemini-2.0-flash',
    );
    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: 'Owner A',
      businessId: 'biz_gov_a',
      action: AuditEvents.backupCreated,
      details: 'Encrypted snapshot created',
    );

    final snap = await ExecutiveGovernanceEngine.evaluate(store);
    expect(snap.delayedDeliveries, 1);
    expect(
      snap.recentAuditEntries.any((e) => e.action == 'AI_GATEWAY_BLOCKED'),
      isFalse,
    );
    expect(
      snap.recentAuditEntries.any((e) => e.action == AuditEvents.backupCreated),
      isTrue,
    );
  });

  test(
    '2. GOV-006: AI Governance savePolicy rejects WORKER or empty roles',
    () async {
      final policy = await AiGovernancePolicyService.getPolicy('biz_gov_a');
      expect(
        () => AiGovernancePolicyService.savePolicy(
          policy: policy,
          actorRole: 'WORKER',
          actorName: 'Cashier',
        ),
        throwsStateError,
      );
      expect(
        () => AiGovernancePolicyService.savePolicy(
          policy: policy,
          actorRole: '',
          actorName: 'Anonymous',
        ),
        throwsStateError,
      );
    },
  );

  testWidgets(
    '3. GOV-004 & GOV-005: WORKER is blocked & BOSS sees Business Workspace Health without Platform Health header',
    (tester) async {
      final workerStore = createMultiTenantStore(role: 'WORKER');
      await tester.pumpWidget(
        MaterialApp(
          home: ExecutiveGovernanceCenterScreen(
            store: workerStore,
            branchId: 'br_a1',
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Access Restricted'), findsOneWidget);

      final bossStore = createMultiTenantStore(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: ExecutiveGovernanceCenterScreen(
            store: bossStore,
            branchId: 'br_a1',
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text('BUSINESS WORKSPACE HEALTH & AUDIT TRAIL'),
        findsOneWidget,
      );
      expect(
        find.text('PLATFORM HEALTH & AUDIT COMPLIANCE TRAIL'),
        findsNothing,
      );
      expect(find.textContaining('5 Enterprise Boxes'), findsNothing);
    },
  );
}
