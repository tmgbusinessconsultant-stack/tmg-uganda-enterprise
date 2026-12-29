// F2 family: docs/families/F2.md
import 'package:flutter/material.dart';

import '../../domain/document_permissions.dart';
import '../../domain/enterprise_document.dart';
import '../../services/document_sharing_service.dart';

void showDocumentShareDialog({
  required BuildContext context,
  required TmgUserContext user,
  required EnterpriseDocument document,
  required VoidCallback onUpdated,
}) {
  String targetType = 'Branch';
  String accessLevel = 'View';
  final targetCtrl = TextEditingController();
  final expiryDaysCtrl = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Internal Document Sharing'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField(
                isExpanded: true,
                initialValue: targetType,
                decoration: const InputDecoration(
                  labelText: 'Share Target Type',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items:
                    const ['User', 'Team', 'Department', 'Branch', 'Business']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                onChanged: (v) {
                  if (v != null) setD(() => targetType = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: targetCtrl,
                decoration: const InputDecoration(
                  labelText: 'Recipient Name / Branch / Team *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField(
                isExpanded: true,
                initialValue: accessLevel,
                decoration: const InputDecoration(
                  labelText: 'Permission Level',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const ['View', 'Comment', 'Edit', 'Approve', 'Owner']
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setD(() => accessLevel = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: expiryDaysCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Expire After Days (Optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              if (targetCtrl.text.trim().isEmpty) return;
              DocumentSharingService.instance.shareDocument(
                user: user,
                documentId: document.id,
                targetType: targetType,
                targetLabel: targetCtrl.text.trim(),
                accessLevel: accessLevel,
                expiresInDays: int.tryParse(expiryDaysCtrl.text.trim()),
              );
              onUpdated();
              Navigator.pop(ctx);
            },
            child: const Text('Grant Access'),
          ),
        ],
      ),
    ),
  );
}
