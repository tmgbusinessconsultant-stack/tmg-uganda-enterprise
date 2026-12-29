// F6 family: docs/families/F6.md
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/document_permissions.dart';
import '../../services/document_audit_service.dart';

class DocumentAuditTab extends StatelessWidget {
  final TmgUserContext user;
  const DocumentAuditTab({super.key, required this.user});
  @override
  Widget build(BuildContext context) {
    final events = DocumentAuditService.instance.eventsForUser(user);
    if (events.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No document audit events recorded yet.'),
        ),
      );
    }
    return Column(
      children: events
          .take(50)
          .map(
            (ev) => Card(
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.history_edu,
                  color: TmgColors.primaryNavy,
                  size: 20,
                ),
                title: Text(
                  '${ev.action} \u2022 ${ev.documentTitle}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  '${ev.details} (${DateFormat('dd MMM HH:mm').format(ev.timestamp)})',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
