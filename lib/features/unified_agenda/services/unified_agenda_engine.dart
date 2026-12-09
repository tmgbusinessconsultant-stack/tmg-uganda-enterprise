import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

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

  static DateTime _secondTuesdayOfFeb(int year) {
    // Feb 1 weekday: Mon=1..Sun=7, Tue=2. Offset to first Tuesday, +7 = second Tuesday
    final feb1 = DateTime(year, 2, 1);
    final offsetToTue = (2 - feb1.weekday + 7) % 7;
    return DateTime(year, 2, 1 + offsetToTue + 7);
  }

  static List<AgendaEventItem> _countryHolidaysForYear(
    int year,
    String currencyCode,
  ) {
    final upper = currencyCode.toUpperCase();
    final isQatarOrGcc = const {
      'QAR',
      'AED',
      'SAR',
      'KWD',
      'BHD',
      'OMR',
    }.contains(upper);
    AgendaEventItem hol(String id, String title, String sub, DateTime d) =>
        AgendaEventItem(
          id: id,
          scopeId: 'COUNTRY',
          category: AgendaEventCategory.countryHoliday,
          title: title,
          subtitle: sub,
          scheduledDate: d,
        );
    final items = <AgendaEventItem>[
      hol(
        'hol_newyear_$year',
        "New Year's Day",
        'Public & Banking Holiday',
        DateTime(year, 1, 1),
      ),
    ];
    if (isQatarOrGcc) {
      items.addAll([
        hol(
          'hol_qa_sports_$year',
          'Qatar National Sport Day',
          'State of Qatar Official Holiday (2nd Tuesday of Feb)',
          _secondTuesdayOfFeb(year),
        ),
        // EID DATES ARE LUNAR - UPDATE EVERY YEAR from official Qatar calendar / API. 2026 values below are approximate.
        hol(
          'hol_eid_fitr_$year',
          'Eid Al-Fitr (Qatar) - CHECK OFFICIAL DATE',
          'Lunar holiday - verify official date each year',
          DateTime(year, 3, 20),
        ),
        hol(
          'hol_eid_adha_$year',
          'Eid Al-Adha (Qatar) - CHECK OFFICIAL DATE',
          'Lunar holiday - verify official date each year',
          DateTime(year, 5, 27),
        ),
        hol(
          'hol_qa_nat_$year',
          'Qatar National Day',
          'State of Qatar Official Holiday - 18 December',
          DateTime(year, 12, 18),
        ),
      ]);
    } else {
      items.addAll([
        hol(
          'hol_ug_lib_$year',
          'NRM Liberation Day (Uganda)',
          'National Public Holiday',
          DateTime(year, 1, 26),
        ),
        hol(
          'hol_ug_martyrs_$year',
          "Uganda Martyrs' Day",
          'National Public Holiday',
          DateTime(year, 6, 3),
        ),
        hol(
          'hol_ug_heroes_$year',
          'National Heroes Day (Uganda)',
          'National Public Holiday',
          DateTime(year, 6, 9),
        ),
        hol(
          'hol_ug_indep_$year',
          'Uganda Independence Day',
          'National Public Holiday - 9 October',
          DateTime(year, 10, 9),
        ),
      ]);
    }
    items.add(
      hol(
        'hol_xmas_$year',
        'Christmas Day',
        'Public Holiday',
        DateTime(year, 12, 25),
      ),
    );
    return items;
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
