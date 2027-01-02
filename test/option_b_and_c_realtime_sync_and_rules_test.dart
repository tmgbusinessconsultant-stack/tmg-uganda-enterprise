import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/auth_session_context.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/multi_branch_governance_engine.dart';
import 'package:tmg_app/services/governance/tenant_governance_repository.dart';

void main() {
  group('Option B & C: Multi-Branch Realtime Governance Sync & Firestore Rules Hardening', () {
    test('1. Remote Firestore governance snapshot hydrates multi-branch state & updates rollup KPIs', () async {
      final session = AuthSessionContext(
        uid: 'owner_doha_01',
        email: 'owner@qatarlogistics.example',
        displayName: 'Tariq Al-Mansoori',
        tenantId: 'tenant_qatar_01',
        roles: const {'administrator'},
        tierKey: 'enterprise',
      );

      final sourceRepo = TenantGovernanceRepository(inMemoryOnly: true);
      final doc = TmgVaultDocument(
        id: 'doc_branch_sop_01',
        tenantId: 'tenant_qatar_01',
        ownerId: 'owner_doha_01',
        scope: 'business',
        title: 'Multi-Branch Customs Clearance SOP',
        extractedText:
            'Clause 1: All branches verify HS codes prior to dispatch.',
      );
      await sourceRepo.createVersion(
        session: session,
        document: doc,
        changeSummary: 'Initial multi-branch SOP',
      );
      await sourceRepo.createSpace(
        session: session,
        name: 'Doha & Wakrah Operations',
        department: 'Logistics',
      );

      final remotePayload = <String, dynamic>{
        'tenantId': 'tenant_qatar_01',
        'versions': {
          doc.id: sourceRepo
              .versionsForDocument(session, doc.id)
              .map((v) => v.toMap())
              .toList(),
        },
        'spaces': sourceRepo
            .spacesForSession(session)
            .map((s) => s.toMap())
            .toList(),
        'auditTrail': sourceRepo
            .auditTrailForSession(session)
            .map((a) => a.toMap())
            .toList(),
      };

      final branchRepo = TenantGovernanceRepository(inMemoryOnly: true);
      await branchRepo.applyRemoteGovernanceSnapshot(
        'tenant_qatar_01',
        remotePayload,
      );

      expect(branchRepo.versionsForDocument(session, doc.id).length, 1);
      expect(branchRepo.spacesForSession(session).length, 1);
      expect(branchRepo.verifyAuditChainForSession(session), isTrue);

      final biz = BusinessModel(
        id: 'tenant_qatar_01',
        businessName: 'Qatar Logistics Group',
        bossName: 'Tariq Al-Mansoori',
        phone: '+9745550909',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 50000,
        amountPaidUGX: 50000,
        branches: [
          BranchModel(
            id: 'br_doha',
            name: 'Doha HQ',
            openTime: '08:00',
            closeTime: '22:00',
            workers: const [],
          ),
          BranchModel(
            id: 'br_wakrah',
            name: 'Al Wakrah Hub',
            openTime: '08:00',
            closeTime: '22:00',
            workers: const [],
          ),
        ],
      );

      final rollup = MultiBranchGovernanceCommandRollup.evaluateBranchRollup(
        business: biz,
        session: session,
        repository: branchRepo,
      );
      expect(rollup.branchCount, 2);
      expect(rollup.collaborationSpaceCount, 1);
      expect(rollup.auditChainVerified, isTrue);
    });

    test('2. Production firestore.rules enforces seller verification, marketplace listings & app certification', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(rules.contains("'verificationStatus'"), isTrue);
      expect(rules.contains("'isVerifiedSeller'"), isTrue);
      expect(
        rules.contains('match /public_marketplace_listings/{listingId}'),
        isTrue,
      );
      expect(rules.contains('match /tmg_marketplace_apps/{appId}'), isTrue);
      expect(
        rules.contains(
          'match /businesses/{businessId}/app_install_requests/{requestId}',
        ),
        isTrue,
      );
      expect('{'.allMatches(rules).length, '}'.allMatches(rules).length);
    });
  });
}
