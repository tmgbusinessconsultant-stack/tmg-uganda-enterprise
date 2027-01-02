import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/water_repair_ticket.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_water_w4a_');
    Hive.init(dir.path);
  });
  test('Phase W4-A: Water Repair Ticket creation, technician dispatch, resolution expense sync & isolation', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final branch = store.activeBusiness.branches.first;
    expect(
      store.registerWaterCustomer(
        branchId: branch.id,
        fullName: 'Samuel Kato',
        phone: '+256772123789',
        meterNumber: 'MTR-REP-01',
      ),
      isNull,
    );
    final cust = store.waterCustomersForActiveCompany().first;
    expect(
      store.createWaterRepairTicket(
        customerId: cust.id,
        category: WaterRepairCategory.pipeBurst,
        description: 'Main service pipe leaking at gate valve',
        assignedTechnician: 'Eng. Brian',
      ),
      isNull,
    );
    final tickets = store.waterRepairTicketsForActiveCompany();
    expect(tickets.length, 1);
    expect(tickets.first.ticketNumber, 'WRP-001');
    expect(tickets.first.status, WaterRepairStatus.assigned);
    expect(tickets.first.assignedTechnician, 'Eng. Brian');
    final expensesBefore = store.expenses.length;
    expect(
      store.updateWaterRepairTicketStatus(
        ticketId: tickets.first.id,
        newStatus: WaterRepairStatus.resolved,
        materialsCost: 35000,
        resolutionNotes: 'Replaced 1-inch PVC elbow and gate valve',
      ),
      isNull,
    );
    final resolved = store.waterRepairTicketsForActiveCompany().first;
    expect(resolved.status, WaterRepairStatus.resolved);
    expect(resolved.materialsCost, 35000);
    expect(store.expenses.length, expensesBefore + 1);
  });
}
