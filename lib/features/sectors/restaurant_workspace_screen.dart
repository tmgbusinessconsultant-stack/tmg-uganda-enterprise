import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class RestaurantWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  const RestaurantWorkspaceScreen({super.key, required this.store});
  @override
  State<RestaurantWorkspaceScreen> createState() => _State();
}

class _State extends State<RestaurantWorkspaceScreen> {
  int _tab = 0;
  String _q = '';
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

  Color _chip(String s) => switch (s) {
    'Settled' => TmgColors.statusGreen,
    'Ready' => TmgColors.info,
    'Preparing' => TmgColors.accentGold,
    'Void' => TmgColors.statusRed,
    _ => TmgColors.statusGrey,
  };

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final all = store.restaurantOrders;
        final today = DateTime.now();
        bool isToday(DateTime d) =>
            d.year == today.year &&
            d.month == today.month &&
            d.day == today.day;
        final settledToday = all.where(
          (o) => o.status == 'Settled' && isToday(o.createdAt),
        );
        final sales = settledToday.fold(0.0, (a, o) => a + o.grandTotal);
        final covers = all
            .where((o) => isToday(o.createdAt))
            .fold(0, (a, o) => a + o.covers);
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: const Text(
              'Restaurant Workspace',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  onPressed: () => _orderForm(null),
                  icon: const Icon(Icons.add),
                  label: const Text('New Order'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _kpi('Open', '${all.where((o) => o.isOpen).length}'),
                    _kpi('Covers today', '$covers'),
                    _kpi('Sales today', store.formatMoney(sales)),
                    _kpi(
                      'Avg ticket',
                      settledToday.isEmpty
                          ? '-'
                          : store.formatMoney(sales / settledToday.length),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Orders')),
                    ButtonSegment(value: 1, label: Text('Kitchen')),
                    ButtonSegment(value: 2, label: Text('Menu / 86')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? _orders(all)
                    : _tab == 1
                    ? _kds(all)
                    : _menu(),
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

  Widget _orders(List<RestaurantOrderModel> all) {
    var list =
        all
            .where(
              (o) =>
                  _q.isEmpty ||
                  o.tableOrCustomer.toLowerCase().contains(_q.toLowerCase()) ||
                  o.orderNumber.toLowerCase().contains(_q.toLowerCase()),
            )
            .toList()
          ..sort((a, b) {
            if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
            return b.createdAt.compareTo(a.createdAt);
          });
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search table, customer, order no',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    all.isEmpty
                        ? 'No orders yet.\nTap New Order for the first table.'
                        : 'No orders match your search.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: TmgColors.textSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final o = list[i];
                    final mins = DateTime.now()
                        .difference(o.createdAt)
                        .inMinutes;
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.restaurant,
                          color: o.isOpen && mins > 30
                              ? TmgColors.statusRed
                              : TmgColors.primaryNavy,
                        ),
                        title: Text(
                          '${o.orderNumber} - ${o.tableOrCustomer}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${o.orderType} - ${o.covers} covers'
                          '${o.serverName.isEmpty ? '' : ' - ${o.serverName}'}'
                          ' - ${mins}m\n${o.itemsSummary}',
                        ),
                        isThreeLine: true,
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Chip(
                              label: Text(
                                o.status,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                ),
                              ),
                              backgroundColor: _chip(o.status),
                              visualDensity: VisualDensity.compact,
                            ),
                            Text(
                              store.formatMoney(o.grandTotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => _detail(o),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _kds(List<RestaurantOrderModel> all) {
    final tickets = all
        .where(
          (o) =>
              o.isOpen &&
              o.lines.any((l) => ['fired', 'preparing'].contains(l.lineStatus)),
        )
        .toList();
    if (tickets.isEmpty) {
      return const Center(
        child: Text(
          'Kitchen clear. Fire a course from an order to send tickets here.',
          textAlign: TextAlign.center,
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: tickets.length,
      itemBuilder: (_, i) {
        final o = tickets[i];
        final mins = DateTime.now().difference(o.createdAt).inMinutes;
        return Card(
          color: mins > 20
              ? TmgColors.negativeSurface
              : TmgColors.warningSurface,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${o.orderNumber} - ${o.tableOrCustomer} - ${mins}m',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                for (var j = 0; j < o.lines.length; j++)
                  if (['fired', 'preparing'].contains(o.lines[j].lineStatus))
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${o.lines[j].qty} x ${o.lines[j].name}'
                            '${o.lines[j].modifiers.isEmpty ? '' : ' (${o.lines[j].modifiers})'}'
                            '${o.lines[j].note.isEmpty ? '' : ' NOTE: ${o.lines[j].note}'}'
                            ' [${o.lines[j].course}/${o.lines[j].station}]',
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              _msg(store.bumpLine(o.id, j, 'ready'), 'Ready'),
                          child: const Text('Bump ready'),
                        ),
                      ],
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _menu() {
    final items = store.catalogItems;
    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No menu items in catalog yet.',
          style: TextStyle(color: TmgColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final it = items[i];
        final eightySixed = it.trackStock && it.stockQty <= 0;
        return Card(
          color: eightySixed ? TmgColors.negativeSurface : null,
          child: ListTile(
            title: Text(it.name),
            subtitle: Text(
              it.trackStock ? 'Stock ${it.stockQty}' : 'Open item',
            ),
            trailing: Text(
              eightySixed ? "86'd" : store.formatMoney(it.sellingPriceUGX),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: eightySixed ? TmgColors.statusRed : null,
              ),
            ),
          ),
        );
      },
    );
  }

  void _detail(RestaurantOrderModel o) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${o.orderNumber} - ${o.tableOrCustomer}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              '${o.orderType} - ${o.covers} covers - ${o.status}\n'
              'Total ${store.formatMoney(o.grandTotal)} '
              'Paid ${store.formatMoney(o.amountPaid)} '
              'Balance ${store.formatMoney(o.balance)}'
              '${o.covers > 1 ? '\nSplit even: ${store.formatMoney(o.grandTotal / o.covers)} per cover' : ''}',
            ),
            const SizedBox(height: 8),
            if (o.lines.isEmpty) Text(o.itemsSummary),
            for (final l in o.lines)
              Text(
                '- ${l.qty} x ${l.name}'
                '${l.modifiers.isEmpty ? '' : ' (${l.modifiers})'} '
                '[${l.course}/${l.lineStatus}] ${store.formatMoney(l.lineTotal)}',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (o.isOpen)
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _orderForm(o);
                    },
                    child: const Text('Add round'),
                  ),
                for (final course in ['starter', 'main', 'dessert', 'drink'])
                  if (o.lines.any(
                    (l) => l.course == course && l.lineStatus == 'held',
                  ))
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _msg(store.fireCourse(o.id, course), '$course fired');
                      },
                      child: Text('Fire $course'),
                    ),
                if (o.isOpen && o.lines.isEmpty)
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      store.advanceRestaurantOrderStatus(o.id);
                    },
                    child: const Text('Advance status'),
                  ),
                if (!['Settled', 'Void'].contains(o.status))
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _msg(
                        store.settleOrder(o.id, amountPaid: o.balance),
                        'Settled',
                      );
                    },
                    child: Text('Settle ${store.formatMoney(o.balance)}'),
                  ),
                if (!['Settled', 'Void'].contains(o.status))
                  TextButton(
                    onPressed: () async {
                      final c = TextEditingController();
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (_) => AlertDialog(
                          title: const Text('Void order'),
                          content: TextField(
                            controller: c,
                            decoration: const InputDecoration(
                              labelText: 'Reason',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Back'),
                            ),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Void'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && ctx.mounted) {
                        Navigator.pop(ctx);
                        _msg(store.voidOrder(o.id, c.text), 'Voided');
                      }
                    },
                    child: const Text(
                      'Void',
                      style: TextStyle(color: TmgColors.statusRed),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _orderForm(RestaurantOrderModel? existing) {
    final table = TextEditingController();
    final covers = TextEditingController(text: '2');
    final qty = TextEditingController(text: '1');
    final mods = TextEditingController();
    final note = TextEditingController();
    String type = 'Dine In';
    String course = 'main';
    String? itemId;
    final items = store.catalogItems;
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
                Text(
                  existing == null
                      ? 'New Order'
                      : 'Add round - ${existing.orderNumber}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (existing == null) ...[
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Order type'),
                    items: ['Dine In', 'Takeaway', 'Delivery']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setS(() => type = v ?? type),
                  ),
                  TextField(
                    controller: table,
                    decoration: const InputDecoration(
                      labelText: 'Table / customer *',
                    ),
                  ),
                  TextField(
                    controller: covers,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Covers'),
                  ),
                ],
                DropdownButtonFormField<String>(
                  initialValue: itemId,
                  decoration: const InputDecoration(labelText: 'Menu item *'),
                  items: items
                      .map(
                        (i) => DropdownMenuItem(
                          value: i.id,
                          child: Text(
                            '${i.name} - ${store.formatMoney(i.sellingPriceUGX)}'
                            '${i.trackStock && i.stockQty <= 0 ? " (86'd)" : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setS(() => itemId = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qty,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Qty'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: course,
                        decoration: const InputDecoration(labelText: 'Course'),
                        items: ['starter', 'main', 'dessert', 'drink']
                            .map(
                              (t) => DropdownMenuItem(value: t, child: Text(t)),
                            )
                            .toList(),
                        onChanged: (v) => setS(() => course = v ?? course),
                      ),
                    ),
                  ],
                ),
                TextField(
                  controller: mods,
                  decoration: const InputDecoration(
                    labelText: 'Modifiers (no pepper, extra...)',
                  ),
                ),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Allergy / kitchen note',
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      final item = items
                          .where((i) => i.id == itemId)
                          .firstOrNull;
                      final q = int.tryParse(qty.text) ?? 0;
                      if (item == null ||
                          q <= 0 ||
                          (existing == null && table.text.trim().isEmpty)) {
                        _msg('Table, item and qty are required.', '');
                        return;
                      }
                      if (item.trackStock && item.stockQty <= 0) {
                        _msg("${item.name} is 86'd (out of stock).", '');
                        return;
                      }
                      final line = RestaurantOrderLine(
                        catalogItemId: item.id,
                        name: item.name,
                        qty: q,
                        unitPrice: item.sellingPriceUGX,
                        modifiers: mods.text.trim(),
                        note: note.text.trim(),
                        course: course,
                        station: course == 'drink' ? 'bar' : 'kitchen',
                      );
                      if (existing == null) {
                        store.createRestaurantOrder(
                          orderType: type,
                          tableOrCustomer: table.text,
                          itemsSummary: '$q x ${item.name}',
                          totalUGX: line.lineTotal,
                          covers: int.tryParse(covers.text) ?? 1,
                          lines: [line],
                        );
                        Navigator.pop(ctx);
                        _msg(null, 'Order opened');
                      } else {
                        final err = store.addOrderLines(existing.id, [line]);
                        Navigator.pop(ctx);
                        _msg(err, 'Round added');
                      }
                    },
                    child: Text(existing == null ? 'Open order' : 'Add round'),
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
