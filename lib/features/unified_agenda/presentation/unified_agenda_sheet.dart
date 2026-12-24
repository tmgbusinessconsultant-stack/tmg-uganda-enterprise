import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/tmg_ai_copilot_sheet.dart';
import '../../../services/offline/tmg_store.dart';
import '../domain/agenda_event_model.dart';
import '../services/unified_agenda_engine.dart';

class UnifiedAgendaSheet extends StatefulWidget {
  const UnifiedAgendaSheet({super.key, required this.store});
  final TmgStore store;
  @override
  State<UnifiedAgendaSheet> createState() => _UnifiedAgendaSheetState();
}

class _UnifiedAgendaSheetState extends State<UnifiedAgendaSheet> {
  int _modeIndex = 0;
  late DateTime _focusedMonth;
  late DateTime _selectedDay;
  final _titleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _newEventDate = DateTime.now();
  late AgendaEventCategory _newCategory;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDay = DateTime(now.year, now.month, now.day);
    _newCategory = widget.store.currentUserRole == 'ADMIN'
        ? AgendaEventCategory.adminGovernance
        : (widget.store.isPersonalWorkspace
              ? AgendaEventCategory.personal
              : AgendaEventCategory.operations);
    _load();
  }

  Future<void> _load() async {
    await UnifiedAgendaEngine.ensureLoaded();
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _pickNewDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _newEventDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) setState(() => _newEventDate = picked);
  }

  Future<void> _saveNewReminder() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final isAdmin = widget.store.currentUserRole == 'ADMIN';
    final isPersonal = widget.store.isPersonalWorkspace;
    final activeBiz = widget.store.activeBusiness;
    final scopeId = isAdmin
        ? 'ADMIN_GLOBAL'
        : (isPersonal ? 'PERSONAL_${activeBiz.id}' : activeBiz.id);
    await UnifiedAgendaEngine.addReminder(
      scopeId: scopeId,
      category: _newCategory,
      title: title,
      subtitle: _noteCtrl.text,
      scheduledDate: _newEventDate,
    );
    _titleCtrl.clear();
    _noteCtrl.clear();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: TmgColors.statusGreen,
        content: Text('Added to Unified Agenda & Calendar!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allEvents = UnifiedAgendaEngine.collectEvents(widget.store);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final nextWeek = today.add(const Duration(days: 7));
    final visibleEvents = _modeIndex == 1
        ? allEvents.where((e) => e.dayOnly == _selectedDay).toList()
        : allEvents
              .where(
                (e) =>
                    e.isOverdue ||
                    e.dayOnly == today ||
                    (e.dayOnly.isAfter(today) && !e.dayOnly.isAfter(nextWeek)),
              )
              .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: TmgColors.primaryNavy,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Unified Agenda & Smart Calendar',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ask Gemmie AI for Morning Briefing',
                    icon: const Icon(
                      Icons.auto_awesome,
                      color: Color(0xFFD97706),
                    ),
                    onPressed: () {
                      final brief =
                          UnifiedAgendaEngine.buildMorningBriefingText(
                            widget.store,
                          );
                      final prompt =
                          'Review my Unified Agenda Briefing below and give me a prioritized action plan for today and this week:\n\n$brief';
                      Navigator.pop(context);
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => TmgAiCopilotSheet(
                          store: widget.store,
                          initialPrompt: prompt,
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Today & 7-Day Agenda'),
                    selected: _modeIndex == 0,
                    onSelected: (_) => setState(() => _modeIndex = 0),
                  ),
                  ChoiceChip(
                    label: const Text('Month Calendar'),
                    selected: _modeIndex == 1,
                    onSelected: (_) => setState(() => _modeIndex = 1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_modeIndex == 1) ...[
                _buildMonthCalendar(allEvents),
                const SizedBox(height: 8),
                Text(
                  'Events on ${_formatDate(_selectedDay)} (${visibleEvents.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              if (visibleEvents.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: TmgColors.borderSubtle),
                  ),
                  child: const Text(
                    'No scheduled deadlines or reminders for this window. Add a personal, business, or admin reminder below.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                )
              else
                ...visibleEvents.map((ev) => _buildEventCard(ev)),
              const Divider(height: 22),
              const Text(
                'Quick Add Reminder / Deadline',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<AgendaEventCategory>(
                isExpanded: true,
                initialValue: _newCategory,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Category for this reminder',
                  border: OutlineInputBorder(),
                ),
                items: AgendaEventCategory.values
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(
                          c.label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _newCategory = v);
                  }
                },
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final isCompact =
                      constraints.maxWidth < 380 || textScale > 1.25;
                  final titleField = TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Title (e.g. QID Renewal, Supplier Payment)',
                      border: OutlineInputBorder(),
                    ),
                  );
                  final dateBtn = SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: _pickNewDate,
                      icon: const Icon(Icons.event, size: 15),
                      label: Text(
                        _formatDate(_newEventDate),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  );
                  if (isCompact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        titleField,
                        const SizedBox(height: 8),
                        dateBtn,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 3, child: titleField),
                      const SizedBox(width: 8),
                      dateBtn,
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _noteCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'Notes / Reference (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _saveNewReminder,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMonthCalendar(List<AgendaEventItem> allEvents) {
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    final startOffset = firstDay.weekday % 7;
    final eventDays = <DateTime, Color>{};
    for (final ev in allEvents) {
      eventDays.putIfAbsent(ev.dayOnly, () => Color(ev.category.colorHex));
    }
    const monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() {
                  _focusedMonth = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month - 1,
                    1,
                  );
                }),
              ),
              Expanded(
                child: Text(
                  '${monthNames[_focusedMonth.month - 1]} ${_focusedMonth.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() {
                  _focusedMonth = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month + 1,
                    1,
                  );
                }),
              ),
            ],
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Text(
                'Sun',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              Text(
                'Mon',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              Text(
                'Tue',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              Text(
                'Wed',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              Text(
                'Thu',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              Text(
                'Fri',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
              Text(
                'Sat',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final cellAspect = (1.15 / textScale).clamp(0.55, 1.15);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: startOffset + daysInMonth,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: cellAspect,
                ),
                itemBuilder: (context, index) {
                  if (index < startOffset) return const SizedBox.shrink();
                  final dayNum = index - startOffset + 1;
                  final cellDate = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month,
                    dayNum,
                  );
                  final isSelected = cellDate == _selectedDay;
                  final dotColor = eventDays[cellDate];
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _selectedDay = cellDate),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? TmgColors.primaryNavy
                            : dotColor?.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : Colors.black87,
                            ),
                          ),
                          if (dotColor != null)
                            Container(
                              margin: const EdgeInsets.only(top: 2),
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.amberAccent
                                    : dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(AgendaEventItem ev) {
    final badgeColor = ev.isOverdue
        ? TmgColors.statusRed
        : (ev.isDueToday
              ? const Color(0xFFD97706)
              : Color(ev.category.colorHex));
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: Container(
          width: 10,
          height: 36,
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        title: Text(
          ev.title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            decoration: ev.completed ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          '${ev.category.label} - ${_formatDate(ev.scheduledDate)}${ev.subtitle.isNotEmpty ? " - ${ev.subtitle}" : ""}',
          style: const TextStyle(fontSize: 11),
        ),
        trailing: ev.isCustomReminder
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      ev.completed
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: TmgColors.statusGreen,
                    ),
                    onPressed: () async {
                      await UnifiedAgendaEngine.toggleReminderCompleted(ev.id);
                      if (!mounted) return;
                      setState(() {});
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () async {
                      await UnifiedAgendaEngine.deleteReminder(ev.id);
                      if (!mounted) return;
                      setState(() {});
                    },
                  ),
                ],
              )
            : Chip(
                label: Text(
                  ev.isOverdue
                      ? 'Overdue'
                      : (ev.isDueToday ? 'Today' : 'Upcoming'),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
      ),
    );
  }
}
