import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/tmg_brand_logo.dart';

class TmgEcosystemHubScreen extends StatefulWidget {
  final String initialSection;
  final MarketConfig marketConfig;
  final VoidCallback onBackToGate;

  const TmgEcosystemHubScreen({
    super.key,
    this.initialSection = 'tools',
    this.marketConfig = MarketConfig.globalConfig,
    required this.onBackToGate,
  });

  @override
  State<TmgEcosystemHubScreen> createState() => _TmgEcosystemHubScreenState();
}

class _TmgEcosystemHubScreenState extends State<TmgEcosystemHubScreen> {
  late String _activeTab = widget.initialSection;

  void _launchOrderOrPortal(String title, String priceLabel, {String targetUrl = 'https://tmgbusinessconsulting.com'}) {
    final msg = 'Hello TMG Business Consulting, I would like to access/order: $title ($priceLabel) via ${widget.marketConfig.brandTitle}.';
    final waUri = Uri.https('wa.me', '/${widget.marketConfig.whatsAppDigits}', {'text': msg});
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Plan / Price: $priceLabel', style: const TextStyle(fontWeight: FontWeight.bold, color: TmgColors.statusGreen)),
            const SizedBox(height: 8),
            Text(
              widget.marketConfig.isGlobal
                  ? 'Pay securely via PayPal / Card on our portal or confirm instantly with our Doha & Global consulting desk on WhatsApp.'
                  : 'Pay via MTN MoMo / Airtel Money or confirm instantly with our Kampala team on WhatsApp.',
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(
                Uri.parse(targetUrl),
                mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
                webOnlyWindowName: '_blank',
              );
            },
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Open Live Portal'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(
                waUri,
                mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
                webOnlyWindowName: '_blank',
              );
            },
            icon: const Icon(Icons.chat, size: 16),
            label: const Text('Order via WhatsApp'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGlobal = widget.marketConfig.isGlobal;
    return Scaffold(
      backgroundColor: const Color(0xFF071120),
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const TmgBrandLogo(size: 36, variant: TmgBrandVariant.consultingDark, subtitle: 'AI Tools • Web Builder • Digital Store', wordmarkFontSize: 14),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFFDBA74)),
            onPressed: widget.onBackToGate,
            icon: const Icon(Icons.apps, size: 16),
            label: const Text('Switch App / Market', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _tabButton('tools', 'AI Business Tools (/tools)', Icons.auto_awesome),
                    _tabButton('website-builder', 'Website Builder (/website-builder)', Icons.web),
                    _tabButton('shop', 'Digital Store & Consulting (/shop)', Icons.storefront),
                  ],
                ),
                const SizedBox(height: 24),
                if (_activeTab == 'tools') ...[
                  const Text('TMG AI Business Tools Suite', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
                  const SizedBox(height: 6),
                  const Text('Enterprise AI generators built for founders, managers, and professionals—powered by TMG Business Consulting.', style: TextStyle(color: Colors.white70, fontSize: 13.5)),
                  const SizedBox(height: 18),
                  _buildGrid([
                    _ItemCardData(title: 'AI Business Plan & Pitch Generator', badge: 'POPULAR', price: isGlobal ? '\$12 / pass' : '35,000 UGX', description: 'Generates bank-ready executive summaries, market sizing, and 3-year financial projections in minutes.', cta: 'Launch AI Tool'),
                    _ItemCardData(title: 'Executive CV & Cover Letter Builder', badge: 'CAREER AI', price: isGlobal ? '\$7 / pass' : '20,000 UGX', description: 'ATS-optimized CVs, LinkedIn summaries, and tailored cover letters for international & local roles.', cta: 'Launch AI Tool'),
                    _ItemCardData(title: 'AI Cashflow & Profit Forecaster', badge: 'FINANCE AI', price: isGlobal ? '\$15 / mo' : '45,000 UGX / mo', description: 'Analyzes sales velocity, expense burn, and restock reorder points across multi-branch stores.', cta: 'Launch AI Tool'),
                    _ItemCardData(title: 'WhatsApp Sales & Promo Copywriter', badge: 'MARKETING AI', price: isGlobal ? '\$9 / mo' : '25,000 UGX / mo', description: 'Creates high-converting customer broadcasts, invoice reminders, and product launch campaigns.', cta: 'Launch AI Tool'),
                  ]),
                ],
                if (_activeTab == 'website-builder') ...[
                  const Text('TMG Instant Website Builder', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
                  const SizedBox(height: 6),
                  const Text('Launch a fast, mobile-first business website connected directly to your TMG POS catalog and WhatsApp ordering.', style: TextStyle(color: Colors.white70, fontSize: 13.5)),
                  const SizedBox(height: 18),
                  _buildGrid([
                    _ItemCardData(title: 'Starter Corporate Website', badge: '48-HR LAUNCH', price: isGlobal ? '\$99 one-time' : '350,000 UGX', description: '5-page custom responsive website with SSL, domain setup, contact forms, and WhatsApp chat button.', cta: 'Build My Website'),
                    _ItemCardData(title: 'E-Commerce + WhatsApp Storefront', badge: 'POS SYNCED', price: isGlobal ? '\$199 one-time' : '700,000 UGX', description: 'Online product catalog synced with TMG inventory, PayPal/MoMo checkout, and automated PDF receipts.', cta: 'Build Online Store'),
                    _ItemCardData(title: 'Custom Enterprise Portal & Web App', badge: 'CUSTOM', price: isGlobal ? '\$499+' : '1,800,000+ UGX', description: 'Bespoke booking portals, SACCO member dashboards, or multi-vendor platforms hosted on Firebase.', cta: 'Request Quote'),
                  ]),
                ],
                if (_activeTab == 'shop') ...[
                  const Text('TMG Digital Store & Executive Consulting', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
                  const SizedBox(height: 6),
                  const Text('Ready-to-deploy Power BI dashboards, Excel financial templates, M365 migrations, and international company formation.', style: TextStyle(color: Colors.white70, fontSize: 13.5)),
                  const SizedBox(height: 18),
                  _buildGrid([
                    _ItemCardData(title: 'Executive Power BI Sales & Profit Kit', badge: 'POWER BI', price: isGlobal ? '\$49' : '180,000 UGX', description: 'Plug-and-play Power BI (.pbix) executive templates for retail, pharmacy, distribution, and SACCO KPIs.', cta: 'Get Template'),
                    _ItemCardData(title: 'Advanced Excel Financial & Payroll Pack', badge: 'EXCEL PRO', price: isGlobal ? '\$29' : '100,000 UGX', description: 'Automated P&L, cashflow budget, inventory valuation, and PAYE/NSSF payroll calculation workbooks.', cta: 'Get Template'),
                    _ItemCardData(title: 'Microsoft 365 & Cloud Workplace Setup', badge: 'CONSULTING', price: isGlobal ? '\$149' : '550,000 UGX', description: 'Custom company email (@yourcompany.com), SharePoint document hubs, Teams, and security governance.', cta: 'Book Setup'),
                    _ItemCardData(title: 'International Company Formation', badge: 'US • UK • UAE • QATAR • UG', price: isGlobal ? '\$299+' : '1,100,000+ UGX', description: 'End-to-end business registration, tax compliance advisory, and banking readiness across 5 jurisdictions.', cta: 'Consult Specialist'),
                  ]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabButton(String key, String label, IconData icon) {
    final selected = _activeTab == key;
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: selected ? const Color(0xFFF97316) : const Color(0xFF10233F),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: selected ? Colors.white : Colors.white24)),
      ),
      onPressed: () => setState(() => _activeTab = key),
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
    );
  }

  Widget _buildGrid(List<_ItemCardData> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 820 ? 2 : 1;
        final cardWidth = cols == 2 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: items.map((item) => SizedBox(
            width: cardWidth,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: const Color(0xFF0F1E36), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFF97316).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
                        child: Text(item.badge, style: const TextStyle(color: Color(0xFFFDBA74), fontWeight: FontWeight.w800, fontSize: 10)),
                      ),
                      Text(item.price, style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w900, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(item.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(item.description, style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.45)),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 11)),
                      onPressed: () => _launchOrderOrPortal(item.title, item.price),
                      icon: const Icon(Icons.arrow_forward, size: 16),
                      label: Text(item.cta, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                    ),
                  ),
                ],
              ),
            ),
          )).toList(),
        );
      },
    );
  }
}

class _ItemCardData {
  final String title;
  final String badge;
  final String price;
  final String description;
  final String cta;
  const _ItemCardData({required this.title, required this.badge, required this.price, required this.description, required this.cta});
}

