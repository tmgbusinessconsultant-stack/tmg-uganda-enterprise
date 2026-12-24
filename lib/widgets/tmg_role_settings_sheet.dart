import 'country_phone_field.dart';
import '../config/app_release_config.dart';
import '../services/governance/industry_migration_service.dart';
import '../services/payments/payment_provider.dart';
import '../features/settings/boss_profile_editor_screen.dart';
import '../features/settings/business_audit_history_screen.dart';
import '../core/utils/country_dial_service.dart';
import '../core/utils/currency_service.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../core/constants/business_types.dart';
import '../core/theme/app_theme.dart';
import '../services/offline/tmg_store.dart';

class TmgRoleSettingsSheet extends StatefulWidget {
  final TmgStore store;
  const TmgRoleSettingsSheet({super.key, required this.store});

  @override
  State<TmgRoleSettingsSheet> createState() => _TmgRoleSettingsSheetState();
}

class _TmgRoleSettingsSheetState extends State<TmgRoleSettingsSheet> {
  final _pinCtrl = TextEditingController();
  bool _revealBossPin = false;
  bool _revealAdminPin = false;
  bool _revealGeminiKey = false;
  String? _trialDaysError;
  late final _geminiCtrl = TextEditingController(
    text: widget.store.geminiApiKey,
  );
  late final _trialDaysCtrl = TextEditingController(
    text: widget.store.defaultTrialDays.toString(),
  );
  late final _headlineCtrl = TextEditingController(
    text: widget.store.landingHeadline,
  );
  late final _subheadlineCtrl = TextEditingController(
    text: widget.store.landingSubheadline,
  );
  late final _promoCtrl = TextEditingController(
    text: widget.store.landingPromoBanner,
  );
  late final _clientAdCtrl = TextEditingController(
    text: widget.store.clientBroadcastAd,
  );
  late int _adDurationDays = widget.store.broadcastAdDurationDays;
  late final _starterFeeCtrl = TextEditingController(
    text: widget.store.starterFeeUGX.toStringAsFixed(0),
  );
  late final _growthFeeCtrl = TextEditingController(
    text: widget.store.growthFeeUGX.toStringAsFixed(0),
  );
  late final _bossFeeCtrl = TextEditingController(text: '0');
  late final _entFeeCtrl = TextEditingController(
    text: widget.store.enterpriseFeeUGX.toStringAsFixed(0),
  );
  late final _appVerCtrl = TextEditingController(
    text: widget.store.latestCloudAppVersion,
  );

  @override
  void dispose() {
    _pinCtrl.dispose();
    _geminiCtrl.dispose();
    _trialDaysCtrl.dispose();
    _headlineCtrl.dispose();
    _subheadlineCtrl.dispose();
    _promoCtrl.dispose();
    _clientAdCtrl.dispose();
    _starterFeeCtrl.dispose();
    _growthFeeCtrl.dispose();
    _bossFeeCtrl.dispose();
    _entFeeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.store.currentUserRole ?? 'BOSS';
    final biz = widget.store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: ListView(
          children: [
            Row(
              children: [
                const Icon(Icons.settings, color: TmgColors.primaryNavy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'APP & SECURITY SETTINGS ($role)',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),

            // 1. WORKER POS SETTINGS (Workers CANNOT change PINs \u2014 Boss controls all Worker PINs)
            if (role == 'WORKER') ...[
              Card(
                color: Colors.blueGrey.shade50,
                child: ListTile(
                  leading: const Icon(
                    Icons.badge,
                    color: TmgColors.primaryNavy,
                  ),
                  title: Text(
                    'Cashier: ${widget.store.loggedInUserName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Business: ${biz.bossName} (${config.title})\nSecurity Note: Worker PINs are managed strictly by your Boss.',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'POS TERMINAL PREFERENCES',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              SwitchListTile(
                title: const Text(
                  'Auto-Open Receipt Preview After Sale',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Show printable receipt immediately after checkout',
                  style: TextStyle(fontSize: 11),
                ),
                value: widget.store.autoShowReceiptAfterSale,
                onChanged: (v) {
                  widget.store.updatePosPreferences(autoReceipt: v);
                  setState(() {});
                },
              ),
              SwitchListTile(
                title: const Text(
                  '80mm Thermal Printer Format',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Optimized for 80mm Bluetooth/USB POS receipt printers',
                  style: TextStyle(fontSize: 11),
                ),
                value: widget.store.thermal80mmDefault,
                onChanged: (v) {
                  widget.store.updatePosPreferences(thermal80mm: v);
                  setState(() {});
                },
              ),
            ],

            // 2. BOSS / OWNER SETTINGS
            if (role == 'BOSS') ...[
              const Text(
                'COMPANY DEFAULT CURRENCY (SINGLE SOURCE)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'All branches, supplier orders, POS, payroll & expenses inherit this currency. Historical records retain their original currency code.',
                style: TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue:
                    CurrencyService.allCurrencies.any(
                      (c) => c.code == widget.store.currencyCode,
                    )
                    ? widget.store.currencyCode
                    : 'USD',
                decoration: const InputDecoration(
                  labelText: 'Active Company Currency',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: CurrencyService.allCurrencies
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.code,
                        child: Text(c.dropdownLabel),
                      ),
                    )
                    .toList(),
                onChanged: (val) async {
                  if (val == null || val == widget.store.currencyCode) {
                    return;
                  }
                  if (!widget.store.hasCompletedSales) {
                    await widget.store.updateBusinessCurrency(val);
                    if (mounted) setState(() {});
                    return;
                  }
                  final oldCur = widget.store.currencyCode;
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      insetPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 18,
                      ),
                      title: const Text('Currency Change'),
                      content: Text(
                        'You have existing completed sales recorded in $oldCur.\n\n'
                        'Changing to $val will NOT convert:\n'
                        '\u2022 Previous sales\n'
                        '\u2022 Previous receipts\n'
                        '\u2022 Previous reports\n'
                        '\u2022 Previous profits\n\n'
                        'Future transactions will use $val.\n\nContinue?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Continue'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await widget.store.updateBusinessCurrency(val);
                    if (mounted) setState(() {});
                  }
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 6,
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              BossProfileEditorScreen(store: widget.store),
                        ),
                      ),
                      icon: const Icon(Icons.business, size: 16),
                      label: const Text('Edit Business Profile & Tax ID'),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              BusinessAuditHistoryScreen(store: widget.store),
                        ),
                      ),
                      icon: const Icon(Icons.history, size: 16),
                      label: const Text(
                        'Business Audit History & Price Wizard',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (role == 'BOSS') ...[
              const Text(
                'BUSINESS SECTOR & WORKSPACE',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<BusinessType>(
                isExpanded: true,
                initialValue: biz.businessType,
                decoration: const InputDecoration(
                  labelText: 'Active Business Sector',
                  border: OutlineInputBorder(),
                ),
                items: BusinessType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(BusinessTypeConfig.configs[t]!.title),
                      ),
                    )
                    .toList(),
                onChanged: (val) async {
                  if (val == null ||
                      val == widget.store.activeBusiness.businessType) {
                    return;
                  }
                  final impact = IndustryMigrationService.assessImpact(
                    store: widget.store,
                    targetSector: val,
                  );
                  final fromCfg =
                      BusinessTypeConfig.configs[impact.fromSector]!;
                  final toCfg = BusinessTypeConfig.configs[val]!;
                  final approved = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Row(
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            color: TmgColors.primaryNavy,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Industry Sector Migration Review',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      content: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Switching from ${fromCfg.title} to ${toCfg.title}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '• Active Catalog Items: ${impact.activeCatalogItems}\n• Ledger & Audit Records: ${impact.activeRecords}\n• Sector-Specific Records: ${impact.sectorSpecificRecords}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                              if (impact.warnings.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.amber.shade400,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'IMPACT & COMPATIBILITY NOTES:',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.amber,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ...impact.warnings.map(
                                        (w) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 3,
                                          ),
                                          child: Text(
                                            '• $w',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              const Text(
                                'All financial ledgers, staff PINs, Power BI exports, and audit logs remain intact.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const Text('Approve & Migrate'),
                        ),
                      ],
                    ),
                  );
                  if (approved == true) {
                    await IndustryMigrationService.executeApprovedMigration(
                      store: widget.store,
                      targetSector: val,
                      approvedBy: widget.store.loggedInUserName,
                    );
                    if (mounted) setState(() {});
                  }
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'BOSS SECURITY PIN',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Update your 4-digit Boss PIN below. To change or revoke a Worker\'s PIN when staff leave, open Dashboard \u2192 Branches & Team.',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pinCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      obscureText: !_revealBossPin,
                      decoration: InputDecoration(
                        labelText: 'New 4-Digit Boss PIN',
                        counterText: '',
                        suffixIcon: IconButton(
                          tooltip: _revealBossPin ? 'Hide PIN' : 'Show PIN',
                          icon: Icon(
                            _revealBossPin
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () =>
                              setState(() => _revealBossPin = !_revealBossPin),
                        ),
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final ok = widget.store.updateBossPin(_pinCtrl.text);
                      if (!ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: TmgColors.statusRed,
                            content: Text('Enter a valid 4-digit numeric PIN!'),
                          ),
                        );
                        return;
                      }
                      _pinCtrl.clear();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: TmgColors.statusGreen,
                          content: Text('Boss PIN updated successfully!'),
                        ),
                      );
                    },
                    child: const Text('Update PIN'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'POS & RECEIPT DEFAULTS',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              SwitchListTile(
                title: const Text(
                  'Auto-Open Receipt Preview After POS Sale',
                  style: TextStyle(fontSize: 13),
                ),
                value: widget.store.autoShowReceiptAfterSale,
                onChanged: (v) {
                  widget.store.updatePosPreferences(autoReceipt: v);
                  setState(() {});
                },
              ),
              Card(
                color: Colors.indigo.shade50,
                child: ListTile(
                  dense: true,
                  title: Text(
                    'Subscription: ${biz.planName}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Fee: ${widget.store.formatMoneyForCurrency(biz.monthlyFeeUGX, biz.currencyCode)}/mo \u2022 Balance Due: ${widget.store.formatMoneyForCurrency(biz.balanceRemainingUGX, biz.currencyCode)}',
                  ),
                  trailing: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () =>
                        _openGlobalSubscriptionCheckout(context, biz),
                    icon: const Icon(Icons.rocket_launch, size: 15),
                    label: const Text(
                      'Upgrade / Pay',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            // 3. TMG SUPER ADMIN SETTINGS (HQ Master Security & Diagnostics)
            if (role == 'ADMIN') ...[
              const Text(
                'GLOBAL DEFAULT COUNTRY & CURRENCY (NEW CLIENT DEFAULTS)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Builder(
                      builder: (ctx) {
                        final activeCountry = CountryDialService.byIso(
                          widget.store.defaultAdminCountryCode,
                        );
                        return InkWell(
                          onTap: () async {
                            final picked = await showEnterpriseCountryPicker(
                              context: ctx,
                              selectedCountry: activeCountry,
                            );
                            if (picked != null) {
                              widget.store.setDefaultPlatformLocale(
                                countryCode: picked.isoCode,
                                currencyCode: picked.currencyCode,
                              );
                              setState(() {});
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Default Country',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    activeCountry.fullDisplayLabel,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down, size: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue:
                          CurrencyService.allCurrencies.any(
                            (c) =>
                                c.code == widget.store.defaultAdminCurrencyCode,
                          )
                          ? widget.store.defaultAdminCurrencyCode
                          : 'USD',
                      decoration: const InputDecoration(
                        labelText: 'Default Currency',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: CurrencyService.allCurrencies
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.code,
                              child: Text(
                                c.dropdownLabel,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (curr) {
                        if (curr == null) {
                          return;
                        }
                        widget.store.setDefaultPlatformLocale(
                          countryCode: widget.store.defaultAdminCountryCode,
                          currencyCode: curr,
                        );
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue:
                    CurrencyService.allCurrencies.any(
                      (c) => c.code == biz.currencyCode,
                    )
                    ? biz.currencyCode
                    : 'USD',
                decoration: InputDecoration(
                  labelText: 'Per-Client Override (${biz.bossName} Currency)',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                items: CurrencyService.allCurrencies
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.code,
                        child: Text(c.dropdownLabel),
                      ),
                    )
                    .toList(),
                onChanged: (curr) {
                  if (curr == null) {
                    return;
                  }
                  widget.store.updateClientLocaleAndCurrency(
                    businessId: biz.id,
                    countryCode: biz.countryCode,
                    dialCode: biz.dialCode,
                    currencyCode: curr,
                  );
                  setState(() {});
                },
              ),
              const SizedBox(height: 14),
              Text(
                'TMG GLOBAL HQ MASTER SECURITY',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pinCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      obscureText: !_revealAdminPin,
                      decoration: InputDecoration(
                        labelText: 'New Master Admin PIN (4-6 digits)',
                        counterText: '',
                        suffixIcon: IconButton(
                          tooltip: _revealAdminPin ? 'Hide PIN' : 'Show PIN',
                          icon: Icon(
                            _revealAdminPin
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () => setState(
                            () => _revealAdminPin = !_revealAdminPin,
                          ),
                        ),
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final ok = widget.store.updateAdminMasterPin(
                        _pinCtrl.text,
                      );
                      if (!ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: TmgColors.statusRed,
                            content: Text('Enter 4 to 6 numeric digits!'),
                          ),
                        );
                        return;
                      }
                      _pinCtrl.clear();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: TmgColors.statusGreen,
                          content: Text('TMG Master Admin PIN updated!'),
                        ),
                      );
                    },
                    child: const Text('Save PIN'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 14),
              const Text(
                'LIVE CLOUD AI GATEWAY (SERVER-MANAGED GEMINI 3.5)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Live AI runs securely via the authenticated Render Cloud Gateway (gemini-3.5-flash-lite). Optional local override key below is only needed for standalone offline-gateway diagnostics.',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _geminiCtrl,
                      obscureText: !_revealGeminiKey,
                      decoration: InputDecoration(
                        labelText: 'Google Gemini API Key (Optional)',
                        hintText: 'AIzaSy...',
                        suffixIcon: IconButton(
                          tooltip: _revealGeminiKey ? 'Hide Key' : 'Show Key',
                          icon: Icon(
                            _revealGeminiKey
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () => setState(
                            () => _revealGeminiKey = !_revealGeminiKey,
                          ),
                        ),
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      widget.store.updateGeminiApiKey(_geminiCtrl.text);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: TmgColors.statusGreen,
                          content: Text(
                            widget.store.geminiApiKey.isEmpty
                                ? 'AI set to 100% Offline Sector Coach mode.'
                                : 'Live Gemini AI Key saved! Online conversational AI active.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Save Key'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'LAUNCH TRIAL CONTROL (ENTERPRISE CAPPED AT 14 DAYS)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Change launch trial days anytime (e.g. 30 at launch \u2192 14 \u2192 7). Enterprise Plan is automatically capped at 14 days max.',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _trialDaysCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) {
                        if (_trialDaysError != null) {
                          setState(() => _trialDaysError = null);
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Standard Trial Days (e.g. 30, 14, 7)',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ).copyWith(errorText: _trialDaysError),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final d = int.tryParse(_trialDaysCtrl.text.trim());
                      if (d == null || d < 1 || d > 60) {
                        setState(() {
                          _trialDaysError = 'Enter a whole number of trial days from 1 to 60.';
                        });
                        return;
                      }
                      widget.store.updateDefaultTrialDays(d);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: TmgColors.statusGreen,
                          content: Text(
                            'Launch Trial set to ${widget.store.defaultTrialDays} days (Enterprise max 14d).',
                          ),
                        ),
                      );
                    },
                    child: const Text('Save Days'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'LANDING PAGE, PUBLIC PRICING & CLIENT ADS',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _headlineCtrl,
                decoration: const InputDecoration(
                  labelText: 'Login Page Headline',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _subheadlineCtrl,
                decoration: const InputDecoration(
                  labelText: 'Login Page Subheadline',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _promoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Login Screen Promo Banner (Leave blank to hide)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _clientAdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Broadcast Ad / Offer to All Boss Dashboards',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: const [1, 3, 7, 30].contains(_adDurationDays)
                    ? _adDurationDays
                    : 7,
                decoration: const InputDecoration(
                  labelText: 'Auto-Expire Client Ad After',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('24 Hours (1 Day)')),
                  DropdownMenuItem(value: 3, child: Text('3 Days')),
                  DropdownMenuItem(
                    value: 7,
                    child: Text('7 Days (Recommended)'),
                  ),
                  DropdownMenuItem(value: 30, child: Text('30 Days')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _adDurationDays = v);
                  }
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _starterFeeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText:
                            'Starter (${widget.store.defaultAdminCurrencyCode})',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _growthFeeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText:
                            'Business (${widget.store.defaultAdminCurrencyCode})',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bossFeeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText:
                            'Free Tier (${widget.store.defaultAdminCurrencyCode})',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _entFeeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText:
                            'Enterprise (${widget.store.defaultAdminCurrencyCode})',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.accentGold,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () {
                    widget.store.updateAdminCommercialConfig(
                      headline: _headlineCtrl.text,
                      subheadline: _subheadlineCtrl.text,
                      promoBanner: _promoCtrl.text,
                      broadcastAd: _clientAdCtrl.text,
                      adDurationDays: _adDurationDays,
                      starterFee: double.tryParse(_starterFeeCtrl.text) ?? 19,
                      growthFee: double.tryParse(_growthFeeCtrl.text) ?? 49,
                      bossFee: double.tryParse(_bossFeeCtrl.text) ?? 0,
                      enterpriseFee: double.tryParse(_entFeeCtrl.text) ?? 149,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: TmgColors.statusGreen,
                        content: Text(
                          'Landing page, subscription prices & client ads updated!',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.campaign),
                  label: const Text(
                    'PUBLISH LANDING, PRICES & ADS',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.storage,
                    color: TmgColors.statusGreen,
                  ),
                  title: const Text(
                    'Offline Hive & Cloud Sync Engine',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  subtitle: Text(
                    'Active Clients: ${widget.store.liveBusinesses.length} \u2022 Pending Offline Sync Items: ${widget.store.pendingSyncCount}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Card(
              color: widget.store.isAppUpdateAvailable
                  ? Colors.green.shade50
                  : Colors.blueGrey.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          widget.store.isAppUpdateAvailable
                              ? Icons.system_update
                              : Icons.verified,
                          color: widget.store.isAppUpdateAvailable
                              ? TmgColors.statusGreen
                              : TmgColors.primaryNavy,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.store.isAppUpdateAvailable
                                ? 'NEW APP UPDATE AVAILABLE (v${widget.store.latestCloudAppVersion})'
                                : 'TMG App Version: v${TmgStore.installedAppVersion} (Up to Date)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (role == 'ADMIN') ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _appVerCtrl,
                              decoration: const InputDecoration(
                                labelText:
                                    'Published Cloud Version (e.g. 1.1.0)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              widget.store.setLatestCloudAppVersion(
                                _appVerCtrl.text,
                              );
                              setState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: TmgColors.statusGreen,
                                  content: Text(
                                    'Published cloud version v${_appVerCtrl.text.trim()}!',
                                  ),
                                ),
                              );
                            },
                            child: const Text('Publish'),
                          ),
                        ],
                      ),
                    ],
                    if (widget.store.isAppUpdateAvailable) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.statusGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => launchUrl(
                              Uri.parse(AppReleaseConfig.androidApkUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                            icon: const Icon(Icons.android, size: 16),
                            label: const Text(
                              'Update Android (.apk)',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => launchUrl(
                              Uri.parse(AppReleaseConfig.windowsZipUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                            icon: const Icon(Icons.desktop_windows, size: 16),
                            label: const Text(
                              'Update Windows (.zip)',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openGlobalSubscriptionCheckout(BuildContext context, dynamic biz) {
    final String currencyCode = (biz.currencyCode as String?) ?? 'USD';
    final options = PaymentProviderRouter.optionsForCurrency(currencyCode);
    GlobalGatewayType selectedGateway = options.first.gateway;
    String selectedPlan = (biz.planName as String?) ?? 'Growth Plan';
    final refCtrl = TextEditingController();

    final plans = <Map<String, dynamic>>[
      {'name': 'Starter Plan', 'ugx': 100000.0},
      {'name': 'Growth Plan', 'ugx': 200000.0},
      {'name': 'Boss Plan', 'ugx': 350000.0},
      {'name': 'Premium Plan', 'ugx': 500000.0},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final currentPlanObj = plans.firstWhere(
            (p) => p['name'] == selectedPlan,
            orElse: () => {
              'name': selectedPlan,
              'ugx': (biz.monthlyFeeUGX as num?)?.toDouble() ?? 200000.0,
            },
          );
          final double planAmountUGX = (currentPlanObj['ugx'] as num)
              .toDouble();

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified_user, color: Colors.indigo),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Upgrade / Renew Subscription ($currencyCode)',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: plans.any((p) => p['name'] == selectedPlan)
                        ? selectedPlan
                        : 'Growth Plan',
                    decoration: const InputDecoration(
                      labelText: 'Select Subscription Tier',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: plans
                        .map(
                          (p) => DropdownMenuItem<String>(
                            value: p['name'] as String,
                            child: Text(
                              '${p['name']} \u2014 ${widget.store.formatMoneyForCurrency((p['ugx'] as num).toDouble(), currencyCode)}/mo',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setModal(() => selectedPlan = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'AVAILABLE PAYMENT GATEWAYS ($currencyCode)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...options.map((opt) {
                    final isSelected = selectedGateway == opt.gateway;
                    return Card(
                      elevation: isSelected ? 2 : 0,
                      color: isSelected
                          ? Colors.indigo.shade50
                          : Colors.grey.shade50,
                      child: ListTile(
                        dense: true,
                        onTap: () =>
                            setModal(() => selectedGateway = opt.gateway),
                        leading: Icon(
                          isSelected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: isSelected
                              ? Colors.indigo.shade700
                              : Colors.grey,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                opt.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            if (opt.isRecommended)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade700,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'RECOMMENDED',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          opt.subtitle,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  TextField(
                    controller: refCtrl,
                    decoration: InputDecoration(
                      labelText: 'Payment Reference / Transaction ID *',
                      hintText: selectedGateway == GlobalGatewayType.mobileMoney
                          ? 'e.g. MP261126.1942.A91827'
                          : 'e.g. TXN-9843120-GLOBAL',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () {
                      final ref = refCtrl.text.trim().toUpperCase();
                      if (ref.length < 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please enter a valid payment transaction reference.',
                            ),
                          ),
                        );
                        return;
                      }
                      final provider = PaymentProviderRouter.byGateway(
                        selectedGateway,
                      );
                      widget.store.submitMoMoPayment(
                        payerPhone: (biz.phone as String?) ?? '',
                        transactionRef:
                            '${provider.providerId.toUpperCase()}:$ref',
                        amountUGX: planAmountUGX,
                        requestedPlanName: selectedPlan,
                        requestedPlanFeeUGX: planAmountUGX,
                        businessId: biz.id as String?,
                      );
                      Navigator.pop(ctx);
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Payment submitted via ${provider.displayName} ($ref)!',
                          ),
                          backgroundColor: Colors.green.shade800,
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_circle),
                    label: Text(
                      'Submit Payment (${widget.store.formatMoneyForCurrency(planAmountUGX, currencyCode)})',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
