import 'package:flutter/material.dart';

import '../../../core/governance/tenant_data_context.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/graph/business_graph_engine.dart';
import '../../../services/intelligence/ask_business_copilot.dart';

class AskBusinessCopilotCard extends StatefulWidget {
  final TenantDataContext tenant;
  final BusinessKnowledgeGraph graph;

  const AskBusinessCopilotCard({
    super.key,
    required this.tenant,
    required this.graph,
  });

  @override
  State<AskBusinessCopilotCard> createState() => _AskBusinessCopilotCardState();
}

class _AskBusinessCopilotCardState extends State<AskBusinessCopilotCard> {
  final TextEditingController _controller = TextEditingController();
  CopilotAnswer? _answer;
  String? _errorText;

  static const List<String> _starterPrompts = [
    'Why did our margin drop?',
    'Compare branch revenue',
    'Top revenue product',
    'What if we raise prices by 5%?',
    'VAT & tax exposure',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _runQuery(String prompt) {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;
    _controller.text = trimmed;
    setState(() {
      _errorText = null;
      try {
        _answer = AskBusinessCopilot.ask(
          tenant: widget.tenant,
          graph: widget.graph,
          question: trimmed,
        );
      } catch (e) {
        _answer = null;
        _errorText = e.toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: TmgColors.primaryNavy.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  size: 20,
                  color: TmgColors.primaryNavy,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'ASK BUSINESS COPILOT \u2022 VERIFIED GRAPH Q&A',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
                if (_answer != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: TmgColors.statusGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_answer!.evidence.confidencePercent}% Confidence',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _starterPrompts.map((p) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text(p, style: const TextStyle(fontSize: 11)),
                      onPressed: () => _runQuery(p),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Ask about margins, branches, products, forecasts, or tax...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: _runQuery,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: () => _runQuery(_controller.text),
                  child: const Text('Ask', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: TmgColors.statusRed,
                ),
              ),
            ],
            if (_answer != null) ...[
              const Divider(height: 18),
              Text(
                _answer!.headline,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _answer!.answerBody,
                style: const TextStyle(
                  fontSize: 12,
                  color: TmgColors.textPrimary,
                  height: 1.35,
                ),
              ),
              if (_answer!.citations.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _answer!.citations.map((c) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TmgColors.bgLight,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: TmgColors.bgLight),
                      ),
                      child: Text(
                        '${c.sourceEngine} \u2022 ${c.metricLabel}: ${c.formattedValue}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
