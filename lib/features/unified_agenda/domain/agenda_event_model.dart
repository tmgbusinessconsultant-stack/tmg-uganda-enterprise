enum AgendaEventCategory {
  personal('Personal', 0xFF0F766E),
  inventoryExpiry('Stock Expiry', 0xFFD97706),
  financeDue('Billing & Credit', 0xFFDC2626),
  adminGovernance('Admin & Tenants', 0xFF1D4ED8),
  operations('Operations', 0xFF475569),
  countryHoliday('Public Holiday', 0xFF7C3AED);

  const AgendaEventCategory(this.label, this.colorHex);
  final String label;
  final int colorHex;
}

class AgendaEventItem {
  const AgendaEventItem({
    required this.id,
    required this.scopeId,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.scheduledDate,
    this.isCustomReminder = false,
    this.completed = false,
  });
  final String id;
  final String scopeId;
  final AgendaEventCategory category;
  final String title;
  final String subtitle;
  final DateTime scheduledDate;
  final bool isCustomReminder;
  final bool completed;
  DateTime get dayOnly =>
      DateTime(scheduledDate.year, scheduledDate.month, scheduledDate.day);
  bool get isOverdue {
    if (category == AgendaEventCategory.countryHoliday) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return !completed && dayOnly.isBefore(today);
  }

  bool get isDueToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dayOnly == today;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'scopeId': scopeId,
    'category': category.name,
    'title': title,
    'subtitle': subtitle,
    'scheduledDate': scheduledDate.toIso8601String(),
    'isCustomReminder': isCustomReminder,
    'completed': completed,
  };
  factory AgendaEventItem.fromJson(Map<String, dynamic> map) {
    final cat = AgendaEventCategory.values.firstWhere(
      (e) => e.name == (map['category'] ?? '').toString(),
      orElse: () => AgendaEventCategory.personal,
    );
    return AgendaEventItem(
      id: (map['id'] ?? '').toString(),
      scopeId: (map['scopeId'] ?? '').toString(),
      category: cat,
      title: (map['title'] ?? '').toString(),
      subtitle: (map['subtitle'] ?? '').toString(),
      scheduledDate:
          DateTime.tryParse((map['scheduledDate'] ?? '').toString()) ??
          DateTime.now(),
      isCustomReminder: map['isCustomReminder'] == true,
      completed: map['completed'] == true,
    );
  }
}
