import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Shared TMG components. Layout/behavior per screen family comes from
/// research (Power BI/Few dashboards, NN/g operational + forms, Material 3);
/// look comes only from TmgColors/TmgType/TmgSpacing tokens.

class TmgKpiCard extends StatelessWidget {
  const TmgKpiCard({
    super.key,
    required this.label,
    required this.value,
    this.deltaLabel,
    this.deltaGood,
    this.sparkValues = const [],
    this.valueColor,
    this.onTap,
  });

  final String label;
  final String value;
  final String? deltaLabel;

  /// True = good (green), false = bad (red), null = neutral.
  /// Caller decides direction-of-good: expenses down is good.
  final bool? deltaGood;
  final List<double> sparkValues;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final deltaColor = deltaGood == null
        ? TmgColors.textSecondary
        : deltaGood!
        ? TmgColors.positive
        : TmgColors.negative;
    return Material(
      color: TmgColors.surface,
      borderRadius: TmgRadius.card,
      child: InkWell(
        onTap: onTap,
        borderRadius: TmgRadius.card,
        child: Container(
          padding: const EdgeInsets.all(TmgSpacing.md),
          decoration: BoxDecoration(
            borderRadius: TmgRadius.card,
            border: Border.all(color: TmgColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TmgType.kpiLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: TmgSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TmgType.kpiValue.copyWith(color: valueColor),
                  maxLines: 1,
                ),
              ),
              const SizedBox(height: TmgSpacing.xs),
              Text(
                deltaLabel ?? ' ',
                style: TmgType.delta.copyWith(color: deltaColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: TmgSpacing.sm),
              SizedBox(
                height: 28,
                width: double.infinity,
                child: sparkValues.length > 2
                    ? CustomPaint(
                        painter: _SparklinePainter(sparkValues, deltaColor),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV) == 0 ? 1.0 : (maxV - minV);
    final dx = size.width / (values.length - 1);
    Offset point(int i) => Offset(
      dx * i,
      size.height - 3 - ((values[i] - minV) / range) * (size.height - 6),
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(point(values.length - 1), 2.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values || old.color != color;
}

class TmgSectionHeader extends StatelessWidget {
  const TmgSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TmgType.sectionTitle),
              if (subtitle != null)
                Text(subtitle!, style: TmgType.sectionSubtitle),
            ],
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class TmgChartCard extends StatelessWidget {
  const TmgChartCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
  });
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TmgSpacing.md),
      decoration: BoxDecoration(
        color: TmgColors.surface,
        borderRadius: TmgRadius.card,
        border: Border.all(color: TmgColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TmgSectionHeader(title: title, subtitle: subtitle),
          const SizedBox(height: TmgSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// Exception/action row: problem left, value right-aligned, tap to act (Few).
class TmgExceptionRow extends StatelessWidget {
  const TmgExceptionRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    this.severity = TmgColors.warning,
    this.onTap,
  });
  final String title;
  final String? subtitle;
  final String value;
  final Color severity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: TmgSpacing.md),
      leading: Container(width: 4, height: 36, color: severity),
      title: Text(
        title,
        style: TmgType.body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TmgType.caption),
      trailing: Text(
        value,
        style: TmgType.delta.copyWith(color: severity, fontSize: 13),
      ),
    );
  }
}

class TmgEmptyState extends StatelessWidget {
  const TmgEmptyState({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(TmgSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.inbox_outlined,
            size: 36,
            color: TmgColors.textSecondary,
          ),
          const SizedBox(height: TmgSpacing.sm),
          Text(
            message,
            style: TmgType.sectionSubtitle,
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: TmgSpacing.sm),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
