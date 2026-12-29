import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/offline/tmg_store.dart';

class TmgLanguageSwitcherButton extends StatelessWidget {
  final TmgStore store;
  final Color foregroundColor;
  const TmgLanguageSwitcherButton({
    super.key,
    required this.store,
    this.foregroundColor = TmgColors.onBrand,
  });
  static const List<Map<String, String>> supportedLanguages = [
    {'code': 'en', 'short': 'EN', 'label': 'English (Global)'},
    {'code': 'ar', 'short': 'AR', 'label': 'العربية (RTL)'},
    {'code': 'sw', 'short': 'SW', 'label': 'Kiswahili'},
    {'code': 'lg', 'short': 'LG', 'label': 'Luganda'},
  ];
  @override
  Widget build(BuildContext context) {
    final activeCode = store.preferredLanguageCode.trim().isNotEmpty
        ? store.preferredLanguageCode.trim().toLowerCase()
        : Localizations.maybeLocaleOf(context)?.languageCode.toLowerCase() ??
              'en';
    final current = supportedLanguages.firstWhere(
      (item) => item['code'] == activeCode,
      orElse: () => supportedLanguages.first,
    );
    return PopupMenuButton<String>(
      tooltip: 'Language & Direction (LTR / RTL)',
      onSelected: store.setPreferredLanguageCode,
      itemBuilder: (context) => supportedLanguages
          .map(
            (lang) => PopupMenuItem<String>(
              value: lang['code']!,
              child: Row(
                children: [
                  Icon(
                    lang['code'] == current['code']
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 16,
                    color: lang['code'] == current['code']
                        ? TmgColors.primaryNavy
                        : TmgColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    lang['label']!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: lang['code'] == current['code']
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.language, size: 16, color: foregroundColor),
            const SizedBox(width: 3),
            Text(
              current['short']!,
              style: TextStyle(
                color: foregroundColor,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
