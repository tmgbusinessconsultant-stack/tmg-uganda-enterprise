import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_sprint3_pos_');
    Hive.init(dir.path);
  });
  test('AC-007, AC-008, EC-007 & EC-008: Credit Threshold Approval, Missing Phone Block & Shift Cash Variance Audit', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final biz = store.activeBusiness;
    final w0 = biz.branches.first.workers.first;
    biz.branches.first.workers[0] = WorkerModel(
      id: w0.id,
      name: w0.name,
      branchId: w0.branchId,
      pin: '4829',
      role: w0.role,
    );
    biz.branches.first.workers.add(
      WorkerModel(
        id: 'sup_br1',
        name: 'Sarah Supervisor',
        branchId: 'br_demo_1',
        pin: '8264',
        role: 'SUPERVISOR',
      ),
    );
    store.loginAsWorker(businessId: biz.id, branchId: 'br_demo_1', pin: '4829');
    store.creditApprovalLimit = 50000;
    store.shiftVarianceTolerance = 10000;
    final missingPhoneErr = store.validateCreditCheckout(
      branchId: 'br_demo_1',
      amount: 20000,
      customerName: 'John Kato',
      customerPhone: '',
    );
    expect(missingPhoneErr, isNotNull);
    final belowLimitErr = store.validateCreditCheckout(
      branchId: 'br_demo_1',
      amount: 30000,
      customerName: 'John Kato',
      customerPhone: '+256772111222',
    );
    expect(belowLimitErr, isNull);
    final aboveNoPinErr = store.validateCreditCheckout(
      branchId: 'br_demo_1',
      amount: 85000,
      customerName: 'John Kato',
      customerPhone: '+256772111222',
    );
    expect(aboveNoPinErr, isNotNull);
    final aboveWithSupPinErr = store.validateCreditCheckout(
      branchId: 'br_demo_1',
      amount: 85000,
      customerName: 'John Kato',
      customerPhone: '+256772111222',
      approvalPin: '8264',
    );
    expect(aboveWithSupPinErr, isNull);
    final milk = store.catalogItems.firstWhere((i) => i.id == 'demo_i4');
    final cashBefore = store.expectedShiftCashForBranch('br_demo_1');
    store.addToCart(milk, 4);
    final receipt = store.checkoutCartWithReceipt(
      branchId: 'br_demo_1',
      workerName: 'Amina',
      paymentMethod: PaymentMethod.cash,
    );
    expect(receipt, isNotNull);
    expect(
      store.expectedShiftCashForBranch('br_demo_1'),
      cashBefore + milk.sellingPriceUGX * 4,
    );
    final counted1 = store.expectedShiftCashForBranch('br_demo_1') - 10000;
    final largeVarBlocked = store.closeShiftWithReconciliation(
      branchId: 'br_demo_1',
      workerName: 'Amina',
      actualCashCounted: counted1,
    );
    expect(largeVarBlocked.error, isNull);
    store.addToCart(milk, 4);
    store.checkoutCartWithReceipt(
      branchId: 'br_demo_1',
      workerName: 'Amina',
      paymentMethod: PaymentMethod.cash,
    );
    final counted2 = store.expectedShiftCashForBranch('br_demo_1') - 20000;
    final blockedOverTol = store.closeShiftWithReconciliation(
      branchId: 'br_demo_1',
      workerName: 'Amina',
      actualCashCounted: counted2,
    );
    expect(blockedOverTol.error, isNotNull);
    final approvedClose = store.closeShiftWithReconciliation(
      branchId: 'br_demo_1',
      workerName: 'Amina',
      actualCashCounted: counted2,
      supervisorPin: '8264',
    );
    expect(approvedClose.error, isNull);
    expect(approvedClose.entry!.variance, -20000);
    expect(approvedClose.entry!.status, 'SUPERVISOR_APPROVED');
  });
}
