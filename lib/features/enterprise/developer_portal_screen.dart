import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../services/enterprise/enterprise_p2_engine.dart';
import '../../services/offline/tmg_store.dart';

class DeveloperPortalScreen extends StatefulWidget {
  final TmgStore store;
  final String developerId;
  const DeveloperPortalScreen({
    super.key,
    required this.store,
    this.developerId = 'dev_kampala_fintech',
  });
  @override
  State<DeveloperPortalScreen> createState() => _DeveloperPortalScreenState();
}

class _DeveloperPortalScreenState extends State<DeveloperPortalScreen> {
  int _tabIndex = 0;

  void _openSubmitAppDialog(MarketplaceDeveloperProfile dev) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '20');
    String category = 'Tax';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Submit App for TMG Certification'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'App Name', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true),
                  items: EnterpriseP2Engine.marketplaceCategories.where((c) => c != 'All').map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly Subscription (USD)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'App Description & Scopes', border: OutlineInputBorder(), isDense: true)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy),
              onPressed: () {
                EnterpriseP2Engine.submitAppForReview(developerId: dev.developerId, developerName: dev.companyName, name: nameCtrl.text.trim().isEmpty ? 'ERP Webhook Bridge' : nameCtrl.text.trim(), description: descCtrl.text.trim().isEmpty ? 'Certified REST & Webhook connector' : descCtrl.text.trim(), category: category, monthlyPriceUsd: double.tryParse(priceCtrl.text.trim()) ?? 20.0, requestedPermissions: const ['read:invoices', 'webhooks:manage']);
                Navigator.pop(ctx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submitted! Awaiting TMG Admin security review before publication.')));
              },
              child: const Text('Submit to Review Queue'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devs = EnterpriseP2Engine.developers;
    final dev = devs.firstWhere((d) => d.developerId == widget.developerId, orElse: () => devs.isNotEmpty ? devs.first : MarketplaceDeveloperProfile(developerId: widget.developerId, companyName: 'Kampala Fintech Studio', taxId: 'TIN-0000', country: 'Uganda', payoutAccount: 'Equity Bank'));
    final myApps = EnterpriseP2Engine.allMarketplaceApps.where((a) => a.developerId == dev.developerId).toList();
    final myLedger = EnterpriseP2Engine.marketplaceRevenueLedger.where((e) => e.developerId == dev.developerId).toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text('TMG Developer Portal (TMG_DEVELOPER)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        actions: [
          TextButton.icon(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.logout, color: TmgColors.accentGold, size: 18), label: const Text('Exit', style: TextStyle(color: TmgColors.accentGold))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: TmgColors.primaryNavy,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dev.companyName, style: const TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.w900, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text('Role: TMG_DEVELOPER • ${dev.country} • Tax ID: ${dev.taxId} • Status: ${dev.status}', style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                  const SizedBox(height: 8),
                  Text('Developer Net Earnings (80% Share): \$${dev.totalEarningsUsd.toStringAsFixed(2)} • Payout: ${dev.payoutAccount}', style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(label: Text('My Apps (${myApps.length})'), selected: _tabIndex == 0, onSelected: (_) => setState(() => _tabIndex = 0)),
              ChoiceChip(label: const Text('Sandbox & API Docs'), selected: _tabIndex == 1, onSelected: (_) => setState(() => _tabIndex = 1)),
              ChoiceChip(label: const Text('Payouts & Reviews'), selected: _tabIndex == 2, onSelected: (_) => setState(() => _tabIndex = 2)),
            ],
          ),
          const SizedBox(height: 12),
          if (_tabIndex == 0) ...[
            Row(
              children: [
                const Expanded(child: Text('SUBMISSION QUEUE & CERTIFIED APPS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black54))),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: TmgColors.primaryNavy),
                  onPressed: dev.status == 'SUSPENDED' ? null : () => _openSubmitAppDialog(dev),
                  icon: const Icon(Icons.upload, size: 16),
                  label: const Text('Submit New App'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...myApps.map((app) => Card(
              child: ListTile(
                title: Text('${app.name} (${app.category}) • \$${app.monthlyPriceUsd.toStringAsFixed(0)}/mo', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text('${app.description}\nCertification: ${app.reviewStatus} • Installs: ${app.installCount} • Rating: ${app.rating}★', style: const TextStyle(fontSize: 11.5)),
                isThreeLine: true,
              ),
            )),
          ] else if (_tabIndex == 1) ...[
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SANDBOX CREDENTIALS & WEBHOOK SDK', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy)),
                    SizedBox(height: 6),
                    SelectableText('Sandbox API Key: tmg_test_sandbox_88419200a4bc', style: TextStyle(fontFamily: 'monospace', fontSize: 12)),
                    SizedBox(height: 6),
                    Text('Supported Webhook Events:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    Text('• invoice.created\n• document.approved\n• client.signed\n• purchase_order.verified\n• workflow.escalated\n• board_pack.generated', style: TextStyle(fontSize: 11.5)),
                  ],
                ),
              ),
            ),
          ] else ...[
            const Text('DEVELOPER PAYOUT LEDGER (80% SHARE)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 8),
            if (myLedger.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('No live subscription settlements recorded in this session yet.')))
            else
              ...myLedger.map((entry) => Card(
                child: ListTile(
                  dense: true,
                  title: Text('${entry.appName} — Gross \$${entry.grossAmountUsd.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  subtitle: Text('Your 80% Payout: \$${entry.developerShareUsd.toStringAsFixed(2)} (Platform Fee: \$${entry.tmgCommissionUsd.toStringAsFixed(2)})', style: const TextStyle(fontSize: 11)),
                ),
              )),
          ],
        ],
      ),
    );
  }
}
