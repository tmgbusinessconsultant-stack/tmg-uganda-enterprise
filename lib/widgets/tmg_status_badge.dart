import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum TmgTone { neutral, info, success, warning, critical }

/// Non-interactive status. Interactive selection = ChoiceChip/FilterChip.
class TmgStatusBadge extends StatelessWidget {
  final String label;
  final TmgTone tone;
  final IconData? icon;
  const TmgStatusBadge(
    this.label, {
    super.key,
    this.tone = TmgTone.neutral,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      TmgTone.neutral => (const Color(0xFFF1F5F9), TmgColors.statusGrey),
      TmgTone.info => (const Color(0xFFE8EFFE), TmgColors.info),
      TmgTone.success => (TmgColors.activeSurface, TmgColors.executiveGreen),
      TmgTone.warning => (const Color(0xFFFEF3C7), TmgColors.accentGold),
      TmgTone.critical => (const Color(0xFFFEE2E2), TmgColors.statusRed),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
