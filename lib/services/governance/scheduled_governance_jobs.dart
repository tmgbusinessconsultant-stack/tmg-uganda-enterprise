import '../../models/auth_session_context.dart';
import '../../models/enterprise_collaboration_models.dart';
import '../../models/personal_finance_models.dart';
import 'compliance_operations_service.dart';
import 'tenant_governance_repository.dart';

class GovernanceNotificationEvent {
  final String id;
  final String tenantId;
  final String type; // 'GrantExpired', 'RetentionExpiryApproaching', 'ReviewDue', 'RetentionAutoArchived'
  final String entityId;
  final String recipientUserId;
  final String title;
  final String message;
  final DateTime createdAt;
  const GovernanceNotificationEvent({
    required this.id,
    required this.tenantId,
    required this.type,
    required this.entityId,
    required this.recipientUserId,
    required this.title,
    required this.message,
    required this.createdAt,
  });
  Map<String, dynamic> toMap() => {
        'id': id,
        'tenantId': tenantId,
        'type': type,
        'entityId': entityId,
        'recipientUserId': recipientUserId,
        'title': title,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
      };
}

class ScheduledGovernanceRunSummary {
  final String tenantId;
  final DateTime runAt;
  final int expiredGrantsRevoked;
  final int retentionApproachingAlerts;
  final int autoArchivedDocuments;
  final int overdueReviewsFlagged;
  final List<GovernanceNotificationEvent> notifications;
  const ScheduledGovernanceRunSummary({
    required this.tenantId,
    required this.runAt,
    required this.expiredGrantsRevoked,
    required this.retentionApproachingAlerts,
    required this.autoArchivedDocuments,
    required this.overdueReviewsFlagged,
    required this.notifications,
  });
}

/// Scheduled lifecycle job runner (designed for daily Cloud Scheduler / Cron execution).
class ScheduledGovernanceJobRunner {
  static Future<ScheduledGovernanceRunSummary> runDailyTenantGovernanceJobs({
    required AuthSessionContext schedulerSession,
    required TenantGovernanceRepository repository,
    required List<TmgVaultDocument> tenantDocuments,
    required List<DocumentShareGrant> mutableGrants,
    int retentionWarningWindowDays = 30,
    int reviewSlaHours = 48,
    DateTime? atTime,
  }) async {
    final now = atTime ?? DateTime.now();
    final notifications = <GovernanceNotificationEvent>[];
    int expiredGrants = 0;
    int retentionAlerts = 0;
    int overdueReviews = 0;
    // Job 1: Expire stale magic links & share grants
    for (int i = 0; i < mutableGrants.length; i++) {
      final g = mutableGrants[i];
      if (!g.revoked && g.expiresAt != null && !now.isBefore(g.expiresAt!)) {
        mutableGrants[i] = g.copyWith(revoked: true);
        expiredGrants++;
        notifications.add(
          GovernanceNotificationEvent(
            id: 'ntf_${now.microsecondsSinceEpoch}_${notifications.length}',
            tenantId: schedulerSession.tenantId,
            type: 'GrantExpired',
            entityId: g.documentId,
            recipientUserId: g.grantedBy,
            title: 'External/Share Access Expired',
            message: 'Access for ${g.recipientName} (${g.recipientId}) expired and was revoked.',
            createdAt: now,
          ),
        );
      }
    }
    // Job 2: Retention lifecycle sweep + upcoming expiry reminders
    final sweep = await ComplianceOperationsService.runRetentionLifecycleSweep(
      session: schedulerSession,
      repository: repository,
      tenantDocuments: tenantDocuments,
      atTime: now,
    );
    for (final doc in tenantDocuments) {
      if (doc.tenantId != null &&
          doc.tenantId!.isNotEmpty &&
          doc.tenantId != schedulerSession.tenantId) {
        continue;
      }
      final policy = repository.retentionForDocument(schedulerSession, doc.id);
      if (policy == null || policy.legalHoldEnabled) continue;
      final expiry = policy.retentionExpiryFrom(doc.createdAt);
      final daysUntilExpiry = expiry.difference(now).inDays;
      if (daysUntilExpiry >= 0 && daysUntilExpiry <= retentionWarningWindowDays) {
        retentionAlerts++;
        notifications.add(
          GovernanceNotificationEvent(
            id: 'ntf_${now.microsecondsSinceEpoch}_${notifications.length}',
            tenantId: schedulerSession.tenantId,
            type: 'RetentionExpiryApproaching',
            entityId: doc.id,
            recipientUserId: doc.ownerId,
            title: 'Retention Policy Expiring Soon',
            message:
                '"${doc.title}" (${policy.name}) expires in $daysUntilExpiry day(s) on ${expiry.toIso8601String().split('T').first}.',
            createdAt: now,
          ),
        );
      }
    }
    // Job 3: Overdue approval SLA reminder checks
    for (final wf in repository.workflowsForSession(schedulerSession)) {
      if ((wf.status == 'submitted' || wf.status == 'in_review') &&
          wf.submittedAt != null) {
        final ageHours = now.difference(wf.submittedAt!).inHours;
        if (ageHours >= reviewSlaHours) {
          overdueReviews++;
          notifications.add(
            GovernanceNotificationEvent(
              id: 'ntf_${now.microsecondsSinceEpoch}_${notifications.length}',
              tenantId: schedulerSession.tenantId,
              type: 'ReviewDue',
              entityId: wf.documentId,
              recipientUserId: wf.submittedBy ?? schedulerSession.uid,
              title: 'Document Approval Overdue (${ageHours}h)',
              message:
                  'Workflow ${wf.id} has been awaiting approval for $ageHours hours (SLA: ${reviewSlaHours}h).',
              createdAt: now,
            ),
          );
        }
      }
    }
    repository.appendOperationalAudit(
      session: schedulerSession,
      entityId: schedulerSession.tenantId,
      entityType: 'scheduled_jobs',
      action: 'DailyGovernanceJobsCompleted',
      metadata: {
        'expiredGrantsRevoked': expiredGrants,
        'retentionApproachingAlerts': retentionAlerts,
        'autoArchivedDocuments': sweep.autoArchivedCount,
        'overdueReviewsFlagged': overdueReviews,
      },
    );
    return ScheduledGovernanceRunSummary(
      tenantId: schedulerSession.tenantId,
      runAt: now,
      expiredGrantsRevoked: expiredGrants,
      retentionApproachingAlerts: retentionAlerts,
      autoArchivedDocuments: sweep.autoArchivedCount,
      overdueReviewsFlagged: overdueReviews,
      notifications: notifications,
    );
  }
}
