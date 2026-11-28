import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import '../services/offline/tmg_store.dart';
class TmgNotificationCenter extends StatelessWidget {
  final TmgStore store;
  const TmgNotificationCenter({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    final alerts = [...store.platformAdminAlerts, ...store.activeClientAlerts.where((a) => a.severity != 'INFO')];
    return OutlinedButton.icon(
      onPressed: () {
        showModalBottomSheet(context: context, isScrollControlled: true, builder: (ctx) => Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('TMG SMART NOTIFICATIONS & ALERTS (${alerts.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx))]),
          const Divider(),
          if (alerts.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('All clients, stock levels, and payments are healthy!'))
          else ConstrainedBox(constraints: const BoxConstraints(maxHeight: 360), child: ListView.builder(shrinkWrap: true, itemCount: alerts.length, itemBuilder: (_, i) { final a = alerts[i]; final bg = a.severity == 'RED' ? Colors.red.shade50 : a.severity == 'YELLOW' ? Colors.amber.shade50 : Colors.blue.shade50; final ic = a.severity == 'RED' ? TmgColors.statusRed : a.severity == 'YELLOW' ? TmgColors.accentGold : TmgColors.primaryNavy; return Card(color: bg, child: ListTile(dense: true, leading: Icon(Icons.notifications_active, color: ic), title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)), subtitle: Text(a.message, style: const TextStyle(fontSize: 11)), onTap: () { if (a.businessId != null) { store.switchActiveBusiness(a.businessId!); } Navigator.pop(ctx); })); })),
        ])));
      },
      icon: Icon(Icons.notifications_active, size: 18, color: alerts.isNotEmpty ? TmgColors.statusRed : TmgColors.primaryNavy),
      label: Text('Alerts (${alerts.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}
