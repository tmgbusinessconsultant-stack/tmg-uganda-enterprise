// F9 family: docs/families/F9.md
import '../../models/ai_history_item.dart';
import '../../core/localization/language_governance_engine.dart';
import '../../widgets/tmg_universal_document_editor.dart';

import 'package:flutter/material.dart';

import '../../core/config/market_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/analytics/tmg_ai_tools_engine.dart';
import '../../services/history/ai_document_history_service.dart';
import '../../widgets/tmg_brand_logo.dart';
import '../vault/tmg_document_vault_screen.dart';

class TmgEcosystemHubScreen extends StatefulWidget {
  final String initialSection; // 'tools', 'workspace', or 'shop'
  final MarketConfig marketConfig;
  final SupportedLanguage language;
  final VoidCallback onBackToGate;

  const TmgEcosystemHubScreen({
    super.key,
    this.initialSection = 'workspace',
    this.marketConfig = MarketConfig.globalConfig,
    required this.onBackToGate,
    this.language = SupportedLanguage.english,
  });

  @override
  State<TmgEcosystemHubScreen> createState() => _TmgEcosystemHubScreenState();
}

class _TmgEcosystemHubScreenState extends State<TmgEcosystemHubScreen> {
  String _selectedCategory = 'MOST_USED';
  String _toolSearch = '';
  _AiToolSpec? _focusedTool;
  AiHistoryItem? _focusedGeneratedDoc;
  late String _activeTab =
      (widget.initialSection == 'tools' || widget.initialSection == 'shop')
      ? 'create'
      : widget.initialSection;

  static const List<_AiToolSpec> _allElevenAiTools = [
    _AiToolSpec(
      slug: 'business-plan',
      title: 'AI Business Plan Generator',
      badge: 'MOST POPULAR',
      priceGlobalAmount: 27,
      priceUgxAmount: 35000,
      promptHint:
          'Describe your business idea, target market, and funding goal...',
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
      promptHint:
          'Enter client name, scope of work, timeline, and deliverables...',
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
      promptHint:
          'Describe your industry, project, or operational risk area...',
      description: 'Risk register matrix with severity scoring, mitigation controls, and owner action plans.',
    ),
    _AiToolSpec(
      slug: 'document-review',
      title: 'AI Document Review Pro',
      badge: 'AUDIT AI',
      priceGlobalAmount: 82,
      priceUgxAmount: 35000,
      promptHint:
          'Paste key clauses or document summary to audit for gaps & risks...',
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

  void _openInteractiveAiTool(_AiToolSpec tool) {
    setState(() {
      _focusedTool = tool;
      _focusedGeneratedDoc = null;
      _activeTab = 'create';
    });
  }

  String _categoryForSlug(String slug) {
    if (slug.contains('business-plan') ||
        slug.contains('productivity') ||
        slug.contains('assistant')) {
      return 'Start & Plan';
    }
    if (slug.contains('cv') || slug.contains('cover-letter')) {
      return 'Career & Personal';
    }
    if (slug.contains('contract') ||
        slug.contains('policy') ||
        slug.contains('risk') ||
        slug.contains('review')) {
      return 'Legal & Compliance';
    }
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
          final result = await TmgAiToolsEngine.generate(
            slug: tool.slug,
            userInput: prompt,
            marketConfig: widget.marketConfig,
          );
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
                  onPressed: () => setState(() {
                    _focusedTool = null;
                    _focusedGeneratedDoc = null;
                  }),
                  icon: const Icon(Icons.arrow_back, color: TmgColors.onBrand),
                  label: const Text(
                    'Back to Use Tools',
                    style: TextStyle(
                      color: TmgColors.onBrand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() {
                    _focusedTool = null;
                    _focusedGeneratedDoc = null;
                    _activeTab = 'vault';
                  }),
                  icon: const Icon(
                    Icons.folder_special,
                    color: TmgColors.executiveGold,
                  ),
                  label: const Text(
                    'Vault',
                    style: TextStyle(
                      color: TmgColors.executiveGold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_focusedGeneratedDoc != null)
              TmgUniversalDocumentEditor(
                document: _focusedGeneratedDoc!,
                marketConfig: widget.marketConfig,
                onDocumentUpdated: (u) =>
                    setState(() => _focusedGeneratedDoc = u),
                onDeleted: () => setState(() {
                  _focusedGeneratedDoc = null;
                  _focusedTool = null;
                  _activeTab = 'vault';
                }),
              )
            else
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1E36),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: TmgColors.executiveGold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'FOCUS MODE \u2022 ${_categoryForSlug(tool.slug).toUpperCase()}',
                          style: const TextStyle(
                            color: TmgColors.executiveGold,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tool.title,
                          style: const TextStyle(
                            color: TmgColors.onBrand,
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tool.description,
                          style: const TextStyle(
                            color: TmgColors.onBrandMuted,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: inputCtrl,
                          maxLines: 5,
                          style: const TextStyle(color: TmgColors.onBrand),
                          decoration: InputDecoration(
                            hintText: tool.promptHint,
                            hintStyle: const TextStyle(
                              color: TmgColors.onBrand54,
                              fontSize: 13,
                            ),
                            filled: true,
                            fillColor: const Color(0xFF071120),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.executiveGreen,
                            foregroundColor: TmgColors.onBrand,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: isGenerating ? null : runTool,
                          icon: const Icon(Icons.auto_awesome, size: 20),
                          label: Text(
                            isGenerating
                                ? 'Generating & Archiving Draft...'
                                : 'Generate & Open in Editor',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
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
    final grouped = <String, List<_AiToolSpec>>{
      'Start & Plan': [],
      'Legal & Compliance': [],
      'Growth & Operations': [],
      'Career & Personal': [],
    };
    for (final t in _allElevenAiTools) {
      grouped[_categoryForSlug(t.slug)]!.add(t);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF071120),
      appBar: AppBar(
        backgroundColor: TmgColors.deepNavy,
        foregroundColor: TmgColors.onBrand,
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: TmgBrandLogo(
            size: 34,
            variant: TmgBrandVariant.consultingDark,
            subtitle:
                'Executive Workspace \u2022 Universal Editor \u2022 Vault',
            wordmarkFontSize: 13.5,
          ),
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: TmgColors.executiveGold,
            ),
            onPressed: widget.onBackToGate,
            icon: const Icon(Icons.apps, size: 16),
            label: Text(
              MediaQuery.of(context).size.width < 420
                  ? 'Switch'
                  : 'Switch App / Market',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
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
                    _tabButton(
                      'create',
                      'Use Tools',
                      Icons.auto_awesome,
                      isPrimaryCta: true,
                    ),
                    _tabButton(
                      'workspace',
                      'My Workplace',
                      Icons.dashboard_customize,
                    ),
                    _tabButton('vault', 'Vault', Icons.folder_special),
                  ],
                ),
                const SizedBox(height: 24),
                if (_activeTab == 'workspace') ...[
                  const Text(
                    'TMG Executive Workspace',
                    style: TextStyle(
                      color: TmgColors.onBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'One calm command center: create executive documents, edit drafts in your Vault, publish to the Marketplace, or access Power BI kits.',
                    style: TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 840 ? 2 : 1;
                      final cardW = cols == 2
                          ? (constraints.maxWidth - 16) / 2
                          : constraints.maxWidth;
                      final doors = [
                        (
                          '1. Use Tools',
                          'Generate & edit Bank-Ready Business Plans, Contracts, SOPs, Proposals & CVs in focus mode.',
                          Icons.auto_awesome,
                          'create',
                        ),
                        (
                          '2. Vault',
                          'Open, edit, rename, duplicate, and export all saved Draft & Final documents to PDF or DOCX.',
                          Icons.folder_special,
                          'vault',
                        ),
                      ];
                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: doors
                            .map(
                              (d) => InkWell(
                                onTap: () => setState(() {
                                  _focusedTool = null;
                                  _activeTab = d.$4;
                                }),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  width: cardW,
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F1E36),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: TmgColors.onBrand54,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        d.$3,
                                        color: TmgColors.positive,
                                        size: 28,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        d.$1,
                                        style: const TextStyle(
                                          color: TmgColors.onBrand,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 20,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        d.$2,
                                        style: const TextStyle(
                                          color: TmgColors.onBrandMuted,
                                          fontSize: 13,
                                          height: 1.45,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'Open Workspace \u2192',
                                        style: TextStyle(
                                          color: TmgColors.executiveGold,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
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
                  ),
                ],
                if (_activeTab == 'create') ...[
                  if (_focusedTool != null)
                    _buildFocusToolWorkspace(_focusedTool!)
                  else ...[
                    const Text(
                      'TMG AI Business Tools Suite',
                      style: TextStyle(
                        color: TmgColors.onBrand,
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Select a category or search below. Every generated document opens immediately in the Universal Editor and saves to your Vault.',
                      style: TextStyle(
                        color: TmgColors.onBrandMuted,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      onChanged: (v) => setState(() => _toolSearch = v),
                      style: const TextStyle(color: TmgColors.onBrand),
                      decoration: InputDecoration(
                        hintText: 'Search 11 executive generators...',
                        hintStyle: const TextStyle(color: TmgColors.onBrand54),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: TmgColors.onBrandMuted,
                        ),
                        filled: true,
                        fillColor: const Color(0xFF0F1E36),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                            label: Text(
                              cat == 'MOST_USED'
                                  ? 'Most Used (6)'
                                  : (cat == 'ALL' ? 'All Tools (11)' : cat),
                              style: TextStyle(
                                color: _selectedCategory == cat
                                    ? TmgColors.onBrand
                                    : TmgColors.onBrandMuted,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedCategory = cat),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_toolSearch.trim().isEmpty &&
                        _selectedCategory == 'MOST_USED') ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10, top: 6),
                        child: Text(
                          'MOST USED QUICK-LAUNCH TOOLS (TOP 6)',
                          style: TextStyle(
                            color: TmgColors.executiveGold,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 840 ? 2 : 1;
                          final cardWidth = cols == 2
                              ? (constraints.maxWidth - 16) / 2
                              : constraints.maxWidth;
                          final topSix = _allElevenAiTools.take(6).toList();
                          return Wrap(
                            spacing: 16,
                            runSpacing: 16,
                            children: topSix.map((tool) {
                              return SizedBox(
                                width: cardWidth,
                                child: Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F1E36),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: TmgColors.onBrand54,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            tool.badge,
                                            style: const TextStyle(
                                              color: Color(0xFFD4AF37),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 11,
                                            ),
                                          ),
                                          const Text(
                                            'INCLUDED',
                                            style: TextStyle(
                                              color: TmgColors.positive,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        tool.title,
                                        style: const TextStyle(
                                          color: TmgColors.onBrand,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        tool.description,
                                        style: const TextStyle(
                                          color: TmgColors.onBrandMuted,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                TmgColors.executiveGreen,
                                            foregroundColor: TmgColors.onBrand,
                                          ),
                                          onPressed: () =>
                                              _openInteractiveAiTool(tool),
                                          icon: const Icon(
                                            Icons.auto_awesome,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Launch AI Generator',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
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
                    ] else
                      for (final entry in grouped.entries)
                        if (_toolSearch.trim().isNotEmpty ||
                            _selectedCategory == 'ALL' ||
                            _selectedCategory == entry.key) ...[
                          Builder(
                            builder: (_) {
                              final q = _toolSearch.trim().toLowerCase();
                              final tools = entry.value
                                  .where(
                                    (t) =>
                                        q.isEmpty ||
                                        t.title.toLowerCase().contains(q) ||
                                        t.description.toLowerCase().contains(q),
                                  )
                                  .toList();
                              if (tools.isEmpty) return const SizedBox.shrink();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: 10,
                                      top: 6,
                                    ),
                                    child: Text(
                                      entry.key.toUpperCase(),
                                      style: const TextStyle(
                                        color: TmgColors.executiveGold,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final cols = constraints.maxWidth >= 840
                                          ? 2
                                          : 1;
                                      final cardWidth = cols == 2
                                          ? (constraints.maxWidth - 16) / 2
                                          : constraints.maxWidth;
                                      return Wrap(
                                        spacing: 16,
                                        runSpacing: 16,
                                        children: tools.map((tool) {
                                          const priceLabel = 'INCLUDED';
                                          return SizedBox(
                                            width: cardWidth,
                                            child: Container(
                                              padding: const EdgeInsets.all(18),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0F1E36),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: TmgColors.onBrand54,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text(
                                                        tool.badge,
                                                        style: const TextStyle(
                                                          color: Color(
                                                            0xFFD4AF37,
                                                          ),
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                      Text(
                                                        priceLabel,
                                                        style: const TextStyle(
                                                          color: TmgColors
                                                              .positive,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Text(
                                                    tool.title,
                                                    style: const TextStyle(
                                                      color: TmgColors.onBrand,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    tool.description,
                                                    style: const TextStyle(
                                                      color: TmgColors
                                                          .onBrandMuted,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 14),
                                                  SizedBox(
                                                    width: double.infinity,
                                                    child: ElevatedButton.icon(
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            TmgColors
                                                                .executiveGreen,
                                                        foregroundColor:
                                                            TmgColors.onBrand,
                                                      ),
                                                      onPressed: () =>
                                                          _openInteractiveAiTool(
                                                            tool,
                                                          ),
                                                      icon: const Icon(
                                                        Icons.auto_awesome,
                                                        size: 16,
                                                      ),
                                                      label: const Text(
                                                        'Launch AI Generator',
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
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
                                  const SizedBox(height: 16),
                                ],
                              );
                            },
                          ),
                        ],
                  ],
                ],
                if (_activeTab == 'vault') ...[
                  TmgDocumentVaultScreen(
                    marketConfig: widget.marketConfig,
                    language: widget.language,
                    embedded: true,
                    onOpenTools: () => setState(() => _activeTab = 'create'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabButton(
    String key,
    String label,
    IconData icon, {
    bool isPrimaryCta = false,
  }) {
    final selected = _activeTab == key;
    final bgColor = isPrimaryCta
        ? (selected ? const Color(0xFF16A34A) : const Color(0xFF15803D))
        : (selected ? const Color(0xFFD4AF37) : const Color(0xFF10233F));
    final fgColor = isPrimaryCta
        ? TmgColors.onBrand
        : (selected ? const Color(0xFF0A192F) : TmgColors.onBrand);
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        padding: EdgeInsets.symmetric(
          horizontal: isPrimaryCta ? 20 : 16,
          vertical: 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isPrimaryCta
                ? TmgColors.positive
                : (selected ? TmgColors.onBrand : TmgColors.onBrand54),
            width: isPrimaryCta ? 1.5 : 1,
          ),
        ),
      ),
      onPressed: () => setState(() => _activeTab = key),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      ),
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
