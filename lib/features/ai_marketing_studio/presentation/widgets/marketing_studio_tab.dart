import 'package:flutter/material.dart';

import 'marketing_media_studio_screen.dart';

import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../../../core/config/market_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../models/catalog_item_model.dart';
import '../../domain/contracts/marketing_workspace.dart';
import '../../data/repositories/marketing_repository.dart';
import '../../data/services/marketing_ai_service.dart';
import '../../data/services/marketing_export_service.dart';
import '../../data/services/marketing_image_generation_service.dart';
import '../../data/repositories/marketing_template_repository.dart';
import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';
import '../../data/repositories/marketing_video_timeline_repository.dart';
import '../../domain/models/marketing_video_timeline.dart';
import '../../domain/services/campaign_validation_service.dart';
import 'marketing_video_studio_workspace.dart';

class MarketingStudioTab extends StatefulWidget {
  final MarketingWorkspace workspace;
  final MarketConfig market;
  final MarketingRepository? repositoryOverride;
  final bool forceOfflineMode;

  const MarketingStudioTab({
    super.key,
    required this.workspace,
    required this.market,
    this.repositoryOverride,
    this.forceOfflineMode = false,
  });

  @override
  State<MarketingStudioTab> createState() => _MarketingStudioTabState();
}

class _MarketingStudioTabState extends State<MarketingStudioTab> {
  late final MarketingRepository _repo;

  MarketingBrandProfile? _brand;
  List<MarketingCampaign> _campaigns = const [];
  MarketingCampaign? _activeCampaign;
  MarketingCreativeAsset? _generatedGraphic;
  MarketingCreativeAspectRatio _selectedAspectRatio =
      MarketingCreativeAspectRatio.square1x1;
  String? _selectedTemplateId;
  String? _selectedProductId;
  bool _videoStudioExpanded = false;

  String _platform = 'instagram_reels';
  String _language = 'en';
  String _objective = 'Product Promotion';
  int _durationSeconds = 30;
  bool _loading = true;
  bool _generating = false;
  bool _brandExpanded = false;

  final _brandNameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _audienceCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _ctaCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final _headlineCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _campaignCtaCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _repo = widget.repositoryOverride ?? MarketingRepository();
    _language = 'en';
    _loadWorkspaceData();
  }

  @override
  void dispose() {
    _brandNameCtrl.dispose();
    _taglineCtrl.dispose();
    _audienceCtrl.dispose();
    _phoneCtrl.dispose();
    _ctaCtrl.dispose();
    _notesCtrl.dispose();
    _headlineCtrl.dispose();
    _captionCtrl.dispose();
    _whatsappCtrl.dispose();
    _campaignCtaCtrl.dispose();
    super.dispose();
  }

  String get _businessId => widget.workspace.businessId.trim();

  List<CatalogItemModel> get _tenantProducts => widget.workspace.catalogProducts
      .where((item) => item.businessId == _businessId)
      .toList();

  Future<void> _loadWorkspaceData() async {
    setState(() => _loading = true);
    try {
      final brand = await _repo.getBrandProfile(
        businessId: _businessId,
        defaultBusinessName: widget.workspace.businessName,
        defaultPhone: widget.workspace.contactPhone,
        defaultLanguage: _language,
      );
      final list = await _repo.listCampaigns(businessId: _businessId);
      if (!mounted) return;
      _syncBrandControllers(brand);
      setState(() {
        _brand = brand;
        _campaigns = list;
        if (_activeCampaign == null && list.isNotEmpty) {
          _selectCampaign(list.first, triggerSetState: false);
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _syncBrandControllers(MarketingBrandProfile brand) {
    _brandNameCtrl.text = brand.businessName;
    _taglineCtrl.text = brand.tagline;
    _audienceCtrl.text = brand.targetAudience;
    _phoneCtrl.text = brand.contactPhone;
    _ctaCtrl.text = brand.defaultCta;
  }

  void _selectCampaign(
    MarketingCampaign campaign, {
    bool triggerSetState = true,
  }) {
    _headlineCtrl.text = campaign.headline;
    _captionCtrl.text = campaign.caption;
    _whatsappCtrl.text = campaign.whatsappMessage;
    _campaignCtaCtrl.text = campaign.callToAction;
    if (triggerSetState) {
      setState(() => _activeCampaign = campaign);
    } else {
      _activeCampaign = campaign;
    }
  }

  Future<void> _saveBrand() async {
    final current = _brand;
    if (current == null) return;
    final updated = current.copyWith(
      businessName: _brandNameCtrl.text.trim().isEmpty
          ? current.businessName
          : _brandNameCtrl.text.trim(),
      tagline: _taglineCtrl.text.trim(),
      targetAudience: _audienceCtrl.text.trim(),
      contactPhone: _phoneCtrl.text.trim(),
      defaultCta: _ctaCtrl.text.trim().isEmpty
          ? current.defaultCta
          : _ctaCtrl.text.trim(),
    );
    final syncStatus = await _repo.saveBrandProfile(updated);
    if (!mounted) return;
    setState(() {
      _brand = updated;
      _brandExpanded = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: TmgColors.primaryNavy,
        content: Text('Brand profile saved (${syncStatus.name}).'),
      ),
    );
  }

  Future<void> _generateNewCampaign() async {
    final brand = _brand;
    if (brand == null || _generating) return;

    final quotaErr = widget.workspace.checkAiGenerationQuota();
    if (quotaErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: TmgColors.statusRed, content: Text(quotaErr)),
      );
      return;
    }

    MarketingProductSnapshot? snapshot;
    if (_selectedProductId != null && _selectedProductId!.isNotEmpty) {
      final found = _tenantProducts.where((p) => p.id == _selectedProductId);
      if (found.isNotEmpty) {
        snapshot = MarketingProductSnapshot.fromCatalogItem(
          found.first,
          businessId: _businessId,
          isOffline: widget.forceOfflineMode,
        );
      }
    }

    setState(() => _generating = true);
    try {
      final campaignId = 'cmp_${DateTime.now().millisecondsSinceEpoch}';
      final generated = await MarketingAiService.generateCampaign(
        request: MarketingCampaignRequest(
          campaignId: campaignId,
          businessId: _businessId,
          platform: _platform,
          language: _language,
          objective: _objective,
          durationSeconds: _durationSeconds,
          customOfferNotes: _notesCtrl.text.trim(),
          productSnapshot: snapshot,
        ),
        brand: brand,
        forceOffline: widget.forceOfflineMode,
        workspaceRole: widget.workspace.userRoleCode,
      );

      final saved = await _repo.saveCampaign(generated);
      final updatedList = await _repo.listCampaigns(businessId: _businessId);
      try {
        widget.workspace.recordAiGenerated();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _campaigns = updatedList;
        _generating = false;
      });
      _selectCampaign(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _generating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TmgColors.statusRed,
          content: Text('Unable to generate campaign: $e'),
        ),
      );
    }
  }

  Future<void> _saveManualEdits() async {
    final active = _activeCampaign;
    final brand = _brand;
    if (active == null || brand == null) return;

    final edited = active.withContentEdit(
      headline: _headlineCtrl.text.trim(),
      caption: _captionCtrl.text.trim(),
      whatsappMessage: _whatsappCtrl.text.trim(),
      callToAction: _campaignCtaCtrl.text.trim(),
    );
    final revalidatedReport = CampaignValidationService.evaluate(
      campaign: edited,
      brand: brand,
    );
    final withReport = edited.copyWith(qualityReport: revalidatedReport);
    final saved = await _repo.saveCampaign(withReport);
    final list = await _repo.listCampaigns(businessId: _businessId);
    if (!mounted) return;
    setState(() {
      _campaigns = list;
    });
    _selectCampaign(saved);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: TmgColors.primaryNavy,
        content: Text(
          'Campaign edits saved & revalidated (human approval required).',
        ),
      ),
    );
  }

  Future<void> _approveActiveCampaign() async {
    final active = _activeCampaign;
    final brand = _brand;
    if (active == null || brand == null) return;
    try {
      final approved = await _repo.approveCampaign(
        campaign: active,
        brand: brand,
      );
      final list = await _repo.listCampaigns(businessId: _businessId);
      if (!mounted) return;
      setState(() {
        _campaigns = list;
      });
      _selectCampaign(approved);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text('Campaign approved & locked for export.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: TmgColors.statusRed, content: Text('$e')),
      );
    }
  }

  Future<void> _duplicateRevision() async {
    final active = _activeCampaign;
    if (active == null) return;
    final rev = await _repo.duplicateAsRevision(
      source: active,
      newCampaignId: 'cmp_${DateTime.now().millisecondsSinceEpoch}',
    );
    final list = await _repo.listCampaigns(businessId: _businessId);
    if (!mounted) return;
    setState(() => _campaigns = list);
    _selectCampaign(rev);
  }

  Future<void> _copyBrief() async {
    final active = _activeCampaign;
    final brand = _brand;
    if (active == null || brand == null) return;
    final text = MarketingExportService.formatCampaignBrief(
      campaign: active,
      brand: brand,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: TmgColors.primaryNavy,
        content: Text('Campaign brief & video prompts copied to clipboard.'),
      ),
    );
  }

  Future<void> _exportPdf() async {
    final active = _activeCampaign;
    final brand = _brand;
    if (active == null || brand == null) return;
    final bytes = await MarketingExportService.buildCampaignPdfBytes(
      campaign: active,
      brand: brand,
      marketConfig: widget.market,
    );
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final brand = _brand;
    final active = _activeCampaign;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const Key('open_media_studio_button'),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MarketingMediaStudioScreen(
                  businessId: widget.workspace.businessId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.movie_creation_outlined),
          label: const Text('Open Media Studio'),
        ),
        const SizedBox(height: 10),
        // 1. Brand Identity Header & Expandable Editor
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.campaign_outlined,
                      color: TmgColors.primaryNavy,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TMG AI MARKETING STUDIO â€¢ ${brand?.businessName ?? ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                          Text(
                            'Grounded catalog ads, 15/30/60s video scripts & quality-gated campaign briefs',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _brandExpanded = !_brandExpanded),
                      icon: Icon(
                        _brandExpanded ? Icons.expand_less : Icons.tune,
                        size: 16,
                      ),
                      label: Text(_brandExpanded ? 'Hide Brand' : 'Brand Kit'),
                    ),
                  ],
                ),
                if (_brandExpanded) ...[
                  const Divider(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _brandNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Brand Name',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _taglineCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Approved Tagline',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: _phoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Verified WhatsApp / Phone',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _ctaCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Default Call to Action',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _saveBrand,
                      icon: const Icon(Icons.save, size: 16),
                      label: const Text('Save Brand Identity'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // 2. Campaign Generator Setup Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. CAMPAIGN SETUP (GROUNDED INVENTORY)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    color: TmgColors.primaryNavy,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: 260,
                      child: DropdownButtonFormField<String?>(
                        key: const Key('marketing_template_selector'),
                        initialValue: _selectedTemplateId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Industry Template (8 Sectors)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Custom Campaign Brief'),
                          ),
                          ...MarketingTemplateRepository.templates.map(
                            (t) => DropdownMenuItem<String?>(
                              value: t.templateId,
                              child: Text(
                                '${t.category.label}: ${t.title}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (tplId) {
                          setState(() {
                            _selectedTemplateId = tplId;
                            if (tplId != null) {
                              final tpl = MarketingTemplateRepository.templates
                                  .firstWhere((e) => e.templateId == tplId);
                              _objective = tpl.objective;
                              _platform = tpl.defaultPlatform;
                              _durationSeconds = tpl.defaultDurationSeconds;
                            }
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedProductId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Catalog Product / Service',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('General Business Promotion'),
                          ),
                          ..._tenantProducts.map(
                            (p) => DropdownMenuItem<String?>(
                              value: p.id,
                              child: Text(
                                '${p.name} (${p.sellingPriceUGX.toInt()} ${p.currencyCode})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedProductId = v),
                      ),
                    ),
                    SizedBox(
                      width: 175,
                      child: DropdownButtonFormField<String>(
                        initialValue: _platform,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Platform',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'instagram_reels',
                            child: Text('Instagram Reels'),
                          ),
                          DropdownMenuItem(
                            value: 'tiktok',
                            child: Text('TikTok Video'),
                          ),
                          DropdownMenuItem(
                            value: 'whatsapp',
                            child: Text('WhatsApp Promo'),
                          ),
                          DropdownMenuItem(
                            value: 'facebook',
                            child: Text('Facebook Ad'),
                          ),
                          DropdownMenuItem(
                            value: 'youtube_shorts',
                            child: Text('YouTube Shorts'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _platform = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 145,
                      child: DropdownButtonFormField<String>(
                        initialValue: _language,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Language',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'ar', child: Text('Arabic')),
                          DropdownMenuItem(value: 'sw', child: Text('Swahili')),
                          DropdownMenuItem(value: 'lg', child: Text('Luganda')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _language = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 130,
                      child: DropdownButtonFormField<int>(
                        initialValue: _durationSeconds,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Duration',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 15, child: Text('15 sec')),
                          DropdownMenuItem(value: 30, child: Text('30 sec')),
                          DropdownMenuItem(value: 60, child: Text('60 sec')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _durationSeconds = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Optional Campaign Angle (e.g., Weekend delivery, Ramadan offer, Corporate bulk)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  key: const Key('marketing_generate_button'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _generating ? null : _generateNewCampaign,
                  icon: Icon(
                    _generating ? Icons.hourglass_top : Icons.auto_awesome,
                    size: 16,
                  ),
                  label: Text(
                    _generating
                        ? 'Generating Grounded Campaign...'
                        : 'Generate Campaign & Video Script',
                  ),
                ),
              ],
            ),
          ),
        ),

        // 3. Active Campaign Preview, Quality Gate, Editor & Export
        if (active != null) ...[
          const SizedBox(height: 10),
          Card(
            key: const Key('marketing_campaign_preview'),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '2. CAMPAIGN PREVIEW & QUALITY GATE (Rev ${active.revision})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor:
                            active.status == MarketingCampaignStatus.approved
                            ? Colors.green.shade100
                            : Colors.amber.shade100,
                        label: Text(
                          active.status.name.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (active.qualityReport != null)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor:
                              active.qualityReport!.passedDeterministicChecks
                              ? Colors.blue.shade50
                              : Colors.red.shade50,
                          label: Text(
                            'QA Score: ${active.qualityReport!.qualityScore}/100',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (active.qualityReport != null &&
                      (active.qualityReport!.blockingErrors.isNotEmpty ||
                          active
                              .qualityReport!
                              .editorialWarnings
                              .isNotEmpty)) ...[
                    const SizedBox(height: 8),
                    for (final err in active.qualityReport!.blockingErrors)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'BLOCKING: $err',
                          style: const TextStyle(
                            color: TmgColors.statusRed,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    for (final warn in active.qualityReport!.editorialWarnings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'REVIEW NOTE: $warn',
                          style: TextStyle(
                            color: Colors.orange.shade900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: active.language == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Column(
                      children: [
                        TextField(
                          key: const Key('marketing_headline_field'),
                          controller: _headlineCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Headline',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _captionCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Social Media Caption',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _whatsappCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'WhatsApp Promo Message',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _campaignCtaCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Call To Action',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'VIDEO STORYBOARD & PRODUCTION PROMPTS',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (int i = 0; i < active.scenes.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Scene ${i + 1} (${active.scenes[i].startSeconds}s - ${active.scenes[i].endSeconds}s)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                          Text(
                            'Visual: ${active.scenes[i].visualDirection}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          Text(
                            'Voiceover: ${active.scenes[i].voiceover}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          if (active.scenes[i].imagePrompt.isNotEmpty)
                            Text(
                              'AI Keyframe Prompt: ${active.scenes[i].imagePrompt}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Colors.blueGrey.shade700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('marketing_save_edits_button'),
                        onPressed: _saveManualEdits,
                        icon: const Icon(Icons.save_as, size: 16),
                        label: const Text('Save Edits'),
                      ),
                      if (widget.workspace.canApproveCampaign)
                        ElevatedButton.icon(
                          key: const Key('marketing_approve_button'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade700,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _approveActiveCampaign,
                          icon: const Icon(Icons.verified, size: 16),
                          label: const Text('Approve Campaign'),
                        ),
                      OutlinedButton.icon(
                        onPressed: _duplicateRevision,
                        icon: const Icon(Icons.copy_all, size: 16),
                        label: const Text('New Revision'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _copyBrief,
                        icon: const Icon(Icons.content_copy, size: 16),
                        label: const Text('Copy Brief'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _exportPdf,
                        icon: const Icon(Icons.picture_as_pdf, size: 16),
                        label: const Text('Export PDF'),
                      ),
                      FilledButton.tonalIcon(
                        key: const Key('marketing_generate_graphic_button'),
                        onPressed: () {
                          final brand = _brand;
                          if (brand == null) return;
                          final asset =
                              MarketingImageGenerationService.renderCampaignGraphic(
                                campaign: active,
                                brand: brand,
                                aspectRatio: _selectedAspectRatio,
                                format: MarketingCreativeFormat.png,
                                previewScale: true,
                              );
                          setState(() => _generatedGraphic = asset);
                        },
                        icon: const Icon(Icons.image_outlined, size: 16),
                        label: const Text('Generate Graphic'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('marketing_export_zip_button'),
                        onPressed: () async {
                          final brand = _brand;
                          if (brand == null) return;
                          final zipBytes =
                              await MarketingExportService.buildCampaignDeliveryZip(
                                campaign: active,
                                brand: brand,
                                marketConfig: widget.market,
                                previewScaleGraphics: true,
                              );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: TmgColors.primaryNavy,
                              content: Text(
                                'Campaign ZIP bundle ready (${(zipBytes.length / 1024).toStringAsFixed(1)} KB: PDF, JSON, PNG, JPEG & SHA256SUMS).',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.folder_zip_outlined, size: 16),
                        label: const Text('Export ZIP Bundle'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Graphic Format:',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      for (final ratio in MarketingCreativeAspectRatio.values)
                        ChoiceChip(
                          label: Text(
                            ratio.label,
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          selected: _selectedAspectRatio == ratio,
                          onSelected: (_) {
                            setState(() => _selectedAspectRatio = ratio);
                          },
                        ),
                    ],
                  ),
                  if (_generatedGraphic != null &&
                      _generatedGraphic!.campaignId == active.campaignId) ...[
                    const SizedBox(height: 10),
                    Container(
                      key: const Key('marketing_generated_graphic_preview'),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PROMOTIONAL GRAPHIC (${_generatedGraphic!.widthPx}x${_generatedGraphic!.heightPx} PNG)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _generatedGraphic!.bytes,
                              height: 220,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],

        // 4. Saved Campaign Library
        if (_campaigns.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '3. SAVED CAMPAIGN LIBRARY (${_campaigns.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final item in _campaigns)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      selected: active?.campaignId == item.campaignId,
                      leading: Icon(
                        item.status == MarketingCampaignStatus.approved
                            ? Icons.verified
                            : Icons.edit_note,
                        color: item.status == MarketingCampaignStatus.approved
                            ? Colors.green
                            : TmgColors.primaryNavy,
                      ),
                      title: Text(
                        item.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        '${item.platform} â€¢ ${item.language.toUpperCase()} â€¢ ${item.durationSeconds}s â€¢ ${item.status.name}',
                        style: const TextStyle(fontSize: 10.5),
                      ),
                      onTap: () => _selectCampaign(item),
                    ),
                ],
              ),
            ),
          ),
          if (brand != null) ...[
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: TmgColors.primaryNavy.withValues(alpha: 0.14),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '4. VIDEO AD STUDIO & TIMELINE EDITOR',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          key: const Key('toggle_video_studio_button'),
                          onPressed: () => setState(
                            () => _videoStudioExpanded = !_videoStudioExpanded,
                          ),
                          icon: Icon(
                            _videoStudioExpanded
                                ? Icons.expand_less
                                : Icons.movie_creation_outlined,
                            size: 16,
                          ),
                          label: Text(
                            _videoStudioExpanded
                                ? 'Hide Video Studio'
                                : 'Open Video Ad Studio',
                          ),
                        ),
                      ],
                    ),
                    if (_videoStudioExpanded) ...[
                      const SizedBox(height: 10),
                      MarketingVideoStudioWorkspace(
                        businessId: widget.workspace.businessId,
                        brand: brand,
                        timelineController: MarketingVideoTimelineController(
                          initialTimeline: active != null
                              ? MarketingVideoTimeline.fromCampaign(
                                  campaign: active,
                                )
                              : MarketingVideoTimeline(
                                  timelineId:
                                      'tl_${widget.workspace.businessId}_draft',
                                  businessId: widget.workspace.businessId,
                                  campaignId: 'cmp_draft',
                                  videoClips: [
                                    MarketingTimelineClip(
                                      clipId: 'clip_intro_1',
                                      title: brand.businessName,
                                      durationMs: 4000,
                                      textOverlay: brand.tagline.isNotEmpty
                                          ? brand.tagline
                                          : brand.businessName,
                                    ),
                                  ],
                                  updatedAtUtc: DateTime.now().toUtc(),
                                ),
                          autosaveRepository:
                              const MarketingVideoTimelineRepository(),
                        ),
                        onExportMp4Requested: () {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Video timeline saved! Ready for H.264 + AAC MP4 export & WhatsApp sharing.',
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
