import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/governance/tenant_data_context.dart';
import 'ask_business_copilot_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/analytics/forecast_engine.dart';
import '../../../services/analytics/root_cause_engine.dart';
import '../../../services/autonomous/autonomous_briefing_scheduler.dart';
import '../../../services/graph/business_graph_engine.dart';

class CeoCockpitScreen extends StatefulWidget {
  final TenantDataContext tenant;
  final String businessName;
  final BusinessKnowledgeGraph graph;
  final String? ownerPhone;

  const CeoCockpitScreen({
    super.key,
    required this.tenant,
    required this.businessName,
    required this.graph,
    this.ownerPhone,
  });

  @override
  State<CeoCockpitScreen> createState() => _CeoCockpitScreenState();
}

class _CeoCockpitScreenState extends State<CeoCockpitScreen> {
  String _selectedRole = 'CEO';
  double _priceDeltaPct = 0.0;
  double _supplierCostDeltaPct = 0.0;
  double _opexDeltaPct = 0.0;

  static const List<String> _roles = [
    'BOARD',
    'INVESTOR',
    'CEO',
    'REGIONAL_MANAGER',
    'BRANCH_MANAGER',
  ];

  @override
  Widget build(BuildContext context) {
    final g = widget.graph;
    final curr = widget.tenant.currencyCode;
    final rootCause = RootCauseEngine.analyze(tenant: widget.tenant, graph: g);
    final simForecast = ForecastEngine.generateForecast(
      tenant: widget.tenant,
      graph: g,
      scenario: WhatIfScenarioInput(
        priceChangePercent: _priceDeltaPct,
        supplierCostChangePercent: _supplierCostDeltaPct,
        expenseChangePercent: _opexDeltaPct,
      ),
    );
    final briefing = AutonomousBriefingScheduler.generateMorningBriefing(
      tenant: widget.tenant,
      businessName: widget.businessName,
      graph: g,
    );

    final f30 = simForecast.horizon(30);
    final f90 = simForecast.horizon(90);
    final f365 = simForecast.horizon(365);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: Text(
          'CEO Cockpit \u2022 ${widget.businessName}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Role Selector
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _roles.map((r) {
                final sel = _selectedRole == r;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: sel,
                    selectedColor: TmgColors.primaryNavy,
                    label: Text(
                      r,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: sel ? Colors.white : TmgColors.primaryNavy,
                      ),
                    ),
                    onSelected: (val) => setState(() => _selectedRole = r),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          // Role-Scoped Executive KPI Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F294A), Color(0xFF1A467D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_selectedRole VIEW \u2022 ${g.externalDatasetsLinked} EXTERNAL SOURCES LINKED',
                  style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _buildRoleKpis(g, f30, f365, rootCause),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Interactive What-If Scenario Simulator
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'WHAT-IF MARGIN & FORECAST SIMULATOR',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _priceDeltaPct = 0.0;
                          _supplierCostDeltaPct = 0.0;
                          _opexDeltaPct = 0.0;
                        }),
                        child: const Text('Reset', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  _sliderRow('Retail Price Adjustment', _priceDeltaPct, -15, 20, (v) => setState(() => _priceDeltaPct = v)),
                  _sliderRow('Supplier / COGS Shift', _supplierCostDeltaPct, -15, 25, (v) => setState(() => _supplierCostDeltaPct = v)),
                  _sliderRow('Operating Expense Shift', _opexDeltaPct, -20, 20, (v) => setState(() => _opexDeltaPct = v)),
                  const Divider(),
                  Text(
                    '30-Day Net Profit: ${f30.projectedNetProfit.format()} (${f30.projectedNetMarginPercent}% margin)',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: TmgColors.statusGreen),
                  ),
                  Text(
                    '90-Day Revenue: ${f90.projectedRevenue.format()} \u2022 365-Day Run-Rate: ${f365.projectedRevenue.format()}',
                    style: const TextStyle(fontSize: 11.5, color: Colors.black87),
                  ),
                  Text(
                    'Currency: $curr \u2022 ${simForecast.evidence.toAuditSummary()}',
                    style: const TextStyle(fontSize: 10.5, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          AskBusinessCopilotCard(tenant: widget.tenant, graph: g),
          const SizedBox(height: 14),
          // Explainable AI 2.0 Root-Cause Findings
          const Text(
            'EXPLAINABLE AI 2.0 \u2022 ROOT-CAUSE & LEAK AUDIT',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Colors.black54),
          ),
          const SizedBox(height: 6),
          if (rootCause.findings.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('No margin leaks or negative-margin SKUs detected across your Business Knowledge Graph.', style: TextStyle(fontSize: 12)),
              ),
            )
          else
            ...rootCause.findings.map(
              (f) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: TmgColors.primaryNavy)),
                      const SizedBox(height: 4),
                      Text('Impact: ${f.financialImpact.format()} \u2022 Confidence: ${f.evidence.confidencePercent}%',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11.5, color: TmgColors.statusRed)),
                      const SizedBox(height: 4),
                      Text(f.evidence.explanation, style: const TextStyle(fontSize: 11.5)),
                      const SizedBox(height: 4),
                      Text('Action: ${f.recommendedAction}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: TmgColors.statusGreen)),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          // Autonomous 06:00 Morning Briefing Card
          Card(
            color: Colors.amber.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: TmgColors.accentGold.withValues(alpha: 0.5)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AUTONOMOUS 06:00 MORNING EXECUTIVE BRIEFING',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy),
                  ),
                  const SizedBox(height: 8),
                  Text(briefing.formattedMessage, style: const TextStyle(fontSize: 11.5, height: 1.35)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF128C7E),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => AutonomousBriefingScheduler.dispatchWhatsAppBriefing(
                          tenant: widget.tenant,
                          briefing: briefing,
                          actorName: _selectedRole,
                          phoneDigits: widget.ownerPhone,
                        ),
                        icon: const Icon(Icons.send, size: 15),
                        label: const Text('Send WhatsApp Briefing', style: TextStyle(fontSize: 11.5)),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: briefing.formattedMessage));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Morning briefing copied to clipboard.')),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 15),
                        label: const Text('Copy Text', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRoleKpis(
    BusinessKnowledgeGraph g,
    HorizonProjection f30,
    HorizonProjection f365,
    RootCauseReport rc,
  ) {
    final tiles = <(String, String)>[];
    switch (_selectedRole) {
      case 'BOARD':
      case 'INVESTOR':
        tiles.addAll([
          ('Annualized Run-Rate', f365.projectedRevenue.format()),
          ('Net Margin', '${rc.currentNetMarginPercent}%'),
          ('365d Projected Profit', f365.projectedNetProfit.format()),
          ('Active Branches', '${g.branchNodes.length}'),
        ]);
        break;
      case 'REGIONAL_MANAGER':
      case 'BRANCH_MANAGER':
        tiles.addAll([
          ('Branch Revenue', g.totalRevenue.format()),
          ('Direct COGS', g.totalCogs.format()),
          ('Active SKUs', '${g.productNodes.length}'),
          ('Staff Tracked', '${g.staffNodes.length}'),
        ]);
        break;
      default: // CEO
        tiles.addAll([
          ('Graph Revenue', g.totalRevenue.format()),
          ('True Net Profit', g.netProfit.format()),
          ('30d Forecast', f30.projectedRevenue.format()),
          ('Margin Delta', '${rc.marginDeltaPercent >= 0 ? "+" : ""}${rc.marginDeltaPercent}%'),
        ]);
    }
    return tiles
        .map(
          (t) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(t.$1, style: const TextStyle(fontSize: 10, color: Colors.white70)),
                Text(t.$2, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white)),
              ],
            ),
          ),
        )
        .toList();
  }

  Widget _sliderRow(String label, double val, double min, double max, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            Text('${val >= 0 ? "+" : ""}${val.toStringAsFixed(1)}%',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy)),
          ],
        ),
        Slider(
          value: val,
          min: min,
          max: max,
          divisions: ((max - min) * 2).toInt(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}