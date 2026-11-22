import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/ai_history_item.dart';
import '../../services/exports/ai_document_docx_service.dart';
import '../../services/exports/ai_document_pdf_service.dart';
import '../../services/history/ai_document_history_service.dart';

class TmgDocumentVaultScreen extends StatefulWidget {
  final MarketConfig marketConfig;
  final VoidCallback? onOpenTools;

  const TmgDocumentVaultScreen({
    super.key,
    this.marketConfig = MarketConfig.globalConfig,
    this.onOpenTools,
  });

  @override
  State<TmgDocumentVaultScreen> createState() => _TmgDocumentVaultScreenState();
}

class _TmgDocumentVaultScreenState extends State<TmgDocumentVaultScreen> {
  List<AiHistoryItem> _docs = [];
  bool _loading = true;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071120),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B192E),
        foregroundColor: Colors.white,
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
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4AF37)))
          : _docs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.folder_open, size: 52, color: Color(0xFFD4AF37)),
                        const SizedBox(height: 12),
                        const Text(
                          'Your TMG Document Vault is empty.',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Generate any Business Plan, Contract, SOP, or Proposal in the AI Tools Hub and it will automatically archive here for offline PDF & Word (.docx) export.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 12.5),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                            foregroundColor: const Color(0xFF0A192F),
                          ),
                          onPressed: () {
                            if (widget.onOpenTools != null) {
                              widget.onOpenTools!();
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text('Open AI Business Tools', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _docs.length,
                  itemBuilder: (_, idx) {
                    final doc = _docs[idx];
                    final dateStr = DateFormat('dd MMM yyyy • HH:mm').format(doc.createdAt);
                    return Card(
                      color: const Color(0xFF0F1E36),
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Colors.white12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    doc.toolTitle,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete Document',
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                  onPressed: () async {
                                    await AiDocumentHistoryService.delete(doc.id);
                                    await _reload();
                                  },
                                ),
                              ],
                            ),
                            Text(
                              '$dateStr • ${doc.usedLiveGemini ? "Live Gemini AI" : "Offline Executive Engine"}',
                              style: const TextStyle(color: Color(0xFFD4AF37), fontSize: 11),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              doc.output,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => AiDocumentPdfService.shareOrDownloadPdf(
                                    toolTitle: doc.toolTitle,
                                    slug: doc.toolSlug,
                                    content: doc.output,
                                    marketConfig: widget.marketConfig,
                                  ),
                                  icon: const Icon(Icons.picture_as_pdf, size: 15),
                                  label: const Text('PDF', style: TextStyle(fontSize: 12)),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1D4ED8),
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => AiDocumentDocxService.exportDocx(
                                    title: doc.toolTitle,
                                    content: doc.output,
                                    slug: doc.toolSlug,
                                  ),
                                  icon: const Icon(Icons.description, size: 15),
                                  label: const Text('Word (.docx)', style: TextStyle(fontSize: 12)),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFD4AF37),
                                    side: const BorderSide(color: Color(0xFFD4AF37)),
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: doc.output));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Copied saved document to clipboard!')),
                                    );
                                  },
                                  icon: const Icon(Icons.copy, size: 15),
                                  label: const Text('Copy', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}


