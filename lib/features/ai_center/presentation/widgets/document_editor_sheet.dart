import '../../../platform_v2/services/tmg_platform_v2_service.dart';
import '../../../platform_v2/domain/platform_v2_models.dart';
import '../../services/document_governance_service.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../../../core/config/market_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/analytics/tmg_ai_tools_engine.dart';
import '../../../../services/exports/ai_document_docx_service.dart';
import '../../../../services/offline/tmg_store.dart';
import '../../domain/document_permissions.dart';
import '../../domain/enterprise_document.dart';
import '../../services/document_approval_service.dart';
import '../../services/document_audit_service.dart';
import '../../services/document_repository.dart';
import '../../services/document_task_service.dart';
import '../../services/quill_pdf_export_service.dart';
import 'share_dialog.dart';

void showEnterpriseDocumentSheet({
  required BuildContext context,
  required TmgUserContext user,
  required EnterpriseDocument document,
  required MarketConfig market,
  TmgStore? store,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _EnterpriseQuillEditorModal(
      user: user,
      document: document,
      market: market,
      store: store,
    ),
  );
}

class _EnterpriseQuillEditorModal extends StatefulWidget {
  final TmgUserContext user;
  final EnterpriseDocument document;
  final MarketConfig market;
  final TmgStore? store;

  const _EnterpriseQuillEditorModal({
    required this.user,
    required this.document,
    required this.market,
    this.store,
  });

  @override
  State<_EnterpriseQuillEditorModal> createState() =>
      _EnterpriseQuillEditorModalState();
}

class _EnterpriseQuillEditorModalState
    extends State<_EnterpriseQuillEditorModal>
    with WidgetsBindingObserver {
  final _repo = DocumentRepository.instance;
  final _approvalSvc = DocumentApprovalService.instance;
  final _taskSvc = DocumentTaskService.instance;

  late QuillController _quillController;
  final _summaryCtrl = TextEditingController();
  final _commentCtrl = TextEditingController();
  final _taskTitleCtrl = TextEditingController();
  final _taskAssigneeCtrl = TextEditingController(text: 'Branch Team');

  Timer? _autosaveTimer;
  bool _hasLock = false;
  bool _hasUnsavedChanges = false;
  String? _autosaveStatus;
  Map<String, String>? _pendingRecoveryDraft;
  DocumentVersion? _comparingVersion;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _quillController = _buildControllerFromDelta(
      widget.document.contentDeltaJson,
      readOnly: true,
    );
    DocumentAuditService.instance.record(
      user: widget.user,
      document: widget.document,
      action: 'Opened',
      details:
          '${widget.user.userName} (${widget.user.roleCode}) opened ${widget.document.title} (${widget.document.version})',
    );
    _repo.saveAndSync();
    _initLockAndRecovery();
  }

  QuillController _buildControllerFromDelta(
    String deltaJson, {
    required bool readOnly,
  }) {
    Document doc;
    try {
      final decoded = jsonDecode(deltaJson);
      final List ops = decoded is List
          ? decoded
          : (decoded is Map && decoded['ops'] is List
                ? decoded['ops'] as List
                : const []);
      doc = ops.isEmpty ? Document() : Document.fromJson(ops);
    } on Exception {
      doc = Document()..insert(0, widget.document.contentPlainText);
    }
    final ctrl = QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
      readOnly: readOnly,
    );
    ctrl.addListener(_onQuillChanged);
    return ctrl;
  }

  Future _initLockAndRecovery() async {
    final canEdit = widget.user.hasPermission(DocumentPermission.editDocuments);
    if (canEdit) {
      final locked = await _repo.acquireEditLock(
        widget.user,
        widget.document.id,
      );
      if (mounted) {
        setState(() {
          _hasLock = locked;
          _quillController.readOnly = !locked;
        });
      }
      if (locked) {
        _autosaveTimer = Timer.periodic(
          const Duration(seconds: 10),
          (Timer _) => _runAutosave(),
        );
      }
    }
    final draft = await _repo.getRecoveryDraft(
      businessId: widget.user.businessId,
      documentId: widget.document.id,
    );
    if (mounted &&
        draft != null &&
        (draft['plainText'] ?? '').trim() !=
            widget.document.contentPlainText.trim()) {
      setState(() => _pendingRecoveryDraft = draft);
    }
  }

  void _onQuillChanged() {
    if (!_hasUnsavedChanges && _hasLock) {
      setState(() => _hasUnsavedChanges = true);
    }
  }

  Future _runAutosave() async {
    if (!_hasLock || !_hasUnsavedChanges) return;
    final deltaJson = jsonEncode(_quillController.document.toDelta().toJson());
    final plainText = _quillController.document.toPlainText().trim();
    await _repo.saveRecoveryDraft(
      businessId: widget.user.businessId,
      documentId: widget.document.id,
      deltaJson: deltaJson,
      plainText: plainText,
    );
    if (mounted) {
      final timeStr = DateFormat('HH:mm:ss').format(DateTime.now().toUtc());
      setState(() {
        _hasUnsavedChanges = false;
        _autosaveStatus = 'Autosaved draft at $timeStr UTC';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _runAutosave();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autosaveTimer?.cancel();
    if (_hasUnsavedChanges && _hasLock) {
      final deltaJson = jsonEncode(
        _quillController.document.toDelta().toJson(),
      );
      final plainText = _quillController.document.toPlainText().trim();
      _repo.saveRecoveryDraft(
        businessId: widget.user.businessId,
        documentId: widget.document.id,
        deltaJson: deltaJson,
        plainText: plainText,
      );
    }
    if (_hasLock) {
      _repo.releaseEditLock(widget.user, widget.document.id);
    }
    _quillController.removeListener(_onQuillChanged);
    _quillController.dispose();
    _summaryCtrl.dispose();
    _commentCtrl.dispose();
    _taskTitleCtrl.dispose();
    _taskAssigneeCtrl.dispose();
    super.dispose();
  }

  Future _openAiWriterInsertDialog() async {
    final promptCtrl = TextEditingController();
    String selectedSlug = TmgAiToolsEngine.allNineTools.first.slug;
    bool generating = false;
    String? previewText;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('AI Writer -> Insert Into Document'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField(
                  isExpanded: true,
                  initialValue: selectedSlug,
                  decoration: const InputDecoration(
                    labelText: 'AI Section Generator',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: TmgAiToolsEngine.allNineTools
                      .map(
                        (t) => DropdownMenuItem(
                          value: t.slug,
                          child: Text(t.title),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => selectedSlug = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: promptCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText:
                        'Describe section to draft (${widget.document.localeSettings.currencyCode})',
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (previewText != null) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'AI Preview:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      previewText!,
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: const Size(0, 30),
              ),
              onPressed: generating
                  ? null
                  : () async {
                      if (promptCtrl.text.trim().isEmpty) return;
                      final aiQuotaErr = TmgPlatformV2Service.instance
                          .checkAiGenerationQuota();
                      if (aiQuotaErr != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: TmgColors.statusRed,
                            content: Text(aiQuotaErr),
                          ),
                        );
                        return;
                      }
                      setD(() => generating = true);
                      final out = await TmgAiToolsEngine.generate(
                        slug: selectedSlug,
                        userInput:
                            '${promptCtrl.text.trim()} (Active Currency: ${widget.document.localeSettings.currencyCode}, Tax: ${widget.document.localeSettings.taxLabel})',
                        marketConfig: widget.market,
                        geminiApiKey: widget.store?.geminiApiKey ?? '',
                      );
                      TmgPlatformV2Service.instance.recordAiGenerated();
                      setD(() {
                        generating = false;
                        previewText = out.output;
                      });
                    },
              icon: const Icon(Icons.auto_awesome, size: 15),
              label: Text(generating ? 'Generating...' : 'Generate Preview'),
            ),
            if (previewText != null)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final insertOffset =
                      _quillController.selection.baseOffset >= 0
                      ? _quillController.selection.baseOffset
                      : _quillController.document.length - 1;
                  _quillController.document.insert(
                    insertOffset.clamp(0, _quillController.document.length - 1),
                    '\n${previewText!}\n',
                  );
                  _hasUnsavedChanges = true;
                  Navigator.pop(ctx);
                },
                child: const Text('Insert Into Document'),
              ),
          ],
        ),
      ),
    );
  }

  List _computeVersionDiff(DocumentVersion older, String currentPlain) {
    final oldLines = older.contentPlainText
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final newLines = currentPlain
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final diff = [];
    for (final line in newLines.difference(oldLines)) {
      diff.add('+ Added: $line');
    }
    for (final line in oldLines.difference(newLines)) {
      diff.add('- Removed: $line');
    }
    return diff;
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final user = widget.user;
    final canApprove = user.hasPermission(DocumentPermission.approveDocuments);
    final canShare = user.hasPermission(DocumentPermission.shareDocuments);
    final canExport = user.hasPermission(DocumentPermission.exportDocuments);
    final canDelete = user.hasPermission(DocumentPermission.deleteDocuments);
    final orgName = widget.store?.activeBusiness.bossName ?? 'TMG Enterprise';
    final mq = MediaQuery.of(context);
    final availableHeight = (mq.size.height - mq.viewInsets.bottom - 12).clamp(
      260.0,
      mq.size.height * 0.94,
    );
    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: mq.viewInsets.bottom + 8,
      ),
      child: SizedBox(
        height: availableHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      Text(
                        '${doc.category} \u2022 ${doc.version} \u2022 ${doc.documentStatus.label} \u2022 ${doc.localeSettings.currencyCode}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Star Document',
                  icon: Icon(
                    doc.isStarred ? Icons.star : Icons.star_border,
                    color: TmgColors.executiveGold,
                  ),
                  onPressed: () {
                    _repo.toggleStar(user, doc.id);
                    setState(() {});
                  },
                ),
                IconButton(
                  tooltip: 'Pin Document',
                  icon: Icon(
                    doc.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                    color: TmgColors.primaryNavy,
                  ),
                  onPressed: () {
                    _repo.togglePin(user, doc.id);
                    setState(() {});
                  },
                ),
                if (mq.viewInsets.bottom > 0)
                  TextButton.icon(
                    onPressed: () => FocusScope.of(context).unfocus(),
                    icon: const Icon(Icons.keyboard_hide, size: 17),
                    label: const Text(
                      'Done',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            if (!_hasLock &&
                user.hasPermission(DocumentPermission.editDocuments))
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock, size: 15, color: Colors.deepOrange),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Read-only mode: Locked for editing by ${doc.editingBy ?? "another user"}.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_pendingRecoveryDraft != null)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.restore_page,
                      size: 16,
                      color: TmgColors.primaryNavy,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Recover unsaved document draft?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final deltaJson =
                            _pendingRecoveryDraft!['deltaJson'] ?? '';
                        _quillController.removeListener(_onQuillChanged);
                        _quillController.dispose();
                        _quillController = _buildControllerFromDelta(
                          deltaJson,
                          readOnly: !_hasLock,
                        );
                        setState(() {
                          _pendingRecoveryDraft = null;
                          _hasUnsavedChanges = true;
                        });
                      },
                      child: const Text('Recover'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await _repo.clearRecoveryDraft(
                          businessId: widget.user.businessId,
                          documentId: doc.id,
                        );
                        if (mounted) {
                          setState(() => _pendingRecoveryDraft = null);
                        }
                      },
                      child: const Text('Discard'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (_hasLock)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: _openAiWriterInsertDialog,
                      icon: const Icon(
                        Icons.auto_awesome,
                        size: 15,
                        color: TmgColors.primaryNavy,
                      ),
                      label: const Text(
                        'AI Writer',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: const Size(0, 30),
                    ),
                    onPressed: () {
                      final err = DocumentGovernanceService.instance
                          .signDocument(
                            user: user,
                            document: doc,
                            captureType: SignatureCaptureType.typed,
                            typedValue: user.userName,
                          );
                      if (err != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: TmgColors.statusRed,
                            content: Text(err),
                          ),
                        );
                      } else {
                        setState(() {});
                      }
                    },
                    icon: const Icon(
                      Icons.draw,
                      size: 15,
                      color: TmgColors.executiveGreen,
                    ),
                    label: Text(
                      DocumentGovernanceService.instance
                                  .recordFor(doc.id)
                                  .signatureStatus ==
                              'signed'
                          ? 'Signed'
                          : 'Sign',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: const Size(0, 30),
                    ),
                    onPressed: () {
                      final gov = DocumentGovernanceService.instance;
                      final current = gov.recordFor(doc.id).lifecycleState;
                      final next = current == DocumentLifecycleState.legalHold
                          ? DocumentLifecycleState.active
                          : DocumentLifecycleState.legalHold;
                      gov.setLifecycleState(
                        user: user,
                        document: doc,
                        newState: next,
                      );
                      setState(() {});
                    },
                    icon: const Icon(
                      Icons.gavel,
                      size: 15,
                      color: Colors.deepPurple,
                    ),
                    label: Text(
                      DocumentGovernanceService.instance
                                  .recordFor(doc.id)
                                  .lifecycleState ==
                              DocumentLifecycleState.legalHold
                          ? 'Legal Hold ON'
                          : 'Legal Hold',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  if (canExport) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () async {
                        final deltaJson = jsonEncode(
                          _quillController.document.toDelta().toJson(),
                        );
                        await QuillPdfExportService.shareOrDownloadPdf(
                          document: doc,
                          deltaJson: deltaJson,
                          organizationName: orgName,
                        );
                        DocumentAuditService.instance.record(
                          user: user,
                          document: doc,
                          action: 'Downloaded',
                          details:
                              'Exported ${doc.title} (${doc.version}) as Delta->PDF',
                        );
                        _repo.saveAndSync();
                      },
                      icon: const Icon(
                        Icons.picture_as_pdf,
                        size: 15,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'PDF',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () async {
                        await AiDocumentDocxService.exportDocx(
                          title: doc.title,
                          content: _quillController.document
                              .toPlainText()
                              .trim(),
                          slug: doc.id,
                        );
                        DocumentAuditService.instance.record(
                          user: user,
                          document: doc,
                          action: 'Downloaded',
                          details:
                              'Exported ${doc.title} (${doc.version}) as DOCX',
                        );
                        _repo.saveAndSync();
                      },
                      icon: const Icon(
                        Icons.description,
                        size: 15,
                        color: Colors.blue,
                      ),
                      label: const Text(
                        'DOCX',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                  if (canShare)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () => showDocumentShareDialog(
                        context: context,
                        user: user,
                        document: doc,
                        onUpdated: () => setState(() {}),
                      ),
                      icon: const Icon(Icons.share, size: 15),
                      label: Text(
                        'Share (${doc.shares.where((s) => s.isActive).length})',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  if (!canApprove &&
                      doc.documentStatus == DocumentWorkflowStatus.draft)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        _approvalSvc.submitForApproval(
                          user: user,
                          documentId: doc.id,
                        );
                        setState(() {});
                      },
                      icon: const Icon(Icons.send, size: 14),
                      label: const Text(
                        'Submit for Approval',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  if (canApprove &&
                      doc.documentStatus != DocumentWorkflowStatus.approved)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        _approvalSvc.decideApproval(
                          user: user,
                          documentId: doc.id,
                          approve: true,
                        );
                        setState(() {});
                      },
                      icon: const Icon(Icons.verified, size: 14),
                      label: const Text(
                        'Approve',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  if (canApprove &&
                      doc.documentStatus == DocumentWorkflowStatus.inReview)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TmgColors.statusRed,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () {
                        _approvalSvc.decideApproval(
                          user: user,
                          documentId: doc.id,
                          approve: false,
                        );
                        setState(() {});
                      },
                      icon: const Icon(Icons.cancel, size: 14),
                      label: const Text(
                        'Reject',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  if (canDelete && !doc.isDeleted)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TmgColors.statusRed,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: const Size(0, 30),
                      ),
                      onPressed: () {
                        _repo.moveToRecycleBin(user: user, documentId: doc.id);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.delete_outline, size: 14),
                      label: const Text(
                        'Trash',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                ],
              ),
            ),
            if (_autosaveStatus != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _autosaveStatus!,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: TmgColors.statusGreen,
                  ),
                ),
              ),
            const Divider(),
            if (_hasLock)
              QuillSimpleToolbar(
                controller: _quillController,
                config: const QuillSimpleToolbarConfig(multiRowsDisplay: false),
              ),
            Expanded(
              child: ListView(
                children: [
                  Container(
                    height: mq.viewInsets.bottom > 0
                        ? (availableHeight * 0.58).clamp(170.0, 320.0)
                        : (availableHeight * 0.54).clamp(320.0, 560.0),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: QuillEditor.basic(
                      controller: _quillController,
                      config: const QuillEditorConfig(
                        padding: EdgeInsets.all(12),
                        expands: true,
                        scrollable: true,
                        placeholder:
                            'Write or format your enterprise document...',
                      ),
                    ),
                  ),
                  if (_hasLock) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _summaryCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Version Change Summary',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            final deltaJson = jsonEncode(
                              _quillController.document.toDelta().toJson(),
                            );
                            final plainText = _quillController.document
                                .toPlainText()
                                .trim();
                            _repo.saveNewVersion(
                              user: user,
                              documentId: doc.id,
                              updatedDeltaJson: deltaJson,
                              updatedPlainText: plainText,
                              changeSummary: _summaryCtrl.text,
                            );
                            _summaryCtrl.clear();
                            setState(() {
                              _hasUnsavedChanges = false;
                              _autosaveStatus = 'Saved ${doc.version}';
                            });
                          },
                          child: const Text('Save Version'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'VERSION HISTORY (${doc.versions.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  ...doc.versions.map(
                    (v) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${v.versionLabel} \u2022 ${v.editorName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        '${v.changeSummary} (${DateFormat('dd MMM HH:mm').format(v.timestampUtc)} UTC)',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          if (v.versionLabel != doc.version)
                            TextButton(
                              onPressed: () => setState(
                                () => _comparingVersion = _comparingVersion == v
                                    ? null
                                    : v,
                              ),
                              child: Text(
                                _comparingVersion == v
                                    ? 'Hide Diff'
                                    : 'Compare',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          if (_hasLock && v.versionLabel != doc.version)
                            TextButton(
                              onPressed: () {
                                _repo.restoreVersion(
                                  user: user,
                                  documentId: doc.id,
                                  versionToRestore: v,
                                );
                                _quillController.removeListener(
                                  _onQuillChanged,
                                );
                                _quillController.dispose();
                                _quillController = _buildControllerFromDelta(
                                  doc.contentDeltaJson,
                                  readOnly: !_hasLock,
                                );
                                setState(() => _comparingVersion = null);
                              },
                              child: const Text(
                                'Restore',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_comparingVersion != null)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Comparing ${_comparingVersion!.versionLabel} vs Current (${doc.version})',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ..._computeVersionDiff(
                            _comparingVersion!,
                            _quillController.document.toPlainText().trim(),
                          ).map(
                            (line) => Text(
                              line,
                              style: TextStyle(
                                fontSize: 11,
                                color: line.startsWith('+')
                                    ? TmgColors.statusGreen
                                    : TmgColors.statusRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Divider(),
                  Text(
                    'COMMENTS (${doc.comments.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  ...doc.comments.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '\u2022 ${c.authorName} (${c.authorRole}): ${c.message}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Add comment...',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.send,
                          color: TmgColors.primaryNavy,
                        ),
                        onPressed: () {
                          _taskSvc.addComment(
                            user: user,
                            documentId: doc.id,
                            message: _commentCtrl.text,
                          );
                          _commentCtrl.clear();
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                  const Divider(),
                  Text(
                    'DOCUMENT TASKS (${doc.tasks.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  ...doc.tasks.map(
                    (t) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: t.completed,
                      title: Text(
                        t.title,
                        style: TextStyle(
                          fontSize: 12,
                          decoration: t.completed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        'Assignee: ${t.assigneeLabel}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onChanged: (bool? _) {
                        _taskSvc.toggleTaskCompletion(
                          user: user,
                          documentId: doc.id,
                          taskId: t.id,
                        );
                        setState(() {});
                      },
                    ),
                  ),
                  if (_hasLock) ...[
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _taskTitleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'New Action Task',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _taskAssigneeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Assignee',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.add_task,
                            color: TmgColors.executiveGreen,
                          ),
                          onPressed: () {
                            _taskSvc.addTask(
                              user: user,
                              documentId: doc.id,
                              title: _taskTitleCtrl.text,
                              assigneeLabel: _taskAssigneeCtrl.text,
                            );
                            _taskTitleCtrl.clear();
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
