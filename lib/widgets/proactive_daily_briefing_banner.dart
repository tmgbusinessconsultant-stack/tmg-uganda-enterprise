import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_service.dart';
import '../features/enterprise/ai_executive_copilot_screen.dart';
import '../features/unified_agenda/services/unified_agenda_engine.dart';
import '../services/analytics/tmg_ai_analyst.dart';
import '../services/offline/tmg_store.dart';
import 'tmg_ai_copilot_sheet.dart';

class ProactiveDailyBriefingBanner extends StatefulWidget {
  final TmgStore store;
  const ProactiveDailyBriefingBanner({super.key, required this.store});
  @override
  State<ProactiveDailyBriefingBanner> createState() =>
      _ProactiveDailyBriefingBannerState();
}

class _ProactiveDailyBriefingBannerState
    extends State<ProactiveDailyBriefingBanner> {
  static final Set _dismissedKeys = {};
  String get _todayKey {
    final now = DateTime.now();
    final role = widget.store.isPersonalWorkspace
        ? 'PERSONAL'
        : (widget.store.currentUserRole ?? 'BOSS');
    return '${widget.store.activeBusinessId}|$role|${now.year}-${now.month}-${now.day}';
  }

  Widget _metricPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.store.isPersonalWorkspace
        ? 'PERSONAL'
        : (widget.store.currentUserRole ?? '').toUpperCase();
    if (role != 'BOSS' && role != 'SUPERVISOR' && role != 'PERSONAL') {
      return const SizedBox.shrink();
    }
    if (_dismissedKeys.contains(_todayKey)) {
      return const SizedBox.shrink();
    }
    final biz = widget.store.activeBusiness;
    final agendaEvents = UnifiedAgendaEngine.collectEvents(widget.store);
    final dueCount = agendaEvents
        .where((e) => e.isOverdue || e.isDueToday)
        .length;
    String titleText;
    String briefingPrompt;
    final pills = <Widget>[];
    if (role == 'PERSONAL') {
      titleText = 'Morning Executive Brief';
      pills.add(
        _metricPill(
          '$dueCount Due Today',
          dueCount > 0 ? TmgColors.warningSurface : TmgColors.infoSurface,
          TmgColors.primaryNavy,
        ),
      );
      briefingPrompt = 'Give me my proactive morning wealth & agenda briefing for today with top priorities.';
    } else {
      final report = TmgAiAnalyst.analyzeBusiness(
        business: biz,
        records: widget.store.records,
        items: widget.store.catalogItems,
        receipts: widget.store.receipts,
        customers: widget.store.customers,
      );
      final lowStockCount = widget.store.catalogItems
          .where((i) => i.trackStock && i.isLowStock)
          .length;
      final forecast30d = CurrencyService.format(
        report.projectedMonthlySalesUGX,
        widget.store.currencyCode,
      );
      titleText = 'Daily Executive Pulse';
      pills.addAll([
        _metricPill(
          'Health ${report.healthScore}/100',
          report.healthScore >= 60
              ? TmgColors.activeSurface
              : TmgColors.warningSurface,
          report.healthScore >= 60 ? TmgColors.positive : TmgColors.warning,
        ),
        _metricPill(
          '30d Forecast $forecast30d',
          TmgColors.infoSurface,
          TmgColors.primaryNavy,
        ),
        _metricPill(
          '$lowStockCount Low Stock',
          lowStockCount > 0 ? TmgColors.negativeSurface : TmgColors.border,
          lowStockCount > 0 ? TmgColors.negative : TmgColors.primaryNavy,
        ),
        _metricPill(
          '$dueCount Agenda Due',
          dueCount > 0 ? TmgColors.warningSurface : TmgColors.infoSurface,
          TmgColors.primaryNavy,
        ),
      ]);
      briefingPrompt =
          'Give me my proactive daily executive briefing for today: summarize my health score (${report.healthScore}/100), 30-day forecast ($forecast30d), $lowStockCount low-stock items, and top 3 priority actions.';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF4F7FF), Color(0xFFEBF0FF)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        border: Border(
          left: const BorderSide(color: TmgColors.accentGold, width: 4),
          bottom: BorderSide(color: TmgColors.infoSurface, width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: TmgColors.primaryNavy.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.insights_rounded,
              size: 16,
              color: TmgColors.primaryNavy,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Text(
                  titleText,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                ...pills,
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => TmgAiCopilotSheet(
                  store: widget.store,
                  initialPrompt: briefingPrompt,
                ),
              );
            },
            icon: const Icon(
              Icons.auto_awesome,
              size: 13,
              color: TmgColors.executiveGold,
            ),
            label: const Text(
              'Brief Me',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
          if (role == 'BOSS') ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Executive Board Briefing',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              icon: const Icon(
                Icons.dashboard_customize_outlined,
                size: 16,
                color: TmgColors.primaryNavy,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        AiExecutiveCopilotScreen(store: widget.store),
                  ),
                );
              },
            ),
          ],
          IconButton(
            tooltip: 'Dismiss for today',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: const Icon(
              Icons.close,
              size: 16,
              color: TmgColors.textSecondary,
            ),
            onPressed: () {
              setState(() {
                _dismissedKeys.add(_todayKey);
              });
            },
          ),
        ],
      ),
    );
  }
}
