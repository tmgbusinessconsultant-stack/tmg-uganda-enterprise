import 'package:flutter/material.dart';
import '../../../services/accounting/enterprise_accounting_engine.dart';

class EnterpriseAccountingLedgerCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;

  const EnterpriseAccountingLedgerCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currencyCode = 'QAR',
  });

  @override
  State<EnterpriseAccountingLedgerCard> createState() =>
      _EnterpriseAccountingLedgerCardState();
}

class _EnterpriseAccountingLedgerCardState
    extends State<EnterpriseAccountingLedgerCard> {
  String? _statusBanner;

  @override
  Widget build(BuildContext context) {
    final tb = EnterpriseAccountingEngine.generateTrialBalance(widget.businessId);
    final pnl = EnterpriseAccountingEngine.generateIncomeStatement(widget.businessId);
    final bs = EnterpriseAccountingEngine.generateBalanceSheet(widget.businessId);
    final cf = EnterpriseAccountingEngine.generateCashFlowStatement(widget.businessId);
    final pack = EnterpriseAccountingEngine.buildFinancialStatementsPack(widget.businessId);
    final ratios = pack.ratios;
    final entries = EnterpriseAccountingEngine.entriesForBusiness(widget.businessId);

    return Container(
      key: const Key('enterprise_accounting_ledger_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0F294A).withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_outlined, size: 18, color: Color(0xFF0F294A)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'General Ledger, Trial Balance & Financial Statements',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                tb.isBalanced ? 'GL BALANCED' : 'UNBALANCED',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: tb.isBalanced ? const Color(0xFF16A34A) : Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _kpiPill('Trial Balance DR', '${widget.currencyCode} ${tb.totalDebits.toStringAsFixed(0)}', const Color(0xFF0F294A)),
              _kpiPill('Net Profit (P&L)', '${widget.currencyCode} ${pnl.netIncome.toStringAsFixed(0)}', pnl.netIncome >= 0 ? const Color(0xFF16A34A) : Colors.red),
              _kpiPill('Total Assets (BS)', '${widget.currencyCode} ${bs.totalAssets.toStringAsFixed(0)}', Colors.indigo),
              _kpiPill('Net Cash Flow', '${widget.currencyCode} ${cf.netCashFlow.toStringAsFixed(0)}', Colors.teal),
              _kpiPill('Gross / Net Margin', '${ratios.grossMarginPercent}% / ${ratios.netMarginPercent}%', const Color(0xFF16A34A)),
              _kpiPill('Current Ratio / ROA', '${ratios.currentRatio}x / ${ratios.returnOnAssetsPercent}%', Colors.purple),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('post_sample_gl_sale_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final je = await EnterpriseAccountingEngine.postJournalEntry(
                    businessId: widget.businessId,
                    reference: 'POS-GL-${entries.length + 1}',
                    description: 'Daily POS Cash Sales Summary',
                    postedBy: widget.bossName,
                    lines: const [
                      JournalLine(accountCode: '1000', debit: 1500, memo: 'Cash receipts'),
                      JournalLine(accountCode: '4000', credit: 1500, memo: 'Retail sales revenue'),
                    ],
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusBanner = 'Posted balanced journal ${je.reference} (${widget.currencyCode} 1,500).';
                  });
                },
                icon: const Icon(Icons.post_add, size: 15),
                label: const Text('Post Balanced Sales Journal', style: TextStyle(fontSize: 11.5)),
              ),
              OutlinedButton.icon(
                key: const ValueKey('close_fiscal_period_btn'),
                onPressed: () async {
                  final closed = await EnterpriseAccountingEngine.closeFiscalPeriod(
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
                icon: const Icon(Icons.lock_clock_outlined, size: 15),
                label: const Text('Close Fiscal Period', style: TextStyle(fontSize: 11.5)),
              ),
              OutlinedButton.icon(
                key: const ValueKey('view_financial_statements_btn'),
                onPressed: () {
                  setState(() {
                    _statusBanner = pack.toExecutiveSummaryText(widget.currencyCode);
                  });
                },
                icon: const Icon(Icons.assessment_outlined, size: 15),
                label: const Text('Financial Statements Summary', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          if (tb.rows.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'ACTIVE CHART OF ACCOUNTS BALANCES',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 4),
            ...tb.rows.take(5).map((r) {
              final amt = r.debitBalance > 0
                  ? 'DR ${r.debitBalance.toStringAsFixed(0)}'
                  : 'CR ${r.creditBalance.toStringAsFixed(0)}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '• ${r.accountCode} ${r.accountName} [${r.category.code}]: ${widget.currencyCode} $amt',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF1E293B)),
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
                color: Colors.teal.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusBanner!,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F294A)),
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
          Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
          Text(value, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}