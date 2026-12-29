import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class SchoolWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const SchoolWorkspaceScreen({super.key, required this.store});
  @override
  State<SchoolWorkspaceScreen> createState() => _State();
}

class _State extends State<SchoolWorkspaceScreen> {
  int _tab = 0;
  String _q = '';
  String _classFilter = 'All';
  TmgStore get store => widget.store;

  void _msg(String? err, String ok) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? ok),
        backgroundColor: err == null
            ? TmgColors.statusGreen
            : TmgColors.statusRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final all = store.schoolStudents;
        final active = all.where((s) => s.studentStatus == 'active').toList();
        final billed = active.fold(0.0, (a, s) => a + s.termFeesBilledUGX);
        final paid = active.fold(0.0, (a, s) => a + s.termFeesPaidUGX);
        final arrears = active.fold(0.0, (a, s) => a + s.feeBalanceUGX);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'School Workspace',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  onPressed: _addStudent,
                  icon: const Icon(Icons.add),
                  label: const Text('Admit Student'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Enrolment', '${active.length}'),
                    _kpi(
                      'Collection',
                      billed <= 0
                          ? '-'
                          : '${(paid / billed * 100).toStringAsFixed(0)}%',
                    ),
                    _kpi('Arrears', store.formatMoney(arrears)),
                    _kpi('Defaulters', '${store.schoolDefaulters.length}'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Students')),
                    ButtonSegment(value: 1, label: Text('Defaulters')),
                    ButtonSegment(value: 2, label: Text('Classes')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _students(active)
                    : _tab == 1
                    ? _defaulters()
                    : _classes(active),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _kpi(String label, String value) => Expanded(
    child: Card(
      color: TmgColors.activeSurface,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: TmgColors.primaryNavy,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: TmgColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _studentTile(SchoolStudentModel s) {
    final bal = s.feeBalanceUGX;
    return Card(
      child: ListTile(
        leading: Icon(
          Icons.school,
          color: bal > 0 ? TmgColors.accentGold : TmgColors.statusGreen,
        ),
        title: Text(
          '${s.studentName} (${s.admissionNumber})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${s.className}${s.stream.isEmpty ? '' : ' ${s.stream}'}'
          ' - ${s.isBoarding ? 'Boarding' : 'Day'}'
          '${s.guardianName.isEmpty ? '' : '\n${s.guardianName} ${s.guardianPhone}'}'
          '\nPaid ${s.collectionPct.toStringAsFixed(0)}%',
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              bal > 0 ? store.formatMoney(bal) : 'CLEARED',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: bal > 0 ? TmgColors.statusRed : TmgColors.statusGreen,
              ),
            ),
            Text(
              'of ${store.formatMoney(s.termFeesBilledUGX)}',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        onTap: () => _detail(s),
      ),
    );
  }

  Widget _students(List<SchoolStudentModel> active) {
    final classes = [
      'All',
      ...{for (final s in active) s.className},
    ];
    var list =
        active
            .where(
              (s) =>
                  (_classFilter == 'All' || s.className == _classFilter) &&
                  (_q.isEmpty ||
                      s.studentName.toLowerCase().contains(_q.toLowerCase()) ||
                      s.admissionNumber.toLowerCase().contains(
                        _q.toLowerCase(),
                      )),
            )
            .toList()
          ..sort((a, b) => a.studentName.compareTo(b.studentName));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search name or admission no',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              for (final c in classes)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(c),
                    selected: _classFilter == c,
                    onSelected: (_) => setState(() => _classFilter = c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    active.isEmpty
                        ? 'No students yet.\nTap Admit Student to enrol the first learner.'
                        : 'No students match this class/search.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: TmgColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _studentTile(list[i]),
                ),
        ),
      ],
    );
  }

  Widget _defaulters() {
    final list = store.schoolDefaulters;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'No defaulters. All active learners cleared.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (_, i) => _studentTile(list[i]),
    );
  }

  Widget _classes(List<SchoolStudentModel> active) {
    final byClass = <String, List<SchoolStudentModel>>{};
    for (final s in active) {
      byClass.putIfAbsent(s.className, () => []).add(s);
    }
    if (byClass.isEmpty) {
      return const Center(
        child: Text(
          'No classes yet.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    final keys = byClass.keys.toList()..sort();
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: keys.length,
      itemBuilder: (_, i) {
        final group = byClass[keys[i]]!;
        final billed = group.fold(0.0, (a, s) => a + s.termFeesBilledUGX);
        final paid = group.fold(0.0, (a, s) => a + s.termFeesPaidUGX);
        return Card(
          child: ListTile(
            title: Text(
              keys[i],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${group.length} learners - '
              '${group.where((s) => s.isBoarding).length} boarding',
            ),
            trailing: Text(
              billed <= 0
                  ? '-'
                  : '${(paid / billed * 100).toStringAsFixed(0)}% collected',
            ),
          ),
        );
      },
    );
  }

  Future<void> _whatsapp(SchoolStudentModel s) async {
    final digits = s.guardianPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'Fee Statement\nStudent: ${s.studentName} (${s.admissionNumber})\n'
        'Class: ${s.className}\nBilled: ${store.formatMoney(s.termFeesBilledUGX)}\n'
        'Paid: ${store.formatMoney(s.termFeesPaidUGX)}\n'
        'Balance: ${store.formatMoney(s.feeBalanceUGX)}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      _msg(null, 'Statement prepared for ${s.studentName}');
    }
  }

  void _detail(SchoolStudentModel s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${s.studentName} (${s.admissionNumber})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${s.className} - ${s.isBoarding ? 'Boarding' : 'Day'} - ${s.studentStatus}\n'
                'Guardian: ${s.guardianName} ${s.guardianPhone}\n'
                'Billed ${store.formatMoney(s.termFeesBilledUGX)} '
                'Paid ${store.formatMoney(s.termFeesPaidUGX)} '
                'Balance ${store.formatMoney(s.feeBalanceUGX)}',
              ),
              const SizedBox(height: 8),
              const Text(
                'Charges',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              if (s.charges.isEmpty) const Text('- none recorded'),
              for (final c in s.charges)
                Text('- ${c.term} ${c.label}: ${store.formatMoney(c.amount)}'),
              const Text(
                'Payments',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              if (s.payments.isEmpty) const Text('- none recorded'),
              for (final p in s.payments)
                Text(
                  '- ${store.formatMoney(p.amount)} ${p.method} ${p.reference} ${p.receiptNo}',
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _recordPayment(s);
                    },
                    child: const Text('Record payment'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _billTerm(s);
                    },
                    child: const Text('Bill new term'),
                  ),
                  OutlinedButton(
                    onPressed: () => _whatsapp(s),
                    child: const Text('WhatsApp statement'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _msg(
                        store.setStudentStatus(s.id, 'withdrawn'),
                        'Marked withdrawn',
                      );
                    },
                    child: const Text(
                      'Withdraw',
                      style: TextStyle(color: TmgColors.statusRed),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _recordPayment(SchoolStudentModel s) {
    final amount = TextEditingController();
    final ref = TextEditingController();
    String method = 'M-Pesa';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Payment - ${s.studentName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Balance ${store.formatMoney(s.feeBalanceUGX)}'),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount *'),
              ),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Method'),
                items:
                    [
                          'M-Pesa',
                          'Mixx',
                          'Airtel Money',
                          'Bank',
                          'Cash',
                          'Control No',
                        ]
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                onChanged: (v) => setS(() => method = v ?? method),
              ),
              TextField(
                controller: ref,
                decoration: const InputDecoration(
                  labelText: 'Reference / txn id',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () {
                final err = store.recordSchoolFeePayment(
                  studentId: s.id,
                  paymentUGX: double.tryParse(amount.text) ?? 0,
                  method: method,
                  reference: ref.text,
                );
                Navigator.pop(ctx);
                _msg(err, 'Payment recorded');
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _billTerm(SchoolStudentModel s) {
    final amount = TextEditingController();
    final term = TextEditingController(text: 'Term 2');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bill term - ${s.studentName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: term,
              decoration: const InputDecoration(labelText: 'Term label'),
            ),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount *'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () {
              final err = store.billNewSchoolTerm(
                studentId: s.id,
                additionalTermFeesUGX: double.tryParse(amount.text) ?? 0,
                termLabel: term.text,
              );
              Navigator.pop(ctx);
              _msg(err, 'Term billed');
            },
            child: const Text('Bill'),
          ),
        ],
      ),
    );
  }

  void _addStudent() {
    final name = TextEditingController();
    final className = TextEditingController();
    final guardian = TextEditingController();
    final phone = TextEditingController();
    final billed = TextEditingController();
    final paid = TextEditingController(text: '0');
    bool boarding = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Admit Student',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Student name *',
                  ),
                ),
                TextField(
                  controller: className,
                  decoration: const InputDecoration(
                    labelText: 'Class * (Std 5, Form 2)',
                  ),
                ),
                TextField(
                  controller: guardian,
                  decoration: const InputDecoration(labelText: 'Guardian name'),
                ),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Guardian phone',
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: billed,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Term fees billed *',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: paid,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Paid on admission',
                        ),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  title: const Text('Boarding'),
                  value: boarding,
                  onChanged: (v) => setS(() => boarding = v),
                ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (name.text.trim().isEmpty ||
                          className.text.trim().isEmpty) {
                        _msg('Student name and class are required.', '');
                        return;
                      }
                      store.addSchoolStudent(
                        studentName: name.text,
                        className: className.text,
                        guardianPhone: phone.text,
                        guardianName: guardian.text,
                        isBoarding: boarding,
                        termFeesBilledUGX: double.tryParse(billed.text) ?? 0,
                        initialPaidUGX: double.tryParse(paid.text) ?? 0,
                      );
                      Navigator.pop(ctx);
                      _msg(null, 'Student admitted');
                    },
                    child: const Text('Admit'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
