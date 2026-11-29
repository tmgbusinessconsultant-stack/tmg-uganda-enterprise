import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../services/analytics/scheduled_digest_engine.dart';
import '../../services/offline/tmg_store.dart';

class ScheduledExecutiveDigestsScreen extends StatefulWidget {
  final TmgStore store;

  const ScheduledExecutiveDigestsScreen({super.key, required this.store});

  @override
  State<ScheduledExecutiveDigestsScreen> createState() =>
      _ScheduledExecutiveDigestsScreenState();
}

class _ScheduledExecutiveDigestsScreenState
    extends State<ScheduledExecutiveDigestsScreen> {
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  String _channel = 'WHATSAPP';
  DigestCadence _cadence = DigestCadence.dailySummary;
  String? _statusBanner;

  @override
  void dispose() {
    _nameCtrl.dispose();
_contactCtrl.dispose();
super.dispose();
}
void _addSubscription() {
final name = _nameCtrl.text.trim().isEmpty
? widget.store.activeBusiness.bossName
: _nameCtrl.text.trim();
final contact = _contactCtrl.text.trim().isEmpty
? widget.store.activeBusiness.phone
: _contactCtrl.text.trim();
ScheduledDigestEngine.createSubscription(
store: widget.store,
recipientName: name,
recipientContact: contact,
channel: _channel,
cadence: _cadence,
);
_nameCtrl.clear();
_contactCtrl.clear();
setState(() {
_statusBanner = 'Added ${_cadence.title} subscription via $_channel.';
});
}
Future _runDueNow() async {
final sent = await ScheduledDigestEngine.runDueDigests(store: widget.store);
if (!mounted) return;
setState(() {
_statusBanner = sent.isNotEmpty
? 'Dispatched ${sent.length} due executive digest(s).'
: 'All active subscriptions are already up to date.';
});
}
Future _retryFailed() async {
final count =
await ScheduledDigestEngine.retryFailedDeliveries(store: widget.store);
if (!mounted) return;
setState(() {
_statusBanner = count > 0
? 'Retried and recovered $count failed digest delivery(s).'
: 'No failed deliveries to retry.';
});
}
@override
Widget build(BuildContext context) {
final bizId = widget.store.activeBusiness.id;
final subs = ScheduledDigestEngine.subscriptionsForBusiness(bizId);
final logs = ScheduledDigestEngine.logsForBusiness(bizId);
final fmt = DateFormat('dd MMM HH:mm');
return Scaffold(
appBar: AppBar(
backgroundColor: TmgColors.primaryNavy,
foregroundColor: Colors.white,
title: const Text(
'Scheduled Executive Digests',
style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
),
),
body: ListView(
padding: const EdgeInsets.all(14),
children: [
if (_statusBanner != null) ...[
Card(
color: Colors.green.shade50,
child: ListTile(
dense: true,
leading: Icon(Icons.check_circle, color: TmgColors.statusGreen),
title: Text(_statusBanner!,
style: const TextStyle(
fontSize: 11.5, fontWeight: FontWeight.bold)),
),
),
const SizedBox(height: 8),
],
// Quick Scheduler Controls
Wrap(
spacing: 8,
runSpacing: 6,
children: [
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.statusGreen,
foregroundColor: Colors.white,
),
onPressed: _runDueNow,
icon: const Icon(Icons.send, size: 15),
label: const Text('Run Due Digests Now',
style: TextStyle(fontSize: 11)),
),
OutlinedButton.icon(
onPressed: _retryFailed,
icon: const Icon(Icons.refresh, size: 15),
label: const Text('Retry Failed Deliveries',
style: TextStyle(fontSize: 11)),
),
],
),
const SizedBox(height: 12),
// Add Executive Subscription Card
Card(
child: Padding(
padding: const EdgeInsets.all(12),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text(
'ADD EXECUTIVE DIGEST SUBSCRIPTION',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.bold,
color: Colors.black54),
),
const SizedBox(height: 8),
TextField(
controller: _nameCtrl,
decoration: const InputDecoration(
labelText: 'Executive / Board Recipient Name',
isDense: true,
border: OutlineInputBorder(),
),
),
const SizedBox(height: 8),
TextField(
controller: _contactCtrl,
decoration: const InputDecoration(
labelText: 'WhatsApp Number or Email Address',
isDense: true,
border: OutlineInputBorder(),
),
),
const SizedBox(height: 8),
Row(
children: [
Expanded(
child: DropdownButtonFormField(
initialValue: _cadence,
decoration: const InputDecoration(
labelText: 'Schedule Cadence',
isDense: true,
border: OutlineInputBorder(),
),
items: DigestCadence.values
.map((c) => DropdownMenuItem(
value: c,
child: Text(c.title,
style: const TextStyle(fontSize: 11)),
))
.toList(),
onChanged: (v) {
if (v != null) setState(() => _cadence = v);
},
),
),
const SizedBox(width: 8),
Expanded(
child: DropdownButtonFormField(
initialValue: _channel,
decoration: const InputDecoration(
labelText: 'Delivery Channel',
isDense: true,
border: OutlineInputBorder(),
),
items: const [
DropdownMenuItem(
value: 'WHATSAPP',
child: Text('WhatsApp',
style: TextStyle(fontSize: 11))),
DropdownMenuItem(
value: 'EMAIL',
child: Text('Email',
style: TextStyle(fontSize: 11))),
DropdownMenuItem(
value: 'IN_APP',
child: Text('In-App Alert',
style: TextStyle(fontSize: 11))),
],
onChanged: (v) {
if (v != null) setState(() => _channel = v);
},
),
),
],
),
const SizedBox(height: 10),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.primaryNavy,
foregroundColor: Colors.white,
),
onPressed: _addSubscription,
icon: const Icon(Icons.add_alert, size: 15),
label: const Text('Save Digest Schedule',
style: TextStyle(fontSize: 11.5)),
),
],
),
),
),
const SizedBox(height: 12),
// Active Subscriptions
Text(
'ACTIVE EXECUTIVE SUBSCRIPTIONS (${subs.length})',
style: const TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.bold,
color: Colors.black54),
),
const SizedBox(height: 6),
if (subs.isEmpty)
const Card(
child: Padding(
padding: EdgeInsets.all(12),
child: Text(
'No digest schedules configured yet. Add a Daily or Weekly executive digest above.',
style: TextStyle(fontSize: 11.5),
),
),
)
else
...subs.map(
(s) => Card(
child: ListTile(
dense: true,
title: Text('${s.cadence.title} • ${s.recipientName}',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 12)),
subtitle: Text(
'${s.channel}: ${s.recipientContact} • ${s.timezoneLabel}',
style: const TextStyle(fontSize: 11)),
trailing: Row(
mainAxisSize: MainAxisSize.min,
children: [
IconButton(
tooltip: 'Send Instant Digest',
icon: const Icon(Icons.bolt, size: 18),
onPressed: () async {
await ScheduledDigestEngine.dispatchSubscription(
store: widget.store, sub: s);
if (!mounted) return;
setState(() {
_statusBanner =
'Sent instant ${s.cadence.title} to ${s.recipientContact}.';
});
},
),
Switch(
value: s.isActive,
onChanged: (val) {
setState(() {
ScheduledDigestEngine.toggleSubscription(s.id, val);
});
},
),
],
),
),
),
),
const SizedBox(height: 12),
// Delivery Audit Logs
Text(
'DELIVERY AUDIT LOGS (${logs.length})',
style: const TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.bold,
color: Colors.black54),
),
const SizedBox(height: 6),
...logs.map(
(l) => Card(
child: ListTile(
dense: true,
title: Text('${l.cadence.title} (${l.channel})',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 11.5)),
subtitle: Text(
'To: ${l.recipientContact} • ${fmt.format(l.attemptedAt)} • Retries: ${l.retryCount}',
style: const TextStyle(fontSize: 10.5)),
trailing: Chip(
label: Text(l.status.name.toUpperCase(),
style: const TextStyle(fontSize: 9.5)),
visualDensity: VisualDensity.compact,
),
),
),
),
],
),
);
}
}
