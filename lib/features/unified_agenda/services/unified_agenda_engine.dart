import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../../../core/config/country_holiday_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../domain/agenda_event_model.dart';

class UnifiedAgendaEngine {
  static const String _boxName = 'tmg_unified_agenda_v1';
  static bool _loaded = false;
  static final List<AgendaEventItem> _customReminders = <AgendaEventItem>[];

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final raw = box.get('reminders');
      if (raw is String && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        _customReminders
          ..clear()
          ..addAll(
            list.whereType<Map>().map(
              (m) => AgendaEventItem.fromJson(Map<String, dynamic>.from(m)),
            ),
          );
      }
    } catch (_) {}
    _loaded = true;
  }

  static Future<void> _persist() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put(
        'reminders',
        jsonEncode(_customReminders.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<void> addReminder({
    required String scopeId,
    required AgendaEventCategory category,
    required String title,
    required String subtitle,
    required DateTime scheduledDate,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;
    _customReminders.add(
      AgendaEventItem(
        id: 'rem_${DateTime.now().microsecondsSinceEpoch}',
        scopeId: scopeId,
        category: category,
        title: cleanTitle,
        subtitle: subtitle.trim(),
        scheduledDate: scheduledDate,
        isCustomReminder: true,
      ),
    );
    await _persist();
  }

  static Future<void> toggleReminderCompleted(String id) async {
    final idx = _customReminders.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final old = _customReminders[idx];
    _customReminders[idx] = AgendaEventItem(
      id: old.id,
      scopeId: old.scopeId,
      category: old.category,
      title: old.title,
      subtitle: old.subtitle,
      scheduledDate: old.scheduledDate,
      isCustomReminder: old.isCustomReminder,
      completed: !old.completed,
    );
    await _persist();
  }

  static Future<void> deleteReminder(String id) async {
    _customReminders.removeWhere((e) => e.id == id);
    await _persist();
  }

  static List<AgendaEventItem> _countryHolidaysForYear(
    int year,
    String currencyCode,
  ) {
    final entries = CountryHolidayService.getHolidaysForCurrencyYear(
      currencyCode: currencyCode,
      year: year,
    );
    return entries
        .map(
          (e) => AgendaEventItem(
            id: 'hol_${e.countryCode}_${e.date.toIso8601String()}_${e.title}',
            scopeId: 'COUNTRY_${e.countryCode}',
            category: AgendaEventCategory.countryHoliday,
            title: e.title,
            subtitle: e.subtitle,
            scheduledDate: e.date,
          ),
        )
        .toList();
  }

  static List<AgendaEventItem> collectEvents(TmgStore store) {
    final events = <AgendaEventItem>[];
    final isAdmin = store.currentUserRole == 'ADMIN';
    final isPersonal = store.isPersonalWorkspace;
    final activeBiz = store.activeBusiness;
    final scopeId = isAdmin
        ? 'ADMIN_GLOBAL'
        : (isPersonal ? 'PERSONAL_${activeBiz.id}' : activeBiz.id);
    for (final rem in _customReminders) {
      if (rem.scopeId == scopeId ||
          (isAdmin && rem.scopeId == 'ADMIN_GLOBAL')) {
        events.add(rem);
      }
    }
    final now = DateTime.now();
    events.addAll(_countryHolidaysForYear(now.year, activeBiz.currencyCode));
    events.addAll(
      _countryHolidaysForYear(now.year + 1, activeBiz.currencyCode),
    );
    if (!isPersonal) {
      for (final item in store.catalogItems) {
        final exp = item.expiryDate;
        if (exp != null) {
          events.add(
            AgendaEventItem(
              id: 'exp_${item.id}',
              scopeId: activeBiz.id,
              category: AgendaEventCategory.inventoryExpiry,
              title: 'Expiry: ${item.name} (${item.stockQty} in stock)',
              subtitle:
                  'Category: ${item.category} - Batch: ${item.batchNumber ?? "Standard"}',
              scheduledDate: exp,
            ),
          );
        }
      }
    }
    if (isAdmin) {
      for (final tenant in store.businesses) {
        if (tenant.isPersonal) continue;
        events.add(
          AgendaEventItem(
            id: 'adm_sub_${tenant.id}',
            scopeId: 'ADMIN_GLOBAL',
            category: AgendaEventCategory.adminGovernance,
            title: 'Tenant Renewal / Trial: ${tenant.businessName}',
            subtitle:
                'Owner: ${tenant.bossName} - Plan: ${tenant.planName} (${tenant.paymentStatusBadge})',
            scheduledDate: tenant.trialEndsAt,
          ),
        );
      }
    } else if (!isPersonal) {
      events.add(
        AgendaEventItem(
          id: 'biz_sub_${activeBiz.id}',
          scopeId: activeBiz.id,
          category: AgendaEventCategory.financeDue,
          title: 'Workspace Plan Renewal (${activeBiz.planName})',
          subtitle: 'Status: ${activeBiz.paymentStatusBadge}',
          scheduledDate: activeBiz.trialEndsAt,
        ),
      );
    }
    events.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
    return events;
  }

  static int urgentCount(TmgStore store) {
    return collectEvents(store)
        .where((e) => e.isOverdue || e.isDueToday)
        .length;
  }

  static String buildMorningBriefingText(TmgStore store) {
    final all = collectEvents(store);
    final overdue = all.where((e) => e.isOverdue).length;
    final todayList = all.where((e) => e.isDueToday).toList();
    final now = DateTime.now();
    final nextWeek = now.add(const Duration(days: 7));
    final weekCount = all
        .where(
          (e) =>
              !e.isOverdue &&
              !e.isDueToday &&
              e.scheduledDate.isBefore(nextWeek),
        )
        .length;
    final buf = StringBuffer()
      ..writeln('TMG Unified Agenda Briefing:')
      ..writeln('- Overdue items: $overdue')
      ..writeln('- Due today: ${todayList.length}')
      ..writeln('- Upcoming in next 7 days: $weekCount');
    for (final item in todayList.take(5)) {
      buf.writeln('  * [${item.category.label}] ${item.title}');
    }
    return buf.toString().trim();
  }
}
