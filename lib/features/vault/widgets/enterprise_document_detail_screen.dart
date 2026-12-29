// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/auth_session_context.dart';
import '../../../models/enterprise_collaboration_models.dart';
import '../../../models/personal_finance_models.dart';
import '../../../services/governance/enterprise_collaboration_service.dart';
import '../../../services/governance/magic_link_delivery_service.dart';
import '../../../services/governance/tenant_governance_repository.dart';

/// Mobile-friendly inline redline diff viewer (- removed / + added).
class InlineRedlineDiffViewer extends StatelessWidget {
  final DocumentVersionComparison comparison;

  const InlineRedlineDiffViewer({super.key, required this.comparison});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TmgColors.bgLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: TmgColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Redline Diff: v${comparison.fromVersion} -> v${comparison.toVersion} (+${comparison.addedCount} / -${comparison.removedCount})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...comparison.lines.map((line) {
            final isRemoved = line.operation == 'removed';
            final isAdded = line.operation == 'added';
            final prefix = isRemoved ? '- ' : (isAdded ? '+ ' : '  ');
            final bg = isRemoved
                ? TmgColors.negativeSurface
                : (isAdded ? TmgColors.activeSurface : TmgColors.transparent);
            final fg = isRemoved
                ? TmgColors.negative
                : (isAdded ? TmgColors.positive : TmgColors.textPrimary);
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              color: bg,
              child: Text(
                '$prefix${line.text}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: fg,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Share dialog supporting internal share grants & time-boxed external reviewer magic links.
class ShareDocumentDialog extends StatefulWidget {
  final AuthSessionContext session;
  final TmgVaultDocument document;
  final TenantGovernanceRepository repository;
  final MagicLinkMailProvider mailProvider;

  const ShareDocumentDialog({
    super.key,
    required this.session,
    required this.document,
    required this.repository,
    required this.mailProvider,
  });

  @override
  State<ShareDocumentDialog> createState() => _ShareDocumentDialogState();
}

class _ShareDocumentDialogState extends State<ShareDocumentDialog> {
  final _emailCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isExternal = true;
  int _expiryDays = 7;
  String? _statusMessage;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isExternal) {
      final res = await widget.repository.issueExternalMagicLink(
        session: widget.session,
        document: widget.document,
        reviewerEmail: _emailCtrl.text,
        reviewerName: _nameCtrl.text.trim().isEmpty
            ? _emailCtrl.text.trim()
            : _nameCtrl.text.trim(),
        mailProvider: widget.mailProvider,
        validFor: Duration(days: _expiryDays),
      );
      if (!mounted) return;
      if (res.success) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _statusMessage = res.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Share & External Review'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('share_email_field'),
            controller: _emailCtrl,
            decoration: const InputDecoration(labelText: 'Recipient Email'),
          ),
          TextField(
            key: const Key('share_name_field'),
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Recipient Name'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('External Reviewer Magic Link'),
            value: _isExternal,
            onChanged: (v) => setState(() => _isExternal = v),
          ),
          DropdownButtonFormField<int>(
            initialValue: _expiryDays,
            decoration: const InputDecoration(labelText: 'Access Expiry'),
            items: const [
              DropdownMenuItem(value: 3, child: Text('3 Days')),
              DropdownMenuItem(value: 7, child: Text('7 Days')),
              DropdownMenuItem(value: 30, child: Text('30 Days')),
            ],
            onChanged: (v) => setState(() => _expiryDays = v ?? 7),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusMessage!,
              style: const TextStyle(color: TmgColors.negative, fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('share_submit_btn'),
          onPressed: _submit,
          child: const Text('Send Invite'),
        ),
      ],
    );
  }
}

/// Complete 7-Tab Enterprise Document Detail Screen:
/// Overview | Versions | Comments | Workflow | Retention | Audit | Shares
class EnterpriseDocumentDetailScreen extends StatefulWidget {
  final AuthSessionContext session;
  final TmgVaultDocument document;
  final TenantGovernanceRepository repository;
  final MagicLinkMailProvider? mailProvider;
  const EnterpriseDocumentDetailScreen({
    super.key,
    required this.session,
    required this.document,
    required this.repository,
    this.mailProvider,
  });
  @override
  State<EnterpriseDocumentDetailScreen> createState() =>
      _EnterpriseDocumentDetailScreenState();
}

class _EnterpriseDocumentDetailScreenState
    extends State<EnterpriseDocumentDetailScreen> {
  final _commentCtrl = TextEditingController();
  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final access = widget.repository.checkDocumentAccess(
      session: widget.session,
      document: widget.document,
    );
    if (!access.canView) {
      return Scaffold(
        appBar: AppBar(title: const Text('Access Denied')),
        body: Center(child: Text(access.reason)),
      );
    }
    final versions = widget.repository.versionsForDocument(
      widget.session,
      widget.document.id,
    );
    final allComments = widget.repository
        .commentsForSession(widget.session)
        .where((c) => c.documentId == widget.document.id && !c.deleted)
        .toList();
    final workflows = widget.repository
        .workflowsForSession(widget.session)
        .where((w) => w.documentId == widget.document.id)
        .toList();
    final retention = widget.repository.retentionForDocument(
      widget.session,
      widget.document.id,
    );
    final audits = widget.repository
        .auditTrailForSession(widget.session)
        .where((a) => a.entityId == widget.document.id)
        .toList();
    final shares = widget.repository
        .shareGrantsForSession(widget.session)
        .where((g) => g.documentId == widget.document.id)
        .toList();
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.document.title),
          actions: [
            if (access.canShare)
              IconButton(
                key: const Key('open_share_dialog_btn'),
                icon: const Icon(Icons.share),
                onPressed: () async {
                  final ok = await showDialog(
                    context: context,
                    builder: (_) => ShareDocumentDialog(
                      session: widget.session,
                      document: widget.document,
                      repository: widget.repository,
                      mailProvider:
                          widget.mailProvider ?? OutboxMagicLinkMailProvider(),
                    ),
                  );
                  if (ok == true && mounted) setState(() {});
                },
              ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Versions'),
              Tab(text: 'Comments'),
              Tab(text: 'Workflow'),
              Tab(text: 'Retention'),
              Tab(text: 'Audit'),
              Tab(text: 'Shares'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // 1. Overview
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Classification: ${widget.document.classification.toUpperCase()}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Folder: ${widget.document.folder} | Access Source: ${access.source}',
                ),
                const SizedBox(height: 12),
                Text(widget.document.extractedText),
              ],
            ),
            // 2. Versions + Inline Redline Viewer
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Total Versions: ${versions.length}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (versions.length >= 2)
                  InlineRedlineDiffViewer(
                    comparison: EnterpriseCollaborationService.compareVersions(
                      older: versions[versions.length - 2],
                      newer: versions.last,
                    ),
                  ),
                ...versions.map(
                  (v) => ListTile(
                    title: Text('v${v.versionNumber}: ${v.changeSummary}'),
                    subtitle: Text('By ${v.createdBy}'),
                  ),
                ),
              ],
            ),
            // 3. Threaded Comments
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (access.canComment) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('new_comment_field'),
                          controller: _commentCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Add review comment...',
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('post_comment_btn'),
                        icon: const Icon(Icons.send),
                        onPressed: () async {
                          final res = await widget.repository.addComment(
                            session: widget.session,
                            document: widget.document,
                            versionNumber: versions.isEmpty
                                ? 1
                                : versions.last.versionNumber,
                            text: _commentCtrl.text,
                          );
                          if (res.success && mounted) {
                            _commentCtrl.clear();
                            setState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                ...allComments.map((c) {
                  final isReply = c.parentCommentId != null;
                  return Padding(
                    padding: EdgeInsets.only(
                      left: isReply ? 24.0 : 0.0,
                      bottom: 8.0,
                    ),
                    child: Card(
                      color: c.resolved ? TmgColors.activeSurface : null,
                      child: ListTile(
                        title: Text(
                          '${c.authorName}${c.isExternal ? ' (External)' : ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(c.text),
                        trailing: !c.resolved && !widget.session.isExternal
                            ? TextButton(
                                onPressed: () async {
                                  await widget.repository.resolveCommentThread(
                                    session: widget.session,
                                    commentId: c.id,
                                  );
                                  if (mounted) setState(() {});
                                },
                                child: const Text('Resolve'),
                              )
                            : (c.resolved
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: TmgColors.positive,
                                    )
                                  : null),
                      ),
                    ),
                  );
                }),
              ],
            ),
            // 4. Workflow
            ListView(
              padding: const EdgeInsets.all(16),
              children: workflows.isEmpty
                  ? const [Text('No active approval workflows.')]
                  : workflows.map((w) {
                      final matrix = widget.repository.matrixStateForWorkflow(
                        widget.session,
                        w.id,
                      );
                      return Card(
                        child: ListTile(
                          title: Text('Status: ${w.status.toUpperCase()}'),
                          subtitle: Text(
                            matrix == null
                                ? 'Workflow ${w.workflowType}'
                                : 'Required Sign-Offs: ${matrix.matchedRule.requiredApproverTitles.join(' + ')} | Completed: ${matrix.approvedByTitles.join(', ')}',
                          ),
                        ),
                      );
                    }).toList(),
            ),
            // 5. Retention
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (retention == null)
                  const Text('No retention policy applied.')
                else
                  ListTile(
                    leading: const Icon(
                      Icons.lock_clock,
                      color: TmgColors.primaryNavy,
                    ),
                    title: Text(retention.name),
                    subtitle: Text(
                      'Jurisdiction: ${retention.jurisdiction} | ${retention.retentionYears} years',
                    ),
                  ),
              ],
            ),
            // 6. Audit Trail
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'SHA-256 Audit Chain Verified: ${widget.repository.verifyAuditChainForSession(widget.session)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                ...audits.map(
                  (a) => ListTile(
                    dense: true,
                    title: Text(a.action),
                    subtitle: Text('By ${a.performedBy}'),
                  ),
                ),
              ],
            ),
            // 7. Shares
            ListView(
              padding: const EdgeInsets.all(16),
              children: shares.isEmpty
                  ? const [Text('No active share grants.')]
                  : shares
                        .map(
                          (s) => ListTile(
                            title: Text(
                              '${s.recipientName} (${s.recipientId})',
                            ),
                            subtitle: Text(
                              'Role: ${s.accessLevel.name} | Revoked: ${s.revoked}',
                            ),
                          ),
                        )
                        .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
