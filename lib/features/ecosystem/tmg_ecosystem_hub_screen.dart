import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/tmg_brand_logo.dart';

class TmgEcosystemHubScreen extends StatefulWidget {
  final String initialSection; // 'tools', 'website-builder', or 'shop'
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
  String _selectedIndustry = 'Corporate Consulting';
  String _selectedTone = 'Professional';
  final TextEditingController _companyCtrl = TextEditingController(text: 'Acme Enterprises');

  static const String _portalBase = 'https://tmgbusinessconsulting.com';
  static const String _apiBase = 'https://tmgbusinessconsulting.com';

  static const List<_AiToolSpec> _allElevenAiTools = [
    _AiToolSpec(
      slug: 'business-plan',
      title: 'AI Business Plan Generator',
      badge: 'MOST POPULAR',
      priceGlobal: '\$27 / mo',
      priceUgx: '35,000 UGX',
      promptHint: 'Describe your business idea, target market, and funding goal...',
      description: 'Bank-ready executive summary, market analysis, SWOT, and 3-year financial projections.',
    ),
    _AiToolSpec(
      slug: 'cv-builder',
      title: 'Executive CV Builder',
      badge: 'CAREER AI',
      priceGlobal: '\$27 / mo',
      priceUgx: '20,000 UGX',
      promptHint: 'Enter your target job title, years of experience, and key achievements...',
      description: 'ATS-optimized international CV & executive profile tailored for GCC, US, UK & East Africa.',
    ),
    _AiToolSpec(
      slug: 'cover-letter',
      title: 'Cover Letter Pro',
      badge: 'CAREER AI',
      priceGlobal: '\$27 / mo',
      priceUgx: '15,000 UGX',
      promptHint: 'Paste the job role, company name, and why you fit...',
      description: 'Persuasive, role-matched executive cover letters generated in seconds.',
    ),
    _AiToolSpec(
      slug: 'business-contracts',
      title: 'AI Business Contracts',
      badge: 'LEGAL OPS',
      priceGlobal: '\$82 / mo',
      priceUgx: '50,000 UGX',
      promptHint: 'Specify contract type (NDA, Service Agreement, Employment, Partnership)...',
      description: 'Structured commercial agreements, NDAs, and service contracts ready for legal review.',
    ),
    _AiToolSpec(
      slug: 'proposal-packs',
      title: 'Client Proposal Packs',
      badge: 'SALES AI',
      priceGlobal: '\$82 / mo',
      priceUgx: '45,000 UGX',
      promptHint: 'Enter client name, scope of work, timeline, and deliverables...',
      description: 'High-converting consulting & B2B project proposals with scope, milestones, and pricing.',
    ),
    _AiToolSpec(
      slug: 'sop-builder',
      title: 'SOP & Operations Builder',
      badge: 'OPERATIONS',
      priceGlobal: '\$82 / mo',
      priceUgx: '40,000 UGX',
      promptHint: 'Enter the department or workflow (POS Closing, Inventory Audit, Onboarding)...',
      description: 'Step-by-step Standard Operating Procedures with checklists and KPI controls.',
    ),
    _AiToolSpec(
      slug: 'policy-generator',
      title: 'Company Policy Generator',
      badge: 'COMPLIANCE',
      priceGlobal: '\$82 / mo',
      priceUgx: '40,000 UGX',
      promptHint: 'Specify policy needed (HR Handbook, Remote Work, Data Privacy, Refund Policy)...',
      description: 'Compliant internal HR, IT security, and customer-facing corporate policies.',
    ),
    _AiToolSpec(
      slug: 'risk-assessment',
      title: 'Enterprise Risk Assessment',
      badge: 'GOVERNANCE',
      priceGlobal: '\$82 / mo',
      priceUgx: '50,000 UGX',
      promptHint: 'Describe your industry, project, or operational risk area...',
      description: 'Risk register matrix with severity scoring, mitigation controls, and owner action plans.',
    ),
    _AiToolSpec(
      slug: 'document-review',
      title: 'AI Document Review Pro',
      badge: 'AUDIT AI',
      priceGlobal: '\$82 / mo',
      priceUgx: '35,000 UGX',
      promptHint: 'Paste key clauses or document summary to audit for gaps & risks...',
      description: 'Flags missing clauses, compliance blind spots, and clarity improvements.',
    ),
    _AiToolSpec(
      slug: 'productivity-planner',
      title: '90-Day Productivity Planner',
      badge: 'EXECUTION',
      priceGlobal: '\$27 / mo',
      priceUgx: '25,000 UGX',
      promptHint: 'List your top 3 business goals for the next 90 days...',
      description: 'Weekly OKR execution roadmap, delegation plan, and KPI tracking schedule.',
    ),
    _AiToolSpec(
      slug: 'business-assistant',
      title: '24/7 AI Business Assistant',
      badge: 'COPILOT',
      priceGlobal: '\$27 / mo',
      priceUgx: '20,000 UGX',
      promptHint: 'Ask any strategy, Excel, Power BI, pricing, or operations question...',
      description: 'On-demand executive advisor trained on TMG consulting & operational frameworks.',
    ),
  ];

  static const Map<String, Map<String, dynamic>> _industryTemplates = {
    'Corporate Consulting': {
      'title': 'Transforming Risk Into Strategic Scale',
      'subtitle': 'Operational engineering, Power BI analytics & market entry frameworks.',
      'cards': ['Market Feasibility', 'Digital Automation', 'Corporate Structuring'],
      'stats': ['QR 450M+ Capital', '140+ Deployments', '99.4% SLA'],
    },
    'Construction': {
      'title': 'Engineering Structural Milestones',
      'subtitle': 'Precision civil contracting, MEP frameworks & project lifecycle control.',
      'cards': ['Civil Contracting', 'MEP Frameworks', 'Project Management'],
      'stats': ['85+ Projects', '100% Safety', '98.2% On-Time'],
    },
    'Technology': {
      'title': 'The Compute Layer for Modern SaaS',
      'subtitle': 'Scalable cloud architectures, AI pipelines & global edge deployments.',
      'cards': ['Global CDN Edge', 'Type-Safe Systems', 'Real-Time Telemetry'],
      'stats': ['99.99% Uptime', '320+ Nodes', '<45ms Latency'],
    },
    'Real Estate': {
      'title': 'Redefining Skyline Luxury & Commercial Assets',
      'subtitle': 'Waterfront residences, Grade-A towers & high-yield property portfolios.',
      'cards': ['Marina Towers', 'Waterfront Villas', 'Commercial Suites'],
      'stats': ['94.8% Occupancy', '1,200+ Units', '8.4% Avg ROI'],
    },
    'Logistics': {
      'title': 'The Connectivity Layer for Regional Logistics',
      'subtitle': 'Port clearing corridors, cold-chain hubs & automated last-mile dispatch.',
      'cards': ['Port Fast-Track', 'Cold-Chain Hubs', 'Last-Mile Routing'],
      'stats': ['15,000T Daily', '99.92% Accuracy', '250K m² Hub'],
    },
  };

  static const Map<String, Color> _toneColors = {
    'Professional': Color(0xFF0F172A),
    'Luxury': Color(0xFF1C1917),
    'Bold': Color(0xFF4C1D95),
    'Friendly': Color(0xFF064E3B),
  };

  @override
  void dispose() {
    _companyCtrl.dispose();
    super.dispose();
  }

  void _openExternal(String url) {
    launchUrl(
      Uri.parse(url),
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  void _openInteractiveAiTool(_AiToolSpec tool) {
    final inputCtrl = TextEditingController();
    String output = '';
    bool isGenerating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B192E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> runTool() async {
            final prompt = inputCtrl.text.trim();
            if (prompt.isEmpty) return;
            setModalState(() => isGenerating = true);
            try {
              final res = await http
                  .post(
                    Uri.parse('$_apiBase/ai/${tool.slug}'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({'prompt': prompt, 'input': prompt}),
                  )
                  .timeout(const Duration(seconds: 8));
              if (res.statusCode >= 200 && res.statusCode < 300) {
                final data = jsonDecode(res.body);
                final text = (data['result'] ?? data['output'] ?? data['message'] ?? data['content'] ?? '').toString();
                if (text.isNotEmpty) {
                  setModalState(() {
                    output = text;
                    isGenerating = false;
                  });
                  return;
                }
              }
            } catch (_) {
              // Offline or unauthenticated fallback generates structured executive draft locally
            }
            setModalState(() {
              output = '''
# ${tool.title.toUpperCase()} — EXECUTIVE DRAFT
Prepared by TMG Business Consulting (${widget.marketConfig.hqLocationLabel})

1. CLIENT BRIEF & OBJECTIVE
   "$prompt"

2. EXECUTIVE RECOMMENDATIONS
   • Scope & Structure: Define clear deliverables, governance milestones, and KPIs aligned with ${widget.marketConfig.regionLabel} standards.
   • Financial & Risk Controls: Track unit economics in ${widget.marketConfig.currencyCode}, enforce approval checkpoints, and document SLA timelines.
   • Immediate Next Action: Review this structured draft, customize figures, or launch the full cloud generator on $_portalBase/ai-tools/${tool.slug}.
''';
              isGenerating = false;
            });
          }
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          tool.title,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                  Text(tool.description, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: inputCtrl,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: tool.promptHint,
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF132644),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: const Color(0xFF0A192F),
                        ),
                        onPressed: isGenerating ? null : runTool,
                        icon: const Icon(Icons.auto_awesome, size: 17),
                        label: Text(
                          isGenerating ? 'Generating...' : 'Generate Draft Now',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                        ),
                        onPressed: () => _openExternal('$_portalBase/ai-tools/${tool.slug}'),
                        icon: const Icon(Icons.open_in_new, size: 15),
                        label: const Text('Open Full Web Tool'),
                      ),
                    ],
                  ),
                  if (output.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF071120),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
                      ),
                      child: SelectableText(
                        output,
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: output));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Copied AI draft to clipboard!')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16, color: Color(0xFFD4AF37)),
                      label: const Text('Copy Draft', style: TextStyle(color: Color(0xFFD4AF37))),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _launchOrderOrPortal(String title, String priceLabel, {String targetUrl = 'https://tmgbusinessconsulting.com/shop'}) {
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
              _openExternal(targetUrl);
            },
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('PayPal / Portal'),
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
        title: const TmgBrandLogo(
          size: 36,
          variant: TmgBrandVariant.consultingDark,
          subtitle: 'AI Tools • Web Builder • Digital Store',
          wordmarkFontSize: 14,
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFD4AF37)),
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
                    _tabButton('tools', '11 AI Business Tools (/tools)', Icons.auto_awesome),
                    _tabButton('website-builder', 'Website Builder (/website-builder)', Icons.web),
                    _tabButton('shop', 'Digital Store & Plans (/shop)', Icons.storefront),
                  ],
                ),
                const SizedBox(height: 24),
                if (_activeTab == 'tools') ...[
                  const Text(
                    'TMG AI Business Tools Suite',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'All 11 executive AI generators imported from TMG Business Consulting—test any tool live or open full cloud access.',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 820 ? 2 : 1;
                      final cardWidth = cols == 2 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: _allElevenAiTools.map((tool) {
                          final priceLabel = isGlobal ? tool.priceGlobal : tool.priceUgx;
                          return SizedBox(
                            width: cardWidth,
                            child: Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F1E36),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD4AF37).withValues(alpha: 0.18),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          tool.badge,
                                          style: const TextStyle(
                                            color: Color(0xFFD4AF37),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        priceLabel,
                                        style: const TextStyle(
                                          color: Colors.greenAccent,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    tool.title,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    tool.description,
                                    style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                                  ),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TmgColors.statusGreen,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 11),
                                      ),
                                      onPressed: () => _openInteractiveAiTool(tool),
                                      icon: const Icon(Icons.auto_awesome, size: 16),
                                      label: const Text('Launch AI Generator', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
                if (_activeTab == 'website-builder') ...[
                  const Text(
                    'TMG Instant Website Builder',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Preview industry templates and tone palettes from TMG Builder Engine, then publish with custom subdomain or domain.',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _companyCtrl,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            labelText: 'Your Business Name',
                            labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
                            filled: true,
                            fillColor: const Color(0xFF0F1E36),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      DropdownButton<String>(
                        dropdownColor: const Color(0xFF0F1E36),
                        value: _selectedIndustry,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        items: _industryTemplates.keys
                            .map((ind) => DropdownMenuItem(value: ind, child: Text(ind)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedIndustry = v);
                        },
                      ),
                      DropdownButton<String>(
                        dropdownColor: const Color(0xFF0F1E36),
                        value: _selectedTone,
                        style: const TextStyle(color: Color(0xFFD4AF37), fontWeight: FontWeight.bold),
                        items: _toneColors.keys
                            .map((t) => DropdownMenuItem(value: t, child: Text('Tone: $t')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedTone = v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Builder(
                    builder: (_) {
                      final tpl = _industryTemplates[_selectedIndustry]!;
                      final bg = _toneColors[_selectedTone]!;
                      final company = _companyCtrl.text.trim().isEmpty ? 'Your Company' : _companyCtrl.text.trim();
                      final cards = (tpl['cards'] as List);
                      final stats = (tpl['stats'] as List);
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LIVE TEMPLATE PREVIEW • $company ($_selectedIndustry)',
                              style: const TextStyle(color: Color(0xFFD4AF37), fontWeight: FontWeight.w800, fontSize: 11),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              tpl['title'] as String,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tpl['subtitle'] as String,
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: cards
                                  .map((c) => Chip(
                                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                                        label: Text(c, style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                                      ))
                                  .toList(),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Key Metrics: ${stats.join("  •  ")}',
                              style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD4AF37),
                                foregroundColor: const Color(0xFF0A192F),
                              ),
                              onPressed: () => _launchOrderOrPortal(
                                'Website Build: $company ($_selectedIndustry • $_selectedTone)',
                                isGlobal ? '\$99 Launch Package' : '350,000 UGX Launch Package',
                                targetUrl: '$_portalBase/sites',
                              ),
                              icon: const Icon(Icons.rocket_launch, size: 17),
                              label: const Text('Launch This Website Now', style: TextStyle(fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                if (_activeTab == 'shop') ...[
                  const Text(
                    'TMG Digital Store & Executive Plans',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'AI Suite subscriptions (Starter / Pro / Business) plus Power BI dashboards, Excel models, and Global Company Formation.',
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                  const SizedBox(height: 18),
                  _buildGrid([
                    _ItemCardData(
                      title: 'AI Tools — Starter Plan',
                      badge: 'STARTER',
                      price: isGlobal ? '\$27 / mo (QAR 99)' : '95,000 UGX / mo',
                      description: 'Essential AI tools access: Basic CV Builder, Business Assistant, and email support.',
                      cta: 'Subscribe Starter',
                    ),
                    _ItemCardData(
                      title: 'AI Tools — Pro Plan (All 11 Tools)',
                      badge: 'MOST POPULAR',
                      price: isGlobal ? '\$82 / mo (QAR 299)' : '290,000 UGX / mo',
                      description: 'Full access to all 11 AI tools: Business Plan, CV, Contracts, Document Review, Risk & SOP.',
                      cta: 'Get Pro Access',
                    ),
                    _ItemCardData(
                      title: 'AI Tools + Human Expert Business Plan',
                      badge: 'ENTERPRISE',
                      price: isGlobal ? '\$274 / mo (QAR 999)' : '950,000 UGX / mo',
                      description: 'Everything in Pro + human consultant review, SOP/Policy pack & 1-on-1 strategy session.',
                      cta: 'Get Business Plan',
                    ),
                    _ItemCardData(
                      title: 'Power BI Executive Dashboard & Excel Kit',
                      badge: 'DIGITAL STORE',
                      price: isGlobal ? '\$49 one-time' : '180,000 UGX',
                      description: 'Plug-and-play Power BI (.pbix) & automated Excel financial/payroll templates.',
                      cta: 'Buy Digital Kit',
                    ),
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
        backgroundColor: selected ? const Color(0xFFD4AF37) : const Color(0xFF10233F),
        foregroundColor: selected ? const Color(0xFF0A192F) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? Colors.white : Colors.white24),
        ),
      ),
      onPressed: () => setState(() => _activeTab = key),
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5)),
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
          children: items
              .map(
                (item) => SizedBox(
                  width: cardWidth,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1E36),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD4AF37).withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.badge,
                                style: const TextStyle(
                                  color: Color(0xFFD4AF37),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            Text(
                              item.price,
                              style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w900, fontSize: 13.5),
                            ),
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
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.statusGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            onPressed: () => _launchOrderOrPortal(item.title, item.price),
                            icon: const Icon(Icons.arrow_forward, size: 16),
                            label: Text(item.cta, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _AiToolSpec {
  final String slug;
  final String title;
  final String badge;
  final String priceGlobal;
  final String priceUgx;
  final String promptHint;
  final String description;
  const _AiToolSpec({
    required this.slug,
    required this.title,
    required this.badge,
    required this.priceGlobal,
    required this.priceUgx,
    required this.promptHint,
    required this.description,
  });
}

class _ItemCardData {
  final String title;
  final String badge;
  final String price;
  final String description;
  final String cta;
  const _ItemCardData({
    required this.title,
    required this.badge,
    required this.price,
    required this.description,
    required this.cta,
  });
}
