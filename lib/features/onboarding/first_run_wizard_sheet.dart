// F8 family: docs/families/F8.md
import 'package:flutter/services.dart';

import '../../core/config/device_context.dart';

import 'package:flutter/material.dart';

import '../../core/config/market_config.dart';
import '../../core/constants/business_types.dart';
import '../../core/constants/industry_dashboard_registry.dart';
import '../../core/forms/dynamic_industry_form_renderer.dart';
import '../../core/forms/industry_form_metadata.dart';
import '../../core/forms/responsive_form_framework.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_dial_service.dart';
import '../../models/catalog_item_model.dart';
import '../../services/firebase/cloud_account_sync_service.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/security/audit_log_service.dart';
import '../../services/security/pin_policy_service.dart';
import '../../widgets/country_phone_field.dart';
import '../../widgets/currency_picker_dropdown.dart';

class FirstRunOnboardingWizard extends StatefulWidget {
  final TmgStore store;
  final MarketConfig marketConfig;
  const FirstRunOnboardingWizard({
    super.key,
    required this.store,
    required this.marketConfig,
  });
  static Future<void> show(
    BuildContext context, {
    required TmgStore store,
    required MarketConfig marketConfig,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          FirstRunOnboardingWizard(store: store, marketConfig: marketConfig),
    );
  }

  @override
  State<FirstRunOnboardingWizard> createState() =>
      _FirstRunOnboardingWizardState();
}

class _FirstRunOnboardingWizardState extends State<FirstRunOnboardingWizard> {
  int _step = 0;
  final _bizNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _branchCtrl = TextEditingController(text: 'Main Branch');
  final _bossPinCtrl = TextEditingController();
  final _workerNameCtrl = TextEditingController(text: 'Staff 1');
  final _workerPinCtrl = TextEditingController();
  final _firstItemNameCtrl = TextEditingController();
  final _firstItemPriceCtrl = TextEditingController();
  final _cloudEmailCtrl = TextEditingController();
  final _cloudPassCtrl = TextEditingController();
  bool _awaitingEmailVerification = false;
  String? _cloudInfoText;
  final Map<String, TextEditingController> _sectorControllers = {};
  final Map<String, String> _sectorDropdowns = {};
  BusinessType _selectedSector = BusinessType.retail;
  // FIX 1: No widget access in initializer
  late String _currencyCode;
  late String _countryIso = DeviceDetector.detect().country.iso;
  bool _obscureWizardPins = true;
  bool _showSectorForm = false;
  String? _errorText;
  bool _saving = false;

  void _syncSectorDefaults(BusinessType sector) {
    final schema = IndustryFormMetadataRegistry.schemaFor(sector);
    for (final c in _sectorControllers.values) {
      c.dispose();
    }
    _sectorControllers.clear();
    _sectorDropdowns.clear();
    for (final f in schema.fields) {
      if (f.fieldType == SectorFieldType.dropdown && f.options.isNotEmpty) {
        _sectorDropdowns[f.key] = f.options.first;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _currencyCode = widget.marketConfig.currencyCode;
    _syncSectorDefaults(_selectedSector);
  }

  @override
  void dispose() {
    _bizNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _phoneCtrl.dispose();
    _branchCtrl.dispose();
    _bossPinCtrl.dispose();
    _workerNameCtrl.dispose();
    _workerPinCtrl.dispose();
    _firstItemNameCtrl.dispose();
    _firstItemPriceCtrl.dispose();
    _cloudEmailCtrl.dispose();
    _cloudPassCtrl.dispose();
    for (final c in _sectorControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _completeWizard() async {
    final sectorCfg = BusinessTypeConfig.configs[_selectedSector]!;
    final sectorSchema = IndustryFormMetadataRegistry.schemaFor(
      _selectedSector,
    );
    final bizName = _bizNameCtrl.text.trim();
    final ownerName = _ownerNameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final branchName = _branchCtrl.text.trim().isEmpty
        ? 'Main ${sectorCfg.branchLabel}'
        : _branchCtrl.text.trim();
    final bossPin = _bossPinCtrl.text.trim();
    final workerName = _workerNameCtrl.text.trim().isEmpty
        ? '${sectorCfg.staffLabel} 1'
        : _workerNameCtrl.text.trim();
    final workerPin = _workerPinCtrl.text.trim();
    if (bizName.isEmpty || ownerName.isEmpty || phone.isEmpty) {
      setState(
        () => _errorText =
            'Complete Business Name, Owner Name, and Phone Number.',
      );
      return;
    }
    final pinErr = PinPolicyService.validateBossAndWorkerPins(
      bossPin: bossPin,
      workerPin: workerPin,
    );
    if (pinErr != null) {
      setState(() => _errorText = pinErr);
      return;
    }
    final firstItemName = _firstItemNameCtrl.text.trim();
    final firstItemPrice =
        double.tryParse(_firstItemPriceCtrl.text.trim()) ?? 0;
    if (firstItemName.isNotEmpty && firstItemPrice > 0) {
      final schemaErr = DynamicIndustryFormRenderer.validateRequired(
        schema: sectorSchema,
        controllers: _sectorControllers,
        dropdownValues: _sectorDropdowns,
      );
      if (schemaErr != null) {
        setState(() => _errorText = schemaErr);
        return;
      }
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    // FIX 2: Pass businessName — if registerNewClient has no such param, analyze will flag it, do NOT drop bizName silently
    widget.store.registerNewClient(
      businessName: bizName,
      bossName: ownerName,
      bossPin: bossPin,
      phone: phone,
      type: _selectedSector,
      planName: 'Free Plan',
      feeUGX: 0,
      currencyCode: _currencyCode,
      branchName: branchName,
      openTime: '08:00',
      closeTime: '21:00',
      managerName: workerName,
      managerPin: workerPin,
    );
    final bizId = widget.store.activeBusiness.id;
    final branchId = widget.store.activeBusiness.branches.first.id;
    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: ownerName,
      businessId: bizId,
      action: AuditEvents.businessCreated,
      details:
          'Created ${sectorCfg.title} business "$bizName" ($_currencyCode) with ${sectorCfg.branchLabel} "$branchName".',
    );
    if (firstItemName.isNotEmpty && firstItemPrice > 0) {
      final attrMap = DynamicIndustryFormRenderer.extractAttributeMap(
        schema: sectorSchema,
        controllers: _sectorControllers,
        dropdownValues: _sectorDropdowns,
      );
      final serializedMeta = DynamicIndustryFormRenderer.serializeAttributes(
        schema: sectorSchema,
        controllers: _sectorControllers,
        dropdownValues: _sectorDropdowns,
      );
      widget.store.addCatalogItem(
        CatalogItemModel(
          id: 'itm_${DateTime.now().microsecondsSinceEpoch}',
          businessId: bizId,
          branchId: branchId,
          name: firstItemName,
          category: sectorCfg.defaultCategories.first,
          costPriceUGX: 0,
          sellingPriceUGX: firstItemPrice,
          currencyCode: _currencyCode,
          trackStock: sectorCfg.defaultTrackStock,
          stockQty: sectorCfg.defaultTrackStock ? 10 : 0,
          reorderLevel: 3,
          description: serializedMeta.isEmpty ? null : serializedMeta,
          industryAttributes: attrMap,
        ),
      );
      await AuditLogService.record(
        actorRole: 'BOSS',
        actorName: ownerName,
        businessId: bizId,
        action: AuditEvents.firstProductCreated,
        details:
            'Created first ${sectorCfg.itemLabel} "$firstItemName" at $firstItemPrice $_currencyCode.',
      );
    }
    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: ownerName,
      businessId: bizId,
      action: AuditEvents.onboardingCompleted,
      details:
          'Completed metadata-driven setup for $bizName (${sectorCfg.title}, $_currencyCode).',
    );
    widget.store.currentUserRole = 'BOSS';
    widget.store.loggedInUserName = ownerName;
    widget.store.loggedInBranchId = branchId;

    final cloudEmail = _cloudEmailCtrl.text.trim();
    final cloudPass = _cloudPassCtrl.text.trim();
    if (cloudEmail.isNotEmpty || cloudPass.isNotEmpty) {
      final act = await CloudAccountSyncService.registerAndSendActivation(
        email: cloudEmail,
        password: cloudPass,
        business: widget.store.activeBusiness,
      );
      if (!mounted) return;
      if (!act.ok) {
        setState(() {
          _saving = false;
          _errorText = act.message;
        });
        return;
      }
      setState(() {
        _saving = false;
        _awaitingEmailVerification = true;
        _cloudInfoText = act.message;
      });
      return;
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _verifyAndProvisionCloud() async {
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final res = await CloudAccountSyncService.verifyEmailAndProvisionTenant(
      business: widget.store.activeBusiness,
    );
    if (!mounted) return;
    if (res.ok) {
      setState(() {
        _saving = false;
      });
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _errorText = res.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sectorCfg = BusinessTypeConfig.configs[_selectedSector]!;
    final dashProfile = IndustryDashboardRegistry.profileFor(_selectedSector);
    final sectorSchema = IndustryFormMetadataRegistry.schemaFor(
      _selectedSector,
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.rocket_launch, color: TmgColors.primaryNavy),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '3-Minute Business Setup (${_step + 1}/3)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (_step + 1) / 3,
                backgroundColor: TmgColors.border,
                color: TmgColors.statusGreen,
              ),
              const SizedBox(height: 12),
              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: TmgColors.negativeSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: TmgColors.statusRed),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      color: TmgColors.statusRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_step == 0) ...[
                ResponsiveFormSection(
                  title: 'Step 1: Business Profile, Industry & Currency',
                  subtitle:
                      'Your entire workspace, forms & AI adapt automatically',
                  icon: Icons.business_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _bizNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Business / Organization Name *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<BusinessType>(
                        isExpanded: true,
                        initialValue: _selectedSector,
                        decoration: const InputDecoration(
                          labelText: 'Business Industry / Sector *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: BusinessType.values
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(
                                  BusinessTypeConfig.configs[t]!.title,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null && v != _selectedSector) {
                            setState(() {
                              _selectedSector = v;
                              _syncSectorDefaults(v);
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      Builder(
                        builder: (ctx) {
                          final activeCountry = CountryDialService.byIso(
                            _countryIso,
                          );
                          return SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: () async {
                                final picked =
                                    await showEnterpriseCountryPicker(
                                      context: ctx,
                                      selectedCountry: activeCountry,
                                    );
                                if (picked != null && mounted) {
                                  setState(() => _countryIso = picked.isoCode);
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                side: const BorderSide(
                                  color: Color(0xFF94A3B8),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                backgroundColor: TmgColors.background,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Country / Region: ${activeCountry.fullDisplayLabel}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: TmgColors.primaryNavy,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 20,
                                    color: Color(0xFF475569),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      CurrencyPickerDropdown(
                        value: _currencyCode,
                        labelText: 'Select Your Operating Currency *',
                        onChanged: (v) => setState(() => _currencyCode = v),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F4FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: TmgColors.infoSurface),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${dashProfile.executiveHeadline} Blueprint',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sectorCfg.subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: TmgColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: dashProfile.primaryKpis
                            .map(
                              (kpi) => Chip(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: TmgColors.surface,
                                label: Text(
                                  kpi,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ] else if (_step == 1) ...[
                ResponsiveFormSection(
                  title: 'Step 2: Executive Owner & ${sectorCfg.branchLabel}',
                  subtitle: 'Configure primary leadership & operating unit',
                  icon: Icons.admin_panel_settings_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _ownerNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Owner / Executive Full Name *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      CountryPhoneField(
                        controller: _phoneCtrl,
                        marketConfig: widget.marketConfig,
                        externalDialCode: CountryDialService.byIso(_countryIso)
                            .dialCode,
                        onCountryChanged: (c) =>
                            setState(() => _countryIso = c.isoCode),
                        labelText: 'Owner Phone Number *',
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _branchCtrl,
                        decoration: InputDecoration(
                          labelText: 'Main ${sectorCfg.branchLabel} Name *',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ResponsiveFormSection(
                  title: 'Step 3: Security PINs & First ${sectorCfg.itemLabel}',
                  subtitle: 'Set role-isolated PINs and optional starter item',
                  icon: Icons.lock_outline,
                  child: ResponsiveFormGrid(
                    maxColumns: 2,
                    children: [
                      TextField(
                        controller: _bossPinCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        maxLength: 4,
                        obscureText: _obscureWizardPins,
                        decoration: InputDecoration(
                          labelText: 'Owner 4-Digit PIN *',
                          counterText: '',
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureWizardPins
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            tooltip: _obscureWizardPins
                                ? 'Show PINs'
                                : 'Hide PINs',
                            onPressed: () => setState(
                              () => _obscureWizardPins = !_obscureWizardPins,
                            ),
                          ),
                        ),
                      ),
                      TextField(
                        controller: _workerNameCtrl,
                        decoration: InputDecoration(
                          labelText: '${sectorCfg.staffLabel} Name',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      TextField(
                        controller: _workerPinCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        maxLength: 4,
                        obscureText: _obscureWizardPins,
                        decoration: InputDecoration(
                          labelText: '${sectorCfg.staffLabel} PIN *',
                          counterText: '',
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureWizardPins
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            tooltip: _obscureWizardPins
                                ? 'Show PINs'
                                : 'Hide PINs',
                            onPressed: () => setState(
                              () => _obscureWizardPins = !_obscureWizardPins,
                            ),
                          ),
                        ),
                      ),
                      TextField(
                        controller: _firstItemNameCtrl,
                        // FIX 3: Rebuild on typing so sector form appears
                        onChanged: (_) => setState(() {
                          _showSectorForm = _firstItemNameCtrl.text
                              .trim()
                              .isNotEmpty;
                        }),
                        decoration: InputDecoration(
                          labelText: 'First ${sectorCfg.itemLabel} (Optional)',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      TextField(
                        controller: _firstItemPriceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Price ($_currencyCode)',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      TextField(
                        controller: _cloudEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Cloud Sync Email (Recommended)',
                          hintText: 'owner@company.com',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      TextField(
                        controller: _cloudPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Cloud Password (min 6 chars)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_showSectorForm)
                  DynamicIndustryFormRenderer(
                    schema: sectorSchema,
                    controllers: _sectorControllers,
                    dropdownValues: _sectorDropdowns,
                    onDropdownChanged: (key, val) {
                      setState(() => _sectorDropdowns[key] = val);
                    },
                  ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  if (_awaitingEmailVerification) ...[
                    if (_cloudInfoText != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TmgColors.activeSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: TmgColors.statusGreen),
                        ),
                        child: Text(
                          _cloudInfoText!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: TmgColors.statusGreen,
                          ),
                        ),
                      ),
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Continue Offline for Now'),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: TmgColors.onBrand,
                      ),
                      onPressed: _saving ? null : _verifyAndProvisionCloud,
                      icon: const Icon(Icons.verified_outlined, size: 16),
                      label: Text(
                        _saving
                            ? 'Activating...'
                            : 'Verify Email & Activate Cloud',
                      ),
                    ),
                  ] else ...[
                    if (_step > 0)
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                _step--;
                                _errorText = null;
                              }),
                        child: const Text('Back'),
                      ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                        foregroundColor: TmgColors.onBrand,
                      ),
                      onPressed: _saving
                          ? null
                          : () {
                              if (_step == 0) {
                                if (_bizNameCtrl.text.trim().isEmpty) {
                                  setState(
                                    () => _errorText =
                                        'Please enter your Business Name.',
                                  );
                                  return;
                                }
                                setState(() {
                                  _step = 1;
                                  _errorText = null;
                                });
                              } else if (_step == 1) {
                                if (_ownerNameCtrl.text.trim().isEmpty) {
                                  setState(
                                    () =>
                                        _errorText = 'Please enter Owner Name.',
                                  );
                                  return;
                                }
                                final phoneErr =
                                    CountryDialService.validatePhone(
                                      _phoneCtrl.text.trim(),
                                    );
                                if (phoneErr != null) {
                                  setState(() => _errorText = phoneErr);
                                  return;
                                }
                                setState(() {
                                  _step = 2;
                                  _errorText = null;
                                });
                              } else {
                                _completeWizard();
                              }
                            },
                      child: Text(
                        _step < 2
                            ? 'Next'
                            : (_saving ? 'Setting Up...' : 'Launch Workspace'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
