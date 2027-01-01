import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/accounting/enterprise_accounting_engine.dart';

import '../../../widgets/tmg_messenger.dart';

class EnterpriseAccountingLedgerCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;
  final bool isDemo;
  final bool canManageAccounting;
  const EnterpriseAccountingLedgerCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currencyCode = 'QAR',
    this.isDemo = true,
    this.canManageAccounting = true,
  });
  @override
  State<EnterpriseAccountingLedgerCard> createState() =>
      _EnterpriseAccountingLedgerCardState();
}

class _EnterpriseAccountingLedgerCardState
    extends State<EnterpriseAccountingLedgerCard> {
  String? _statusBanner;
  Widget _buildFinancialSnapshotChart({
    required double debits,
    required double assets,
    required double netIncome,
    required double netCash,
  }) {
    final vals = [
      debits.clamp(0.0, double.infinity),
      assets.clamp(0.0, double.infinity),
      netIncome.clamp(0.0, double.infinity),
      netCash.clamp(0.0, double.infinity),
    ];
    final peak = vals.reduce((a, b) => a > b ? a : b);
    if (peak <= 0) return const SizedBox.shrink();
    final maxY = peak * 1.25;
    final fmt = NumberFormat.compact(locale: 'en_US');
    const labels = ['Trial DR', 'Assets', 'Net P&L', 'Net Cash'];
    const colors = [
      TmgColors.primaryNavy,
      TmgColors.info,
      TmgColors.statusGreen,
      TmgColors.positive,
    ];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: SizedBox(
        height: 115,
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
                  reservedSize: 40,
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
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        labels[i],
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: TmgColors.brand,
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
                      top: Radius.circular(4),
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
    final tb = EnterpriseAccountingEngine.generateTrialBalance(
      widget.businessId,
    );
    final pnl = EnterpriseAccountingEngine.generateIncomeStatement(
      widget.businessId,
    );
    final bs = EnterpriseAccountingEngine.generateBalanceSheet(
      widget.businessId,
    );
    final cf = EnterpriseAccountingEngine.generateCashFlowStatement(
      widget.businessId,
    );
    final pack = EnterpriseAccountingEngine.buildFinancialStatementsPack(
      widget.businessId,
    );
    final ratios = pack.ratios;
    final entries = EnterpriseAccountingEngine.entriesForBusiness(
      widget.businessId,
    );
    return Container(
      key: const Key('enterprise_accounting_ledger_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.brand.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_outlined,
                size: 20,
                color: TmgColors.brand,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'General Ledger, Trial Balance & Financial Statements',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.brand,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      (tb.isBalanced
                              ? const Color(0xFF16A34A)
                              : TmgColors.negative)
                          .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  tb.isBalanced ? 'GL BALANCED' : 'UNBALANCED',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: tb.isBalanced
                        ? const Color(0xFF16A34A)
                        : TmgColors.negative,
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
              _kpiPill(
                'Trial Balance DR',
                '${widget.currencyCode} ${tb.totalDebits.toStringAsFixed(0)}',
                TmgColors.brand,
              ),
              _kpiPill(
                'Net Profit (P&L)',
                '${widget.currencyCode} ${pnl.netIncome.toStringAsFixed(0)}',
                pnl.netIncome >= 0
                    ? const Color(0xFF16A34A)
                    : TmgColors.negative,
              ),
              _kpiPill(
                'Total Assets (BS)',
                '${widget.currencyCode} ${bs.totalAssets.toStringAsFixed(0)}',
                TmgColors.info,
              ),
              _kpiPill(
                'Net Cash Flow',
                '${widget.currencyCode} ${cf.netCashFlow.toStringAsFixed(0)}',
                TmgColors.positive,
              ),
              _kpiPill(
                'Gross / Net Margin',
                '${ratios.grossMarginPercent}% / ${ratios.netMarginPercent}%',
                const Color(0xFF16A34A),
              ),
              _kpiPill(
                'Current Ratio / ROA',
                '${ratios.currentRatio}x / ${ratios.returnOnAssetsPercent}%',
                TmgColors.info,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildFinancialSnapshotChart(
            debits: tb.totalDebits,
            assets: bs.totalAssets,
            netIncome: pnl.netIncome,
            netCash: cf.netCashFlow,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (widget.isDemo)
                ElevatedButton.icon(
                  key: const ValueKey('post_sample_gl_sale_btn'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.brand,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: () async {
                    final je =
                        await EnterpriseAccountingEngine.postJournalEntry(
                          businessId: widget.businessId,
                          reference: 'POS-GL-${entries.length + 1}',
                          description: 'Daily POS Cash Sales Summary',
                          postedBy: widget.bossName,
                          lines: const [
                            JournalLine(
                              accountCode: '1000',
                              debit: 1500,
                              memo: 'Cash receipts',
                            ),
                            JournalLine(
                              accountCode: '4000',
                              credit: 1500,
                              memo: 'Retail sales revenue',
                            ),
                          ],
                        );
                    if (!mounted) return;
                    setState(() {
                      _statusBanner =
                          'Posted balanced journal ${je.reference} (${widget.currencyCode} 1,500).';
                    });
                  },
                  icon: const Icon(Icons.post_add, size: 16),
                  label: const Text(
                    'Post Balanced Sales Journal',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              if (widget.canManageAccounting)
                OutlinedButton.icon(
                  key: const ValueKey('close_fiscal_period_btn'),
                  onPressed: () async {
                    final closed =
                        await EnterpriseAccountingEngine.closeFiscalPeriod(
                          businessId: widget.businessId,
                          fiscalLabel: 'FY2026',
                          closedBy: widget.bossName,
                        );
                    if (!mounted) return;
                    setState(() {
                      _statusBanner = closed == null
                          ? 'No open revenue/expense balances to close.'
                          : 'Closed FY2026 to Retained Earnings (${closed.reference}).';
                    });
                  },
                  icon: const Icon(Icons.lock_clock_outlined, size: 16),
                  label: const Text(
                    'Close Fiscal Period',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              OutlinedButton.icon(
                key: const ValueKey('view_financial_statements_btn'),
                onPressed: () {
                  setState(() {
                    _statusBanner = pack.toExecutiveSummaryText(
                      widget.currencyCode,
                    );
                  });
                },
                icon: const Icon(Icons.assessment_outlined, size: 16),
                label: const Text(
                  'Financial Statements Summary',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (tb.rows.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'ACTIVE CHART OF ACCOUNTS BALANCES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: TmgColors.statusGrey,
              ),
            ),
            const SizedBox(height: 4),
            ...tb.rows.take(5).map((r) {
              final amt = r.debitBalance > 0
                  ? 'DR ${r.debitBalance.toStringAsFixed(0)}'
                  : 'CR ${r.creditBalance.toStringAsFixed(0)}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '\u2022 ${r.accountCode} ${r.accountName} [${r.category.code}]: ${widget.currencyCode} $amt',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1E293B),
                  ),
                ),
              );
            }),
          ],
          if (_statusBanner != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('accounting_ledger_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _statusBanner!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: TmgColors.brand,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy statement summary',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: TmgColors.brand,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _statusBanner!));
                      TmgMessenger.info(
                        context,
                        'Financial statement copied to clipboard.',
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kpiPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: TmgColors.statusGrey),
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
