import 'dart:async';

import '../core/localization/language_governance_engine.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config/market_config.dart';
import '../core/theme/app_theme.dart';
import '../models/ai_history_item.dart';
import '../services/exports/ai_document_docx_service.dart';
import '../services/exports/ai_document_pdf_service.dart';
import '../services/history/ai_document_history_service.dart';

import 'tmg_messenger.dart';

class TmgUniversalDocumentEditor extends StatefulWidget {
  final AiHistoryItem document;
  final MarketConfig marketConfig;
  final SupportedLanguage language;
  final ValueChanged<AiHistoryItem>? onDocumentUpdated;
  final VoidCallback? onDeleted;
  final bool enableAutoSave;

  const TmgUniversalDocumentEditor({
    super.key,
    required this.document,
    required this.marketConfig,
    this.language = SupportedLanguage.english,
    this.onDocumentUpdated,
    this.onDeleted,
    this.enableAutoSave = true,
  });

  @override
  State<TmgUniversalDocumentEditor> createState() =>
      _TmgUniversalDocumentEditorState();
}

class _TmgUniversalDocumentEditorState
    extends State<TmgUniversalDocumentEditor> {
  late AiHistoryItem _doc;
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  Timer? _autoSaveTimer;
  String _saveStateLabel = 'Auto-Saved';

  @override
  void initState() {
    super.initState();
    _doc = widget.document;
    _titleCtrl = TextEditingController(text: _doc.toolTitle);
    _bodyCtrl = TextEditingController(text: _doc.output);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  void _scheduleAutoSave() {
    if (!widget.enableAutoSave) return;
    setState(() => _saveStateLabel = 'Saving draft...');
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 1200), () async {
      await _persist(incrementVersion: false);
    });
  }

  Future<void> _persist({
    required bool incrementVersion,
    String? status,
  }) async {
    final updated = await AiDocumentHistoryService.updateContent(
      _doc,
      _bodyCtrl.text,
      newTitle: _titleCtrl.text,
      status: status,
      incrementVersion: incrementVersion,
    );
    if (!mounted) return;
    setState(() {
      _doc = updated;
      _saveStateLabel = incrementVersion
          ? 'Saved V${updated.version}'
          : 'Auto-Saved';
    });
    widget.onDocumentUpdated?.call(updated);
  }

  void _insertFormatting(String prefix, [String suffix = '']) {
    final text = _bodyCtrl.text;
    final sel = _bodyCtrl.selection;
    final start = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final end = sel.isValid && sel.end >= start ? sel.end : start;
    final selected = text.substring(start, end);
    final replacement = '$prefix${selected.isEmpty ? 'Text' : selected}$suffix';
    final updatedText = text.replaceRange(start, end, replacement);
    _bodyCtrl.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: start + replacement.length),
    );
    _scheduleAutoSave();
  }

  Future<void> _renameDialog() async {
    final ctrl = TextEditingController(text: _titleCtrl.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: const Text('Rename Document'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Document Title',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      _titleCtrl.text = ctrl.text.trim();
      await _persist(incrementVersion: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFinal = _doc.status == 'FINAL';
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: TmgColors.onBrand,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TmgColors.borderSubtle),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _titleCtrl,
                      onChanged: (_) => _scheduleAutoSave(),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: TmgColors.textDark,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Untitled Executive Document',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isFinal
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_doc.status} - V${_doc.version}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isFinal
                            ? const Color(0xFF166534)
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _saveStateLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: TmgColors.executiveGreen,
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: TmgColors.bgLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TmgColors.borderSubtle),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _toolBtn('B', 'Bold', () => _insertFormatting('**', '**')),
                    _toolBtn('I', 'Italic', () => _insertFormatting('*', '*')),
                    _toolBtn(
                      'H1',
                      'Heading 1',
                      () => _insertFormatting('\n# '),
                    ),
                    _toolBtn(
                      'H2',
                      'Heading 2',
                      () => _insertFormatting('\n## '),
                    ),
                    _toolBtn(
                      'List',
                      'Bullet Item',
                      () => _insertFormatting('\n- '),
                    ),
                    _toolBtn(
                      '+ Section',
                      'Add Section',
                      () => _insertFormatting('\n\n## NEW SECTION\n'),
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      avatar: const Icon(Icons.edit, size: 16),
                      label: const Text(
                        'Rename',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: _renameDialog,
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.copy_all, size: 16),
                      label: const Text(
                        'Duplicate',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final copy = await AiDocumentHistoryService.duplicate(
                          _doc,
                        );
                        if (!context.mounted) return;
                        TmgMessenger.info(
                          context,
                          'Duplicated as "${copy.toolTitle}" in Vault.',
                        );
                      },
                    ),
                    ActionChip(
                      avatar: Icon(
                        isFinal ? Icons.edit_note : Icons.verified,
                        size: 16,
                        color: TmgColors.executiveGreen,
                      ),
                      label: Text(
                        isFinal ? 'Set Draft' : 'Mark Final',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _persist(
                        incrementVersion: false,
                        status: isFinal ? 'DRAFT' : 'FINAL',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _bodyCtrl,
                onChanged: (_) => _scheduleAutoSave(),
                maxLines: null,
                minLines: 14,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.6,
                  color: TmgColors.textDark,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: TmgColors.onBrand,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: TmgColors.borderSubtle),
                  ),
                  hintText: 'Edit your executive document here...',
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.executiveGreen,
                      foregroundColor: TmgColors.onBrand,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => _persist(incrementVersion: true),
                    icon: const Icon(Icons.save, size: 16),
                    label: Text(
                      'Save Version (V${_doc.version + 1})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await _persist(incrementVersion: false);
                          await AiDocumentPdfService.shareOrDownloadPdf(
                            slug: _doc.toolSlug,
                            toolTitle: _titleCtrl.text.trim(),
                            content: _bodyCtrl.text,
                            marketConfig: widget.marketConfig,
                            language: widget.language,
                          );
                        },
                        icon: const Icon(
                          Icons.picture_as_pdf,
                          size: 16,
                          color: TmgColors.negative,
                        ),
                        label: const Text('Export PDF'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await _persist(incrementVersion: false);
                          await AiDocumentDocxService.exportDocx(
                            title: _titleCtrl.text.trim(),
                            content: _bodyCtrl.text,
                            slug: _doc.toolSlug,
                          );
                        },
                        icon: const Icon(
                          Icons.description,
                          size: 16,
                          color: TmgColors.info,
                        ),
                        label: const Text('Export DOCX'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: _bodyCtrl.text),
                          );
                          TmgMessenger.info(
                            context,
                            'Copied document text to clipboard!',
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy'),
                      ),
                      if (widget.onDeleted != null)
                        TextButton.icon(
                          onPressed: () async {
                            await AiDocumentHistoryService.delete(_doc.id);
                            widget.onDeleted?.call();
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: TmgColors.statusRed,
                          ),
                          label: const Text(
                            'Delete',
                            style: TextStyle(color: TmgColors.statusRed),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolBtn(String label, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: TmgColors.onBrand,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: TmgColors.borderSubtle),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: TmgColors.textDark,
            ),
          ),
        ),
      ),
    );
  }
}
