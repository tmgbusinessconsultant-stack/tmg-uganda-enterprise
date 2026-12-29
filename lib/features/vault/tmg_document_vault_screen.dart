// F2 family: docs/families/F2.md
import 'package:flutter/material.dart';

import '../../core/localization/language_governance_engine.dart';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/ai_history_item.dart';
import '../../services/exports/ai_document_docx_service.dart';
import '../../services/exports/ai_document_pdf_service.dart';
import '../../services/history/ai_document_history_service.dart';
import '../../widgets/tmg_universal_document_editor.dart';

import '../../widgets/tmg_messenger.dart';

class TmgDocumentVaultScreen extends StatefulWidget {
  final MarketConfig marketConfig;
  final SupportedLanguage language;
  final VoidCallback? onOpenTools;
  final bool embedded;

  const TmgDocumentVaultScreen({
    super.key,
    required this.marketConfig,
    this.language = SupportedLanguage.english,
    this.onOpenTools,
    this.embedded = false,
  });

  @override
  State<TmgDocumentVaultScreen> createState() => _TmgDocumentVaultScreenState();
}

class _TmgDocumentVaultScreenState extends State<TmgDocumentVaultScreen> {
  List<AiHistoryItem> _docs = [];
  bool _loading = true;
  String _searchQuery = '';
  String _activeFilter = 'ALL';
  AiHistoryItem? _editingDoc;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await AiDocumentHistoryService.all();
    if (!mounted) return;
    setState(() {
      _docs = list;
      _loading = false;
    });
  }

  List<AiHistoryItem> get _filteredDocs {
    return _docs.where((d) {
      if (_activeFilter == 'DRAFT' && d.status != 'DRAFT') return false;
      if (_activeFilter == 'FINAL' && d.status != 'FINAL') return false;
      if (_activeFilter == 'UGANDA' && d.currencyCode != 'UGX') return false;
      if (_activeFilter == 'GLOBAL' && d.currencyCode == 'UGX') return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        if (!d.toolTitle.toLowerCase().contains(q) &&
            !d.output.toLowerCase().contains(q) &&
            !d.toolSlug.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Widget _buildBody() {
    if (_editingDoc != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton.icon(
              onPressed: () async {
                setState(() => _editingDoc = null);
                await _reload();
              },
              icon: const Icon(Icons.arrow_back, color: TmgColors.onBrand),
              label: const Text(
                'Back to My Documents (Vault)',
                style: TextStyle(
                  color: TmgColors.onBrand,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TmgUniversalDocumentEditor(
              document: _editingDoc!,
              marketConfig: widget.marketConfig,
              language: widget.language,
              onDocumentUpdated: (updated) =>
                  setState(() => _editingDoc = updated),
              onDeleted: () async {
                setState(() => _editingDoc = null);
                await _reload();
              },
            ),
          ],
        ),
      );
    }
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: TmgColors.executiveGold),
      );
    }
    final visible = _filteredDocs;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(color: TmgColors.onBrand),
                decoration: InputDecoration(
                  hintText: 'Search documents by title, tool, or content...',
                  hintStyle: const TextStyle(color: TmgColors.onBrand54),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: TmgColors.onBrandMuted,
                  ),
                  filled: true,
                  fillColor: const Color(0xFF0F1E36),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: TmgColors.onBrand54),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in <List<String>>[
                    ['ALL', 'All (${_docs.length})'],
                    ['DRAFT', 'Drafts'],
                    ['FINAL', 'Final'],
                    ['UGANDA', 'Uganda (UGX)'],
                    ['GLOBAL', 'Global (USD/QAR)'],
                  ])
                    ChoiceChip(
                      selected: _activeFilter == entry[0],
                      selectedColor: TmgColors.executiveGreen,
                      backgroundColor: const Color(0xFF0F1E36),
                      label: Text(
                        entry[1],
                        style: TextStyle(
                          color: _activeFilter == entry[0]
                              ? TmgColors.onBrand
                              : TmgColors.onBrandMuted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      onSelected: (_) =>
                          setState(() => _activeFilter = entry[0]),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (visible.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1E36),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: TmgColors.onBrand54),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.folder_open,
                        size: 48,
                        color: TmgColors.executiveGold,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Your TMG Document Vault is ready.',
                        style: TextStyle(
                          color: TmgColors.onBrand,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Generate any Business Plan, Contract, SOP, or Proposal in Create Document and it opens immediately in the Universal Editor.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: TmgColors.onBrandMuted,
                          fontSize: 13,
                        ),
                      ),
                      if (widget.onOpenTools != null) ...[
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.executiveGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: widget.onOpenTools,
                          icon: const Icon(Icons.auto_awesome, size: 16),
                          label: const Text('Create New Document'),
                        ),
                      ],
                    ],
                  ),
                )
              else
                ...visible.map((doc) {
                  final isFinal = doc.status == 'FINAL';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1E36),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: TmgColors.onBrand54),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                doc.toolTitle,
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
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
                                '${doc.status} - V${doc.version}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isFinal
                                      ? const Color(0xFF166534)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${doc.marketLabel} (${doc.currencyCode}) - Updated ${DateFormat('dd MMM yyyy - HH:mm').format(doc.effectiveUpdatedAt)}',
                          style: const TextStyle(
                            color: TmgColors.onBrandMuted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.executiveGreen,
                                foregroundColor: TmgColors.onBrand,
                              ),
                              onPressed: () =>
                                  setState(() => _editingDoc = doc),
                              icon: const Icon(Icons.edit, size: 16),
                              label: const Text(
                                'Edit Document',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TmgColors.onBrand,
                              ),
                              onPressed: () async {
                                await AiDocumentHistoryService.duplicate(doc);
                                await _reload();
                              },
                              icon: const Icon(Icons.copy_all, size: 16),
                              label: const Text('Duplicate'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TmgColors.onBrand,
                              ),
                              onPressed: () =>
                                  AiDocumentPdfService.shareOrDownloadPdf(
                                    slug: doc.toolSlug,
                                    toolTitle: doc.toolTitle,
                                    content: doc.output,
                                    marketConfig: widget.marketConfig,
                                    language: widget.language,
                                  ),
                              icon: const Icon(
                                Icons.picture_as_pdf,
                                size: 16,
                                color: TmgColors.negative,
                              ),
                              label: const Text('PDF'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TmgColors.onBrand,
                              ),
                              onPressed: () => AiDocumentDocxService.exportDocx(
                                title: doc.toolTitle,
                                content: doc.output,
                                slug: doc.toolSlug,
                              ),
                              icon: const Icon(
                                Icons.description,
                                size: 16,
                                color: Colors.lightBlueAccent,
                              ),
                              label: const Text('DOCX'),
                            ),
                            IconButton(
                              tooltip: 'Copy Text',
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: doc.output),
                                );
                                TmgMessenger.info(
                                  context,
                                  'Copied to clipboard!',
                                );
                              },
                              icon: const Icon(
                                Icons.content_copy,
                                color: TmgColors.onBrandMuted,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              onPressed: () async {
                                await AiDocumentHistoryService.delete(doc.id);
                                await _reload();
                              },
                              icon: const Icon(
                                Icons.delete_outline,
                                color: TmgColors.negative,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _buildBody();
    return Scaffold(
      backgroundColor: const Color(0xFF071120),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B192E),
        foregroundColor: TmgColors.onBrand,
        title: Text(
          'TMG Document Vault (${_docs.length})',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Vault',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SingleChildScrollView(child: _buildBody()),
    );
  }
}
