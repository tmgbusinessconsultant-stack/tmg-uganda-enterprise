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

// ============================================================================
// TMG-EP04: Global Enterprise Design System Components (TMG-024 to TMG-029)
// ============================================================================

enum TmgBadgeTone { positive, warning, negative, info, neutral }

class TmgStatusBadge extends StatelessWidget {
  const TmgStatusBadge({
    super.key,
    required this.label,
    this.tone = TmgBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final TmgBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (tone) {
      TmgBadgeTone.positive => (TmgColors.positive, TmgColors.activeSurface),
      TmgBadgeTone.warning => (
        const Color(0xFF92400E), // >= 7:1 contrast on warningSurface
        TmgColors.warningSurface,
      ),
      TmgBadgeTone.negative => (TmgColors.negative, TmgColors.negativeSurface),
      TmgBadgeTone.info => (TmgColors.info, TmgColors.infoSurface),
      TmgBadgeTone.neutral => (TmgColors.textPrimary, const Color(0xFFF1F5F9)),
    };

    return Semantics(
      label: 'Status: $label',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TmgSpacing.sm,
          vertical: TmgSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(TmgRadius.xs),
          border: Border.all(color: fg.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TmgEnterprisePageHeader extends StatelessWidget {
  const TmgEnterprisePageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.contextChips = const [],
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> contextChips;
  final List<Widget> actions;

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
      child: Wrap(
        spacing: TmgSpacing.md,
        runSpacing: TmgSpacing.smd,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (contextChips.isNotEmpty) ...[
                  Wrap(
                    spacing: TmgSpacing.sm,
                    runSpacing: TmgSpacing.xs,
                    children: contextChips,
                  ),
                  const SizedBox(height: TmgSpacing.xs),
                ],
                Text(title, style: TmgType.headline),
                if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TmgType.bodySm.copyWith(
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Wrap(
              spacing: TmgSpacing.sm,
              runSpacing: TmgSpacing.sm,
              children: actions,
            ),
        ],
      ),
    );
  }
}

class TmgSearchFilterToolbar extends StatelessWidget {
  const TmgSearchFilterToolbar({
    super.key,
    required this.searchHint,
    required this.searchQuery,
    required this.onSearchChanged,
    this.filterChips = const [],
    this.trailing,
  });

  final String searchHint;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final List<Widget> filterChips;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(TmgSpacing.smd),
      decoration: BoxDecoration(
        color: TmgColors.surface,
        borderRadius: TmgRadius.card,
        border: Border.all(color: TmgColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: TmgControlTokens.controlHeightMd,
                  child: TextFormField(
                    initialValue: searchQuery,
                    onChanged: onSearchChanged,
                    decoration: InputDecoration(
                      hintText: searchHint,
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => onSearchChanged(''),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: TmgSpacing.smd,
                      ),
                    ),
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: TmgSpacing.sm),
                trailing!,
              ],
            ],
          ),
          if (filterChips.isNotEmpty) ...[
            const SizedBox(height: TmgSpacing.sm),
            Wrap(
              spacing: TmgSpacing.sm,
              runSpacing: TmgSpacing.xs,
              children: filterChips,
            ),
          ],
        ],
      ),
    );
  }
}

class TmgRecordCard extends StatelessWidget {
  const TmgRecordCard({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    this.metadata = const [],
    this.actions = const [],
    this.isSelected = false,
    this.isHighlighted = false,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? badge;
  final List<Widget> metadata;
  final List<Widget> actions;
  final bool isSelected;
  final bool isHighlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = isSelected
        ? TmgColors.primaryNavy
        : isHighlighted
        ? TmgColors.warning
        : TmgColors.border;

    return Material(
      color: isSelected
          ? TmgColors.infoSurface
          : isHighlighted
          ? TmgColors.warningSurface
          : TmgColors.surface,
      borderRadius: TmgRadius.card,
      child: InkWell(
        onTap: onTap,
        borderRadius: TmgRadius.card,
        child: Container(
          padding: const EdgeInsets.all(TmgSpacing.md),
          decoration: BoxDecoration(
            borderRadius: TmgRadius.card,
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TmgType.title.copyWith(fontSize: 15),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: TmgType.bodySm.copyWith(
                              color: TmgColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: TmgSpacing.sm),
                    badge!,
                  ],
                ],
              ),
              if (metadata.isNotEmpty) ...[
                const SizedBox(height: TmgSpacing.sm),
                Wrap(
                  spacing: TmgSpacing.md,
                  runSpacing: TmgSpacing.xs,
                  children: metadata,
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: TmgSpacing.smd),
                Wrap(
                  spacing: TmgSpacing.sm,
                  runSpacing: TmgSpacing.xs,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TmgLoadingState extends StatelessWidget {
  const TmgLoadingState({
    super.key,
    this.message = 'Loading workspace data...',
  });
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(TmgSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: TmgColors.primaryNavy),
            const SizedBox(height: TmgSpacing.md),
            Text(message, style: TmgType.bodySm),
          ],
        ),
      ),
    );
  }
}

class TmgErrorState extends StatelessWidget {
  const TmgErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TmgSpacing.lg),
      decoration: BoxDecoration(
        color: TmgColors.negativeSurface,
        borderRadius: TmgRadius.card,
        border: Border.all(color: TmgColors.negative.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: TmgColors.negative,
            size: 32,
          ),
          const SizedBox(height: TmgSpacing.sm),
          Text(
            message,
            style: TmgType.body.copyWith(color: TmgColors.textPrimary),
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: TmgSpacing.smd),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

class TmgNavDestination {
  const TmgNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;
}

/// Adaptive Enterprise Workspace Shell (TMG-025):
/// - <600dp: Bottom NavigationBar
/// - 600..1199dp: NavigationRail
/// - >=1200dp: Expanded NavigationRail + optional right contextual detail panel
class TmgAdaptiveShell extends StatelessWidget {
  const TmgAdaptiveShell({
    super.key,
    required this.appBar,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.detailPanel,
    this.banner,
  });

  final PreferredSizeWidget appBar;
  final List<TmgNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget? detailPanel;
  final Widget? banner;

  Widget _withBadge(IconData iconData, int count) {
    if (count <= 0) return Icon(iconData);
    return Badge(label: Text('$count'), child: Icon(iconData));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompact = width < 600;
        final isDesktopWide = width >= 1200;

        if (isCompact) {
          return Scaffold(
            backgroundColor: TmgColors.background,
            appBar: appBar,
            body: Column(
              children: [
                ?banner,
                Expanded(child: body),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              destinations: destinations
                  .map(
                    (d) => NavigationDestination(
                      icon: _withBadge(d.icon, d.badgeCount),
                      selectedIcon: _withBadge(d.selectedIcon, d.badgeCount),
                      label: d.label,
                    ),
                  )
                  .toList(),
            ),
          );
        }

        return Scaffold(
          backgroundColor: TmgColors.background,
          appBar: appBar,
          body: Column(
            children: [
              ?banner,
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NavigationRail(
                      extended: isDesktopWide,
                      selectedIndex: selectedIndex,
                      onDestinationSelected: onDestinationSelected,
                      backgroundColor: TmgColors.surface,
                      labelType: isDesktopWide
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      destinations: destinations
                          .map(
                            (d) => NavigationRailDestination(
                              icon: _withBadge(d.icon, d.badgeCount),
                              selectedIcon: _withBadge(
                                d.selectedIcon,
                                d.badgeCount,
                              ),
                              label: Text(d.label),
                            ),
                          )
                          .toList(),
                    ),
                    const VerticalDivider(width: 1, color: TmgColors.border),
                    Expanded(flex: 3, child: body),
                    if (isDesktopWide && detailPanel != null) ...[
                      const VerticalDivider(width: 1, color: TmgColors.border),
                      SizedBox(
                        width: 360,
                        child: ColoredBox(
                          color: TmgColors.surface,
                          child: detailPanel!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
