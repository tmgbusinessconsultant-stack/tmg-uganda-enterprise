import 'package:flutter/material.dart';

import '../../../services/finance/statutory_tax_and_reconciliation_engine.dart';

import '../../../core/theme/app_theme.dart';

class StatutoryTaxReconciliationCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;
  final double grossTaxableSales;
  final double taxablePurchases;
  final double expectedBatchAmount;

  const StatutoryTaxReconciliationCard({
    super.key,
    required this.businessId,
    required this.bossName,
    required this.currencyCode,
    this.grossTaxableSales = 4800000,
    this.taxablePurchases = 1950000,
    this.expectedBatchAmount = 1250000,
  });

  @override
  State<StatutoryTaxReconciliationCard> createState() =>
      _StatutoryTaxReconciliationCardState();
}

class _StatutoryTaxReconciliationCardState
    extends State<StatutoryTaxReconciliationCard> {
  String _channel = 'Bank Settlement';

  @override
  Widget build(BuildContext context) {
    final schedule = StatutoryTaxAndReconciliationEngine.computeTaxSchedule(
      businessId: widget.businessId,
      currencyCode: widget.currencyCode,
      grossTaxableSales: widget.grossTaxableSales,
      taxablePurchases: widget.taxablePurchases,
    );
    final entries =
        StatutoryTaxAndReconciliationEngine.reconciliationsForBusiness(
          widget.businessId,
        );
    final matchedCount = entries.where((e) => e.isMatched).length;

    return Container(
      key: const Key('statutory_tax_reconciliation_card'),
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
                Icons.account_balance_wallet_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Statutory Regional Tax Engine & Bank / MoMo Reconciliation',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                schedule.jurisdiction.code,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: StatutoryTaxAndReconciliationEngine.jurisdictions.values
                .map((j) {
                  final selected = j.code == schedule.jurisdiction.code;
                  return ChoiceChip(
                    label: Text(
                      j.label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        StatutoryTaxAndReconciliationEngine.setJurisdiction(
                          businessId: widget.businessId,
                          jurisdictionCode: j.code,
                          actorName: widget.bossName,
                        );
                      });
                    },
                  );
                })
                .toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _metricChip(
                'VAT Rate',
                '${schedule.jurisdiction.standardVatPercent.toStringAsFixed(0)}%',
                const Color(0xFF0F294A),
              ),
              _metricChip(
                'Net Tax Payable',
                '${widget.currencyCode} ${schedule.netVatPayable.toStringAsFixed(0)}',
                TmgColors.info,
              ),
              _metricChip(
                'Reconciled Batches',
                '$matchedCount / ${entries.length}',
                const Color(0xFF16A34A),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              DropdownButton(
                value: _channel,
                underline: const SizedBox.shrink(),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF0F294A),
                  fontWeight: FontWeight.w600,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Bank Settlement',
                    child: Text('Bank Settlement'),
                  ),
                  DropdownMenuItem(value: 'MTN MoMo', child: Text('MTN MoMo')),
                  DropdownMenuItem(
                    value: 'Airtel Money',
                    child: Text('Airtel Money'),
                  ),
                  DropdownMenuItem(
                    value: 'Card POS Payout',
                    child: Text('Card POS Payout'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _channel = v);
                },
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () {
                  setState(() {
                    StatutoryTaxAndReconciliationEngine.recordReconciliation(
                      businessId: widget.businessId,
                      actorName: widget.bossName,
                      channel: _channel,
                      reference: 'BATCH-${entries.length + 101}',
                      ledgerExpected: widget.expectedBatchAmount,
                      statementSettled: widget.expectedBatchAmount,
                    );
                  });
                },
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text(
                  'Reconcile Batch',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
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
