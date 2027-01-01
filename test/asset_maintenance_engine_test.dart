import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('Priority 2 & 3: Enterprise Asset & Maintenance Management', () {
    setUpAll(() {
      final dir = Directory.systemTemp.createTempSync('tmg_asset_test_');
      Hive.init(dir.path);
    });

    setUp(() {
      AssetMaintenanceEngine.clearForTest();
    });

    test('1. Registers Assets under BosModule.operations across Vehicles, Pumps, Generators & Meters', () {
      expect(
        BosGovernanceGuard.pillarForRoute('asset_registry'),
        equals(BosModule.operations),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('maintenance_tickets'),
        equals(BosModule.operations),
      );

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      final pump = AssetMaintenanceEngine.registerAsset(
        store: store,
        branchId: branchId,
        name: 'Grundfos Submersible Borehole Pump #1',
        category: AssetCategory.pumpOrBorehole,
        serialOrPlate: 'GF-9940-UG',
        purchaseCost: 6500000,
      );

      expect(pump.assetCode, equals('AST-001'));
      expect(pump.status, equals(AssetOperationalStatus.operational));
      expect(
        AssetMaintenanceEngine.assetsForBusiness(store.activeBusiness.id)
            .length,
        equals(1),
      );
    });

    test('2. Full Maintenance Lifecycle: Breakdown Ticket -> Technician -> Work Order -> Expense & Restore', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;

      final gen = AssetMaintenanceEngine.registerAsset(
        store: store,
        branchId: branchId,
        name: 'Perkins 65kVA Standby Generator',
        category: AssetCategory.generator,
        serialOrPlate: 'PK-65-KLA',
        purchaseCost: 18000000,
      );

      final beforeExpenses = store.allExpenses.length;

      final ticket = AssetMaintenanceEngine.openMaintenanceTicket(
        store: store,
        assetId: gen.id,
        issueDescription: 'Alternator belt snapped & fuel filter clogged',
        priority: 'CRITICAL',
      );
      expect(ticket, isNotNull);
      expect(gen.status, equals(AssetOperationalStatus.underMaintenance));

      final assignErr = AssetMaintenanceEngine.assignTechnician(
        ticketId: ticket!.id,
        technicianName: 'Eng. Kato Brian',
        technicianPhone: '+256772444111',
      );
      expect(assignErr, isNull);
      expect(ticket.status, equals(MaintenanceTicketStatus.assigned));

      final doneErr = AssetMaintenanceEngine.completeWorkOrder(
        store: store,
        ticketId: ticket.id,
        repairCost: 420000,
        resolutionNotes: 'Replaced alternator belt, fuel filter, and tested under full load.',
      );
      expect(doneErr, isNull);
      expect(ticket.status, equals(MaintenanceTicketStatus.completed));
      expect(gen.status, equals(AssetOperationalStatus.operational));
      expect(gen.totalMaintenanceCost, equals(420000));
      expect(store.allExpenses.length, equals(beforeExpenses + 1));
    });
  });
}
