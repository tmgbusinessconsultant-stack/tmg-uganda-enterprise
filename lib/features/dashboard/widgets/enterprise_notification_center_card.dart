import 'package:flutter/material.dart';

import '../../../services/notifications/enterprise_notification_center_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseNotificationCenterCard extends StatefulWidget {
  final String businessId;

  const EnterpriseNotificationCenterCard({super.key, required this.businessId});

  @override
  State<EnterpriseNotificationCenterCard> createState() =>
      _EnterpriseNotificationCenterCardState();
}

class _EnterpriseNotificationCenterCardState
    extends State<EnterpriseNotificationCenterCard> {
  @override
  Widget build(BuildContext context) {
    final feed = EnterpriseNotificationCenterEngine.feedForBusiness(
      widget.businessId,
    );
    final unread = feed.where((n) => !n.isRead).length;

    return Container(
      key: const Key('enterprise_notification_center_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Enterprise Cross-Module Notification Center',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Container(
                key: const Key('notification_unread_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: unread > 0
                      ? TmgColors.warning.withValues(alpha: 0.14)
                      : TmgColors.positive.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unread Unread',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: unread > 0 ? TmgColors.warning : TmgColors.positive,
                  ),
                ),
              ),
              if (unread > 0) ...[
                const SizedBox(width: 6),
                TextButton(
                  key: const ValueKey('mark_all_notifications_read_btn'),
                  onPressed: () {
                    setState(() {
                      EnterpriseNotificationCenterEngine.markAllRead(
                        widget.businessId,
                      );
                    });
                  },
                  child: const Text(
                    'Acknowledge All',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (feed.isEmpty)
            const Text(
              'All cross-module operations clear — 0 pending approvals, overdue tasks, or asset alerts.',
              style: TextStyle(
                fontSize: 12,
                color: TmgColors.positive,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            ...feed.take(6).map((item) {
              final sevColor = item.severity == NotificationSeverity.critical
                  ? TmgColors.negative
                  : item.severity == NotificationSeverity.high
                  ? TmgColors.warning
                  : const Color(0xFF0F294A);
              return Container(
                key: ValueKey('notif_row_${item.id}'),
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: item.isRead
                      ? const Color(0xFFF8FAFC)
                      : sevColor.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '[${item.category.label}] ${item.title}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                              color: sevColor,
                            ),
                          ),
                          Text(
                            item.subtitle,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!item.isRead)
                      TextButton(
                        key: ValueKey('mark_read_btn_${item.id}'),
                        onPressed: () {
                          setState(() {
                            EnterpriseNotificationCenterEngine.markRead(
                              item.id,
                            );
                          });
                        },
                        child: const Text(
                          'Dismiss',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
