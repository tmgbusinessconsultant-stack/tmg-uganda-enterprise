import '../../models/ai_history_item.dart';
import '../../widgets/tmg_universal_document_editor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/analytics/tmg_ai_tools_engine.dart';
import '../../services/history/ai_document_history_service.dart';
import '../../widgets/tmg_brand_logo.dart';
import '../vault/tmg_document_vault_screen.dart';

class TmgEcosystemHubScreen extends StatefulWidget {
  final String initialSection; // 'tools', 'website-builder', or 'shop'
  final MarketConfig marketConfig;
  final VoidCallback onBackToGate;

  const TmgEcosystemHubScreen({
    super.key,
    this.initialSection = 'workspace',
    this.marketConfig = MarketConfig.globalConfig,
    required this.onBackToGate,
  });

  @override
  State<TmgEcosystemHubScreen> createState() => _TmgEcosystemHubScreenState();
}

class _TmgEcosystemHubScreenState extends State<TmgEcosystemHubScreen> {
  String _selectedCategory = 'MOST_USED';
  String _toolSearch = '';
  _AiToolSpec? _focusedTool;
  AiHistoryItem? _focusedGeneratedDoc;
  late String _activeTab = widget.initialSection == 'tools' ? 'create' : widget.initialSection;
  String _selectedIndustry = 'Corporate Consulting';
  String _selectedTone = 'Professional';
  final TextEditingController _companyCtrl = TextEditingController(text: 'Acme Enterprises');
  final TextEditingController _customDomainCtrl = TextEditingController();
  bool _useCustomDomain = false;

  static const String _portalHost = 'portal.tmgbusinessconsulting.com';

  String get _siteSlug {
    final raw = _companyCtrl.text.trim().toLowerCase();
    final cleaned = raw.replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    return cleaned.isEmpty ? 'my-business' : cleaned;
  }

  String get _liveSiteUrl {
    if (_useCustomDomain && _customDomainCtrl.text.trim().isNotEmpty) {
      final host = _customDomainCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'^https?://'), '');
      return Uri.https(host, '/').toString();
    }
    return Uri.https(_portalHost, '/s/$_siteSlug').toString();
  }

  static const List<_AiToolSpec> _allElevenAiTools = [
    _AiToolSpec(
      slug: 'business-plan',
      title: 'AI Business Plan Generator',
      badge: 'MOST POPULAR',
      priceGlobalAmount: 27,
      priceUgxAmount: 35000,
      promptHint: 'Describe your business idea, target market, and funding goal...',
      description: 'Bank-ready executive summary, market analysis, SWOT, and 3-year financial projections.',
    ),
    _AiToolSpec(
      slug: 'cv-builder',
      title: 'Executive CV Builder',
      badge: 'CAREER AI',
      priceGlobalAmount: 27,
      priceUgxAmount: 20000,
      promptHint: 'Enter your target job title, years of experience, and key achievements...',
      description: 'ATS-optimized international CV & executive profile tailored for GCC, US, UK & East Africa.',
    ),
    _AiToolSpec(
      slug: 'cover-letter',
      title: 'Cover Letter Pro',
      badge: 'CAREER AI',
      priceGlobalAmount: 27,
      priceUgxAmount: 15000,
      promptHint: 'Paste the job role, company name, and why you fit...',
      description: 'Persuasive, role-matched executive cover letters generated in seconds.',
    ),
    _AiToolSpec(
      slug: 'business-contracts',
      title: 'AI Business Contracts',
      badge: 'LEGAL OPS',
      priceGlobalAmount: 82,
      priceUgxAmount: 50000,
      promptHint: 'Specify contract type (NDA, Service Agreement, Employment, Partnership)...',
      description: 'Structured commercial agreements, NDAs, and service contracts ready for legal review.',
    ),
    _AiToolSpec(
      slug: 'proposal-packs',
      title: 'Client Proposal Packs',
      badge: 'SALES AI',
      priceGlobalAmount: 82,
      priceUgxAmount: 45000,
      promptHint: 'Enter client name, scope of work, timeline, and deliverables...',
      description: 'High-converting consulting & B2B project proposals with scope, milestones, and pricing.',
    ),
    _AiToolSpec(
      slug: 'sop-builder',
      title: 'SOP & Operations Builder',
      badge: 'OPERATIONS',
      priceGlobalAmount: 82,
      priceUgxAmount: 40000,
      promptHint: 'Enter the department or workflow (POS Closing, Inventory Audit, Onboarding)...',
      description: 'Step-by-step Standard Operating Procedures with checklists and KPI controls.',
    ),
    _AiToolSpec(
      slug: 'policy-generator',
      title: 'Company Policy Generator',
      badge: 'COMPLIANCE',
      priceGlobalAmount: 82,
      priceUgxAmount: 40000,
      promptHint: 'Specify policy needed (HR Handbook, Remote Work, Data Privacy, Refund Policy)...',
      description: 'Compliant internal HR, IT security, and customer-facing corporate policies.',
    ),
    _AiToolSpec(
      slug: 'risk-assessment',
      title: 'Enterprise Risk Assessment',
      badge: 'GOVERNANCE',
      priceGlobalAmount: 82,
      priceUgxAmount: 50000,
      promptHint: 'Describe your industry, project, or operational risk area...',
      description: 'Risk register matrix with severity scoring, mitigation controls, and owner action plans.',
    ),
    _AiToolSpec(
      slug: 'document-review',
      title: 'AI Document Review Pro',
      badge: 'AUDIT AI',
      priceGlobalAmount: 82,
      priceUgxAmount: 35000,
      promptHint: 'Paste key clauses or document summary to audit for gaps & risks...',
      description: 'Flags missing clauses, compliance blind spots, and clarity improvements.',
    ),
    _AiToolSpec(
      slug: 'productivity-planner',
      title: '90-Day Productivity Planner',
      badge: 'EXECUTION',
      priceGlobalAmount: 27,
      priceUgxAmount: 25000,
      promptHint: 'List your top 3 business goals for the next 90 days...',
      description: 'Weekly OKR execution roadmap, delegation plan, and KPI tracking schedule.',
    ),
    _AiToolSpec(
      slug: 'business-assistant',
      title: '24/7 AI Business Assistant',
      badge: 'COPILOT',
      priceGlobalAmount: 27,
      priceUgxAmount: 20000,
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
    _customDomainCtrl.dispose();
    super.dispose();
  }


  void _launchOrderOrPortal(String title, String price, {String? portalPath}) {
    final uri = Uri.https('wa.me', '/97470454450', {
      'text': 'Hello TMG Business Consulting, I would like to order: $title ($price).',
    });
    launchUrl(
      uri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  void _openInteractiveAiTool(_AiToolSpec tool) {
    setState(() {
      _focusedTool = tool;
      _focusedGeneratedDoc = null;
      _activeTab = 'create';
    });
  }

  String _categoryForSlug(String slug) {
    if (slug.contains('business-plan') || slug.contains('productivity') || slug.contains('assistant')) return 'Start & Plan';
    if (slug.contains('cv') || slug.contains('cover-letter')) return 'Career & Personal';
    if (slug.contains('contract') || slug.contains('policy') || slug.contains('risk') || slug.contains('review')) return 'Legal & Compliance';
    return 'Growth & Operations';
  }

  Widget _buildFocusToolWorkspace(_AiToolSpec tool) {
    final inputCtrl = TextEditingController();
    bool isGenerating = false;
    return StatefulBuilder(
      builder: (ctx, setFocusState) {
        Future<void> runTool() async {
          final prompt = inputCtrl.text.trim();
          if (prompt.isEmpty) return;
          setFocusState(() => isGenerating = true);
          final result = await TmgAiToolsEngine.generate(slug: tool.slug, userInput: prompt, marketConfig: widget.marketConfig);
          final saved = await AiDocumentHistoryService.save(
            toolSlug: tool.slug,
            toolTitle: tool.title,
            output: result.output,
            prompt: prompt,
            usedLiveGemini: result.usedLiveGemini,
            currencyCode: widget.marketConfig.currencyCode,
            status: 'DRAFT',
          );
          if (!mounted) return;
          setState(() => _focusedGeneratedDoc = saved);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => setState(() { _focusedTool = null; _focusedGeneratedDoc = null; }),
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  label: const Text('Back to Create Document', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() { _focusedTool = null; _focusedGeneratedDoc = null; _activeTab = 'vault'; }),
                  icon: const Icon(Icons.folder_special, color: TmgColors.executiveGold),
                  label: const Text('My Documents (Vault)', style: TextStyle(color: TmgColors.executiveGold, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_focusedGeneratedDoc != null)
              TmgUniversalDocumentEditor(
                document: _focusedGeneratedDoc!,
                marketConfig: widget.marketConfig,
                onDocumentUpdated: (u) => setState(() => _focusedGeneratedDoc = u),
                onDeleted: () => setState(() { _focusedGeneratedDoc = null; _focusedTool = null; _activeTab = 'vault'; }),
              )
            else
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1E36),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: TmgColors.executiveGold.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('FOCUS MODE • ${_categoryForSlug(tool.slug).toUpperCase()}', style: const TextStyle(color: TmgColors.executiveGold, fontWeight: FontWeight.w800, fontSize: 11)),
                        const SizedBox(height: 6),
                        Text(tool.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
                        const SizedBox(height: 6),
                        Text(tool.description, style: const TextStyle(color: Colors.white70, fontSize: 13.5)),
                        const SizedBox(height: 16),
                        TextField(
                          controller: inputCtrl,
                          maxLines: 5,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: tool.promptHint,
                            hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                            filled: true,
                            fillColor: const Color(0xFF071120),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: isGenerating ? null : runTool,
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: Text(isGenerating ? 'Generating & Archiving Draft...' : 'Generate & Open in Editor', style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<_AiToolSpec>>{'Start & Plan': [], 'Legal & Compliance': [], 'Growth & Operations': [], 'Career & Personal': []};
    for (final t in _allElevenAiTools) { grouped[_categoryForSlug(t.slug)]!.add(t); }

    return Scaffold(
      backgroundColor: const Color(0xFF071120),
      appBar: AppBar(
        backgroundColor: TmgColors.deepNavy,
        foregroundColor: Colors.white,
        title: const TmgBrandLogo(size: 36, variant: TmgBrandVariant.consultingDark, subtitle: 'Executive Workspace • Universal Editor • Vault', wordmarkFontSize: 14),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: TmgColors.executiveGold),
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
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _tabButton('workspace', 'My Workspace (Home)', Icons.dashboard_customize),
                    _tabButton('create', 'Create Document', Icons.auto_awesome),
                    _tabButton('vault', 'My Documents (Vault)', Icons.folder_special),
                    _tabButton('website-builder', 'Website Builder (/website-builder)', Icons.web),
                    _tabButton('shop', 'Digital Store & Plans (/shop)', Icons.storefront),
                  ],
                ),
                const SizedBox(height: 24),
                if (_activeTab == 'workspace') ...[
                  const Text('TMG Executive Workspace', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
                  const SizedBox(height: 6),
                  const Text('One calm command center: create executive documents, edit drafts in your Vault, launch websites, or access Power BI kits.', style: TextStyle(color: Colors.white70, fontSize: 13.5)),
                  const SizedBox(height: 20),
                  LayoutBuilder(builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 760 ? 2 : 1;
                    final cardW = cols == 2 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
                    final doors = [
                      ('1. Create Document', 'Generate & edit Bank-Ready Business Plans, Contracts, SOPs, Proposals & CVs in focus mode.', Icons.auto_awesome, 'create'),
                      ('2. My Documents (Vault)', 'Open, edit, rename, duplicate, and export all saved Draft & Final documents to PDF or DOCX.', Icons.folder_special, 'vault'),
                      ('3. Website & Store', 'Build and publish responsive HTML5 corporate websites with custom domains & free SSL.', Icons.language, 'website-builder'),
                      ('4. Dashboard & Plans', 'Compare executive add-on plans, Power BI dashboards, and automated Excel payroll kits.', Icons.insights, 'shop'),
                    ];
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: doors.map((d) => InkWell(
                        onTap: () => setState(() { _focusedTool = null; _activeTab = d.$4; }),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: cardW,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(color: const Color(0xFF0F1E36), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(d.$3, color: Colors.greenAccent, size: 28),
                            const SizedBox(height: 12),
                            Text(d.$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                            const SizedBox(height: 6),
                            Text(d.$2, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45)),
                            const SizedBox(height: 12),
                            const Text('Open Workspace →', style: TextStyle(color: TmgColors.executiveGold, fontWeight: FontWeight.w800, fontSize: 13)),
                          ]),
                        ),
                      )).toList(),
                    );
                  }),
                ],
                if (_activeTab == 'create') ...[
                  if (_focusedTool != null)
                    _buildFocusToolWorkspace(_focusedTool!)
                  else ...[
                    const Text('TMG AI Business Tools Suite', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
                    const SizedBox(height: 6),
                    const Text('Select a category or search below. Every generated document opens immediately in the Universal Editor and saves to your Vault.', style: TextStyle(color: Colors.white70, fontSize: 13.5)),
                    const SizedBox(height: 14),
                    TextField(
                      onChanged: (v) => setState(() => _toolSearch = v),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search 11 executive generators...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(Icons.search, color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF0F1E36),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cat in ['MOST_USED', 'ALL', ...grouped.keys])
                          ChoiceChip(
                            selected: _selectedCategory == cat,
                            selectedColor: TmgColors.executiveGreen,
                            backgroundColor: const Color(0xFF0F1E36),
                            label: Text(cat == 'MOST_USED' ? 'Most Used (6)' : (cat == 'ALL' ? 'All Tools (11)' : cat), style: TextStyle(color: _selectedCategory == cat ? Colors.white : Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                            onSelected: (_) => setState(() => _selectedCategory = cat),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_toolSearch.trim().isEmpty && _selectedCategory == 'MOST_USED') ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10, top: 6),
                        child: Text('MOST USED QUICK-LAUNCH TOOLS (TOP 6)', style: TextStyle(color: TmgColors.executiveGold, fontWeight: FontWeight.w900, fontSize: 12.5)),
                      ),
                      LayoutBuilder(builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 820 ? 2 : 1;
                        final cardWidth = cols == 2 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
                        final topSix = _allElevenAiTools.take(6).toList();
                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: topSix.map((tool) {
                            return SizedBox(
                              width: cardWidth,
                              child: Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(color: const Color(0xFF0F1E36), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                    Text(tool.badge, style: const TextStyle(color: Color(0xFFD4AF37), fontWeight: FontWeight.w800, fontSize: 10)),
                                    const Text('INCLUDED', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w900, fontSize: 13)),
                                  ]),
                                  const SizedBox(height: 10),
                                  Text(tool.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                  const SizedBox(height: 6),
                                  Text(tool.description, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white),
                                      onPressed: () => _openInteractiveAiTool(tool),
                                      icon: const Icon(Icons.auto_awesome, size: 16),
                                      label: const Text('Launch AI Generator', style: TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                ]),
                              ),
                            );
                          }).toList(),
                        );
                      }),
                    ] else
                    for (final entry in grouped.entries)
                      if (_toolSearch.trim().isNotEmpty || _selectedCategory == 'ALL' || _selectedCategory == entry.key) ...[
                        Builder(builder: (_) {
                          final q = _toolSearch.trim().toLowerCase();
                          final tools = entry.value.where((t) => q.isEmpty || t.title.toLowerCase().contains(q) || t.description.toLowerCase().contains(q)).toList();
                          if (tools.isEmpty) return const SizedBox.shrink();
                          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(padding: const EdgeInsets.only(bottom: 10, top: 6), child: Text(entry.key.toUpperCase(), style: const TextStyle(color: TmgColors.executiveGold, fontWeight: FontWeight.w900, fontSize: 12.5))),
                            LayoutBuilder(builder: (context, constraints) {
                              final cols = constraints.maxWidth >= 820 ? 2 : 1;
                              final cardWidth = cols == 2 ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
                              return Wrap(
                                spacing: 16,
                                runSpacing: 16,
                                children: tools.map((tool) {
                                  const priceLabel = 'INCLUDED';
                                  return SizedBox(
                                    width: cardWidth,
                                    child: Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(color: const Color(0xFF0F1E36), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                          Text(tool.badge, style: const TextStyle(color: Color(0xFFD4AF37), fontWeight: FontWeight.w800, fontSize: 10)),
                                          Text(priceLabel, style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w900, fontSize: 13)),
                                        ]),
                                        const SizedBox(height: 10),
                                        Text(tool.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                        const SizedBox(height: 6),
                                        Text(tool.description, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                                        const SizedBox(height: 14),
                                        SizedBox(
                                          width: double.infinity,
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.executiveGreen, foregroundColor: Colors.white),
                                            onPressed: () => _openInteractiveAiTool(tool),
                                            icon: const Icon(Icons.auto_awesome, size: 16),
                                            label: const Text('Launch AI Generator', style: TextStyle(fontWeight: FontWeight.bold)),
                                          ),
                                        ),
                                      ]),
                                    ),
                                  );
                                }).toList(),
                              );
                            }),
                            const SizedBox(height: 16),
                          ]);
                        }),
                      ],
                  ],
                ],
                if (_activeTab == 'vault') ...[
                  TmgDocumentVaultScreen(marketConfig: widget.marketConfig, embedded: true, onOpenTools: () => setState(() => _activeTab = 'create')),
                ],
                if (_activeTab == 'website-builder') ...[
const Text(
'TMG Website Builder & Hosting Studio',
style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
),
const SizedBox(height: 6),
const Text(
'Generate a complete, responsive HTML5 business website with 5 industry templates, 4 executive palettes & exportable HTML package.',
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
DropdownButton(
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
DropdownButton(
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
final liveUrl = _liveSiteUrl;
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
Container(
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
decoration: BoxDecoration(
color: Colors.black38,
borderRadius: BorderRadius.circular(8),
border: Border.all(color: Colors.white24),
),
child: Row(
children: [
const Icon(Icons.lock, color: Colors.greenAccent, size: 14),
const SizedBox(width: 6),
Expanded(
child: Text(
liveUrl,
overflow: TextOverflow.ellipsis,
style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12),
),
),
IconButton(
tooltip: 'Copy Live Website URL',
padding: EdgeInsets.zero,
constraints: const BoxConstraints(),
icon: const Icon(Icons.copy, color: Colors.white70, size: 15),
onPressed: () {
Clipboard.setData(ClipboardData(text: liveUrl));
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text('Copied website URL: $liveUrl')),
);
},
),
],
),
),
const SizedBox(height: 10),
Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Connect My Own Custom Domain (Optional — Free Subdomain Included)',
                                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Switch.adaptive(
                                  activeTrackColor: const Color(0xFFD4AF37),
                                  value: _useCustomDomain,
                                  onChanged: (v) => setState(() => _useCustomDomain = v),
                                ),
                              ],
                            ),
if (_useCustomDomain) ...[
TextField(
controller: _customDomainCtrl,
onChanged: (_) => setState(() {}),
style: const TextStyle(color: Colors.white, fontSize: 12.5),
decoration: InputDecoration(
hintText: 'e.g. yourcompany.com (Add CNAME -> $_portalHost)',
hintStyle: const TextStyle(color: Colors.white54, fontSize: 11.5),
filled: true,
fillColor: Colors.black26,
isDense: true,
border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
),
),
const SizedBox(height: 10),
],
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
'Website Build: $company ($liveUrl • $_selectedIndustry • $_selectedTone)',
'${widget.marketConfig.formatPrice(widget.marketConfig.isGlobal ? 99 : 350000)} Launch Package (Free SSL & Subdomain)',
portalPath: '/sites',
),
icon: const Icon(Icons.rocket_launch, size: 17),
label: const Text('Publish Live (*.tmg.africa)', style: TextStyle(fontWeight: FontWeight.w900)),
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
'AI Tools & Consulting Add-On Packs (separate from core POS plans) plus Power BI & Excel kits.',
style: TextStyle(color: Colors.white70, fontSize: 13.5),
),
const SizedBox(height: 18),
_buildGrid([
_ItemCardData(
title: 'AI Tools — Starter Plan',
badge: 'STARTER',
price: '${widget.marketConfig.formatPrice(widget.marketConfig.isGlobal ? 27 : 95000)} / mo',
description: 'Essential AI tools access: Basic CV Builder, Business Assistant, and email support.',
cta: 'Subscribe Starter',
),
_ItemCardData(
title: 'AI Tools — Pro Plan (All 11 Tools)',
badge: 'MOST POPULAR',
price: '${widget.marketConfig.formatPrice(widget.marketConfig.isGlobal ? 82 : 290000)} / mo',
description: 'Full access to all 11 AI tools: Business Plan, CV, Contracts, Document Review, Risk & SOP.',
cta: 'Get Pro Access',
),
_ItemCardData(
title: 'AI Tools + Human Expert Business Plan',
badge: 'ENTERPRISE',
price: '${widget.marketConfig.formatPrice(widget.marketConfig.isGlobal ? 274 : 950000)} / mo',
description: 'Everything in Pro + human consultant review, SOP/Policy pack & 1-on-1 strategy session.',
cta: 'Get Business Plan',
),
_ItemCardData(
title: 'Power BI Executive Dashboard & Excel Kit',
badge: 'DIGITAL STORE',
price: '${widget.marketConfig.formatPrice(widget.marketConfig.isGlobal ? 49 : 180000)} one-time',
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
final double priceGlobalAmount;
  final double priceUgxAmount;
final String promptHint;
final String description;
const _AiToolSpec({
required this.slug,
required this.title,
required this.badge,
required this.priceGlobalAmount,
    required this.priceUgxAmount,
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




























