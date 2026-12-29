// F7 family: docs/families/F7.md
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/document_governance_models.dart';
import '../../../models/personal_finance_models.dart';
import '../../../services/governance/enterprise_collaboration_service.dart';
import '../../../services/governance/enterprise_document_governance_service.dart';

/// Permission-aware document review panel enforcing UI controls backed by service-layer authorization.
class DocumentReviewGovernanceSheet extends StatelessWidget {
  final TmgVaultDocument document;
  final String tierKey;
  final String actorId;
  final WorkflowRole? actorRole;
  final String? magicLinkToken;
  final EnterpriseCollaborationService collaborationService;
  final EnterpriseDocumentGovernanceService governanceService;
  final VoidCallback? onEditPressed;
  final VoidCallback? onSharePressed;
  final VoidCallback? onDeletePressed;
  final VoidCallback? onCommentPressed;

  const DocumentReviewGovernanceSheet({
    super.key,
    required this.document,
    required this.tierKey,
    required this.actorId,
    this.actorRole,
    this.magicLinkToken,
    required this.collaborationService,
    required this.governanceService,
    this.onEditPressed,
    this.onSharePressed,
    this.onDeletePressed,
    this.onCommentPressed,
  });

  @override
  Widget build(BuildContext context) {
    final access = collaborationService.checkAccess(
      document: document,
      actorId: actorId,
      actorRole: actorRole,
      magicLinkToken: magicLinkToken,
    );

    if (!access.canView) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Access Denied: You do not have permission to view this document.',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    final comments = collaborationService.activeCommentsForDocument(
      document.id,
    );
    final retention = governanceService.retentionPolicyForDocument(document.id);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (access.isExternalReviewer)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TmgColors.warningSurface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'External Reviewer Mode: View & Comment Only (Editing, Sharing & Deletion Disabled)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            Text(
              document.title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'Access Source: ${access.source} | Folder: ${document.folder}',
              style: const TextStyle(fontSize: 12, color: TmgColors.textMuted),
            ),
            if (retention != null) ...[
              const SizedBox(height: 6),
              Text(
                'Retention Lock: ${retention.name} (${retention.retentionYears} yrs)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (access.canComment)
                  OutlinedButton.icon(
                    onPressed: onCommentPressed,
                    icon: const Icon(Icons.comment_outlined, size: 16),
                    label: Text('Comment (${comments.length})'),
                  ),
                if (access.canEdit)
                  ElevatedButton.icon(
                    onPressed: onEditPressed,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                if (access.canShare)
                  OutlinedButton.icon(
                    onPressed: onSharePressed,
                    icon: const Icon(Icons.share_outlined, size: 16),
                    label: const Text('Share'),
                  ),
                if (access.canDelete)
                  OutlinedButton.icon(
                    onPressed: onDeletePressed,
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Delete'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
