import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/config/market_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../../ai_center/domain/document_permissions.dart';
import '../../ai_center/presentation/widgets/document_editor_sheet.dart';
import '../domain/p3_ecosystem_models.dart';
import '../domain/platform_v2_models.dart';
import '../services/tmg_p3_ecosystem_service.dart';
import '../services/tmg_platform_v2_service.dart';

class P3MarketplaceGrowthTab extends StatefulWidget {
  final TmgStore store;
  final TmgUserContext user;
  final MarketConfig market;
  final VoidCallback onDocumentCloned;

  const P3MarketplaceGrowthTab({
    super.key,
    required this.store,
    required this.user,
    required this.market,
    required this.onDocumentCloned,
  });

  @override
  State<P3MarketplaceGrowthTab> createState() => _P3MarketplaceGrowthTabState();
}

class _P3MarketplaceGrowthTabState extends State<P3MarketplaceGrowthTab> {
  final _p3 = TmgP3EcosystemService.instance;
  final _v2 = TmgPlatformV2Service.instance;
  String _query = '';
  String _category = 'ALL';

  String get _activeCurrency =>
      (_v2.activeUser?.currencyCode.isNotEmpty == true ? _v2.activeUser!.currencyCode : widget.store.currencyCode).toUpperCase();

  double _localizeUsd(double usd) {
    if (usd <= 0) return 0;
    final ref29Local = CurrencyService.planFeeForCurrency('business', _activeCurrency);
    final rate = ref29Local > 0 ? (ref29Local / 29.0) : 1.0;
    return usd * rate;
  }

  Future<void> _openPublishDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '0');
    String cat = 'Legal';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          title: const Text('Publish Template to Global Store', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Template Title *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder(), isDense: true),
                  items: const ['Legal', 'HR', 'Finance', 'Operations', 'Executive']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) { if (v != null) setD(() => cat = v); },
                ),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Short Summary *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Canonical Price in USD (0 = Free)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(controller: bodyCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Template Content *', border: OutlineInputBorder())),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || bodyCtrl.text.trim().isEmpty) return;
                await _p3.publishMarketplaceTemplate(
                  author: widget.user,
                  title: titleCtrl.text,
                  category: cat,
                  description: descCtrl.text.trim().isEmpty ? 'Community published $cat template' : descCtrl.text,
                  plainText: bodyCtrl.text,
                  priceUsd: double.tryParse(priceCtrl.text.trim()) ?? 0.0,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) setState(() {});
              },
              child: const Text('Publish Globally'),
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _openWhiteLabelDialog() async {
    final wsId = widget.user.businessId;
    final current = _p3.whiteLabelFor(wsId);
    final brandCtrl = TextEditingController(text: current.brandName);
    final domainCtrl = TextEditingController(text: current.customDomain);
    final watermarkCtrl = TextEditingController(text: current.customPdfWatermark);
    bool hideTmg = current.hideTmgBranding;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          title: const Text('Enterprise White-Label Configuration', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: brandCtrl, decoration: const InputDecoration(labelText: 'White-Label Brand Name', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: domainCtrl, decoration: const InputDecoration(labelText: 'Custom Domain (e.g. ://yourcompany.com)', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: watermarkCtrl, decoration: const InputDecoration(labelText: 'Enterprise PDF Watermark', border: OutlineInputBorder(), isDense: true)),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hide TMG Co-Branding (Enterprise Only)'),
                  value: hideTmg,
                  onChanged: (v) => setD(() => hideTmg = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
              onPressed: () async {
                final err = await _p3.saveWhiteLabelConfig(
                  workspaceId: wsId,
                  config: EnterpriseWhiteLabelConfig(
                    workspaceId: wsId,
                    brandName: brandCtrl.text.trim(),
                    customDomain: domainCtrl.text.trim(),
                    customPdfWatermark: watermarkCtrl.text.trim(),
                    hideTmgBranding: hideTmg,
                  ),
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (err != null && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TmgColors.statusRed, content: Text(err)));
                } else if (mounted) {
                  setState(() {});
                }
              },
              child: const Text('Save White-Label'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listings = _p3.searchListings(query: _query, category: _category);
    final refAcc = _p3.referralAccountFor(
      uid: _v2.activeUser?.uid ?? widget.user.userId,
      payoutCurrencyCode: _activeCurrency,
    );
    final localEarnings = CurrencyService.format(_localizeUsd(refAcc.earningsUsd), _activeCurrency);
    final wl = _p3.whiteLabelFor(widget.user.businessId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. GLOBAL REFERRAL & AFFILIATE PROGRAM CARD (CURRENCY-NEUTRAL)
        Card(
          color: Colors.indigo.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'GLOBAL REFERRAL & AFFILIATE PARTNER PROGRAM (20% COMMISSION)',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: TmgColors.primaryNavy),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openWhiteLabelDialog,
                      icon: const Icon(Icons.branding_watermark, size: 15),
                      label: const Text('White-Label', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(label: Text('Code: ${refAcc.referralCode}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    Chip(label: Text('Signups: ${refAcc.referredSignups} • Paid: ${refAcc.paidConversions}', style: const TextStyle(fontSize: 11))),
                    Chip(label: Text('Earnings: $localEarnings (\$${refAcc.earningsUsd.toStringAsFixed(2)} USD)', style: const TextStyle(fontSize: 11))),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: 'https://tmgbusinessconsulting.com{refAcc.referralCode}'));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied referral link for ${refAcc.referralCode}!')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 15),
                      label: const Text('Copy Global Referral Link', style: TextStyle(fontSize: 11.5)),
                    ),
                    const SizedBox(width: 8),
                    if (_v2.activePlan.tier == TmgPlanTier.enterprise)
                      Expanded(
                        child: Text(
                          'Brand: ${wl.brandName}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TmgColors.primaryNavy),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. PUBLIC TEMPLATE STORE & MARKETPLACE HEADER
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PUBLIC TEMPLATE STORE (${listings.length} • $_activeCurrency)',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGold, foregroundColor: Colors.black),
              onPressed: _openPublishDialog,
              icon: const Icon(Icons.publish, size: 15),
              label: const Text('Publish Template', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Search global templates (MSA, CV, Budget, SOP, Contract)...',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['ALL', 'Legal', 'HR', 'Finance', 'Operations']
                .map((cat) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(cat, style: const TextStyle(fontSize: 11.5)),
                        selected: _category == cat,
                        onSelected: (_) => setState(() => _category = cat),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        ...listings.map((item) {
          final priceLabel = item.isFree
              ? 'FREE'
              : '${CurrencyService.format(_localizeUsd(item.priceUsd), _activeCurrency)} (\$${item.priceUsd.toStringAsFixed(0)} USD)';
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: Text(
                '${item.category} • By ${item.authorName} • ${item.downloadsCount} uses • $priceLabel\n${item.description}',
                style: const TextStyle(fontSize: 11.5),
              ),
              isThreeLine: true,
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
                onPressed: () {
                  final res = _p3.cloneMarketplaceTemplateToWorkspace(
                    user: widget.user,
                    listing: item,
                    activeCurrencyCode: _activeCurrency,
                  );
                  if (res.error != null) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TmgColors.statusRed, content: Text(res.error!)));
                  } else if (res.document != null) {
widget.onDocumentCloned();
showEnterpriseDocumentSheet(
context: context,
user: widget.user,
document: res.document!,
market: widget.market,
store: widget.store,
);
}
},
child: const Text('Use', style: TextStyle(fontSize: 11.5)),
),
),
);
}),
],
);
}
}
