import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/compliance/enterprise_retention_legal_hold_engine.dart';
import 'package:tmg_app/services/enterprise/enterprise_organization_hierarchy_service.dart';
import 'package:tmg_app/services/firebase/enterprise_cloud_sync_service.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    Hive.init(Directory.systemTemp.createTempSync('tmg_p2_ent_').path);
  });

  group('P2 Enterprise Foundation: Hierarchy, Chunked Batching, Auditor & Legal Hold', () {
    test('EnterpriseCloudSyncService chunks bulk operations below Firestore 500-write ceiling', () {
      final items = List.generate(950, (i) => 'op_$i');
      final chunks = EnterpriseCloudSyncService.chunkItems(items);
      expect(chunks, hasLength(3));
      expect(chunks[0], hasLength(400));
      expect(chunks[1], hasLength(400));
      expect(chunks[2], hasLength(150));
      expect(
        EnterpriseCloudSyncService.realtimeListenerLimit,
        lessThanOrEqualTo(500),
      );
    });

    test('BusinessModel & EnterpriseOrganizationHierarchyService resolve multi-tier subsidiaries', () {
      final holding = BusinessModel(
        id: 'biz_holding_qa',
        bossName: 'Al-Mansoor Group',
        phone: '+97470454450',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        currencyCode: 'QAR',
        countryCode: 'QA',
        entityCode: 'HQ-QA',
        monthlyFeeUGX: 179,
        amountPaidUGX: 179,
        branches: const [],
      );
      final subUg = BusinessModel(
        id: 'biz_sub_ug',
        bossName: 'Al-Mansoor Uganda Ltd',
        phone: '+256700111222',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        currencyCode: 'UGX',
        countryCode: 'UG',
        parentBusinessId: 'biz_holding_qa',
        entityCode: 'SUB-UG-01',
        monthlyFeeUGX: 180000,
        amountPaidUGX: 180000,
        branches: const [],
      );
      final subKe = BusinessModel(
        id: 'biz_sub_ke',
        bossName: 'Al-Mansoor Kenya Ltd',
        phone: '+254700111222',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        currencyCode: 'KES',
        countryCode: 'KE',
        parentBusinessId: 'biz_sub_ug',
        entityCode: 'SUB-KE-02',
        monthlyFeeUGX: 6500,
        amountPaidUGX: 6500,
        branches: const [],
      );

      expect(holding.isSubsidiary, isFalse);
      expect(subUg.isSubsidiary, isTrue);
      final roundTrip = BusinessModel.fromJson(subUg.toJson());
      expect(roundTrip.parentBusinessId, equals('biz_holding_qa'));
      expect(roundTrip.entityCode, equals('SUB-UG-01'));
      final directSubs = EnterpriseOrganizationHierarchyService.subsidiariesOf(
        'biz_holding_qa',
        [holding, subUg, subKe],
      );
      expect(directSubs.map((b) => b.id), equals(['biz_sub_ug']));
      final groupIds =
          EnterpriseOrganizationHierarchyService.consolidatedGroupIds(
            'biz_holding_qa',
            [holding, subUg, subKe],
          );
      expect(groupIds, equals({'biz_holding_qa', 'biz_sub_ug', 'biz_sub_ke'}));
    });

    test('External Auditors are strictly read-only and Legal Hold blocks tenant deletion', () async {
      expect(
        () => EnterpriseOrganizationHierarchyService.assertWriteAllowed(
          roleCode: 'AUDITOR',
          module: EnterpriseModule.accountingGl,
          action: PermissionAction.create,
        ),
        throwsA(predicate((e) => e is RbacAccessDeniedException)),
      );
      EnterpriseRetentionLegalHoldEngine.resetForTesting();
      EnterpriseOrganizationHierarchyService.assertTenantDeletionAllowed(
        'biz_hold_test',
      );
      final hold = await EnterpriseRetentionLegalHoldEngine.placeLegalHold(
        businessId: 'biz_hold_test',
        caseReference: 'CASE-2026-881',
        reason: 'Statutory tax audit preservation',
        placedBy: 'Chief Compliance Officer',
      );
      expect(
        () =>
            EnterpriseOrganizationHierarchyService.assertTenantDeletionAllowed(
              'biz_hold_test',
            ),
        throwsA(predicate((e) => e is RetentionComplianceException)),
      );
      await EnterpriseRetentionLegalHoldEngine.releaseLegalHold(
        businessId: 'biz_hold_test',
        holdId: hold.holdId,
        releasedBy: 'Chief Compliance Officer',
      );
      EnterpriseOrganizationHierarchyService.assertTenantDeletionAllowed(
        'biz_hold_test',
      );
    });
  });
}
