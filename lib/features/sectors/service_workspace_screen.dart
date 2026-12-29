import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class ServiceWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const ServiceWorkspaceScreen({super.key, required this.store});
  @override
  State<ServiceWorkspaceScreen> createState() => _State();
}

class _State extends State<ServiceWorkspaceScreen> {
  int _tab = 0;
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
        final open = store.serviceJobs.where((j) => j.isOpen).length;
        final ready = store.serviceJobs
            .where((j) => j.status == 'ready')
            .length;
        final billed = store.serviceJobs.fold(0.0, (a, j) => a + j.price);
        final unpaid = store.serviceJobs
            .where((j) => j.isOpen)
            .fold(0.0, (a, j) => a + j.balance);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Service Jobs',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            onPressed: _addJob,
            icon: const Icon(Icons.add),
            label: const Text('New Job'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Open jobs', '$open'),
                    _kpi('Ready', '$ready'),
                    _kpi('Billed', store.formatMoney(billed)),
                    _kpi('Unpaid', store.formatMoney(unpaid)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Jobs')),
                    ButtonSegment(value: 1, label: Text('Ready')),
                    ButtonSegment(value: 2, label: Text('Summary')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 2 ? _summary() : _jobs(readyOnly: _tab == 1),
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

  String _label(String s) => s.replaceAll('_', ' ').toUpperCase();

  Widget _jobs({required bool readyOnly}) {
    final list = store.serviceJobs
        .where((j) => !readyOnly || j.status == 'ready')
        .toList();
    if (list.isEmpty) {
      return Center(
        child: Text(
          readyOnly
              ? 'Nothing ready for collection.'
              : 'No jobs yet.\nTap New Job to receive the first job.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final j = list[i];
        return Card(
          child: ListTile(
            leading: Icon(
              Icons.build,
              color: j.status == 'ready'
                  ? TmgColors.statusGreen
                  : j.isOpen
                  ? TmgColors.accentGold
                  : TmgColors.textSecondary,
            ),
            title: Text(
              '${j.serviceName} (${j.jobNo})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${j.customerName} ${j.customerPhone}'
              ' - ${_label(j.status)}'
              '${j.itemDescription.isEmpty ? '' : '\n${j.itemDescription}'}'
              '${j.dueDate.isEmpty ? '' : '\nDue ${j.dueDate}'}',
            ),
            isThreeLine: true,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  store.formatMoney(j.price),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  j.balance > 0
                      ? 'bal ${store.formatMoney(j.balance)}'
                      : 'PAID',
                  style: TextStyle(
                    fontSize: 11,
                    color: j.balance > 0
                        ? TmgColors.statusRed
                        : TmgColors.statusGreen,
                  ),
                ),
              ],
            ),
            onTap: () => _detail(j),
          ),
        );
      },
    );
  }

  Widget _summary() {
    final collected = store.serviceJobs.fold(0.0, (a, j) => a + j.amountPaid);
    final done = store.serviceJobs.where((j) => j.status == 'collected').length;
    final byTech = <String, int>{};
    for (final j in store.serviceJobs) {
      if (j.technician.isNotEmpty) {
        byTech[j.technician] = (byTech[j.technician] ?? 0) + 1;
      }
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: ListTile(
            title: const Text('Collected'),
            trailing: Text(
              store.formatMoney(collected),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('Collected jobs'),
            trailing: Text(
              '$done',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        for (final e in byTech.entries)
          Card(
            child: ListTile(
              title: Text(e.key),
              subtitle: const Text('technician'),
              trailing: Text(
                '${e.value} jobs',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }

  TextField _field(
    TextEditingController c,
    String label, {
    bool number = false,
  }) => TextField(
    controller: c,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(labelText: label),
  );

  void _addJob() {
    final customer = TextEditingController();
    final phone = TextEditingController();
    final service = TextEditingController();
    final item = TextEditingController();
    final tech = TextEditingController();
    final price = TextEditingController();
    final deposit = TextEditingController(text: '0');
    final due = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Job'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(customer, 'Customer *'),
              _field(phone, 'Phone'),
              _field(service, 'Service * (screen repair, haircut)'),
              _field(item, 'Item (Samsung A14, dress...)'),
              _field(tech, 'Technician'),
              _field(price, 'Price *', number: true),
              _field(deposit, 'Deposit', number: true),
              _field(due, 'Due date (2026-01-05)'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back'),
          ),
          ElevatedButton(
            onPressed: () {
              final err = store.addServiceJob(
                customerName: customer.text,
                customerPhone: phone.text,
                serviceName: service.text,
                itemDescription: item.text,
                technician: tech.text,
                price: double.tryParse(price.text) ?? 0,
                deposit: double.tryParse(deposit.text) ?? 0,
                dueDate: due.text,
              );
              Navigator.pop(ctx);
              _msg(err, 'Job received');
            },
            child: const Text('Receive'),
          ),
        ],
      ),
    );
  }

  Future<void> _whatsapp(ServiceJobModel j) async {
    final digits = j.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'Hello ${j.customerName}, your ${j.serviceName} '
        '(${j.jobNo}) is ${_label(j.status)}.\n'
        'Price: ${store.formatMoney(j.price)}\n'
        'Balance: ${store.formatMoney(j.balance)}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      _msg(null, 'Message prepared');
    }
  }

  void _detail(ServiceJobModel j) {
    final pay = TextEditingController();
    const next = {
      'received': 'in_progress',
      'in_progress': 'ready',
      'ready': 'collected',
    };
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${j.serviceName} (${j.jobNo})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${j.customerName} ${j.customerPhone} - ${_label(j.status)}\n'
                '${j.itemDescription}\nTechnician: ${j.technician}\n'
                'Price ${store.formatMoney(j.price)} '
                'Paid ${store.formatMoney(j.amountPaid)} '
                'Balance ${store.formatMoney(j.balance)}',
              ),
              const SizedBox(height: 10),
              _field(pay, 'Record payment', number: true),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      final err = store.updateServiceJob(
                        j.id,
                        addPayment: double.tryParse(pay.text) ?? 0,
                      );
                      Navigator.pop(ctx);
                      _msg(err, 'Payment recorded');
                    },
                    child: const Text('Save payment'),
                  ),
                  if (next.containsKey(j.status))
                    ElevatedButton(
                      onPressed: () {
                        store.updateServiceJob(j.id, status: next[j.status]);
                        Navigator.pop(ctx);
                        _msg(null, _label(next[j.status]!));
                      },
                      child: Text('Move to ${_label(next[j.status]!)}'),
                    ),
                  OutlinedButton(
                    onPressed: () => _whatsapp(j),
                    child: const Text('WhatsApp customer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
