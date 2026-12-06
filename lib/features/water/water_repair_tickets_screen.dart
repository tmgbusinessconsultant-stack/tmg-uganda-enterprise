import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_repair_ticket.dart';
import '../../services/offline/tmg_store.dart';

class WaterRepairTicketsScreen extends StatefulWidget {
  final TmgStore store;
  const WaterRepairTicketsScreen({super.key, required this.store});

  @override
  State<WaterRepairTicketsScreen> createState() =>
      _WaterRepairTicketsScreenState();
}

class _WaterRepairTicketsScreenState extends State<WaterRepairTicketsScreen> {
  WaterRepairStatus? _filter;

  Future<void> _openCreateDialog() async {
    final customers = widget.store.waterCustomersForActiveCompany();
    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Register at least one water customer first.'),
        ),
      );
      return;
    }
    var selectedCustomerId = customers.first.id;
    var selectedCategory = WaterRepairCategory.pipeBurst;
    final descCtrl = TextEditingController();
    final techCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('Log Water Complaint / Repair Ticket'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedCustomerId,
                  decoration: const InputDecoration(
                    labelText: 'Customer *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: customers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text('${c.fullName} (${c.meterNumber})'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedCustomerId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<WaterRepairCategory>(
                  isExpanded: true,
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Issue Category *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: WaterRepairCategory.values
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => selectedCategory = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Fault Details *',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: techCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assign Technician (Optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final err = widget.store.createWaterRepairTicket(
                  customerId: selectedCustomerId,
                  category: selectedCategory,
                  description: descCtrl.text,
                  assignedTechnician: techCtrl.text,
                );
                if (err != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: TmgColors.statusRed,
                      content: Text(err),
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx);
              },
              child: const Text('Create Ticket'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openResolveDialog(WaterRepairTicket ticket) async {
    final techCtrl = TextEditingController(text: ticket.assignedTechnician);
    final costCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('Resolve ${ticket.ticketNumber}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: techCtrl,
              decoration: const InputDecoration(
                labelText: 'Technician',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: costCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Materials Cost (${ticket.currencyCode})',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Resolution Notes',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.store.updateWaterRepairTicketStatus(
                ticketId: ticket.id,
                newStatus: WaterRepairStatus.resolved,
                assignedTechnician: techCtrl.text,
                materialsCost: double.tryParse(costCtrl.text.trim()) ?? 0,
                resolutionNotes: notesCtrl.text,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Mark Resolved'),
          ),
        ],
      ),
    );
  }

  Future<void> _notifyCustomerWhatsApp(WaterRepairTicket t) async {
    final customers = widget.store.waterCustomersForActiveCompany();
    final match = customers.where((c) => c.id == t.customerId).toList();
    final rawPhone = match.isNotEmpty ? match.first.phone : '';
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final techNote = t.assignedTechnician.trim().isNotEmpty
        ? '\nTechnician: ${t.assignedTechnician.trim()}'
        : '';
    final resNote = (t.resolutionNotes ?? '').trim().isNotEmpty
        ? '\nUpdate: ${t.resolutionNotes!.trim()}'
        : '';
    final text =
        'TMG Water Utility Update\n'
        'Ticket: ${t.ticketNumber} (${t.category.label})\n'
        'Customer: ${t.customerName} | Meter: ${t.meterNumber}\n'
        'Status: ${t.status.label}$techNote$resNote';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': text},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Prepared customer update for ${t.customerName} (${t.ticketNumber})',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final tickets = widget.store.waterRepairTicketsForActiveCompany(
          status: _filter,
        );
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: Colors.white,
            title: Text(
              'Water Complaints & Repairs (${tickets.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: Colors.white,
            onPressed: _openCreateDialog,
            icon: const Icon(Icons.build),
            label: const Text('Log Repair Ticket'),
          ),
          body: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: _filter == null,
                        label: const Text('All'),
                        onSelected: (_) => setState(() => _filter = null),
                      ),
                    ),
                    for (final st in WaterRepairStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selected: _filter == st,
                          label: Text(st.label),
                          onSelected: (_) => setState(() => _filter = st),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: tickets.isEmpty
                    ? const Center(child: Text('No repair tickets logged yet.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 84),
                        itemCount: tickets.length,
                        itemBuilder: (context, idx) {
                          final t = tickets[idx];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${t.ticketNumber} \u2022 ${t.category.label}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: TmgColors.primaryNavy,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Chip(
                                        label: Text(
                                          t.status.label,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${t.customerName} (${t.meterNumber}) \u2022 ${t.zoneName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  Text(
                                    t.description,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                  Text(
                                    'Logged: ${DateFormat('dd MMM HH:mm').format(t.createdAt)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black54,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      if (t.status == WaterRepairStatus.open ||
                                          t.status ==
                                              WaterRepairStatus.assigned)
                                        OutlinedButton(
                                          onPressed: () => widget.store
                                              .updateWaterRepairTicketStatus(
                                                ticketId: t.id,
                                                newStatus: WaterRepairStatus
                                                    .inProgress,
                                              ),
                                          child: const Text('Start Field Work'),
                                        ),
                                      if (t.status !=
                                              WaterRepairStatus.resolved &&
                                          t.status != WaterRepairStatus.closed)
                                        ElevatedButton(
                                          onPressed: () =>
                                              _openResolveDialog(t),
                                          child: const Text('Resolve Ticket'),
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _notifyCustomerWhatsApp(t),
                                            icon: const Icon(
                                              Icons.chat,
                                              size: 15,
                                              color: TmgColors.statusGreen,
                                            ),
                                            label: const Text(
                                              'Notify Customer',
                                              style: TextStyle(fontSize: 11.5),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
