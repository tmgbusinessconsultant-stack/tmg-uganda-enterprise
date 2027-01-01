import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/auth_session_context.dart';
import 'package:tmg_app/models/document_governance_models.dart';
import 'package:tmg_app/models/enterprise_collaboration_models.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/governance/offline_sync_conflict_service.dart';
import 'package:tmg_app/services/governance/scheduled_governance_jobs.dart';
import 'package:tmg_app/services/governance/tenant_governance_repository.dart';

void main() {
  group('P6.1 Offline Sync & Conflict Resolution + P6.2 Scheduled Jobs', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('tmg_p6_12_');
      await Hive.close();
      Hive.init(tempDir.path);
    });
    tearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
    test('1. Offline Queue Persistence & Version Conflict Detection (v6A vs v6B) instead of Last-Write-Wins', () async {
      final repo = TenantGovernanceRepository(hiveBoxName: 'p61_gov_box');
      await repo.rehydrateFromStorage();
      final sync1 = OfflineSyncConflictService(hiveBoxName: 'p61_sync_box');
      await sync1.rehydrate();
      final userASession = AuthSessionContext(
        uid: 'uid_legal_a',
        tenantId: 'tenant_qatar_01',
        roles: {'administrator'},
        tierKey: 'enterprise',
      );
      // User A edits document offline starting from baseVersion 5 -> localVersion 6
      await sync1.enqueueOfflineMutation(
        session: userASession,
        entityType: 'document_version',
        entityId: 'doc_msa_500',
        baseVersion: 5,
        localVersion: 6,
        payload: {
          'title': 'Master Services Agreement',
          'extractedText': 'Payment Terms: Net 15 (User A offline edit)',
          'changeSummary': 'Offline payment term revision',
        },
      );
      // Also enqueue an offline comment which has no version conflict
      await sync1.enqueueOfflineMutation(
        session: userASession,
        entityType: 'comment',
        entityId: 'doc_msa_500',
        payload: {'text': 'Updated Section 2 while on flight.'},
      );
      // Simulate restart before reconnect -> queue survives in Hive
      await Hive.box<String>('p61_sync_box').close();
      final sync2 = OfflineSyncConflictService(hiveBoxName: 'p61_sync_box');
      await sync2.rehydrate();
      expect(sync2.pendingEntriesForSession(userASession).length, 2);
      // Reconnect: Server is already at version 6 (User B synced v6B earlier!)
      final serverHeadV6B = DocumentVersion(
        id: 'ver_srv_6b',
        documentId: 'doc_msa_500',
        versionNumber: 6,
        title: 'Master Services Agreement',
        extractedText: 'Payment Terms: Net 45 (User B synced first)',
        createdBy: 'uid_legal_b',
      );
      final outcome = await sync2.flushQueueWithConflictCheck(
        session: userASession,
        serverHeadVersionsByDocId: {'doc_msa_500': serverHeadV6B},
        governanceRepo: repo,
      );
      expect(outcome.syncedCount, 1); // Offline comment synced cleanly
      expect(
        outcome.conflictCount,
        1,
      ); // Offline edit flagged as conflict instead of overwriting v6B
      expect(sync2.unresolvedConflictsForSession(userASession).length, 1);
      final conflict = sync2.unresolvedConflictsForSession(userASession).first;
      expect(conflict.baseVersion, 5);
      expect(conflict.remoteHeadVersion.extractedText, contains('Net 45'));
      expect(conflict.localBranchVersion.extractedText, contains('Net 15'));
      // Explicitly resolve conflict and verify audit chain
      final resolved = await sync2.resolveConflict(
        session: userASession,
        conflictId: conflict.id,
        resolutionStrategy: 'merged',
        governanceRepo: repo,
      );
      expect(resolved?.status, 'resolved');
      expect(sync2.unresolvedConflictsForSession(userASession), isEmpty);
      expect(repo.verifyAuditChainForSession(userASession), isTrue);
    });
    test('2. Scheduled Daily Governance Jobs: Expire Stale Grants, Retention Reminders & Overdue SLA Alerts', () async {
      final repo = TenantGovernanceRepository(hiveBoxName: 'p62_gov_box');
      await repo.rehydrateFromStorage();

      final schedulerSession = AuthSessionContext(
        uid: 'system_scheduler',
        tenantId: 'tenant_qatar_01',
        roles: {'administrator'},
        titles: {'CEO'},
        tierKey: 'enterprise',
      );

      final submittedTime = DateTime.now();
      final checkTime = submittedTime.add(const Duration(hours: 50));

      final grants = [
        DocumentShareGrant(
          id: 'shr_stale_1',
          documentId: 'doc_audit_q4',
          recipientId: 'ext@auditor.example',
          recipientName: 'External Auditor',
          isExternalReviewer: true,
          accessLevel: ShareAccessLevel.externalReviewer,
          grantedBy: 'uid_cfo',
          grantedAt: checkTime.subtract(const Duration(days: 9)),
          expiresAt: checkTime.subtract(const Duration(days: 2)),
        ),
      ];

      final docExpiringSoon = TmgVaultDocument(
        id: 'doc_tax_2021',
        ownerId: 'uid_cfo',
        scope: 'business',
        tenantId: 'tenant_qatar_01',
        title: 'FY2021 Tax Ledger',
        createdAt: DateTime(
          checkTime.year - 5,
          checkTime.month,
          checkTime.day,
        ).add(const Duration(days: 15)),
      );
      await repo.applyRetentionPolicy(
        session: schedulerSession,
        document: docExpiringSoon,
        policy: RetentionPolicyTemplate.tax(jurisdiction: 'UG'),
      );

      await repo.submitWorkflowWithMatrix(
        session: schedulerSession,
        document: docExpiringSoon,
        amountUsd: 15000.0,
      );

      final summary =
          await ScheduledGovernanceJobRunner.runDailyTenantGovernanceJobs(
            schedulerSession: schedulerSession,
            repository: repo,
            tenantDocuments: [docExpiringSoon],
            mutableGrants: grants,
            retentionWarningWindowDays: 30,
            reviewSlaHours: 48,
            atTime: checkTime,
          );

      expect(summary.expiredGrantsRevoked, 1);
      expect(grants.first.revoked, isTrue);
      expect(summary.retentionApproachingAlerts, 1);
      expect(summary.overdueReviewsFlagged, 1);
      expect(
        summary.notifications.map((n) => n.type).toList(),
        containsAll([
          'GrantExpired',
          'RetentionExpiryApproaching',
          'ReviewDue',
        ]),
      );
      expect(repo.verifyAuditChainForSession(schedulerSession), isTrue);
    });
  });
}
