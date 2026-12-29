import '../../features/ai_center/domain/enterprise_document.dart';
import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../crm/enterprise_crm_pipeline_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../resilience/self_healing_resilience_engine.dart';

enum NotificationCategory {
  approvals('Approvals'),
  tasksSla('Tasks & SLA'),
  hrLeave('HR & Leave'),
  documents('Documents'),
  crmFollowUp('CRM Follow-Ups'),
  assetsWarranty('Assets & Warranty'),
  governance('Governance');

  final String label;
  const NotificationCategory(this.label);
}

enum NotificationSeverity {
  critical('CRITICAL', 3),
  high('HIGH', 2),
  medium('MEDIUM', 1);

  final String code;
  final int rank;
  const NotificationSeverity(this.code, this.rank);
}

class EnterpriseNotificationItem {
  final String id;
  final String businessId;
  final NotificationCategory category;
  final NotificationSeverity severity;
  final String title;
  final String subtitle;
  final bool isRead;

  const EnterpriseNotificationItem({
    required this.id,
    required this.businessId,
    required this.category,
    required this.severity,
    required this.title,
    required this.subtitle,
    this.isRead = false,
  });
}

/// Phase 11.2 (v3.82.0): Cross-Module Enterprise Notification & Alert Center
class EnterpriseNotificationCenterEngine {
  static final Set<String> _readIds = <String>{};

  static List<EnterpriseNotificationItem> feedForBusiness(
    String businessId, {
    DateTime? nowOverride,
  }) {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    final clean = businessId.trim();
    final raw = <EnterpriseNotificationItem>[];

    // 1. Governance Kill Switch check
    if (!SelfHealingResilienceEngine.isSelfHealingEnabled) {
      raw.add(
        EnterpriseNotificationItem(
          id: 'notif_kill_switch_$clean',
          businessId: clean,
          category: NotificationCategory.governance,
          severity: NotificationSeverity.critical,
          title: 'Autonomous Self-Healing Kill Switch Paused',
          subtitle:
              'Background queue & offline sync recovery is currently disabled.',
        ),
      );
    }

    // 2. Tasks & SLA escalations
    for (final t in EnterpriseTaskApprovalEngine.tasksForBusiness(clean)) {
      if (t.status == EnterpriseTaskStatus.escalated || t.isOverdue(now)) {
        raw.add(
          EnterpriseNotificationItem(
            id: 'notif_task_${t.id}',
            businessId: clean,
            category: NotificationCategory.tasksSla,
            severity: NotificationSeverity.high,
            title: 'Overdue / Escalated Task: ${t.title}',
            subtitle: 'Assigned to ${t.assigneeName} (${t.status.code})',
          ),
        );
      }
    }

    // 3. Pending Manager Approvals
    for (final req in EnterpriseTaskApprovalEngine.pendingApprovalsForBusiness(
      clean,
    )) {
      raw.add(
        EnterpriseNotificationItem(
          id: 'notif_apr_${req.id}',
          businessId: clean,
          category: NotificationCategory.approvals,
          severity: NotificationSeverity.high,
          title: 'Approval Due: ${req.title}',
          subtitle:
              '${req.currencyCode} ${req.amount.toStringAsFixed(0)} • Requested by ${req.requestedBy}',
        ),
      );
    }

    // 4. HR Leave Requests
    for (final lv in EnterpriseHrWorkforceEngine.leavesFor(clean)) {
      if (lv.status == 'PENDING') {
        raw.add(
          EnterpriseNotificationItem(
            id: 'notif_leave_${lv.id}',
            businessId: clean,
            category: NotificationCategory.hrLeave,
            severity: NotificationSeverity.medium,
            title: 'Leave Request: ${lv.workerName} (${lv.leaveType})',
            subtitle: '${lv.daysRequested} day(s) awaiting manager approval.',
          ),
        );
      }
    }

    // 5. Documents In Review
    for (final doc in EnterpriseDocumentCenterService.documentsForBusiness(
      clean,
    )) {
      if (doc.businessId == clean &&
          doc.documentStatus == DocumentWorkflowStatus.inReview) {
        raw.add(
          EnterpriseNotificationItem(
            id: 'notif_doc_${doc.id}',
            businessId: clean,
            category: NotificationCategory.documents,
            severity: NotificationSeverity.medium,
            title: 'Document Awaiting Approval & E-Sign: ${doc.title}',
            subtitle: 'Version ${doc.version} • ${doc.category}',
          ),
        );
      }
    }

    // 6. CRM Follow-Ups due within 24 hours
    for (final deal in EnterpriseCrmPipelineEngine.dealsForBusiness(clean)) {
      if (deal.isOpen && deal.nextFollowUpUtc != null) {
        final hoursUntil = deal.nextFollowUpUtc!.difference(now).inHours;
        if (hoursUntil <= 24) {
          raw.add(
            EnterpriseNotificationItem(
              id: 'notif_crm_${deal.id}',
              businessId: clean,
              category: NotificationCategory.crmFollowUp,
              severity: hoursUntil < 0
                  ? NotificationSeverity.high
                  : NotificationSeverity.medium,
              title: 'CRM Follow-Up Due: ${deal.companyName}',
              subtitle:
                  '${deal.leadName} • ${deal.currencyCode} ${deal.dealValue.toStringAsFixed(0)} (${deal.stage.label})',
            ),
          );
        }
      }
    }

    // 7. Asset Maintenance & Warranty Alerts
    for (final ast in EnterpriseAssetLifecycleEngine.assetsForBusiness(clean)) {
      if (ast.isMaintenanceDue(now)) {
        raw.add(
          EnterpriseNotificationItem(
            id: 'notif_ast_maint_${ast.id}',
            businessId: clean,
            category: NotificationCategory.assetsWarranty,
            severity: NotificationSeverity.high,
            title: 'Preventive Maintenance Due: ${ast.assetTag} (${ast.name})',
            subtitle:
                'Category: ${ast.category} • Schedule technician service.',
          ),
        );
      }
      if (ast.isWarrantyExpiringSoon(now)) {
        raw.add(
          EnterpriseNotificationItem(
            id: 'notif_ast_war_${ast.id}',
            businessId: clean,
            category: NotificationCategory.assetsWarranty,
            severity: NotificationSeverity.medium,
            title: 'Warranty Expiring Soon: ${ast.assetTag} (${ast.name})',
            subtitle: 'Review vendor renewal or extended service coverage.',
          ),
        );
      }
    }

    final mapped =
        raw
            .map(
              (item) => EnterpriseNotificationItem(
                id: item.id,
                businessId: item.businessId,
                category: item.category,
                severity: item.severity,
                title: item.title,
                subtitle: item.subtitle,
                isRead: _readIds.contains(item.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.severity.rank.compareTo(a.severity.rank));

    return mapped;
  }

  static int unreadCount(String businessId, {DateTime? nowOverride}) {
    return feedForBusiness(
      businessId,
      nowOverride: nowOverride,
    ).where((n) => !n.isRead).length;
  }

  static void markRead(String notificationId) {
    _readIds.add(notificationId.trim());
  }

  static void markAllRead(String businessId, {DateTime? nowOverride}) {
    for (final n in feedForBusiness(businessId, nowOverride: nowOverride)) {
      _readIds.add(n.id);
    }
  }

  static void resetForTesting() {
    _readIds.clear();
  }
}
