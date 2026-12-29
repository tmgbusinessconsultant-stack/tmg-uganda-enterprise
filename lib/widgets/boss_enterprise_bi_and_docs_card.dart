import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_service.dart';
import '../services/enterprise/enterprise_p2_engine.dart';
import '../services/offline/tmg_store.dart';
import 'tmg_marketplace_sheet.dart';
import 'enterprise_phase6_sheet.dart';
import 'external_stakeholder_portal_sheet.dart';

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
  State<BossEnterpriseBiAndDocsCard> createState() =>
      _BossEnterpriseBiAndDocsCardState();
}

class _BossEnterpriseBiAndDocsCardState
    extends State<BossEnterpriseBiAndDocsCard> {
  String? _reportingCurrency;

  void _openVersionDiffAndCommentsDialog(EnterpriseDocumentRecord doc) {
    final commentCtrl = TextEditingController();
    final mentionCtrl = TextEditingController(text: doc.assignedReviewer);
    bool escalateFlag = doc.escalated;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final freshDoc = EnterpriseP2Engine.documentsForBusiness(
            widget.businessId,
          ).firstWhere((d) => d.docId == doc.docId, orElse: () => doc);
          return AlertDialog(
            title: Text(
              '${freshDoc.title} • v${freshDoc.version} Collaboration & SLA',
            ),
            content: SizedBox(
              width: 470,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Chain: ${freshDoc.approvalChain.join(' -> ')} • Owner: ${freshDoc.assignedReviewer} (${freshDoc.slaBadgeLabel})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'VERSION DIFF HISTORY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...freshDoc.versionHistory.map(
                      (v) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: TmgColors.bgLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'v${v.version} (${v.author}): ${v.summaryOfChanges}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const Divider(),
                    const Text(
                      'COLLABORATION & @MENTION TASK ASSIGNMENT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (freshDoc.comments.isEmpty)
                      const Text(
                        'No review notes yet.',
                        style: TextStyle(
                          fontSize: 12,
                          color: TmgColors.textSecondary,
                        ),
                      )
                    else
                      ...freshDoc.comments.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• ${c.authorName} (${c.authorRole}): ${c.message}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: mentionCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Assign Reviewer (@Mention)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: commentCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Add review note (e.g. @FinanceLead please verify tax)...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Escalate Approval SLA Priority',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: escalateFlag,
                      onChanged: (v) =>
                          setDialogState(() => escalateFlag = v ?? false),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: TmgColors.primaryNavy,
                ),
                onPressed: () {
                  final text = commentCtrl.text.trim();
                  if (text.isEmpty && !escalateFlag) return;
                  EnterpriseP2Engine.addDocumentComment(
                    docId: freshDoc.docId,
                    authorName: widget.businessName,
                    authorRole: 'BOSS',
                    message: text.isEmpty
                        ? 'Escalated SLA review priority'
                        : text,
                    assignReviewer: mentionCtrl.text.trim().isEmpty
                        ? null
                        : mentionCtrl.text.trim(),
                    escalateNow: escalateFlag,
                  );
                  commentCtrl.clear();
                  setDialogState(() {});
                  setState(() {});
                },
                child: const Text('Update & Notify'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openExternalGuestPortalPreview(EnterpriseDocumentRecord doc) {
    EnterpriseP2Engine.recordExternalGuestShare(
      businessId: widget.businessId,
      actorName: widget.businessName,
      docTitle: doc.title,
      guestUrl: doc.guestShareToken,
    );
    Clipboard.setData(ClipboardData(text: doc.guestShareToken));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('External Client Guest Portal Preview'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TmgColors.primaryNavy.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: TmgColors.primaryNavy.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.watermarkText,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: TmgColors.statusRed,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    doc.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'Status: ${doc.status} • Version v${doc.version}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  if (doc.workerSignature != null)
                    Text(
                      doc.workerSignature!,
                      style: const TextStyle(fontSize: 11),
                    ),
                  if (doc.signedBy != null)
                    Text(
                      'Executive Sign-Off: ${doc.signedBy}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Read-only guest link copied to clipboard & logged in Compliance Audit Trail:',
              style: TextStyle(fontSize: 11, color: TmgColors.textSecondary),
            ),
            const SizedBox(height: 4),
            SelectableText(
              doc.guestShareToken,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _buildForecastComparisonChart(
    double currentSales,
    double currentProfit,
    double projSales,
    double projProfit,
  ) {
    final fmt = NumberFormat.compact(locale: 'en_US');
    final vals = [
      currentSales.clamp(0.0, double.infinity),
      projSales.clamp(0.0, double.infinity),
      currentProfit.clamp(0.0, double.infinity),
      projProfit.clamp(0.0, double.infinity),
    ];
    final peak = vals.reduce((a, b) => a > b ? a : b);
    final maxY = (peak > 0 ? peak : 1000.0) * 1.25;
    const labels = ['Sales', '30d Sales', 'Profit', '30d Profit'];
    const colors = [
      TmgColors.primaryNavy,
      TmgColors.info,
      TmgColors.statusGreen,
      TmgColors.accentGold,
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.infoSurface.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: TmgColors.primaryNavy.withValues(alpha: 0.16),
        ),
      ),
      child: SizedBox(
        height: 120,
        child: BarChart(
          BarChartData(
            barTouchData: const BarTouchData(enabled: false),
            maxY: maxY,
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  getTitlesWidget: (v, _) => Text(
                    fmt.format(v),
                    style: const TextStyle(
                      fontSize: 11,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= labels.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: List.generate(
              4,
              (i) => BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: vals[i],
                    color: colors[i],
                    width: 22,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matchingBiz = widget.store.businesses
        .where((b) => b.id == widget.businessId)
        .toList();
    final activeBiz = matchingBiz.isNotEmpty
        ? matchingBiz.first
        : widget.store.activeBusiness;
    final activeCurrency = _reportingCurrency ?? activeBiz.currencyCode;
    final bi = matchingBiz.isNotEmpty
        ? EnterpriseP2Engine.buildExecutiveBi(
            business: activeBiz,
            allRecords: widget.store.allRecords,
            reportingCurrency: activeCurrency,
            peerBusinesses: widget.store.businesses,
          )
        : EnterpriseP2Engine.buildForecast(
            totalSales: widget.totalSales,
            totalExpenses: widget.totalExpenses,
            recordCount: widget.recordCount,
            workerCount: widget.workerCount,
          );
    final docs = EnterpriseP2Engine.documentsForBusiness(widget.businessId);
    final pendingDocs = docs
        .where((d) => d.status == 'PENDING_APPROVAL')
        .toList();
    final convertedSales = CurrencyService.convert(
      widget.totalSales,
      activeBiz.currencyCode,
      activeCurrency,
    );
    final convertedProfit = CurrencyService.convert(
      widget.totalSales - widget.totalExpenses,
      activeBiz.currencyCode,
      activeCurrency,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_graph,
                  color: TmgColors.primaryNavy,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'EXECUTIVE BI FORECASTING & DOCUMENT APPROVALS',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
                DropdownButton(
                  value:
                      EnterpriseP2Engine.supportedReportingCurrencies.contains(
                        activeCurrency,
                      )
                      ? activeCurrency
                      : 'UGX',
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.primaryNavy,
                  ),
                  items: EnterpriseP2Engine.supportedReportingCurrencies
                      .map(
                        (c) =>
                            DropdownMenuItem(value: c, child: Text('FX: $c')),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _reportingCurrency = val);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildForecastComparisonChart(
              convertedSales,
              convertedProfit,
              bi.projected30DaySales,
              bi.projected30DayProfit,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _statPill(
                  '30-Day Sales Forecast',
                  CurrencyService.format(
                    bi.projected30DaySales,
                    activeCurrency,
                  ),
                  TmgColors.statusGreen,
                ),
                _statPill(
                  '30-Day Profit Forecast',
                  CurrencyService.format(
                    bi.projected30DayProfit,
                    activeCurrency,
                  ),
                  TmgColors.primaryNavy,
                ),
                _statPill(
                  'Forecast Confidence',
                  '${bi.confidencePercent}%',
                  TmgColors.info,
                ),
                _statPill(
                  'FX Gain/Loss',
                  activeBiz.currencyCode.trim().toUpperCase() ==
                          activeCurrency.trim().toUpperCase()
                      ? CurrencyService.format(0.0, activeCurrency)
                      : 'Not Available',
                  TmgColors.positive,
                ),
                _statPill(
                  'Rev / Staff',
                  CurrencyService.format(
                    bi.avgRevenuePerWorker,
                    activeCurrency,
                  ),
                  TmgColors.info,
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (bi.confidencePercent / 100.0).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: TmgColors.border,
              color: TmgColors.info,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 4),
            Text(
              'Confidence Drivers: ${bi.confidenceDrivers.join(' • ')}',
              style: const TextStyle(
                fontSize: 11,
                color: TmgColors.textSecondary,
              ),
            ),
            if (bi.countryComparison.isNotEmpty ||
                bi.branchRankings.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ...bi.countryComparison
                      .take(3)
                      .map(
                        (c) => Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${c.countryName}: ${CurrencyService.format(c.revenue, activeCurrency)} (${c.marginPercent.toStringAsFixed(0)}% margin)',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                  ...bi.branchRankings
                      .take(3)
                      .map(
                        (b) => Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '#${b.rank} ${b.branchName}: ${CurrencyService.format(b.revenue, activeCurrency)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                ],
              ),
            ],
            const Divider(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: const Size(0, 28),
                  ),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => TmgMarketplaceSheet(
                      store: widget.store,
                      businessId: widget.businessId,
                      businessName: widget.businessName,
                    ),
                  ),
                  icon: const Icon(Icons.storefront, size: 14),
                  label: const Text(
                    'App Store',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: const Size(0, 28),
                  ),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => EnterprisePhase6Sheet(
                      store: widget.store,
                      businessId: widget.businessId,
                      businessName: widget.businessName,
                      reportingCurrency: activeCurrency,
                    ),
                  ),
                  icon: const Icon(Icons.hub, size: 14),
                  label: const Text(
                    'Search & Rules',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: const Size(0, 28),
                  ),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ExternalStakeholderPortalSheet(
                      store: widget.store,
                      businessId: widget.businessId,
                      businessName: widget.businessName,
                      reportingCurrency: activeCurrency,
                    ),
                  ),
                  icon: const Icon(Icons.public, size: 14),
                  label: const Text(
                    'Portals & Board Packs',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'ENTERPRISE DOCUMENT WORKSPACE (@MENTIONS, SLA, DIFFS & GUEST PORTAL)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ),
                Text(
                  '${pendingDocs.length} Pending',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...docs.map(
              (doc) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: TmgColors.bgLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: TmgColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          doc.status == 'APPROVED'
                              ? Icons.verified
                              : Icons.pending_actions,
                          size: 16,
                          color: doc.status == 'APPROVED'
                              ? TmgColors.statusGreen
                              : TmgColors.warning,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${doc.title} (v${doc.version})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: doc.escalated
                                  ? TmgColors.statusRed.withValues(alpha: 0.12)
                                  : TmgColors.primaryNavy.withValues(
                                      alpha: 0.08,
                                    ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              doc.slaBadgeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: doc.escalated
                                    ? TmgColors.statusRed
                                    : TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${doc.category} • Owner: ${doc.assignedReviewer} • Chain: ${doc.approvalChain.join(' -> ')}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                    if (doc.workerSignature != null)
                      Text(
                        doc.workerSignature!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: TmgColors.info,
                        ),
                      ),
                    if (doc.signedBy != null)
                      Text(
                        'Digitally Signed by ${doc.signedBy}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: TmgColors.statusGreen,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (doc.status != 'APPROVED')
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 30),
                            ),
                            onPressed: () {
                              setState(() {
                                EnterpriseP2Engine.approveAndSignDocument(
                                  docId: doc.docId,
                                  signerName: widget.businessName,
                                );
                              });
                            },
                            icon: const Icon(Icons.draw, size: 14),
                            label: const Text(
                              'Approve & Sign',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 30),
                          ),
                          onPressed: () =>
                              _openVersionDiffAndCommentsDialog(doc),
                          icon: const Icon(Icons.difference, size: 14),
                          label: Text(
                            'Diff & @Notes (${doc.comments.length})',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 30),
                          ),
                          onPressed: () => _openExternalGuestPortalPreview(doc),
                          icon: const Icon(Icons.open_in_new, size: 14),
                          label: const Text(
                            'Guest Portal',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: TmgColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
