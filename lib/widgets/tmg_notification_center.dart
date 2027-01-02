import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/messaging/conversation_authorization_service.dart';
import '../services/offline/tmg_store.dart';

class TmgNotificationCenter extends StatelessWidget {
  final TmgStore store;
  final bool iconOnly;
  final String Function(int alertCount)? labelBuilder;
  const TmgNotificationCenter({
    super.key,
    required this.store,
    this.iconOnly = false,
    this.labelBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final alerts = [
      ...store.platformAdminAlerts,
      ...store.activeClientAlerts.where((a) => a.severity != 'INFO'),
    ];
    final notificationLabel =
        labelBuilder?.call(alerts.length) ?? 'Alerts (${alerts.length})';
    final button = OutlinedButton.icon(
      style: iconOnly
          ? OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
              side: BorderSide.none,
            )
          : null,
      onPressed: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (ctx) => Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.notifications_active,
                            color: TmgColors.primaryNavy,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'TMG ENTERPRISE ALERTS (${alerts.length})',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                if (alerts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'All workspaces, stock levels, and payments are healthy!',
                        style: TextStyle(
                          color: TmgColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: alerts.length,
                      itemBuilder: (_, i) {
                        final a = alerts[i];
                        final isRed = a.severity == 'RED';
                        final isYellow = a.severity == 'YELLOW';
                        final bg = isRed
                            ? TmgColors.negativeSurface
                            : isYellow
                            ? TmgColors.warningSurface
                            : TmgColors.infoSurface;
                        final ic = isRed
                            ? TmgColors.statusRed
                            : isYellow
                            ? TmgColors.accentGold
                            : TmgColors.primaryNavy;
                        return Card(
                          color: bg,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: ic.withValues(alpha: 0.35)),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: Icon(
                              isRed
                                  ? Icons.error_outline
                                  : Icons.notifications_active_outlined,
                              color: ic,
                            ),
                            title: Text(
                              a.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              a.message,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onTap: () {
                              final targetBizId = a.businessId;
                              if (targetBizId != null &&
                                  targetBizId.isNotEmpty) {
                                final targetMatch = store.businesses.where(
                                  (b) => b.id == targetBizId,
                                );
                                if (targetMatch.isNotEmpty &&
                                    ConversationAuthorizationService.canSwitchBusiness(
                                      targetBusiness: targetMatch.first,
                                      currentUserRole: store.currentUserRole,
                                      activeWorkerId: store.activeWorkerId,
                                    )) {
                                  store.switchActiveBusiness(targetBizId);
                                }
                              }
                              Navigator.pop(ctx);
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
      icon: Icon(
        Icons.notifications_active,
        size: 20,
        color: alerts.isNotEmpty ? TmgColors.statusRed : TmgColors.primaryNavy,
        semanticLabel: notificationLabel,
      ),
      label: iconOnly
          ? const SizedBox.shrink()
          : Text(
              'Alerts (${alerts.length})',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
    );
    return iconOnly
        ? Tooltip(
            message: notificationLabel,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(child: button),
            ),
          )
        : button;
  }
}
