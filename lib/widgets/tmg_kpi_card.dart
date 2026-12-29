import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class TmgKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final double? deltaPercent; // +12.5 / -3.2
  final String? deltaPeriod; // vs last month
  final bool lowerIsBetter;
  final VoidCallback? onTap;
  const TmgKpiCard({
    super.key,
    required this.label,
    required this.value,
    this.deltaPercent,
    this.deltaPeriod,
    this.lowerIsBetter = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final d = deltaPercent;
    final good = d == null || d == 0 ? null : (d > 0) != lowerIsBetter;
    final color = good == null
        ? TmgColors.statusGrey
        : good
        ? TmgColors.executiveGreen
        : TmgColors.statusRed;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: t.labelMedium),
              const SizedBox(height: 4),
              Text(value, style: t.headlineSmall),
              if (d != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      d > 0
                          ? Icons.arrow_upward
                          : d < 0
                          ? Icons.arrow_downward
                          : Icons.remove,
                      size: 14,
                      color: color,
                    ),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        '${d.abs().toStringAsFixed(1)}%${deltaPeriod == null ? '' : ' $deltaPeriod'}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
