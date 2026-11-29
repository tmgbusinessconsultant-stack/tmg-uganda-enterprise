import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_service.dart';
import '../../services/analytics/enterprise_forecasting_engine.dart';
import '../../services/offline/tmg_store.dart';

class EnterpriseForecastingScreen extends StatefulWidget {
  final TmgStore store;
  const EnterpriseForecastingScreen({super.key, required this.store});
  @override
  State<EnterpriseForecastingScreen> createState() =>
      _EnterpriseForecastingScreenState();
}

class _EnterpriseForecastingScreenState
    extends State<EnterpriseForecastingScreen> {
  ForecastScenario _scenario = ForecastScenario.baseCase;

  @override
  Widget build(BuildContext context) {
    final report = EnterpriseForecastingEngine.buildForecast(
      store: widget.store,
      scenario: _scenario,
    );
    final curr = report.currencyCode;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Enterprise Forecasting (30/60/90d)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Export Forecast PDF',
            onPressed: () =>
                EnterpriseForecastingEngine.exportForecastPdf(report),
            icon: const Icon(Icons.picture_as_pdf),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text(
            'SCENARIO MODELING',
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: ForecastScenario.values
                .map(
                  (s) => ChoiceChip(
                    label: Text(s.label, style: const TextStyle(fontSize: 11.5)),
                    selected: _scenario == s,
                    onSelected: (_) => setState(() => _scenario = s),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Card(
            color: TmgColors.primaryNavy,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${report.scenario.label.toUpperCase()} PROJECTION',
                        style: const TextStyle(
                            color: Colors.amberAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5),
                      ),
                      Chip(
                        backgroundColor: Colors.white12,
                        label: Text(
                          'Cash Runway: ${report.estimatedCashRunwayDays} Days',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.scenario.subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '30 / 60 / 90-DAY FINANCIAL & DEMAND HORIZONS',
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54),
          ),
          const SizedBox(height: 6),
          ...report.horizons.map(
            (h) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${h.days}-DAY FORECAST HORIZON',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.indigo.shade900),
                    ),
                    const Divider(height: 12),
                    Text(
                      'Projected Revenue: ${CurrencyService.format(h.projectedRevenue, curr)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 11.5),
                    ),
                    Text(
                      'Projected Expenses: ${CurrencyService.format(h.projectedExpenses, curr)}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    Text(
                      'Net Cashflow: ${CurrencyService.format(h.projectedNetCashflow, curr)} • Ending Cash: ${CurrencyService.format(h.projectedEndingCash, curr)}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: h.projectedNetCashflow >= 0
                              ? TmgColors.statusGreen
                              : Colors.red.shade700),
                    ),
                    Text(
                      'Est. Procurement Demand: ${CurrencyService.format(h.projectedProcurementDemand, curr)}',
                      style: const TextStyle(
                          fontSize: 10.5, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'PREDICTIVE EXECUTIVE EARLY-WARNING ALERTS',
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54),
          ),
          const SizedBox(height: 6),
          ...report.warnings.map(
            (w) => Card(
              child: ListTile(
                dense: true,
                leading: Icon(
                  w.severity == 'CRITICAL'
                      ? Icons.error
                      : w.severity == 'WARNING'
                          ? Icons.warning_amber
                          : Icons.check_circle,
                  color: w.severity == 'CRITICAL'
                      ? Colors.red
                      : w.severity == 'WARNING'
                          ? Colors.orange
                          : TmgColors.statusGreen,
                ),
                title: Text(w.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12)),
                subtitle: Text(w.detail, style: const TextStyle(fontSize: 11)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'INVENTORY STOCKOUT RUNWAY (${report.inventoryRunway.length} SKUs)',
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54),
          ),
          const SizedBox(height: 6),
          ...report.inventoryRunway.map(
            (r) => Card(
              child: ListTile(
                dense: true,
                title: Text(r.itemName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 11.5)),
                subtitle: Text(
                    'Stock: ${r.currentStock} • Reorder Level: ${r.reorderLevel}',
                    style: const TextStyle(fontSize: 10.5)),
                trailing: Chip(
                  label: Text('${r.estimatedDaysRemaining}d left',
                      style: const TextStyle(fontSize: 10)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
