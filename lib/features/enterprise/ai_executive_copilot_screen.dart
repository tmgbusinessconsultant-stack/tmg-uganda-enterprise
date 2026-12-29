// F2 family: docs/families/F2.md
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
      _briefingFuture = AiExecutiveCopilotEngine.generateBriefing(
        store: widget.store,
      );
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
      _briefingFuture = AiExecutiveCopilotEngine.generateBriefing(
        store: widget.store,
      );
    });
  }

  Color _severityColor(InsightSeverity s) {
    switch (s) {
      case InsightSeverity.critical:
        return TmgColors.negative;
      case InsightSeverity.warning:
        return TmgColors.warning;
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
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'AI Executive Co-Pilot',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
              : TmgColors.negative;

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (_lastOutcome != null) ...[
                Card(
                  color: TmgColors.activeSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: TmgColors.statusGreen),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.check_circle,
                      color: TmgColors.statusGreen,
                    ),
                    title: Text(
                      'Executed (${_lastOutcome!.referenceId})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    subtitle: Text(
                      _lastOutcome!.summary,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Card(
                color: TmgColors.primaryNavy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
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
                              color: TmgColors.executiveGold,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: TmgColors.onBrand54),
                            ),
                            child: Text(
                              'AI Health: ${report.healthScore}/100 (${report.healthLabel})',
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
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
                          backgroundColor: TmgColors.onBrand54,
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
                              TmgColors.negative,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _signalTile(
                              'WARNINGS',
                              '$warningCount',
                              TmgColors.warning,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _signalTile(
                              'OPPORTUNITIES',
                              '$oppCount',
                              TmgColors.positive,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        report.executiveSummary,
                        style: const TextStyle(
                          color: TmgColors.onBrand,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                      const Divider(color: TmgColors.onBrand54),
                      Text(
                        report.managementCommentary,
                        style: const TextStyle(
                          color: TmgColors.onBrandMuted,
                          fontSize: 11,
                          height: 1.3,
                        ),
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
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: () =>
                        AiExecutiveCopilotEngine.exportNarrativePdf(report),
                    icon: const Icon(Icons.picture_as_pdf, size: 16),
                    label: const Text(
                      'Export Briefing PDF',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(text: report.toDocxHtml()),
                    ),
                    icon: const Icon(Icons.description, size: 16),
                    label: const Text(
                      'Export Board DOCX',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(text: report.toBoardNarrative()),
                    ),
                    icon: const Icon(Icons.share, size: 16),
                    label: const Text(
                      'Share Narrative',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'AUTOMATED INSIGHTS, RISKS & 1-CLICK EXECUTION',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              ...report.insights.map((i) {
                final sevColor = _severityColor(i.severity);
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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
                            Icon(
                              _severityIcon(i.severity),
                              color: sevColor,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                i.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: sevColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                i.severity.name.toUpperCase(),
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(i.finding, style: const TextStyle(fontSize: 12)),
                        const Divider(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: TmgColors.infoSurface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Recommended: ${i.recommendedAction}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Estimated Impact: ${i.estimatedImpact}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _executeAction(i),
                          icon: const Icon(Icons.bolt, size: 16),
                          label: Text(
                            i.actionLabel,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
              const Text(
                'REQUIRED BOARD DECISIONS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.textSecondary,
                ),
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
                                const Icon(
                                  Icons.gavel_rounded,
                                  size: 14,
                                  color: TmgColors.primaryNavy,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    d,
                                    style: const TextStyle(fontSize: 12),
                                  ),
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
        color: TmgColors.onBrand.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.onBrandMuted,
            ),
          ),
          Text(
            count,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
