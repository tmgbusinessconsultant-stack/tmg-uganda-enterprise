import 'package:flutter/material.dart';

class TmgStepHeader extends StatelessWidget {
  final int step; // 1-based
  final int total;
  final String title;
  const TmgStepHeader({
    super.key,
    required this.step,
    required this.total,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Step $step of $total', style: t.labelMedium),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: step / total,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
        ),
        const SizedBox(height: 12),
        Text(title, style: t.titleLarge),
      ],
    );
  }
}
