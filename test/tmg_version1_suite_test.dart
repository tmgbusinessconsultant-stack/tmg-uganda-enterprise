import 'dart:io';

import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/analytics/tmg_ai_analyst.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/analytics/tmg_offline_feature_coach.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('tmg_v1_').path);
  });
  group('TMG Business Suite v1.0 \u2014 End-to-End Verification', () {
    test('1. Multi-Tenant Registration, Role Privacy & PIN Security', () {
      final store = TmgStore();
      expect(TmgStore.isStrongPin('1234'), isFalse);
      expect(TmgStore.isStrongPin('0000'), isFalse);
      expect(TmgStore.isStrongPin('4829'), isTrue);

      final regErr = store.tryRegisterAndLoginBoss(
        bossName: 'Kampala Fresh Mart',
        phone: '+256772555111',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Growth Plan',
        feeUGX: 50000,
        branchName: 'Ntinda Branch',
        openTime: '08:00',
        closeTime: '22:00',
        workerName: 'Grace',
        workerPin: '7391',
      );
      expect(regErr, isNull);
      expect(store.currentUserRole, 'BOSS');
      expect(store.activeBusiness.bossName, 'Kampala Fresh Mart');

      // Worker login scoped to company phone & assigned branch
      final biz = store.activeBusiness;
      final branch = biz.branches.first;
      store.logout();
      expect(store.currentUserRole, isNull);

      final wrongWorker = store.loginAsWorker(
        businessId: biz.id,
        branchId: branch.id,
        pin: '9999',
      );
      expect(wrongWorker, isFalse);

      final validWorker = store.loginAsWorker(
        businessId: biz.id,
        branchId: branch.id,
        pin: '7391',
      );
      expect(validWorker, isTrue);
      expect(store.currentUserRole, 'WORKER');
    });

    test(
      '2. Version 1.0 POS Checkout, Suppliers, Expenses, Attendance & Payroll',
      () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final branchId = store.activeBusiness.branches.first.id;

        // Suppliers & Supplier Debt Ledger
        store.addSupplier(
          name: 'Mukwano Distributors Ltd',
          phone: '+256700111222',
          category: 'FMCG Wholesale',
          branchId: branchId,
          initialPurchaseUGX: 1500000,
          initialPaidUGX: 1000000,
        );
        expect(store.suppliers.length, 1);
        expect(store.totalSupplierDebtUGX, 500000);

        store.recordSupplierPurchaseOrPayment(
          supplierId: store.suppliers.first.id,
          paymentMadeUGX: 300000,
        );
        expect(store.totalSupplierDebtUGX, 200000);

        // Categorized Operating Expenses
        store.addCategorizedExpense(
          branchId: branchId,
          category: 'Electricity',
          description: 'UMEME Yaka Token',
          amountUGX: 120000,
          paymentMethod: 'MTN MoMo',
          recordedBy: 'Demo Business Owner',
        );
        expect(store.expenses.length, 1);
        expect(store.totalCategorizedExpensesUGX, 120000);

        // Staff Attendance Clock-In & Clock-Out
        store.clockInWorker(
          branchId: branchId,
          workerId: 'w_demo_1',
          workerName: 'Sarah (Demo Cashier)',
        );
        expect(store.attendanceRecords.length, 1);
        expect(store.attendanceRecords.first.clockOut, isNull);

        store.clockOutWorker('w_demo_1');
        expect(store.attendanceRecords.first.clockOut, isNotNull);

        // Payroll & Payslip Generation (auto-logs Salaries expense)
        store.generatePayslip(
          branchId: branchId,
          workerId: 'w_demo_1',
          workerName: 'Sarah (Demo Cashier)',
          monthLabel: 'November 2026',
          baseSalaryUGX: 450000,
          allowancesUGX: 50000,
          advancesDeductedUGX: 100000,
        );
        expect(store.payslips.length, 1);
        expect(store.payslips.first.netPayUGX, 400000);
        expect(store.totalPayrollPaidUGX, 400000);
        expect(
          store.totalCategorizedExpensesUGX,
          520000,
        ); // 120k Electricity + 400k Salaries

        // Power BI Executive Analytics Report
        final report = TmgAiAnalyst.analyzeBusiness(
          business: store.activeBusiness,
          records: store.records,
          items: store.catalogItems,
          receipts: store.receipts,
          customers: store.customers,
        );
        expect(report.grossSalesUGX, greaterThan(0));
        expect(report.healthScore, inInclusiveRange(0, 100));
      },
    );

    test('3. AI Co-Pilot Role Scopes & Fallback Coach Verification', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');

      final bossCoach = TmgOfflineFeatureCoach.answerQuestion(
        store,
        'how is my profit',
      );
      expect(bossCoach.isNotEmpty, isTrue);

      store.enterDemoWorkspace(role: 'WORKER');
      final workerCoach = TmgOfflineFeatureCoach.answerQuestion(
        store,
        'how to sell',
      );
      expect(workerCoach, contains('WORKER POS'));

      final aiReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'how to sell',
      );
      expect(aiReply.text.isNotEmpty, isTrue);
    });
  });
}
