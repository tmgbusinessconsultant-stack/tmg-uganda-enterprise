import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_theme.dart';
import '../services/enterprise/enterprise_p2_engine.dart';
import '../services/offline/tmg_store.dart';

class BossEnterpriseBiAndDocsCard extends StatefulWidget {
  final TmgStore store;
  final String businessId;
  final String businessName;
  final double totalSales;
  final double totalExpenses;
  final int recordCount;
  final int workerCount;
  const BossEnterpriseBiAndDocsCard({
    super.key,
    required this.store,
    required this.businessId,
    required this.businessName,
    required this.totalSales,
    required this.totalExpenses,
    required this.recordCount,
    required this.workerCount,
  });
  @override
  State<BossEnterpriseBiAndDocsCard> createState() => _BossEnterpriseBiAndDocsCardState();
}

class _BossEnterpriseBiAndDocsCardState extends State<BossEnterpriseBiAndDocsCard> {
  @override
  Widget build(BuildContext context) {
    final forecast = EnterpriseP2Engine.buildForecast(
      totalSales: widget.totalSales,
      totalExpenses: widget.totalExpenses,
      recordCount: widget.recordCount,
      workerCount: widget.workerCount,
    );
    final docs = EnterpriseP2Engine.documentsForBusiness(widget.businessId);
    final pendingDocs = docs.where((d) => d.status == 'PENDING_APPROVAL').toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_graph, color: TmgColors.primaryNavy, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('EXECUTIVE BI FORECASTING & DOCUMENT APPROVALS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy)),
                ),
                Chip(label: Text('${pendingDocs.length} Pending Sign-Off', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)), visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _statPill('30-Day Sales Forecast', widget.store.formatMoney(forecast.projected30DaySales), TmgColors.statusGreen),
                _statPill('30-Day Profit Forecast', widget.store.formatMoney(forecast.projected30DayProfit), TmgColors.primaryNavy),
                _statPill('Net Margin', '${forecast.profitMarginPercent.toStringAsFixed(1)}%', Colors.teal),
                _statPill('Rev / Staff', widget.store.formatMoney(forecast.avgRevenuePerWorker), Colors.indigo),
              ],
            ),
            const Divider(height: 18),
            const Text('ENTERPRISE DOCUMENT WORKSPACE (WATERMARKS, SIGNATURES & GUEST LINKS)', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.black54)),
            const SizedBox(height: 6),
            ...docs.map((doc) => Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(doc.status == 'APPROVED' ? Icons.verified : Icons.pending_actions, size: 16, color: doc.status == 'APPROVED' ? TmgColors.statusGreen : Colors.orange.shade800),
                      const SizedBox(width: 6),
                      Expanded(child: Text('${doc.title} (v${doc.version})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                      Text(doc.status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: doc.status == 'APPROVED' ? TmgColors.statusGreen : Colors.orange.shade800)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text('${doc.category} • ${doc.watermarkText} • Retention: ${(doc.retentionDays / 365).round()} yrs', style: const TextStyle(fontSize: 10.5, color: Colors.black54)),
                  if (doc.signedBy != null)
                    Text('Digitally Signed by ${doc.signedBy}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: TmgColors.statusGreen)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (doc.status != 'APPROVED')
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), minimumSize: const Size(0, 30)),
                          onPressed: () {
                            setState(() {
                              EnterpriseP2Engine.approveAndSignDocument(docId: doc.docId, signerName: '${widget.businessName} Owner');
                            });
                          },
                          icon: const Icon(Icons.draw, size: 14),
                          label: const Text('Approve & Sign', style: TextStyle(fontSize: 11)),
                        ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), minimumSize: const Size(0, 30)),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: doc.guestShareToken));
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Watermarked external guest link copied!')));
                        },
                        icon: const Icon(Icons.link, size: 14),
                        label: const Text('Copy Guest Link', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _statPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withValues(alpha: 0.25))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.black54)),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}


