import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tmg_breakpoints.dart';

/// Standard Enterprise Responsive Form Grid:
/// - Mobile (< 600px): 1 column
/// F4: Compact<600 1col, Medium/Expanded 2col, Large1200+ up to maxColumns
class ResponsiveFormGrid extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final double runSpacing;
  final int maxColumns;
  const ResponsiveFormGrid({
    super.key,
    required this.children,
    this.spacing = 12,
    this.runSpacing = 12,
    this.maxColumns = 3,
  });
  @override
  Widget build(BuildContext context) {
    final visible = children.where((w) => w is! SizedBox).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int cols = 1;
        if (width >= TmgBreakpoints.large) {
          cols = maxColumns.clamp(1, 4);
        } else if (width >= TmgBreakpoints.medium) {
          cols = maxColumns >= 2 ? 2 : 1;
        }
        if (cols == 1) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < visible.length; i++) ...[
                visible[i],
                if (i < visible.length - 1) SizedBox(height: runSpacing),
              ],
            ],
          );
        }
        final itemWidth = (width - (spacing * (cols - 1))) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: visible
              .map((child) => SizedBox(width: itemWidth, child: child))
              .toList(),
        );
      },
    );
  }
}

class ResponsiveFormSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;
  final Color? accentColor;
  const ResponsiveFormSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.child,
    this.accentColor,
  });
  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? TmgColors.primaryNavy;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TmgColors.bgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 11,
                color: TmgColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Material(type: MaterialType.transparency, child: child),
        ],
      ),
    );
  }
}
