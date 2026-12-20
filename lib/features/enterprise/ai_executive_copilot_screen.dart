import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../services/analytics/ai_executive_copilot_engine.dart';
import '../../services/offline/tmg_store.dart';

class AiExecutiveCopilotScreen extends StatefulWidget {
  final TmgStore store;
  const AiExecutiveCopilotScreen({super.key, required this.store});
  @override
  State<AiExecutiveCopilotScreen> createState() =>
      _AiExecutiveCopilotScreenState();
}

class _AiExecutiveCopilotScreenState extends State<AiExecutiveCopilotScreen> {
  late Future<ExecutiveBriefingReport> _briefingFuture =
      AiExecutiveCopilotEngine.generateBriefing(store: widget.store);
  ActionExecutionOutcome? _lastOutcome;

  void _refresh() {
    setState(() {
      _briefingFuture =
          AiExecutiveCopilotEngine.generateBriefing(store: widget.store);
    });
  }

  Future<void> _executeAction(ExecutiveInsight insight) async {
    final outcome = await AiExecutiveCopilotEngine.executeInsightAction(
      store: widget.store,
      insight: insight,
    );
    if (!mounted) return;
    setState(() {
      _lastOutcome = outcome;
      _briefingFuture =
          AiExecutiveCopilotEngine.generateBriefing(store: widget.store);
    });
  }

  Color _severityColor(InsightSeverity s) {
    switch (s) {
      case InsightSeverity.critical:
        return Colors.red.shade700;
      case InsightSeverity.warning:
        return Colors.orange.shade800;
      case InsightSeverity.opportunity:
        return TmgColors.statusGreen;
    }
  }

  IconData _severityIcon(InsightSeverity s) {
    switch (s) {
      case InsightSeverity.critical:
        return Icons.error_outline_rounded;
      case InsightSeverity.warning:
        return Icons.warning_amber_rounded;
      case InsightSeverity.opportunity:
        return Icons.trending_up_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'AI Executive Co-Pilot',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Regenerate Briefing',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<ExecutiveBriefingReport>(
        future: _briefingFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final report = snapshot.data!;
          final criticalCount = report.insights
              .where((i) => i.severity == InsightSeverity.critical)
              .length;
          final warningCount = report.insights
              .where((i) => i.severity == InsightSeverity.warning)
              .length;
          final oppCount = report.insights
              .where((i) => i.severity == InsightSeverity.opportunity)
              .length;
          final scoreColor = report.healthScore >= 80
              ? TmgColors.statusGreen
              : report.healthScore >= 60
                  ? TmgColors.accentGold
                  : Colors.redAccent;

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (_lastOutcome != null) ...[
                Card(
                  color: Colors.green.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: TmgColors.statusGreen),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_circle, color: TmgColors.statusGreen),
                    title: Text(
                      'Executed (${_lastOutcome!.referenceId})',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    subtitle: Text(
                      _lastOutcome!.summary,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Card(
                color: TmgColors.primaryNavy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'EXECUTIVE BOARD BRIEFING',
                            style: TextStyle(
                                color: Colors.amberAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Text(
                              'AI Health: ${report.healthScore}/100 (${report.healthLabel})',
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (report.healthScore / 100.0).clamp(0.05, 1.0),
                          minHeight: 6,
                          backgroundColor: Colors.white12,
                          color: scoreColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _signalTile(
                              'CRITICAL',
                              '$criticalCount',
                              Colors.redAccent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _signalTile(
                              'WARNINGS',
                              '$warningCount',
                              Colors.orangeAccent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _signalTile(
                              'OPPORTUNITIES',
                              '$oppCount',
                              Colors.greenAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        report.executiveSummary,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12, height: 1.35),
                      ),
                      const Divider(color: Colors.white24),
                      Text(
                        report.managementCommentary,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () =>
                        AiExecutiveCopilotEngine.exportNarrativePdf(report),
                    icon: const Icon(Icons.picture_as_pdf, size: 15),
                    label: const Text('Export Briefing PDF',
                        style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => SharePlus.instance
                        .share(ShareParams(text: report.toDocxHtml())),
                    icon: const Icon(Icons.description, size: 15),
                    label: const Text('Export Board DOCX',
                        style: TextStyle(fontSize: 11)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => SharePlus.instance
.share(ShareParams(text: report.toBoardNarrative())),
icon: const Icon(Icons.share, size: 15),
label: const Text('Share Narrative',
style: TextStyle(fontSize: 11)),
),
],
),
const SizedBox(height: 14),
const Text(
'AUTOMATED INSIGHTS, RISKS & 1-CLICK EXECUTION',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.bold,
color: Colors.black54),
),
const SizedBox(height: 6),
...report.insights.map(
(i) {
final sevColor = _severityColor(i.severity);
return Card(
margin: const EdgeInsets.only(bottom: 8),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(10),
side: BorderSide(color: sevColor.withValues(alpha: 0.35)),
),
child: Padding(
padding: const EdgeInsets.all(12),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Icon(_severityIcon(i.severity), color: sevColor, size: 18),
const SizedBox(width: 6),
Expanded(
child: Text(
i.title,
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 12.5),
),
),
Container(
padding: const EdgeInsets.symmetric(
horizontal: 8, vertical: 3),
decoration: BoxDecoration(
color: sevColor,
borderRadius: BorderRadius.circular(10),
),
child: Text(
i.severity.name.toUpperCase(),
style: const TextStyle(
color: Colors.white,
fontSize: 9.5,
fontWeight: FontWeight.bold),
),
),
],
),
const SizedBox(height: 6),
Text(i.finding, style: const TextStyle(fontSize: 11.5)),
const Divider(height: 14),
Container(
width: double.infinity,
padding: const EdgeInsets.all(8),
decoration: BoxDecoration(
color: Colors.indigo.shade50,
borderRadius: BorderRadius.circular(6),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Recommended: ${i.recommendedAction}',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.bold,
color: Colors.indigo.shade900),
),
const SizedBox(height: 2),
Text(
'Estimated Impact: ${i.estimatedImpact}',
style: const TextStyle(
fontSize: 11, color: Colors.black87),
),
],
),
),
const SizedBox(height: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: Colors.indigo.shade800,
foregroundColor: Colors.white,
visualDensity: VisualDensity.compact,
),
onPressed: () => _executeAction(i),
icon: const Icon(Icons.bolt, size: 15),
label: Text(
i.actionLabel,
style: const TextStyle(fontSize: 11),
),
),
],
),
),
);
},
),
const SizedBox(height: 10),
const Text(
'REQUIRED BOARD DECISIONS',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.bold,
color: Colors.black54),
),
const SizedBox(height: 6),
Card(
child: Padding(
padding: const EdgeInsets.all(12),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: report.requiredDecisions
.map(
(d) => Padding(
padding: const EdgeInsets.only(bottom: 5),
child: Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Icon(Icons.gavel_rounded,
size: 14, color: TmgColors.primaryNavy),
const SizedBox(width: 6),
Expanded(
child: Text(d,
style: const TextStyle(fontSize: 11.5)),
),
],
),
),
)
.toList(),
),
),
),
],
);
},
),
);
}
Widget _signalTile(String label, String count, Color accent) {
return Container(
padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
decoration: BoxDecoration(
color: Colors.white.withValues(alpha: 0.1),
borderRadius: BorderRadius.circular(8),
border: Border.all(color: accent.withValues(alpha: 0.5)),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
label,
style: const TextStyle(
fontSize: 9,
fontWeight: FontWeight.w800,
color: Colors.white70,
),
),
Text(
count,
style: TextStyle(
fontSize: 15,
fontWeight: FontWeight.w900,
color: accent,
),
),
],
),
);
}
}
