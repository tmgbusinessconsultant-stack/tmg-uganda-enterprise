import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tmg_components.dart';
import '../../../services/offline/tmg_store.dart';
import '../../ai_center/domain/document_permissions.dart';
import '../../ai_center/domain/enterprise_document.dart';
import '../../ai_center/services/document_governance_service.dart';
import '../../ai_center/services/enterprise_document_center_service.dart';

class EnterpriseDocumentCenterCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final TmgUserContext? currentUser;
  final TmgStore? store;

  const EnterpriseDocumentCenterCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currentUser,
    this.store,
  });

  @override
  State<EnterpriseDocumentCenterCard> createState() =>
      _EnterpriseDocumentCenterCardState();
}

class _EnterpriseDocumentCenterCardState
    extends State<EnterpriseDocumentCenterCard> {
  String? _statusMessage;
  bool _isErrorStatus = false;
  String _searchQuery = '';
  String _statusFilter = 'ALL'; // ALL | IN_REVIEW | APPROVED | SIGNED

  TmgUserContext get _resolvedActor {
    if (widget.currentUser != null) {
      return widget.currentUser!;
    }
    if (widget.store != null) {
      return TmgUserContext.fromStore(widget.store!);
    }
    return TmgUserContext.readOnlyViewer(
      businessId: widget.businessId,
      userName: 'Unverified Session (Read-Only)',
    );
  }

  /// TMG-050: Explicit Revision Editor Dialog (replaces blind text append).
  void _showRevisionDialog(TmgUserContext actor, EnterpriseDocument doc) {
    final contentCtrl = TextEditingController(text: doc.contentPlainText);
    final summaryCtrl = TextEditingController();
    String? errorText;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Commit New Revision (${doc.title})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current Version: ${doc.version} • Editor: ${actor.userName}',
                  style: TmgType.caption,
                ),
                const SizedBox(height: TmgSpacing.sm),
                TextField(
                  key: const Key('doc_revision_summary_field'),
                  controller: summaryCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Change Summary *',
                    hintText: 'Describe what changed in this revision',
                  ),
                ),
                const SizedBox(height: TmgSpacing.sm),
                TextField(
                  key: const Key('doc_revision_content_field'),
                  controller: contentCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Document Content *',
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: TmgSpacing.sm),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: TmgColors.negative,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_doc_revision_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: () async {
                final summary = summaryCtrl.text.trim();
                final body = contentCtrl.text.trim();
                if (summary.isEmpty) {
                  setDialogState(
                    () => errorText = 'Change summary is required.',
                  );
                  return;
                }
                if (body.isEmpty) {
                  setDialogState(
                    () => errorText = 'Document content cannot be empty.',
                  );
                  return;
                }
                Navigator.pop(dCtx);
                try {
                  final updated =
                      await EnterpriseDocumentCenterService.commitRevision(
                        user: actor,
                        documentId: doc.id,
                        updatedPlainText: body,
                        changeSummary: summary,
                      );
                  if (!mounted || updated == null) return;
                  setState(() {
                    _isErrorStatus = false;
                    _statusMessage =
                        'Committed ${updated.version} for "${updated.title}".';
                  });
                } catch (e) {
                  if (!mounted) return;
                  setState(() {
                    _isErrorStatus = true;
                    _statusMessage = e.toString();
                  });
                }
              },
              child: const Text('Commit Revision'),
            ),
          ],
        ),
      ),
    );
  }

  /// TMG-050 & TMG-051: Document Detail, Version History & Signature Evidence Sheet.
  void _showDocumentDetailsDialog(
    TmgUserContext actor,
    EnterpriseDocument doc,
    bool canEdit,
  ) {
    final gov = DocumentGovernanceService.instance.recordFor(doc.id);
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text('${doc.title} (${doc.version})'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: TmgSpacing.sm,
                  runSpacing: TmgSpacing.xs,
                  children: [
                    TmgStatusBadge(
                      label: doc.documentStatus.label,
                      tone: doc.documentStatus == DocumentWorkflowStatus.approved
                          ? TmgBadgeTone.positive
                          : TmgBadgeTone.warning,
                    ),
                    TmgStatusBadge(
                      label: gov.signatureStatus == 'signed'
                          ? 'E-Signed'
                          : 'Awaiting Signature',
                      tone: gov.signatureStatus == 'signed'
                          ? TmgBadgeTone.positive
                          : TmgBadgeTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: TmgSpacing.sm),
                Text(
                  'Owner: ${doc.createdBy} • Category: ${doc.category}',
                  style: TmgType.caption,
                ),
                const Divider(height: TmgSpacing.md),
                const Text('DOCUMENT CONTENT', style: TmgType.kpiLabel),
                const SizedBox(height: TmgSpacing.xs),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(TmgSpacing.smd),
                  decoration: BoxDecoration(
                    color: TmgColors.background,
                    borderRadius: BorderRadius.circular(TmgRadius.sm),
                    border: Border.all(color: TmgColors.border),
                  ),
                  child: Text(doc.contentPlainText, style: TmgType.bodySm),
                ),
                const SizedBox(height: TmgSpacing.md),
                const Text('ELECTRONIC SIGNATURE EVIDENCE', style: TmgType.kpiLabel),
                const SizedBox(height: TmgSpacing.xs),
                if (gov.signatures.isEmpty)
                  const Text(
                    'No electronic signatures recorded yet.',
                    style: TmgType.caption,
                  )
                else
                  ...gov.signatures.map(
                    (sig) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'Signed by ${sig.signerName} (${sig.signerUserId}) • ${DateFormat('dd MMM yyyy HH:mm').format(sig.signedAtUtc)} UTC • Hash: ${sig.signatureHash.substring(0, 12)}...',
                        style: TmgType.caption.copyWith(
                          color: TmgColors.positive,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: TmgSpacing.md),
                const Text('VERSION HISTORY', style: TmgType.kpiLabel),
                const SizedBox(height: TmgSpacing.xs),
                ...doc.versions.whereType<DocumentVersion>().map(
                      (v) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${v.versionLabel} • ${v.changeSummary}',
                          style: TmgType.label,
                        ),
                        subtitle: Text(
                          'By ${v.editorName} • ${DateFormat('dd MMM HH:mm').format(v.timestampUtc)} UTC',
                          style: TmgType.caption,
                        ),
                        trailing: canEdit && v.versionLabel != doc.version
                            ? TextButton(
                                onPressed: () async {
                                  Navigator.pop(dCtx);
                                  await EnterpriseDocumentCenterService.restoreVersion(
                                    user: actor,
                                    documentId: doc.id,
                                    targetVersionLabel: v.versionLabel,
                                  );
                                  if (!mounted) return;
                                  setState(() {
                                    _isErrorStatus = false;
                                    _statusMessage =
                                        'Restored ${v.versionLabel} as new revision for "${doc.title}".';
                                  });
                                },
                                child: const Text('Restore'),
                              )
                            : null,
                      ),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actor = _resolvedActor;
    final canCreate = actor.hasPermission(DocumentPermission.createDocuments);
    final canEdit = actor.hasPermission(DocumentPermission.editDocuments);
    final canApproveAndSign = actor.hasPermission(
      DocumentPermission.approveDocuments,
    );

    final summary = EnterpriseDocumentCenterService.summarizeBusiness(
      widget.businessId,
    );
    final allDocs = EnterpriseDocumentCenterService.documentsForBusiness(
      widget.businessId,
    );

    final q = _searchQuery.trim().toLowerCase();
    final docs = allDocs.where((doc) {
      final gov = DocumentGovernanceService.instance.recordFor(doc.id);
      final isSigned =
          gov.signatureStatus == 'signed' || gov.signatures.isNotEmpty;
      if (_statusFilter == 'IN_REVIEW' &&
          doc.documentStatus != DocumentWorkflowStatus.inReview) {
        return false;
      }
      if (_statusFilter == 'APPROVED' &&
          doc.documentStatus != DocumentWorkflowStatus.approved) {
        return false;
      }
      if (_statusFilter == 'SIGNED' && !isSigned) {
        return false;
      }
      if (q.isEmpty) return true;
      return doc.title.toLowerCase().contains(q) ||
          doc.category.toLowerCase().contains(q) ||
          (doc.documentType ?? '').toLowerCase().contains(q);
    }).toList();

    return Container(
      key: const Key('enterprise_document_center_card'),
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
                Icons.folder_special_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Enterprise Document Center (SOPs, Contracts & E-Sign)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${summary.totalDocuments} Docs • ${summary.signedCount} Signed',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                canApproveAndSign
                    ? Icons.verified_user_outlined
                    : Icons.lock_outline,
                size: 14,
                color: canApproveAndSign
                    ? TmgColors.positive
                    : const Color(0xFF64748B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Actor: ${actor.userName} (${actor.roleCode})${canApproveAndSign ? '' : ' • Read-Only Mode'}',
                  key: const Key('document_center_actor_badge'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _statChip(
                'In Review',
                summary.inReviewCount.toString(),
                TmgColors.warning,
              ),
              _statChip(
                'Approved',
                summary.approvedCount.toString(),
                const Color(0xFF16A34A),
              ),
              _statChip(
                'E-Signed',
                summary.signedCount.toString(),
                TmgColors.positive,
              ),
              _statChip(
                'Versions',
                summary.totalVersions.toString(),
                const Color(0xFF0F294A),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '1-TAP INDUSTRY COMPLIANCE TEMPLATES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: EnterpriseDocumentCenterService.complianceTemplates.map((
              tpl,
            ) {
              return ActionChip(
                key: ValueKey('create_doc_tpl_${tpl.id}'),
                avatar: const Icon(Icons.note_add_outlined, size: 14),
                label: Text(
                  '${tpl.sector}: ${tpl.documentType}',
                  style: const TextStyle(fontSize: 11),
                ),
                onPressed: canCreate
                    ? () async {
                        try {
                          final created =
                              await EnterpriseDocumentCenterService.createFromTemplate(
                                user: actor,
                                template: tpl,
                              );
                          if (!mounted) return;
                          setState(() {
                            _isErrorStatus = false;
                            _statusMessage =
                                'Created "${created.title}" (${created.version}) — In Review.';
                          });
                        } catch (e) {
                          if (!mounted) return;
                          setState(() {
                            _isErrorStatus = true;
                            _statusMessage = e.toString();
                          });
                        }
                      }
                    : null,
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          TmgSearchFilterToolbar(
            searchHint: 'Search documents by title, type, or category...',
            searchQuery: _searchQuery,
            onSearchChanged: (v) => setState(() => _searchQuery = v),
            filterChips: [
              for (final f in const [
                ('ALL', 'All'),
                ('IN_REVIEW', 'In Review'),
                ('APPROVED', 'Approved'),
                ('SIGNED', 'E-Signed'),
              ])
                FilterChip(
                  label: Text(f.$2, style: const TextStyle(fontSize: 11)),
                  selected: _statusFilter == f.$1,
                  onSelected: (_) => setState(() => _statusFilter = f.$1),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (docs.isEmpty)
            const TmgEmptyState(
              message: 'No controlled documents match the current search or filter.',
            )
          else
            ...docs.take(6).map((doc) {
              final gov = DocumentGovernanceService.instance.recordFor(doc.id);
              final isSigned =
                  gov.signatureStatus == 'signed' || gov.signatures.isNotEmpty;
              return Container(
                key: ValueKey('controlled_doc_row_${doc.id}'),
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${doc.title} (${doc.version})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F294A),
                            ),
                          ),
                        ),
                        TmgStatusBadge(
                          label: isSigned
                              ? 'APPROVED & SIGNED'
                              : doc.documentStatus.label,
                          tone: isSigned
                              ? TmgBadgeTone.positive
                              : TmgBadgeTone.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          key: ValueKey('inspect_doc_btn_${doc.id}'),
                          onPressed: () =>
                              _showDocumentDetailsDialog(actor, doc, canEdit),
                          icon: const Icon(Icons.visibility_outlined, size: 14),
                          label: const Text(
                            'Inspect & History',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        if (canEdit)
                          OutlinedButton.icon(
                            key: ValueKey('revise_doc_btn_${doc.id}'),
                            onPressed: () => _showRevisionDialog(actor, doc),
                            icon: const Icon(Icons.history_edu, size: 14),
                            label: const Text(
                              'New Revision',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        if (!isSigned && canApproveAndSign)
                          ElevatedButton.icon(
                            key: ValueKey('approve_sign_doc_btn_${doc.id}'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F294A),
                              foregroundColor: TmgColors.onBrand,
                            ),
                            onPressed: () async {
                              final err =
                                  await EnterpriseDocumentCenterService.approveAndSign(
                                    user: actor,
                                    documentId: doc.id,
                                  );
                              if (!mounted) return;
                              setState(() {
                                _isErrorStatus = err != null;
                                _statusMessage =
                                    err ??
                                    'Approved & Electronically Signed "${doc.title}" (${doc.version}).';
                              });
                            },
                            icon: const Icon(Icons.draw_outlined, size: 14),
                            label: const Text(
                              'Approve & E-Sign',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          if (_statusMessage != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('document_center_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: (_isErrorStatus ? TmgColors.negative : TmgColors.positive)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (_isErrorStatus
                          ? TmgColors.negative
                          : TmgColors.positive)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                _statusMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F294A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

