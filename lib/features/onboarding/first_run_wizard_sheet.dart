import '../../core/utils/country_dial_service.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/market_config.dart';
import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../models/catalog_item_model.dart';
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
      builder: (_) => FirstRunOnboardingWizard(
        store: store,
        marketConfig: marketConfig,
      ),
    );
  }

  @override
  State<FirstRunOnboardingWizard> createState() => _FirstRunOnboardingWizardState();
}

class _FirstRunOnboardingWizardState extends State<FirstRunOnboardingWizard> {
  int _step = 0;
  final _bizNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _branchCtrl = TextEditingController(text: 'Main Branch');
  final _bossPinCtrl = TextEditingController();
  final _workerNameCtrl = TextEditingController(text: 'Cashier 1');
  final _workerPinCtrl = TextEditingController();
  final _firstItemNameCtrl = TextEditingController();
  final _firstItemPriceCtrl = TextEditingController();

  BusinessType _selectedSector = BusinessType.retail;
  late String _currencyCode = widget.marketConfig.currencyCode;
  String? _errorText;
  bool _saving = false;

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
    super.dispose();
  }

  Future<void> _completeWizard() async {
    final bizName = _bizNameCtrl.text.trim();
    final ownerName = _ownerNameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final branchName = _branchCtrl.text.trim().isEmpty ? 'Main Branch' : _branchCtrl.text.trim();
    final bossPin = _bossPinCtrl.text.trim();
    final workerName = _workerNameCtrl.text.trim().isEmpty ? 'Cashier 1' : _workerNameCtrl.text.trim();
    final workerPin = _workerPinCtrl.text.trim();

    if (bizName.isEmpty || ownerName.isEmpty || phone.isEmpty) {
      setState(() => _errorText = 'Complete Business Name, Owner Name, and Phone Number.');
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

    setState(() {
      _saving = true;
      _errorText = null;
    });

    widget.store.registerNewClient(
      bossName: ownerName,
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
      details: 'Created business "$bizName" ($_currencyCode) with branch "$branchName".',
    );

    final firstItemName = _firstItemNameCtrl.text.trim();
    final firstItemPrice = double.tryParse(_firstItemPriceCtrl.text.trim()) ?? 0;
    if (firstItemName.isNotEmpty && firstItemPrice > 0) {
      widget.store.addCatalogItem(
        CatalogItemModel(
          id: 'itm_${DateTime.now().microsecondsSinceEpoch}',
          businessId: bizId,
          branchId: branchId,
          name: firstItemName,
          category: 'General',
          costPriceUGX: 0,
          sellingPriceUGX: firstItemPrice,
          stockQty: 10,
          reorderLevel: 3,
        ),
      );
      await AuditLogService.record(
        actorRole: 'BOSS',
        actorName: ownerName,
        businessId: bizId,
        action: AuditEvents.firstProductCreated,
        details: 'Created first catalog item "$firstItemName" at $firstItemPrice $_currencyCode.',
      );
    }

    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: ownerName,
      businessId: bizId,
      action: AuditEvents.onboardingCompleted,
      details: 'Completed 3-minute setup for $bizName ($_currencyCode).',
    );

    widget.store.currentUserRole = 'BOSS';
    widget.store.loggedInUserName = ownerName;
    widget.store.loggedInBranchId = branchId;

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      scrollable: true,
      title: Row(
        children: [
          const Icon(Icons.rocket_launch, color: TmgColors.primaryNavy),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '3-Minute Business Setup (${_step + 1}/3)',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / 3,
              backgroundColor: Colors.blueGrey.shade100,
              color: TmgColors.statusGreen,
            ),
            const SizedBox(height: 12),
            if (_errorText != null) ...[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                child: Text(_errorText!, style: const TextStyle(color: TmgColors.statusRed, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 10),
            ],
            if (_step == 0) ...[
              const Text('Step 1: Business Profile & Currency', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(controller: _bizNameCtrl, decoration: const InputDecoration(labelText: 'Business / Company Name *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              DropdownButtonFormField<BusinessType>(
                          isExpanded: true,
                initialValue: _selectedSector,
                decoration: const InputDecoration(labelText: 'Business Sector *', border: OutlineInputBorder(), isDense: true),
                items: BusinessType.values.map((t) => DropdownMenuItem(value: t, child: Text(BusinessTypeConfig.configs[t]!.title))).toList(),
                onChanged: (v) { if (v != null) setState(() => _selectedSector = v); },
              ),
              const SizedBox(height: 8),
              CurrencyPickerDropdown(
                value: _currencyCode,
                labelText: 'Select Your Currency *',
                onChanged: (v) => setState(() => _currencyCode = v),
              ),
            ] else if (_step == 1) ...[
              const Text('Step 2: Owner Account & Main Branch', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(controller: _ownerNameCtrl, decoration: const InputDecoration(labelText: 'Owner / Executive Full Name *', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              CountryPhoneField(controller: _phoneCtrl, marketConfig: widget.marketConfig, labelText: 'Owner Phone Number *'),
              const SizedBox(height: 8),
              TextField(controller: _branchCtrl, decoration: const InputDecoration(labelText: 'Main Branch Name *', border: OutlineInputBorder(), isDense: true)),
            ] else ...[
              const Text('Step 3: Security PINs & First Product', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(controller: _bossPinCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, decoration: const InputDecoration(labelText: 'Owner 4-Digit PIN (Non-Sequential) *', counterText: '', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: _workerNameCtrl, decoration: const InputDecoration(labelText: 'Cashier Name', border: OutlineInputBorder(), isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _workerPinCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, decoration: const InputDecoration(labelText: 'Cashier PIN *', counterText: '', border: OutlineInputBorder(), isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(flex: 2, child: TextField(controller: _firstItemNameCtrl, decoration: const InputDecoration(labelText: 'First Product (Optional)', border: OutlineInputBorder(), isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _firstItemPriceCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Selling Price ($_currencyCode)', border: const OutlineInputBorder(), isDense: true))),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (_step > 0)
          OutlinedButton(
            onPressed: _saving ? null : () => setState(() { _step--; _errorText = null; }),
            child: const Text('Back'),
          ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
          onPressed: _saving
              ? null
              : () {
                  if (_step == 0) {
                    if (_bizNameCtrl.text.trim().isEmpty) {
                      setState(() => _errorText = 'Please enter your Business Name.');
                      return;
                    }
                    setState(() { _step = 1; _errorText = null; });
                  } else if (_step == 1) {
                    if (_ownerNameCtrl.text.trim().isEmpty) {
                      setState(() => _errorText = 'Please enter Owner Name.');
                      return;
                    }
                    final phoneErr = CountryDialService.validatePhone(_phoneCtrl.text.trim());
                    if (phoneErr != null) {
                      setState(() => _errorText = phoneErr);
                      return;
                    }
                    setState(() { _step = 2; _errorText = null; });
                  } else {
                    _completeWizard();
                  }
                },
          child: Text(_step < 2 ? 'Next' : (_saving ? 'Setting Up...' : 'Launch Workspace')),
        ),
      ],
    );
  }
}



