import 'package:flutter/material.dart';

import '../../ai_center/domain/document_permissions.dart';
import '../../ai_center/services/document_governance_service.dart';
import '../../ai_center/services/enterprise_document_center_service.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/offline/tmg_store.dart';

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

  /// Resolves the authenticated actor strictly from an injected trusted
  /// context or verified TmgStore session; never fabricates BOSS privileges.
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
    final docs = EnterpriseDocumentCenterService.documentsForBusiness(
      widget.businessId,
    );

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
          const Text(
            'CONTROLLED DOCUMENTS, VERSION HISTORY & E-SIGNATURES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          ...docs.take(4).map((doc) {
            final gov = DocumentGovernanceService.instance.recordFor(doc.id);
            final isSigned =
                gov.signatureStatus == 'signed' || gov.signatures.isNotEmpty;
            return Container(
              key: ValueKey('controlled_doc_row_${doc.id}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                      Text(
                        isSigned
                            ? 'APPROVED & SIGNED'
                            : doc.documentStatus.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSigned
                              ? TmgColors.positive
                              : TmgColors.warning,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (canEdit)
                        OutlinedButton.icon(
                          key: ValueKey('revise_doc_btn_${doc.id}'),
                          onPressed: () async {
                            try {
                              final updated =
                                  await EnterpriseDocumentCenterService.commitRevision(
                                    user: actor,
                                    documentId: doc.id,
                                    updatedPlainText:
                                        '${doc.contentPlainText}\n• Revision submitted by ${actor.userName}.',
                                    changeSummary: 'Controlled document revision',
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
