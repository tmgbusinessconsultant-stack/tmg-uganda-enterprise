import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/crm/enterprise_crm_pipeline_engine.dart';

class EnterpriseCrmPipelineCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;

  const EnterpriseCrmPipelineCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currencyCode = 'QAR',
  });

  @override
  State<EnterpriseCrmPipelineCard> createState() =>
      _EnterpriseCrmPipelineCardState();
}

class _EnterpriseCrmPipelineCardState extends State<EnterpriseCrmPipelineCard> {
  String? _statusMsg;

  CrmPipelineStage _nextStage(CrmPipelineStage current) {
    switch (current) {
      case CrmPipelineStage.lead:
        return CrmPipelineStage.qualified;
      case CrmPipelineStage.qualified:
        return CrmPipelineStage.opportunity;
      case CrmPipelineStage.opportunity:
        return CrmPipelineStage.proposal;
      case CrmPipelineStage.proposal:
        return CrmPipelineStage.won;
      case CrmPipelineStage.won:
      case CrmPipelineStage.lost:
        return CrmPipelineStage.won;
    }
  }

  Widget _buildFunnelChart(List<dynamic> deals) {
    final stages = [
      CrmPipelineStage.lead,
      CrmPipelineStage.qualified,
      CrmPipelineStage.opportunity,
      CrmPipelineStage.proposal,
      CrmPipelineStage.won,
    ];
    const labels = ['Lead', 'Qual.', 'Opp.', 'Prop.', 'Won'];
    final totals = stages
        .map(
          (st) => deals
              .where((d) => d.stage == st)
              .fold<double>(0.0, (s, d) => s + d.dealValue),
        )
        .toList();
    final peak = totals.reduce((a, b) => a > b ? a : b);
    if (peak <= 0) return const SizedBox.shrink();
    final maxY = peak * 1.25;
    final fmt = NumberFormat.compact(locale: 'en_US');

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PIPELINE STAGE DISTRIBUTION',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.statusGrey,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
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
                  totals.length,
                  (i) => BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: totals[i],
                        color: i == 4
                            ? TmgColors.statusGreen
                            : TmgColors.primaryNavy.withValues(
                                alpha: 0.72 + (i * 0.06),
                              ),
                        width: 20,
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final analytics = EnterpriseCrmPipelineEngine.analyzePipeline(
      widget.businessId,
    );
    final deals = EnterpriseCrmPipelineEngine.dealsForBusiness(
      widget.businessId,
    );
    return Container(
      key: const Key('enterprise_crm_pipeline_card'),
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
                Icons.trending_up_rounded,
                size: 20,
                color: TmgColors.brand,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'CRM & Sales Funnel Pipeline (Leads \u2192 Revenue)',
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
                  color: TmgColors.positive.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Win Rate: ${analytics.winConversionRatePercent}%',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: TmgColors.positive,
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
              _kpi(
                'Open Pipeline',
                '${widget.currencyCode} ${analytics.openPipelineValue.toStringAsFixed(0)}',
                TmgColors.brand,
              ),
              _kpi(
                'Weighted Forecast',
                '${widget.currencyCode} ${analytics.weightedForecastValue.toStringAsFixed(0)}',
                TmgColors.info,
              ),
              _kpi(
                'Closed Won',
                '${widget.currencyCode} ${analytics.wonRevenueValue.toStringAsFixed(0)}',
                const Color(0xFF16A34A),
              ),
              _kpi('Top Source', analytics.topLeadSource, TmgColors.positive),
            ],
          ),
          if (deals.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildFunnelChart(deals),
          ],
          const SizedBox(height: 10),
          ElevatedButton.icon(
            key: const ValueKey('add_crm_lead_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.brand,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () async {
              final deal = await EnterpriseCrmPipelineEngine.createLead(
                businessId: widget.businessId,
                leadName: 'Procurement Director',
                companyName: 'Lusail Hospitality Group #${deals.length + 1}',
                leadSource: 'Enterprise Tender',
                dealValue: 25000,
                currencyCode: widget.currencyCode,
                ownerName: widget.bossName,
                nextFollowUpUtc: DateTime.now().toUtc().add(
                  const Duration(days: 1),
                ),
              );
              if (!mounted) return;
              setState(() {
                _statusMsg =
                    'Added lead "${deal.companyName}" (${widget.currencyCode} 25,000) + follow-up task.';
              });
            },
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
            label: const Text(
              'New Enterprise Lead + Follow-Up',
              style: TextStyle(fontSize: 12),
            ),
          ),
          if (deals.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'ACTIVE SALES FUNNEL OPPORTUNITIES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: TmgColors.statusGrey,
              ),
            ),
            const SizedBox(height: 4),
            ...deals.take(4).map((d) {
              return Container(
                key: ValueKey('crm_deal_row_${d.id}'),
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: TmgColors.background,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${d.companyName} (${d.currencyCode} ${d.dealValue.toStringAsFixed(0)}) \u2022 ${d.stage.label}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TmgColors.brand,
                        ),
                      ),
                    ),
                    if (d.isOpen)
                      TextButton(
                        key: ValueKey('advance_crm_deal_btn_${d.id}'),
                        onPressed: () async {
                          final next = _nextStage(d.stage);
                          await EnterpriseCrmPipelineEngine.advanceStage(
                            businessId: widget.businessId,
                            dealId: d.id,
                            newStage: next,
                            actorName: widget.bossName,
                          );
                          if (!mounted) return;
                          setState(() {
                            _statusMsg = next == CrmPipelineStage.won
                                ? 'Closed Won "${d.companyName}" & posted ${d.currencyCode} ${d.dealValue.toStringAsFixed(0)} to GL Revenue!'
                                : 'Advanced "${d.companyName}" to ${next.label}.';
                          });
                        },
                        child: Text(
                          'Move \u2192 ${_nextStage(d.stage).label}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('crm_pipeline_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: TmgColors.brand,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kpi(String label, String val, Color color) {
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
            val,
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
