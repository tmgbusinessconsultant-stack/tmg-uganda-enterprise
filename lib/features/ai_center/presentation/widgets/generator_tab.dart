// F2 family: docs/families/F2.md
import 'package:flutter/material.dart';

import '../../../../core/config/market_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/analytics/tmg_ai_tools_engine.dart';
import '../../../../services/document_standards/enterprise_document_formatter.dart';
import '../../../../services/offline/tmg_store.dart';
import '../../../platform_v2/presentation/subscription_upgrade_dialog.dart';
import '../../../platform_v2/services/tmg_platform_v2_service.dart';
import '../../domain/document_permissions.dart';
import '../../domain/enterprise_document.dart';
import '../../services/document_repository.dart';
import '../../services/global_template_library.dart';
import 'document_editor_sheet.dart';

import '../../../../widgets/tmg_messenger.dart';

class AiGeneratorTab extends StatefulWidget {
  final TmgStore store;
  final TmgUserContext user;
  final MarketConfig market;
  final VoidCallback onDocumentCreated;

  const AiGeneratorTab({
    super.key,
    required this.store,
    required this.user,
    required this.market,
    required this.onDocumentCreated,
  });

  @override
  State<AiGeneratorTab> createState() => _AiGeneratorTabState();
}

class _AiGeneratorTabState extends State<AiGeneratorTab> {
  AiToolDefinition? _selectedTool;
  final _titleCtrl = TextEditingController();
  final _promptCtrl = TextEditingController();
  DocumentClassification _classification = DocumentClassification.internal;
  bool _isGenerating = false;
  String _searchQuery = '';
  String _selectedCategory = 'ALL';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _promptCtrl.dispose();
    super.dispose();
  }

  String _mapCategory(AiToolDefinition tool) {
    final t = tool.title.toLowerCase();
    if (t.contains('contract') ||
        t.contains('nda') ||
        t.contains('legal') ||
        t.contains('compliance')) {
      return 'Legal';
    }
    if (t.contains('hr') ||
        t.contains('job') ||
        t.contains('cv') ||
        t.contains('interview') ||
        t.contains('staff')) {
      return 'HR';
    }
    if (t.contains('tax') ||
        t.contains('financial') ||
        t.contains('budget') ||
        t.contains('invoice')) {
      return 'Finance';
    }
    if (t.contains('sop') ||
        t.contains('checklist') ||
        t.contains('operation')) {
      return 'Operations';
    }
    return 'Executive';
  }

  void _showQuotaBlock(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: TmgColors.statusRed,
        content: Text(message),
        action: SnackBarAction(
          label: 'Upgrade',
          textColor: TmgColors.executiveGold,
          onPressed: () => showSubscriptionUpgradeDialog(
            context: context,
            currencyCode: widget.store.currencyCode,
          ),
        ),
      ),
    );
  }

  void _createFromGlobalTemplate(GlobalDocumentTemplate tpl) {
    final v2 = TmgPlatformV2Service.instance;
    final docErr = v2.checkDocumentCreationQuota();
    if (docErr != null) {
      _showQuotaBlock(docErr);
      return;
    }

    final locale = GlobalTemplateLibrary.resolveLocaleFromStore(widget.store);
    final clientOrg = widget.store.activeBusiness.businessName.trim().isNotEmpty
        ? widget.store.activeBusiness.businessName.trim()
        : widget.store.activeBusiness.bossName;
    final docTitle = '${tpl.title} \u2022 $clientOrg';
    final plainText = tpl.buildContent(widget.store, locale);
    final formattedTemplate = EnterpriseDocumentFormatter.formatDeliverable(
      slug: 'template-${tpl.documentType.toLowerCase().replaceAll(' ', '-')}',
      title: docTitle,
      userBrief: tpl.description,
      coreBody: plainText,
      marketConfig: widget.market,
      workspaceRole: widget.user.roleCode,
      clientOrganization: clientOrg,
      preparedFor: widget.user.userName,
    );
    final deltaJson = tpl.buildDeltaJson(widget.store, locale);
    final res = DocumentRepository.instance.createDocument(
      user: widget.user,
      title: docTitle,
      category: tpl.category,
      contentDeltaJson: deltaJson,
      contentPlainText: formattedTemplate,
      templateId: tpl.id,
      documentType: tpl.documentType,
      localeSettings: locale,
      description: tpl.description,
      tags: tpl.tags,
      autoApprove: widget.user.hasPermission(
        DocumentPermission.approveDocuments,
      ),
    );
    if (res.document != null) {
      v2.recordDocumentCreated();
      widget.onDocumentCreated();
      showEnterpriseDocumentSheet(
        context: context,
        user: widget.user,
        document: res.document!,
        market: widget.market,
        store: widget.store,
      );
    }
  }

  Future<void> _generate(AiToolDefinition tool) async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) {
      TmgMessenger.error(context, 'Enter project or business details first.');
      return;
    }
    final v2 = TmgPlatformV2Service.instance;
    final aiErr = v2.checkAiGenerationQuota();
    if (aiErr != null) {
      _showQuotaBlock(aiErr);
      return;
    }
    final docErr = v2.checkDocumentCreationQuota();
    if (docErr != null) {
      _showQuotaBlock(docErr);
      return;
    }

    setState(() => _isGenerating = true);
    try {
      final locale = GlobalTemplateLibrary.resolveLocaleFromStore(widget.store);
      final clientOrg =
          widget.store.activeBusiness.businessName.trim().isNotEmpty
          ? widget.store.activeBusiness.businessName.trim()
          : widget.store.activeBusiness.bossName;
      final title = _titleCtrl.text.trim().isEmpty
          ? '${tool.title} \u2022 $clientOrg'
          : _titleCtrl.text.trim();
      final generated = await TmgAiToolsEngine.generate(
        slug: tool.slug,
        userInput:
            '$prompt (Currency: ${locale.currencyCode}, Tax: ${locale.taxLabel}, Locale: ${locale.localeCode})',
        marketConfig: widget.market,
        geminiApiKey: widget.store.geminiApiKey,
        businessId: widget.user.businessId,
        workspaceRole: widget.user.roleCode,
        clientOrganization: clientOrg,
      );
      final formatted = EnterpriseDocumentFormatter.formatDeliverableScored(
        slug: tool.slug,
        title: title,
        userBrief: prompt,
        coreBody: generated.output,
        marketConfig: widget.market,
        workspaceRole: widget.user.roleCode,
        clientOrganization: clientOrg,
        preparedFor: widget.user.userName,
      );
      final res = DocumentRepository.instance.createDocument(
        user: widget.user,
        title: title,
        category: _mapCategory(tool),
        documentType: tool.title,
        localeSettings: locale,
        description: 'Generated by TMG AI Center (${tool.title})',
        contentPlainText: formatted.text,
        aiSlug: tool.slug,
        qualityScore: formatted.score.overallScore,
        qualityGate: formatted.score.isClientReady
            ? 'Client Ready'
            : 'Draft Only',
        aiSourceLive: generated.usedLiveGemini,
        tags: [tool.category.label, _mapCategory(tool), 'AI Generated'],
        classification: _classification,
        autoApprove: widget.user.hasPermission(
          DocumentPermission.approveDocuments,
        ),
      );
      if (!mounted) return;
      if (res.error != null) {
        TmgMessenger.error(context, res.error!);
      } else if (res.document != null) {
        v2.recordAiGenerated();
        v2.recordDocumentCreated();
        _titleCtrl.clear();
        _promptCtrl.clear();
        setState(() => _selectedTool = null);
        widget.onDocumentCreated();
        showEnterpriseDocumentSheet(
          context: context,
          user: widget.user,
          document: res.document!,
          market: widget.market,
          store: widget.store,
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedTool != null) {
      final tool = _selectedTool!;
      return Card(
        color: TmgColors.bgLight,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      tool.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _selectedTool = null),
                    child: const Text('Back'),
                  ),
                ],
              ),
              Text(
                tool.description,
                style: const TextStyle(
                  fontSize: 12,
                  color: TmgColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Document Title (Optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<DocumentClassification>(
                isExpanded: true,
                initialValue: _classification,
                decoration: const InputDecoration(
                  labelText: 'Security Classification',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: DocumentClassification.values
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _classification = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _promptCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: tool.promptHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: _isGenerating ? null : () => _generate(tool),
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: Text(
                    _isGenerating
                        ? 'Generating Document...'
                        : 'Generate & Open in Rich Editor',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final q = _searchQuery.trim().toLowerCase();
    final filteredTemplates = GlobalTemplateLibrary.allTenTemplates.where((
      tpl,
    ) {
      if (_selectedCategory != 'ALL' &&
          tpl.category.toLowerCase() != _selectedCategory.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return tpl.title.toLowerCase().contains(q) ||
          tpl.description.toLowerCase().contains(q);
    }).toList();

    final filteredTools = TmgAiToolsEngine.allNineTools.where((tool) {
      final cat = _mapCategory(tool);
      if (_selectedCategory != 'ALL' &&
          cat.toLowerCase() != _selectedCategory.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return tool.title.toLowerCase().contains(q) ||
          tool.description.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Filter templates & AI generators...',
            prefixIcon: Icon(Icons.search, size: 20),
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children:
                ['ALL', 'Legal', 'HR', 'Finance', 'Operations', 'Executive']
                    .map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            cat,
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: _selectedCategory == cat,
                          onSelected: (sel) =>
                              setState(() => _selectedCategory = cat),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'GLOBAL TEMPLATE LIBRARY (${filteredTemplates.length} \u2022 ${widget.store.currencyCode})',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: TmgColors.primaryNavy,
          ),
        ),
        const SizedBox(height: 6),
        ...filteredTemplates.map(
          (tpl) => Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              leading: const CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFFEFF6FF),
                child: Icon(
                  Icons.article_outlined,
                  size: 16,
                  color: TmgColors.primaryNavy,
                ),
              ),
              title: Text(
                tpl.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${tpl.category} \u2022 ${tpl.description}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(
                Icons.open_in_new,
                size: 16,
                color: TmgColors.primaryNavy,
              ),
              onTap: () => _createFromGlobalTemplate(tpl),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'AI EXECUTIVE DOCUMENT GENERATORS (${filteredTools.length})',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: TmgColors.primaryNavy,
          ),
        ),
        const SizedBox(height: 6),
        ...filteredTools.map(
          (tool) => Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: TmgColors.primaryNavy,
                child: Text(
                  '${tool.number}',
                  style: const TextStyle(
                    color: TmgColors.onBrand,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(
                tool.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                '${_mapCategory(tool)} \u2022 ${tool.description}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => setState(() => _selectedTool = tool),
            ),
          ),
        ),
      ],
    );
  }
}
