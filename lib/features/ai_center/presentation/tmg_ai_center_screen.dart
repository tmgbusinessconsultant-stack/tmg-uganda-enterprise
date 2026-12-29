// F9 family: docs/families/F9.md
import 'package:flutter/material.dart';

import '../../../core/localization/language_governance_engine.dart';

import '../../../core/config/market_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/analytics/tmg_ai_tools_engine.dart';
import '../../../services/offline/tmg_store.dart';
import '../../platform_v2/services/tmg_platform_v2_service.dart';
import '../domain/document_permissions.dart';
import '../services/document_repository.dart';
import '../services/global_template_library.dart';
import '../services/knowledge_base_service.dart';
import 'widgets/audit_tab.dart';
import 'widgets/document_editor_sheet.dart';
import 'widgets/generator_tab.dart';
import '../../ai_marketing_studio/adapters/enterprise_marketing_workspace_adapter.dart';
import '../../ai_marketing_studio/presentation/widgets/marketing_studio_tab.dart';
import 'widgets/vault_tab.dart';

import '../../../widgets/tmg_messenger.dart';

class TmgAiCenterScreen extends StatefulWidget {
  final TmgStore store;
  const TmgAiCenterScreen({super.key, required this.store});

  @override
  State<TmgAiCenterScreen> createState() => _TmgAiCenterScreenState();
}

class _TmgAiCenterScreenState extends State<TmgAiCenterScreen> {
  final _repo = DocumentRepository.instance;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _quickPromptCtrl = TextEditingController();
  int _activeTab = 0;
  String _drawerSearch = '';
  bool _quickGenerating = false;

  @override
  void initState() {
    super.initState();
    _repo.ensureHydrated();
    final user = TmgUserContext.fromStore(widget.store);
    if (!user.hasPermission(DocumentPermission.createDocuments)) {
      _activeTab = 1;
    }
  }

  @override
  void dispose() {
    _quickPromptCtrl.dispose();
    super.dispose();
  }

  MarketConfig get _market => widget.store.isGlobalMarket
      ? MarketConfig.globalConfig
      : MarketConfig.ugandaConfig;

  Future<void> _submitQuickAiComposer(TmgUserContext user) async {
    final prompt = _quickPromptCtrl.text.trim();
    if (prompt.isEmpty || _quickGenerating) return;

    final v2 = TmgPlatformV2Service.instance;
    final quotaErr =
        v2.checkAiGenerationQuota() ?? v2.checkDocumentCreationQuota();
    if (quotaErr != null) {
      TmgMessenger.error(context, quotaErr);
      return;
    }

    setState(() => _quickGenerating = true);
    try {
      final locale = GlobalTemplateLibrary.resolveLocaleFromStore(widget.store);
      final tool = TmgAiToolsEngine.allNineTools.first;
      final generated = await TmgAiToolsEngine.generate(
        slug: tool.slug,
        userInput:
            '$prompt (Currency: ${locale.currencyCode}, Tax: ${locale.taxLabel}, Locale: ${locale.localeCode})',
        marketConfig: _market,
        geminiApiKey: widget.store.geminiApiKey,
      );
      final title = prompt.length > 44
          ? '${prompt.substring(0, 44)}...'
          : prompt;
      final res = _repo.createDocument(
        user: user,
        title: '$title \u2022 ${widget.store.activeBusiness.bossName}',
        category: 'Executive',
        documentType: 'AI Instant Draft',
        localeSettings: locale,
        description: 'Drafted via TMG AI Quick Composer',
        contentPlainText: generated.output,
        tags: const ['AI Instant', 'Executive'],
        autoApprove: user.hasPermission(DocumentPermission.approveDocuments),
      );
      if (!mounted) return;
      if (res.document != null) {
        v2.recordAiGenerated();
        v2.recordDocumentCreated();
        _quickPromptCtrl.clear();
        setState(() => _activeTab = 1);
        showEnterpriseDocumentSheet(
          context: context,
          user: user,
          document: res.document!,
          market: _market,
          store: widget.store,
        );
      }
    } finally {
      if (mounted) setState(() => _quickGenerating = false);
    }
  }

  Widget _buildMetaStyleDrawer(
    TmgUserContext user,
    bool canCreate,
    bool canAudit,
  ) {
    final recentDocs = KnowledgeBaseService.instance.searchDocuments(
      user,
      query: _drawerSearch,
    );
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search documents & history...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  filled: true,
                  fillColor: TmgColors.bgLight,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _drawerSearch = v),
              ),
            ),
            if (canCreate)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.edit_square,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text(
                  'New AI Document',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _activeTab = 0);
                },
              ),
            ListTile(
              dense: true,
              leading: const Icon(
                Icons.folder_copy_outlined,
                color: TmgColors.primaryNavy,
              ),
              title: Text(canCreate ? 'Document Vault' : 'Assigned Docs'),
              onTap: () {
                Navigator.pop(context);
                setState(() => _activeTab = 1);
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(
                Icons.menu_book_outlined,
                color: TmgColors.primaryNavy,
              ),
              title: const Text('Knowledge Base'),
              onTap: () {
                Navigator.pop(context);
                setState(() => _activeTab = 2);
              },
            ),
            if (canCreate)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.storefront_outlined,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text('Global Template Store'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _activeTab = 4);
                },
              ),
            if (canAudit)
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.history,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text('Audit Trail'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _activeTab = 3);
                },
              ),
            const Divider(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                'RECENT DOCUMENTS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: TmgColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: recentDocs.isEmpty
                  ? const Center(
                      child: Text(
                        'No documents yet',
                        style: TextStyle(
                          fontSize: 12,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: recentDocs.length,
                      itemBuilder: (_, i) {
                        final d = recentDocs[i];
                        return ListTile(
                          dense: true,
                          title: Text(
                            d.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${d.category} \u2022 ${d.version}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            showEnterpriseDocumentSheet(
                              context: context,
                              user: user,
                              document: d,
                              market: _market,
                              store: widget.store,
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = TmgUserContext.fromStore(widget.store);
    final canCreate = user.hasPermission(DocumentPermission.createDocuments);
    final canAudit = user.hasPermission(DocumentPermission.globalSearch);

    return ListenableBuilder(
      listenable: _repo,
      builder: (context, child) {
        return Scaffold(
          key: _scaffoldKey,
          drawer: _buildMetaStyleDrawer(user, canCreate, canAudit),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Document History & Menu',
                          icon: const Icon(
                            Icons.menu,
                            color: TmgColors.primaryNavy,
                          ),
                          onPressed: () =>
                              _scaffoldKey.currentState?.openDrawer(),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                canCreate
                                    ? 'TMG AI & DOCUMENT STUDIO'
                                    : 'MY DOCUMENTS & KNOWLEDGE BASE',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              Text(
                                '${widget.store.activeBusiness.bossName} \u2022 ${user.roleCode}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          TmgColors.transparent,
                          TmgColors.textPrimary,
                          TmgColors.textPrimary,
                          TmgColors.transparent,
                        ],
                        stops: [0.0, 0.02, 0.98, 1.0],
                      ).createShader(bounds),
                      blendMode: BlendMode.dstIn,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (canCreate) ...[
                              ChoiceChip(
                                selectedColor: TmgColors.primaryNavy,
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  'AI Studio',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _activeTab == 0
                                        ? TmgColors.onBrand
                                        : TmgColors.primaryNavy,
                                  ),
                                ),
                                selected: _activeTab == 0,
                                onSelected: (sel) =>
                                    setState(() => _activeTab = 0),
                              ),
                              const SizedBox(width: 6),
                              ChoiceChip(
                                selectedColor: TmgColors.primaryNavy,
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  'Marketing Studio',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _activeTab == 5
                                        ? TmgColors.onBrand
                                        : TmgColors.primaryNavy,
                                  ),
                                ),
                                selected: _activeTab == 5,
                                onSelected: (sel) =>
                                    setState(() => _activeTab = 5),
                              ),
                              const SizedBox(width: 6),
                            ],
                            ChoiceChip(
                              selectedColor: TmgColors.primaryNavy,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                canCreate ? 'Vault' : 'Assigned Docs',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _activeTab == 1
                                      ? TmgColors.onBrand
                                      : TmgColors.primaryNavy,
                                ),
                              ),
                              selected: _activeTab == 1,
                              onSelected: (sel) =>
                                  setState(() => _activeTab = 1),
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              selectedColor: TmgColors.primaryNavy,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                'Knowledge',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _activeTab == 2
                                      ? TmgColors.onBrand
                                      : TmgColors.primaryNavy,
                                ),
                              ),
                              selected: _activeTab == 2,
                              onSelected: (sel) =>
                                  setState(() => _activeTab = 2),
                            ),

                            if (canAudit) ...[
                              const SizedBox(width: 6),
                              ChoiceChip(
                                selectedColor: TmgColors.primaryNavy,
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  'Audit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _activeTab == 3
                                        ? TmgColors.onBrand
                                        : TmgColors.primaryNavy,
                                  ),
                                ),
                                selected: _activeTab == 3,
                                onSelected: (sel) =>
                                    setState(() => _activeTab = 3),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_activeTab == 0 && canCreate)
                      AiGeneratorTab(
                        store: widget.store,
                        user: user,
                        market: _market,
                        onDocumentCreated: () => setState(() => _activeTab = 1),
                      )
                    else if (_activeTab == 1)
                      DocumentVaultTab(
                        user: user,
                        market: _market,
                        knowledgeBaseOnly: false,
                      )
                    else if (_activeTab == 2)
                      DocumentVaultTab(
                        user: user,
                        market: _market,
                        knowledgeBaseOnly: true,
                      )
                    else if (_activeTab == 5 && canCreate)
                      MarketingStudioTab(
                        workspace: EnterpriseMarketingWorkspaceAdapter(
                          store: widget.store,
                          user: user,
                        ),
                        market: _market,
                        language: SupportedLanguage.fromCode(
                          widget.store.preferredLanguageCode,
                        ),
                      )
                    else
                      DocumentAuditTab(user: user),
                  ],
                ),
              ),
              if (canCreate)
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  decoration: BoxDecoration(
                    color: TmgColors.onBrand,
                    border: Border(top: BorderSide(color: TmgColors.border)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Browse Templates',
                        icon: const Icon(
                          Icons.add_circle_outline,
                          color: TmgColors.primaryNavy,
                        ),
                        onPressed: () => setState(() => _activeTab = 4),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _quickPromptCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (val) => _submitQuickAiComposer(user),
                          decoration: InputDecoration(
                            hintText: 'Ask TMG AI to draft any document...',
                            filled: true,
                            fillColor: TmgColors.bgLight,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide.none,
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: TmgColors.primaryNavy,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            _quickGenerating
                                ? Icons.hourglass_top
                                : Icons.arrow_upward,
                            size: 20,
                            color: TmgColors.onBrand,
                          ),
                          onPressed: _quickGenerating
                              ? null
                              : () => _submitQuickAiComposer(user),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
