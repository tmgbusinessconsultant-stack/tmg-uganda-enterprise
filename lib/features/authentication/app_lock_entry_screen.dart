// F8 family: docs/families/F8.md
import '../partners/delivery_company_fleet_screen.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/services.dart';

import '../../models/partners/partner_profile.dart';
import '../partners/partner_onboarding_sheet.dart';
import '../partners/partner_hub_screen.dart';
import '../../services/security/enterprise_sso_service.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';
import 'package:flutter/material.dart';

import '../../core/config/market_config.dart';
import '../../core/config/device_context.dart';
import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_dial_service.dart';
import '../../core/utils/currency_service.dart';
import '../../models/business_model.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/payments/payment_provider.dart';
import '../../services/firebase/firebase_auth_guard.dart';
import '../../services/firebase/firebase_tenant_provisioning_service.dart';
import '../../widgets/country_phone_field.dart';
import '../platform_v2/domain/platform_v2_models.dart';
import '../platform_v2/presentation/p3_marketplace_growth_tab.dart';
import '../ai_center/domain/document_permissions.dart';
import '../platform_v2/services/tmg_platform_v2_service.dart';
import 'verified_email_identity_dialog.dart';
import 'presentation/tmg_premium_login_widgets.dart';
import '../../config/app_release_config.dart';

import '../../widgets/tmg_messenger.dart';

class TmgAppLockEntryScreen extends StatefulWidget {
  final TmgStore store;
  final MarketConfig initialMarketConfig;
  final int initialTab;
  final TmgAccountType? initialAccountType;
  final String? initialPlanId;
  final String? initialCurrencyCode;
  final VoidCallback? onExploreMarketplace;
  final VoidCallback? onGetHelp;

  const TmgAppLockEntryScreen({
    super.key,
    required this.store,
    required this.initialMarketConfig,
    this.initialTab = 0,
    this.initialAccountType,
    this.initialPlanId,
    this.initialCurrencyCode,
    this.onExploreMarketplace,
    this.onGetHelp,
  });

  @override
  State<TmgAppLockEntryScreen> createState() => _TmgAppLockEntryScreenState();
}

class _TmgAppLockEntryScreenState extends State<TmgAppLockEntryScreen> {
  int _tab = 0;
  int _regStep = 0;
  String _role = 'BOSS';
  late final MarketConfig _marketCfg = widget.initialMarketConfig;
  String? _errorMsg;
  bool _showSuperAdminChip = false;
  bool _rememberMe = false;
  bool _hasRememberedLogin = false;
  bool _biometricAvailable = false;
  String _biometricLabel = 'Unlock with Fingerprint / Face ID';
  final LocalAuthentication _localAuth = LocalAuthentication();

  TmgAccountType _regAccountType = TmgAccountType.business;
  String _selectedPlanId = 'business';
  String? _hoveredPlanId;
  int? _hoveredTab;
  TmgAccountType? _hoveredAccountType;
  BusinessType _regSector = BusinessType.retail;
  bool _regPayNow = false;
  bool _regAcceptedTerms = true;
  bool _showSuccessCard = false;
  bool _cloudProvisioningBusy = false;
  bool _cloudOwnerProvisioned = false;
  String? _cloudProvisioningMessage;
  bool _hasResumableDraft = false;

  String? _createdBusinessId;
  String _createdPhone = '';
  String _createdPin = '';
  String _createdWorkspaceName = '';
  String _createdPlanName = '';
  String _createdCurrency = 'USD';
  String _createdScopeSummary = '';
  TmgAccountType _createdType = TmgAccountType.business;
  String _createdPlanId = 'business';

  final _phoneCtrl = TextEditingController();
  String _fullSignInPhone = '';
  final _pinCtrl = TextEditingController();
  final FocusNode _pinFocus = FocusNode();
  bool _pinFocused = false;
  String? _selectedBranchId;

  final _regBizCtrl = TextEditingController();
  final _regOwnerCtrl = TextEditingController();
  final _regPhoneCtrl = TextEditingController();
  String _fullRegPhone = '';
  final _regBranchCtrl = TextEditingController(text: 'Main Branch');
  final _regOpenTimeCtrl = TextEditingController(text: '08:00');
  final _regCloseTimeCtrl = TextEditingController(text: '21:00');
  final _regOwnerPinCtrl = TextEditingController();
  final _regCashierPinCtrl = TextEditingController();
  final _regPaymentRefCtrl = TextEditingController();
  bool _obscureSignInPin = true;
  bool _obscureRegPins = true;
  late final _device = DeviceDetector.detect();
  late String _regCountryIso = _device.country.iso;
  late String _regCurrency = _device.country.currencyCode;

  static const String _hiddenAccountsBoxName = 'tmg_hidden_quick_accounts_v1';
  String? _selectedQuickAccountId;
  final Set<String> _hiddenQuickAccountIds = <String>{};

  bool _isSeedOrDemoBusiness(BusinessModel b) {
    if (b.isDemo) return true;
    final idLower = b.id.trim().toLowerCase();
    final nameLower = b.businessName.trim().toLowerCase();
    return idLower == 'biz_001' ||
        idLower == 'biz_002' ||
        idLower.startsWith('demo_') ||
        idLower.startsWith('demo-') ||
        idLower.startsWith('seed_') ||
        nameLower.contains('demo workspace');
  }

  List<BusinessModel> get _eligibleQuickAccounts {
    return widget.store.businesses
        .where(
          (b) =>
              !_isSeedOrDemoBusiness(b) &&
              !_hiddenQuickAccountIds.contains(b.id),
        )
        .toList();
  }

  Future<void> _loadHiddenQuickAccounts() async {
    try {
      final box = Hive.isBoxOpen(_hiddenAccountsBoxName)
          ? Hive.box(_hiddenAccountsBoxName)
          : await Hive.openBox(_hiddenAccountsBoxName);
      final saved = box.get('hidden_ids');
      if (saved is List && mounted) {
        setState(() {
          _hiddenQuickAccountIds.addAll(saved.map((e) => e.toString()));
        });
      }
    } catch (_) {}
  }

  Future<void> _forgetQuickAccount(BusinessModel biz) async {
    setState(() {
      _hiddenQuickAccountIds.add(biz.id);
      if (_selectedQuickAccountId == biz.id) {
        _selectedQuickAccountId = null;
        _phoneCtrl.clear();
        _fullSignInPhone = '';
        _pinCtrl.clear();
      }
      _errorMsg = null;
    });
    try {
      final box = Hive.isBoxOpen(_hiddenAccountsBoxName)
          ? Hive.box(_hiddenAccountsBoxName)
          : await Hive.openBox(_hiddenAccountsBoxName);
      await box.put('hidden_ids', _hiddenQuickAccountIds.toList());
    } catch (_) {}
  }

  String _maskPhoneForAccountCard(String rawPhone) {
    final clean = rawPhone.trim();
    if (clean.length <= 6) return clean;
    final prefix = clean.substring(0, clean.length > 8 ? 4 : 3);
    final suffix = clean.substring(clean.length - 4);
    return '$prefix \u2022\u2022\u2022\u2022 $suffix';
  }

  void _selectQuickAccount(BusinessModel biz) {
    final isPersonal = biz.accountType == TmgAccountType.personal;
    setState(() {
      _selectedQuickAccountId = biz.id;
      _role = isPersonal ? 'PERSONAL' : 'BOSS';
      _phoneCtrl.text = biz.phone;
      _fullSignInPhone = biz.phone;
      _pinCtrl.clear();
      _errorMsg = null;
    });
  }

  String _sectorTitle(BusinessType bt) {
    final cfg = BusinessTypeConfig.configs[bt];
    if (cfg != null) return cfg.title;
    final n = bt.name;
    return n.isEmpty ? 'General' : '${n.toUpperCase()}${n.substring(1)}';
  }

  List<TmgSubscriptionPlan> _plansForSelectedType() {
    final v2 = TmgPlatformV2Service.instance;
    if (_regAccountType == TmgAccountType.personal) {
      return [v2.planById('personal_free'), v2.planById('personal_premium')];
    }
    return [
      v2.planById('free'),
      v2.planById('starter'),
      v2.planById('business'),
      v2.planById('enterprise'),
    ];
  }

  TmgSubscriptionPlan get _activeSelectedPlan =>
      TmgPlatformV2Service.instance.planById(_selectedPlanId);

  double _planPriceInSelectedCurrency(TmgSubscriptionPlan plan) {
    if (plan.monthlyUsd <= 0) return 0.0;
    return CurrencyService.convert(plan.monthlyUsd, 'USD', _regCurrency);
  }

  String _planEntitlementSummary(TmgSubscriptionPlan plan) {
    if (_regAccountType == TmgAccountType.personal) {
      final aiCap = plan.maxAiGenerationsPerMonth < 0
          ? 'Unlimited'
          : '${plan.maxAiGenerationsPerMonth}';
      return plan.planId == 'personal_premium'
          ? 'Income & Expense Wallet \u2022 Savings & Debt Goals \u2022 $aiCap AI Finance Coach Insights/mo \u2022 PDF & DOCX Statements'
          : 'Income & Expense Wallet \u2022 Savings & Debt Goals \u2022 $aiCap AI Coach Questions/mo \u2022 PDF Statements';
    }
    final brLabel = plan.maxBranches < 0
        ? 'Unlimited Branches'
        : '${plan.maxBranches} Branch${plan.maxBranches == 1 ? '' : 'es'}';
    final stLabel = plan.maxStaff < 0
        ? 'Unlimited Staff'
        : '${plan.maxStaff} Staff';
    final modules = <String>[
      if (plan.allowPos) 'POS',
      if (plan.allowInventory) 'Inventory',
      if (plan.allowPayroll) 'Payroll',
      if (plan.allowAuditLogs) 'Audit Logs',
      if (plan.allowRetentionPolicies) 'Enterprise Vault',
    ];
    return '$brLabel \u2022 $stLabel \u2022 ${modules.join(' \u2022 ')}';
  }

  @override
  void initState() {
    super.initState();
    _pinFocus.addListener(() {
      if (mounted) setState(() => _pinFocused = _pinFocus.hasFocus);
    });
    _loadHiddenQuickAccounts();
    _loadRememberedLogin();
    _tab = widget.initialTab;
    if (widget.initialAccountType != null) {
      _regAccountType = widget.initialAccountType!;
      _selectedPlanId = _regAccountType == TmgAccountType.personal
          ? 'personal_free'
          : 'business';
    }
    if (widget.initialPlanId != null && widget.initialPlanId!.isNotEmpty) {
      _selectedPlanId = widget.initialPlanId!;
    }
    if (widget.initialCurrencyCode != null &&
        widget.initialCurrencyCode!.isNotEmpty) {
      _regCurrency = widget.initialCurrencyCode!;
    }
    _checkBiometrics();
    _checkSavedDraft();
  }

  Future<void> _loadRememberedLogin() async {
    try {
      final box = Hive.isBoxOpen(_hiddenAccountsBoxName)
          ? Hive.box(_hiddenAccountsBoxName)
          : await Hive.openBox(_hiddenAccountsBoxName);
      final saved = box.get('remembered_login');
      if (saved is Map && mounted) {
        setState(() {
          _rememberMe = saved['remember'] == true;
          if (_rememberMe) {
            _role = (saved['role'] ?? 'BOSS').toString();
            _phoneCtrl.text = (saved['phone'] ?? '').toString();
            _fullSignInPhone = _phoneCtrl.text;
            _hasRememberedLogin = true;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _saveRememberedLogin() async {
    try {
      final box = Hive.isBoxOpen(_hiddenAccountsBoxName)
          ? Hive.box(_hiddenAccountsBoxName)
          : await Hive.openBox(_hiddenAccountsBoxName);
      await box.put('remembered_login', {
        'remember': _rememberMe,
        'role': _rememberMe ? _role : '',
        'phone': _rememberMe
            ? (_fullSignInPhone.trim().isNotEmpty
                  ? _fullSignInPhone.trim()
                  : _phoneCtrl.text.trim())
            : '',
      });
    } catch (_) {}
  }

  Future<void> _checkSavedDraft() async {
    try {
      final draft = await widget.store.loadAuthDraft();
      if (draft != null && draft.isNotEmpty && mounted) {
        setState(() => _hasResumableDraft = true);
      }
    } catch (_) {}
  }

  Future<void> _resumeSavedDraft() async {
    try {
      final draft = await widget.store.loadAuthDraft();
      if (draft == null || !mounted) return;
      setState(() {
        _tab = 1;
        _regAccountType = TmgAccountType.fromName(
          (draft['accountType'] ?? 'business').toString(),
        );
        _selectedPlanId =
            (draft['planId'] ??
                    (_regAccountType == TmgAccountType.personal
                        ? 'personal_free'
                        : 'business'))
                .toString();
        _regOwnerCtrl.text = (draft['ownerName'] ?? '').toString();
        _regPhoneCtrl.text = (draft['phone'] ?? '').toString();
        _fullRegPhone = (draft['fullPhone'] ?? '').toString();
        _regBizCtrl.text = (draft['businessName'] ?? '').toString();
        _regBranchCtrl.text = (draft['branchName'] ?? 'Main Branch').toString();
        final savedCurrency = (draft['currencyCode'] ?? '').toString();
        if (savedCurrency.isNotEmpty) _regCurrency = savedCurrency;
        _regStep = (draft['step'] as num?)?.toInt().clamp(0, 2) ?? 0;
        _hasResumableDraft = false;
        _errorMsg = null;
      });
    } catch (_) {}
  }

  Future<void> _persistDraft() async {
    try {
      await widget.store.saveAuthDraft({
        'accountType': _regAccountType.name,
        'planId': _selectedPlanId,
        'ownerName': _regOwnerCtrl.text.trim(),
        'phone': _regPhoneCtrl.text.trim(),
        'fullPhone': _fullRegPhone.trim(),
        'businessName': _regBizCtrl.text.trim(),
        'branchName': _regBranchCtrl.text.trim(),
        'currencyCode': _regCurrency,
        'step': _regStep,
      });
    } catch (_) {}
  }

  Future<void> _checkBiometrics() async {
    if (kIsWeb) return;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported && !canCheck) return;
      final enrolled = await _localAuth.getAvailableBiometrics();
      if (enrolled.isEmpty && !supported) return;
      final hasFace = enrolled.contains(BiometricType.face);
      final hasFinger = enrolled.contains(BiometricType.fingerprint);
      final label = hasFace && hasFinger
          ? 'Unlock with Face ID / Fingerprint'
          : hasFace
          ? 'Unlock with Face ID'
          : hasFinger
          ? 'Unlock with Fingerprint'
          : 'Unlock with Device Biometrics';
      if (mounted) {
        setState(() {
          _biometricAvailable = true;
          _biometricLabel = label;
        });
      }
    } catch (_) {}
  }

  Future<void> _handleEnterpriseSso(EnterpriseSsoProvider provider) async {
    setState(() => _errorMsg = null);
    final res = await EnterpriseSsoService.signInWithSso(
      store: widget.store,
      provider: provider,
    );
    if (!mounted) return;
    if (!res.success) {
      setState(() {
        _errorMsg = res.message;
        if (res.needsOnboarding) {
          _tab = 1;
          final prefillName = (res.displayName ?? '').trim();
          if (prefillName.isNotEmpty && _regOwnerCtrl.text.trim().isEmpty) {
            _regOwnerCtrl.text = prefillName;
          }
          if (prefillName.isNotEmpty && _regBizCtrl.text.trim().isEmpty) {
            _regBizCtrl.text = '$prefillName Enterprise';
          }
        }
      });
    }
  }

  Future<void> _handleBiometricUnlock() async {
    setState(() => _errorMsg = null);
    if (widget.store.businesses.isEmpty) {
      setState(
        () => _errorMsg = 'Register or sign in once with your PIN before using Biometric Unlock.',
      );
      return;
    }
    try {
      final didAuth = await _localAuth.authenticate(
        localizedReason: 'Verify your identity to unlock TMG Workspace',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!didAuth || !mounted) return;
      final cleanPhone =
          (_fullSignInPhone.trim().isNotEmpty
                  ? _fullSignInPhone.trim()
                  : _phoneCtrl.text.trim())
              .toLowerCase()
              .replaceAll(' ', '');
      BusinessModel target = widget.store.activeBusiness;
      if (cleanPhone.isNotEmpty) {
        for (final b in widget.store.businesses) {
          final bp = b.phone.toLowerCase().replaceAll(' ', '');
          if (bp == cleanPhone || bp.endsWith(cleanPhone)) {
            target = b;
            break;
          }
        }
      }
      final ok = widget.store.loginAsBossWithTrustedAuth(
        businessId: target.id,
        authMethod: 'biometric',
      );
      if (ok) {
        if (FirebaseAuthGuard.isFirebaseReady &&
            FirebaseAuthGuard.hasVerifiedEmailIdentity) {
          widget.store.startRealtimeCloudSync(target.id);
        }
        return;
      }
      if (!ok && mounted) {
        setState(
          () => _errorMsg =
              'Biometric verified, please enter your PIN to complete sign-in.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMsg = 'Biometric unlock unavailable on this device. Please use your PIN.',
        );
      }
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    _pinFocus.dispose();
    _regBizCtrl.dispose();
    _regOwnerCtrl.dispose();
    _regPhoneCtrl.dispose();
    _regBranchCtrl.dispose();
    _regOpenTimeCtrl.dispose();
    _regCloseTimeCtrl.dispose();
    _regOwnerPinCtrl.dispose();
    _regCashierPinCtrl.dispose();
    _regPaymentRefCtrl.dispose();
    super.dispose();
  }

  void _handleSignIn() {
    _saveRememberedLogin();
    setState(() => _errorMsg = null);
    if (widget.store.isLoginLockedOut) {
      setState(
        () => _errorMsg =
            'Too many failed PIN attempts. Wait ${widget.store.loginLockoutSecondsLeft}s.',
      );
      return;
    }

    final pin = _pinCtrl.text.trim();
    final phoneInput = _fullSignInPhone.trim().isNotEmpty
        ? _fullSignInPhone.trim()
        : _phoneCtrl.text.trim();

    if (_role != 'ADMIN' &&
        _role != 'WORKER' &&
        _role != 'SUPERVISOR' &&
        phoneInput.isEmpty) {
      setState(() => _errorMsg = 'Enter your phone or ID.');
      return;
    }
    if (_role == 'ADMIN') {
      if (widget.store.loginAsAdmin(pin)) return;
      setState(() => _errorMsg = 'Invalid Super Admin Master PIN.');
      return;
    }

    if (_role == 'SUPPLIER') {
      if (pin.length != 6) {
        setState(() => _errorMsg = 'Enter your 6-digit Supplier PIN.');
        return;
      }
      final res = widget.store.loginAsSupplier(
        phoneOrCode: phoneInput,
        plainPin: pin,
      );
      if (!res.success) {
        setState(
          () => _errorMsg =
              res.error ?? 'Invalid Supplier phone/code or 6-digit PIN.',
        );
      }
      return;
    }
    if (_role == 'PARTNER') {
      if (pin.length != 4) {
        setState(() => _errorMsg = 'Enter your 4-digit Partner PIN.');
        return;
      }
      final err = widget.store.loginAsPartner(
        phoneOrId: phoneInput,
        plainPin: pin,
      );
      if (err != null) {
        setState(() => _errorMsg = err);
      }
      return;
    }
    if (pin.length != 4) {
      setState(() => _errorMsg = 'Enter your 4-digit PIN.');
      return;
    }
    if (_role == 'BOSS' || _role == 'PERSONAL') {
      final ok = widget.store.loginAsBoss(phoneOrName: phoneInput, pin: pin);
      if (!ok) {
        setState(
          () => _errorMsg = widget.store.isLoginLockedOut
              ? '5 failed attempts! Locked for 60 seconds.'
              : 'Phone or 4-digit Owner PIN not matched. Try again or Create Workspace.',
        );
      }
      return;
    }
    if (widget.store.businesses.isEmpty) {
      setState(
        () => _errorMsg = 'No workspace registered on this device yet. Tap Create Workspace first.',
      );
      return;
    }
    final cleanPhone = phoneInput.toLowerCase().replaceAll(' ', '');
    BusinessModel? matchedBiz;
    for (final b in widget.store.businesses) {
      final bp = b.phone.toLowerCase().replaceAll(' ', '');
      if (cleanPhone.isEmpty || bp == cleanPhone || bp.endsWith(cleanPhone)) {
        matchedBiz = b;
        break;
      }
    }
    matchedBiz ??= widget.store.activeBusiness;
    if (matchedBiz.isPersonal) {
      setState(
        () => _errorMsg = 'Personal accounts do not have staff/cashier logins. Sign in as Owner.',
      );
      return;
    }
    final branchId =
        _selectedBranchId ??
        (matchedBiz.branches.isNotEmpty
            ? matchedBiz.branches.first.id
            : 'br_001');
    final ok = widget.store.loginAsWorker(
      businessId: matchedBiz.id,
      branchId: branchId,
      pin: pin,
    );
    if (!ok) {
      setState(
        () => _errorMsg =
            'Invalid 4-digit Cashier PIN for ${matchedBiz!.bossName}.',
      );
    }
  }

  void _advanceFromStep2() {
    setState(() => _errorMsg = null);
    final isPersonal = _regAccountType == TmgAccountType.personal;
    final ownerName = _regOwnerCtrl.text.trim();
    final bizName = _regBizCtrl.text.trim();
    final ownerPin = _regOwnerPinCtrl.text.trim();
    final cashierPin = _regCashierPinCtrl.text.trim();
    if (ownerName.length < 2) {
      setState(
        () => _errorMsg = isPersonal
            ? 'Enter your Full Name.'
            : 'Enter the Owner Full Name.',
      );
      return;
    }
    if (!isPersonal && bizName.length < 2) {
      setState(() => _errorMsg = 'Enter your Business / Company Name.');
      return;
    }
    if (!TmgStore.isStrongPin(ownerPin)) {
      setState(
        () =>
            _errorMsg = 'Use a strong 4-digit PIN (avoid 1234, 1111, or 0000).',
      );
      return;
    }
    if (!isPersonal) {
      if (!TmgStore.isStrongPin(cashierPin)) {
        setState(
          () => _errorMsg =
              'Use a strong 4-digit Cashier PIN (avoid 1234, 1111, or 0000).',
        );
        return;
      }
      if (ownerPin == cashierPin) {
        setState(
          () => _errorMsg = 'Owner PIN and Cashier PIN must be different.',
        );
        return;
      }
    }
    _persistDraft();
    setState(() => _regStep = 2);
  }

  Future _handleRegister() async {
    setState(() => _errorMsg = null);
    final isPersonal = _regAccountType == TmgAccountType.personal;
    final plan = _activeSelectedPlan;
    final isPaidPlan = plan.monthlyUsd > 0;
    final bizName = _regBizCtrl.text.trim();
    final ownerName = _regOwnerCtrl.text.trim();
    final phone = _fullRegPhone.trim().isNotEmpty
        ? _fullRegPhone.trim()
        : _regPhoneCtrl.text.trim();
    final ownerPin = _regOwnerPinCtrl.text.trim();
    final cashierPin = _regCashierPinCtrl.text.trim();
    final branchName = _regBranchCtrl.text.trim().isEmpty
        ? 'Main Branch'
        : _regBranchCtrl.text.trim();
    if (!_regAcceptedTerms) {
      setState(
        () =>
            _errorMsg = 'Please accept the Terms of Service & Privacy Policy.',
      );
      return;
    }
    if (isPaidPlan && _regPayNow && _regPaymentRefCtrl.text.trim().length < 4) {
      setState(
        () => _errorMsg =
            'Enter your payment transaction reference to activate paid plan.',
      );
      return;
    }
    final country = CountryDialService.byIso(_regCountryIso);
    final localFee = _planPriceInSelectedCurrency(plan);
    final workspaceDisplayName = isPersonal
        ? '$ownerName Personal'
        : '$bizName ($ownerName)';
    final planLabel = isPaidPlan
        ? '${plan.name} (${_regPayNow ? 'Active' : 'Trial'})'
        : plan.name;
    final err = widget.store.tryRegisterAndLoginBoss(
      accountType: _regAccountType,
      bossName: workspaceDisplayName,
      phone: phone,
      bossPin: ownerPin,
      type: isPersonal ? BusinessType.retail : _regSector,
      planName: planLabel,
      feeUGX: localFee,
      currencyCode: _regCurrency,
      countryCode: country.isoCode,
      dialCode: country.dialCode,
      branchName: isPersonal ? '' : branchName,
      openTime: _regOpenTimeCtrl.text.trim().isEmpty
          ? '08:00'
          : _regOpenTimeCtrl.text.trim(),
      closeTime: _regCloseTimeCtrl.text.trim().isEmpty
          ? '21:00'
          : _regCloseTimeCtrl.text.trim(),
      workerName: isPersonal ? '' : 'Cashier 1',
      workerPin: isPersonal ? '' : cashierPin,
      payNowWithMoMo: !isPaidPlan || _regPayNow,
      momoTransactionRef: (isPaidPlan && _regPayNow)
          ? _regPaymentRefCtrl.text.trim()
          : null,
      deferAutoLogin: true,
    );
    if (err != null) {
      setState(() => _errorMsg = err);
      return;
    }
    _createdBusinessId = widget.store.businesses.first.id;
    _cloudOwnerProvisioned = false;
    _cloudProvisioningMessage = null;
    TmgPlatformV2Service.instance.pendingAccountType = _regAccountType;
    setState(() {
      _createdPhone = phone;
      _createdPin = ownerPin;
      _createdWorkspaceName = isPersonal ? '$ownerName Personal' : bizName;
      _createdPlanName = plan.name;
      _createdPlanId = plan.planId;
      _createdCurrency = _regCurrency;
      _createdScopeSummary = isPersonal ? 'Personal Wallet' : branchName;
      _createdType = _regAccountType;
      _hasResumableDraft = false;
      _showSuccessCard = true;
    });
    widget.store.clearAuthDraft();
  }

  Future<void> _connectCreatedTenantToVerifiedEmail() async {
    final businessId = _createdBusinessId;
    if (businessId == null) {
      setState(
        () => _cloudProvisioningMessage =
            'The local workspace ID is unavailable.',
      );
      return;
    }
    if (!FirebaseTenantProvisioningService.isEndpointConfigured) {
      setState(
        () => _cloudProvisioningMessage = 'Cloud provisioning is not configured in this app build. The workspace remains local/offline.',
      );
      return;
    }
    if (!FirebaseAuthGuard.isFirebaseReady) {
      setState(
        () => _cloudProvisioningMessage = 'Firebase is unavailable in this app build. The workspace remains local/offline.',
      );
      return;
    }
    if (!FirebaseAuthGuard.hasVerifiedEmailIdentity) {
      final verified = await showVerifiedEmailIdentityDialog(context);
      if (!verified || !mounted) return;
    }

    setState(() {
      _cloudProvisioningBusy = true;
      _cloudProvisioningMessage = null;
    });
    try {
      final business = widget.store.businesses.firstWhere(
        (candidate) => candidate.id == businessId,
      );
      await FirebaseTenantProvisioningService.provisionNewTenantOwner(
        businessId: business.id,
        displayName: business.businessName.isNotEmpty
            ? business.businessName
            : business.bossName,
        phone: business.phone,
      );
      if (mounted) {
        setState(() {
          _cloudOwnerProvisioned = true;
          _cloudProvisioningMessage = 'Verified identity and server-managed owner membership are ready.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _cloudProvisioningMessage = error.toString());
      }
    } finally {
      if (mounted) setState(() => _cloudProvisioningBusy = false);
    }
  }

  void _enterCreatedWorkspace() {
    widget.store.loginAsBoss(phoneOrName: _createdPhone, pin: _createdPin);
  }

  void _openCloudAccountRecoverySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cloud Account & Recovery',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: TmgColors.primaryNavy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Recover your local 4-digit PIN, restore an existing cloud workspace, or sign in after continuing offline.',
              style: TextStyle(fontSize: 13, color: TmgColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.pin_outlined,
                color: TmgColors.primaryNavy,
              ),
              title: const Text(
                'Reset 4-Digit Owner PIN',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Verify registered phone, branch & owner email',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _openForgotPinDialog();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.cloud_sync_outlined,
                color: TmgColors.executiveGreen,
              ),
              title: const Text(
                'Sign In with Cloud Email & Password',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Restore verified workspace across devices or verify pending email',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _role = 'BOSS');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openMarketplace() {
    if (widget.onExploreMarketplace != null) {
      widget.onExploreMarketplace!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Marketplace')),
          body: P3MarketplaceGrowthTab(
            store: widget.store,
            user: TmgUserContext.fromStore(widget.store),
            market: _marketCfg,
            onDocumentCloned: () {},
          ),
        ),
      ),
    );
  }

  Future<void> _openPartnerNetwork() async {
    PartnerProfile? registered;
    await showModalBottomSheet<PartnerProfile>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => PartnerOnboardingSheet(
        onSubmitted: (draft) {
          registered = widget.store.registerPartnerProfile(draft);
        },
      ),
    );
    if (registered == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PartnerHubScreen(
          store: widget.store,
          partner: registered!,
          onSignOut: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  void _openDeliveryPortal() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeliveryCompanyFleetScreen(store: widget.store),
      ),
    );
  }

  void _openHelp() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Get Help',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'TMG Support: ${_marketCfg.supportPhoneDisplay}',
                style: const TextStyle(
                  fontSize: 13,
                  color: TmgColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.cloud_sync_outlined,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text(
                  'Cloud Account & Recovery',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openCloudAccountRecoverySheet();
                },
              ),
              if (_role == 'BOSS')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.pin_outlined,
                    color: TmgColors.primaryNavy,
                  ),
                  title: const Text(
                    'Forgot PIN?',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openForgotPinDialog();
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.handshake_outlined,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text(
                  'Join TMG Partner Network',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openPartnerNetwork();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.local_shipping_outlined,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text(
                  '3PL Delivery Company Fleet Portal',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openDeliveryPortal();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.play_circle_outline,
                  color: TmgColors.primaryNavy,
                ),
                title: const Text(
                  'Try Guest Demo Sandbox (No Real Data)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.store.enterDemoWorkspace(
                    market: _marketCfg.market,
                    role: 'BOSS',
                  );
                },
              ),
              if (widget.onGetHelp != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.support_agent_outlined,
                    color: TmgColors.primaryNavy,
                  ),
                  title: const Text(
                    'Contact TMG Support',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    widget.onGetHelp!();
                  },
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openForgotPinDialog() {
    if (_role != 'BOSS' && _role != 'PERSONAL') {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Forgot your PIN?'),
          content: const Text(
            'Staff PINs are reset by the Business Owner. Ask the Owner to open Settings, Staff & PINs, select your name, and set a new PIN. Then sign in here with the new PIN.',
            style: TextStyle(fontSize: 13, height: 1.45),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgAuthTokens.navy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Got it'),
            ),
          ],
        ),
      );
      return;
    }
    final recPhoneCtrl = TextEditingController();
    final recBranchCtrl = TextEditingController(text: 'Main Branch');
    final recEmailCtrl = TextEditingController();
    final recNewPinCtrl = TextEditingController();
    String? recErr;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('Recover Owner 4-Digit PIN'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Verify your registered Phone and First Branch Name (or Personal) to set a new 4-digit PIN offline.',
                  style: TextStyle(
                    fontSize: 12,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                if (recErr != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      recErr!,
                      style: const TextStyle(
                        color: TmgColors.statusRed,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                CountryPhoneField(
                  controller: recPhoneCtrl,
                  labelText: 'Registered Phone *',
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: recBranchCtrl,
                  decoration: const InputDecoration(
                    labelText: 'First Branch Name / Personal *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: recNewPinCtrl,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Strong 4-Digit PIN *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () {
                final err = widget.store.recoverBossPin(
                  phone: recPhoneCtrl.text.trim(),
                  firstBranchName: recBranchCtrl.text.trim(),
                  ownerEmail: recEmailCtrl.text.trim(),
                  newPin: recNewPinCtrl.text.trim(),
                );
                if (err != null) {
                  setD(() => recErr = err);
                } else {
                  Navigator.pop(ctx);
                  TmgMessenger.success(
                    context,
                    'PIN reset successfully! Sign in with your new 4-digit PIN.',
                  );
                }
              },
              child: const Text('Reset PIN'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountTypeCard({
    bool expandInRow = true,
    required TmgAccountType type,
    required IconData icon,
    required String title,
    required String subtitle,
    required List highlights,
  }) {
    final selected = _regAccountType == type;
    final isHoveredAcct = _hoveredAccountType == type;
    final card = InkWell(
      onHover: (h) => setState(() => _hoveredAccountType = h ? type : null),
      hoverColor: Colors.transparent,
      onTap: () {
        setState(() {
          _regAccountType = type;
          _selectedPlanId = type == TmgAccountType.personal
              ? 'personal_free'
              : 'business';
          _errorMsg = null;
        });
        _persistDraft();
      },
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? TmgColors.primaryNavy
                : (isHoveredAcct
                      ? TmgColors.statusGrey
                      : TmgColors.borderControl),
            width: selected ? 2.0 : (isHoveredAcct ? 1.6 : 1.0),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? TmgColors.primaryNavy
                      : TmgColors.primaryNavy,
                ),
                const Spacer(),
                if (selected)
                  const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: TmgColors.primaryNavy,
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: selected ? TmgColors.primaryNavy : TmgColors.primaryNavy,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: TmgColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            for (final item in highlights)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '\u2713 $item',
                  style: const TextStyle(
                    fontSize: 11,
                    color: TmgColors.textPrimary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return expandInRow ? Expanded(child: card) : card;
  }

  Widget _buildAuthTab(int value, IconData icon, String label) {
    final selected = _tab == value;
    final hovered = _hoveredTab == value && !selected;
    return Expanded(
      child: InkWell(
        onHover: (h) => setState(() => _hoveredTab = h ? value : null),
        hoverColor: Colors.transparent,
        onTap: () => setState(() {
          _tab = value;
          _errorMsg = null;
        }),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 52,
          decoration: BoxDecoration(
            color: hovered ? const Color(0xFFF1F5F9) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? TmgColors.primaryNavy : TmgColors.borderControl,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? TmgColors.primaryNavy
                    : const Color(0xFF475569),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? TmgColors.primaryNavy
                        : const Color(0xFF475569),
                  ),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                const Icon(Icons.check, size: 16, color: TmgColors.primaryNavy),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWizardStepHeader() {
    final steps = const [
      '1. Workspace & Plan',
      '2. Profile & PIN',
      '3. Review & Launch',
    ];
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: InkWell(
              onTap: i < _regStep ? () => setState(() => _regStep = i) : null,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                decoration: BoxDecoration(
                  color: TmgColors.onBrand,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _regStep >= i
                        ? TmgColors.primaryNavy
                        : TmgColors.borderControl,
                    width: _regStep == i ? 2.0 : 1.0,
                  ),
                ),
                child: Text(
                  steps[i],
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _regStep == i
                        ? TmgColors.primaryNavy
                        : (i < _regStep
                              ? TmgColors.primaryNavy
                              : TmgColors.textSecondary),
                  ),
                ),
              ),
            ),
          ),
          if (i < steps.length - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }

  Widget _buildSuccessConfirmationCard() {
    final isPersonal = _createdType == TmgAccountType.personal;
    final createdPlan = TmgPlatformV2Service.instance.planById(_createdPlanId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF24A148).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF24A148), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.verified,
                    color: Color(0xFF24A148),
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isPersonal
                          ? 'Personal Workspace Created'
                          : _cloudOwnerProvisioned
                          ? 'Cloud Owner Membership Provisioned'
                          : 'Workspace Created Locally',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$_createdWorkspaceName \u2022 $_createdPlanName \u2022 $_createdCurrency \u2022 $_createdScopeSummary',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Unlocked Entitlements: ${_planEntitlementSummary(createdPlan)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: TmgColors.textPrimary,
                  height: 1.35,
                ),
              ),
              if (isPersonal) ...[
                const SizedBox(height: 6),
                const Text(
                  'Available Anytime After 1-Tap Business Upgrade: \u{1F512} POS \u{1F512} Inventory \u{1F512} Staff \u{1F512} Marketplace Seller \u{1F512} Payroll',
                  style: TextStyle(
                    fontSize: 11,
                    color: TmgColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!isPersonal) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: TmgColors.infoSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TmgColors.infoSurface),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _cloudOwnerProvisioned
                      ? 'Cloud identity connected'
                      : 'Cloud setup is separate from local registration',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _cloudProvisioningMessage ?? 'Local/offline use is available now. Cloud access requires a verified email and server-created membership.',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _cloudProvisioningBusy
                      ? null
                      : _connectCreatedTenantToVerifiedEmail,
                  icon: _cloudProvisioningBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _cloudOwnerProvisioned
                              ? Icons.verified_user
                              : Icons.cloud_sync_outlined,
                        ),
                  label: Text(
                    _cloudProvisioningBusy
                        ? 'Connecting\u2026'
                        : _cloudOwnerProvisioned
                        ? 'Owner identity connected'
                        : 'Connect verified email',
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0A192F),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TmgColors.accentGold),
          ),
          child: Row(
            children: [
              Icon(
                isPersonal ? Icons.savings : Icons.inventory_2,
                color: TmgColors.accentGold,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'RECOMMENDED FIRST ACTION',
                      style: TextStyle(
                        color: TmgColors.accentGold,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPersonal
                          ? 'Create your first savings goal in your Personal Wallet'
                          : 'Add your first product or service to your catalog',
                      style: const TextStyle(
                        color: TmgColors.onBrand,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: _enterCreatedWorkspace,
          icon: const Icon(Icons.arrow_forward, size: 20),
          label: Text(
            isPersonal
                ? 'START: CREATE FIRST SAVINGS GOAL'
                : 'START SETUP & ADD FIRST PRODUCT',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
      ],
    );
  }

  Future<void> _openCloudSuperAdminDialog() async {
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final newPinCtrl = TextEditingController(text: _pinCtrl.text.trim());
    String? dialogErr;
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setDialogState) => AlertDialog(
          title: const Text('Verified Super Admin HQ Sign-In'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Sign in with your authorized Firebase Super Admin email to unlock HQ & Client Management on any device.',
                  style: TextStyle(
                    fontSize: 12,
                    color: TmgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Super Admin Email *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newPinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Set Local 6-Digit Master PIN (Optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (dialogErr != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      dialogErr!,
                      style: const TextStyle(
                        color: TmgColors.negative,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        dialogErr = null;
                      });
                      final err = await widget.store
                          .loginWithVerifiedAdminGoogle(
                            setLocalPin: newPinCtrl.text,
                          );
                      if (!dCtx.mounted) return;
                      if (err == null) {
                        Navigator.pop(dCtx);
                      } else {
                        setDialogState(() {
                          busy = false;
                          dialogErr = err;
                        });
                      }
                    },
              child: const Text('Use Google'),
            ),
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        dialogErr = null;
                      });
                      final err = await widget.store
                          .loginWithVerifiedAdminEmail(
                            email: emailCtrl.text,
                            password: passCtrl.text,
                            setLocalPin: newPinCtrl.text,
                          );
                      if (!dCtx.mounted) return;
                      if (err == null) {
                        Navigator.pop(dCtx);
                      } else {
                        setDialogState(() {
                          busy = false;
                          dialogErr = err;
                        });
                      }
                    },
              child: Text(busy ? 'Verifying...' : 'Unlock HQ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeBiz = widget.store.businesses.isNotEmpty
        ? widget.store.activeBusiness
        : null;
    final availableCurrencies = CurrencyService.allCurrencies
        .map((c) => c.code)
        .toList();
    if (!availableCurrencies.contains(_regCurrency)) {
      _regCurrency = availableCurrencies.first;
    }
    final isPersonalReg = _regAccountType == TmgAccountType.personal;
    final regCountry = CountryDialService.byIso(_regCountryIso);
    final availablePlans = _plansForSelectedType();
    if (!availablePlans.any((p) => p.planId == _selectedPlanId)) {
      _selectedPlanId = availablePlans.first.planId;
    }
    final selectedPlan = _activeSelectedPlan;
    final selectedPlanFee = _planPriceInSelectedCurrency(selectedPlan);
    final selectedPlanPriceText = CurrencyService.format(
      selectedPlanFee,
      _regCurrency,
    );
    final gatewayOptions = PaymentProviderRouter.optionsForCurrency(
      _regCurrency,
    );
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: false,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          labelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
          floatingLabelStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F2942),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF94A3B8)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF94A3B8)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF0F2942), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) =>
                  s.contains(WidgetState.hovered) &&
                      !s.contains(WidgetState.selected)
                  ? const Color(0xFFF1F5F9)
                  : Colors.white,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? const Color(0xFF0F2942)
                  : const Color(0xFF475569),
            ),
            side: WidgetStateProperty.resolveWith(
              (s) => BorderSide(
                color: s.contains(WidgetState.selected)
                    ? const Color(0xFF0F2942)
                    : (s.contains(WidgetState.hovered)
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF94A3B8)),
                width: s.contains(WidgetState.selected) ? 2 : 1,
              ),
            ),
            textStyle: const WidgetStatePropertyAll(
              TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            ),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                TmgAuthHeader(
                  onLongPress: () => setState(() {
                    _showSuperAdminChip = !_showSuperAdminChip;
                    if (!_showSuperAdminChip && _role == 'ADMIN') {
                      _role = 'BOSS';
                    }
                  }),
                ),
                Transform.translate(
                  offset: const Offset(0, -28),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: _tab == 0 ? 430 : 560,
                      ),
                      child: Card(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            TmgAuthTokens.radiusCard,
                          ),
                        ),
                        elevation: 12,
                        shadowColor: TmgAuthTokens.navy.withValues(alpha: 0.18),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _tab == 0
                                    ? (_hasRememberedLogin
                                          ? 'Welcome Back'
                                          : 'Welcome')
                                    : 'Create Account',
                                textAlign: _tab == 0
                                    ? TextAlign.left
                                    : TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: TmgAuthTokens.navy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _tab == 0
                                    ? (_hasRememberedLogin
                                          ? 'Sign in to continue to your TMG Enterprise account.'
                                          : 'Sign in to your TMG Enterprise account, or create a workspace.')
                                    : 'Create your global TMG Enterprise workspace.',
                                textAlign: _tab == 0
                                    ? TextAlign.left
                                    : TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: TmgColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (_tab == 1) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TmgColors.onBrand,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: TmgColors.borderControl,
                                      width: 1.1,
                                    ),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.public,
                                        color: TmgColors.primaryNavy,
                                        size: 16,
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Worldwide Edition \u2022 Multi-Currency & All Countries',
                                          style: TextStyle(
                                            color: TmgColors.textSecondary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.verified_user,
                                        color: TmgColors.primaryNavy,
                                        size: 14,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              if (_showSuccessCard)
                                _buildSuccessConfirmationCard()
                              else ...[
                                Row(
                                  children: [
                                    _buildAuthTab(
                                      0,
                                      Icons.lock_open,
                                      'Sign In',
                                    ),
                                    const SizedBox(width: 8),
                                    _buildAuthTab(
                                      1,
                                      Icons.add_business,
                                      'Create Workspace',
                                    ),
                                  ],
                                ),
                                if (_hasResumableDraft && _tab == 1) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: TmgColors.warningSurface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: TmgColors.warning,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.restore,
                                          size: 16,
                                          color: TmgColors.textPrimary,
                                        ),
                                        const SizedBox(width: 6),
                                        const Expanded(
                                          child: Text(
                                            'Unfinished workspace draft found.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _resumeSavedDraft,
                                          child: const Text(
                                            'Resume',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                if (_errorMsg != null) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: TmgColors.negativeSurface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: TmgColors.statusRed,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.error_outline_rounded,
                                          size: 16,
                                          color: TmgColors.statusRed,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _errorMsg!,
                                            style: const TextStyle(
                                              color: TmgColors.statusRed,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                if (_tab == 0) ...[
                                  if (_eligibleQuickAccounts.isNotEmpty) ...[
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.account_circle_outlined,
                                                size: 14,
                                                color: TmgColors.primaryNavy,
                                              ),
                                              const SizedBox(width: 5),
                                              const Expanded(
                                                child: Text(
                                                  'PICK A SAVED WORKSPACE',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.6,
                                                    color:
                                                        TmgColors.primaryNavy,
                                                  ),
                                                ),
                                              ),
                                              if (_selectedQuickAccountId !=
                                                  null)
                                                InkWell(
                                                  onTap: () => setState(() {
                                                    _selectedQuickAccountId =
                                                        null;
                                                    _phoneCtrl.clear();
                                                    _fullSignInPhone = '';
                                                    _pinCtrl.clear();
                                                    _errorMsg = null;
                                                  }),
                                                  child: const Text(
                                                    'Use another account',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          TmgColors.primaryNavy,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                              children: [
                                                for (final biz
                                                    in _eligibleQuickAccounts)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 6,
                                                        ),
                                                    child: InkWell(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      onTap: () =>
                                                          _selectQuickAccount(
                                                            biz,
                                                          ),
                                                      child: AnimatedContainer(
                                                        duration:
                                                            const Duration(
                                                              milliseconds: 150,
                                                            ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 10,
                                                              vertical: 7,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              _selectedQuickAccountId ==
                                                                  biz.id
                                                              ? const Color(
                                                                  0xFFEFF6FF,
                                                                )
                                                              : TmgColors
                                                                    .onBrand,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                          border: Border.all(
                                                            color:
                                                                _selectedQuickAccountId ==
                                                                    biz.id
                                                                ? const Color(
                                                                    0xFF0F2942,
                                                                  )
                                                                : const Color(
                                                                    0xFFCBD5E1,
                                                                  ),
                                                            width:
                                                                _selectedQuickAccountId ==
                                                                    biz.id
                                                                ? 1.5
                                                                : 1.0,
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            CircleAvatar(
                                                              radius: 13,
                                                              backgroundColor:
                                                                  TmgColors
                                                                      .primaryNavy,
                                                              child: Text(
                                                                biz.bossName
                                                                        .trim()
                                                                        .isNotEmpty
                                                                    ? biz.bossName
                                                                          .trim()[0]
                                                                          .toUpperCase()
                                                                    : 'T',
                                                                style: const TextStyle(
                                                                  color: TmgColors
                                                                      .accentGold,
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 8,
                                                            ),
                                                            Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  biz.bossName,
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w800,
                                                                    color: TmgColors
                                                                        .primaryNavy,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  '${_maskPhoneForAccountCard(biz.phone)} \u2022 ${biz.currencyCode}',
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    color: Color(
                                                                      0xFF475569,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            Tooltip(
                                                              message: 'Forget profile from quick list',
                                                              child: InkWell(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      12,
                                                                    ),
                                                                onTap: () =>
                                                                    _forgetQuickAccount(
                                                                      biz,
                                                                    ),
                                                                child: const Padding(
                                                                  padding:
                                                                      EdgeInsets.all(
                                                                        3,
                                                                      ),
                                                                  child: Icon(
                                                                    Icons
                                                                        .close_rounded,
                                                                    size: 14,
                                                                    color: Color(
                                                                      0xFF64748B,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  InkWell(
                                    key: const Key(
                                      'login_account_type_dropdown',
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      TmgAuthTokens.radiusField,
                                    ),
                                    onTap: () async {
                                      final roles =
                                          <(String, String, IconData)>[
                                            (
                                              'BOSS',
                                              'Business Owner (BOSS)',
                                              Icons.business_center,
                                            ),
                                            (
                                              'PERSONAL',
                                              'Personal',
                                              Icons.account_balance_wallet,
                                            ),
                                            (
                                              'SUPERVISOR',
                                              'Supervisor',
                                              Icons.verified_user,
                                            ),
                                            (
                                              'WORKER',
                                              'Cashier POS',
                                              Icons.point_of_sale,
                                            ),
                                            (
                                              'SUPPLIER',
                                              'Supplier',
                                              Icons.local_shipping,
                                            ),
                                            (
                                              'PARTNER',
                                              'Network Partner',
                                              Icons.handshake,
                                            ),
                                            if (_showSuperAdminChip ||
                                                _role == 'ADMIN')
                                              (
                                                'ADMIN',
                                                'Super Admin',
                                                Icons.admin_panel_settings,
                                              ),
                                          ];
                                      final picked =
                                          await showModalBottomSheet<String>(
                                            context: context,
                                            isScrollControlled: true,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                    top: Radius.circular(20),
                                                  ),
                                            ),
                                            builder: (ctx) => SafeArea(
                                              child: ConstrainedBox(
                                                constraints: BoxConstraints(
                                                  maxHeight:
                                                      MediaQuery.of(ctx)
                                                          .size
                                                          .height *
                                                      0.8,
                                                ),
                                                child: ListView(
                                                  shrinkWrap: true,
                                                  children: [
                                                    const Padding(
                                                      padding:
                                                          EdgeInsets.fromLTRB(
                                                            20,
                                                            16,
                                                            20,
                                                            8,
                                                          ),
                                                      child: Text(
                                                        'Account Type',
                                                        style: TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: TmgAuthTokens
                                                              .navy,
                                                        ),
                                                      ),
                                                    ),
                                                    for (final r in roles)
                                                      ListTile(
                                                        dense: true,
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        leading: Icon(
                                                          r.$3,
                                                          color: TmgAuthTokens
                                                              .navy,
                                                        ),
                                                        title: Text(
                                                          r.$2,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                        ),
                                                        trailing: _role == r.$1
                                                            ? const Icon(
                                                                Icons
                                                                    .check_circle,
                                                                color:
                                                                    TmgAuthTokens
                                                                        .navy,
                                                              )
                                                            : null,
                                                        onTap: () =>
                                                            Navigator.pop(
                                                              ctx,
                                                              r.$1,
                                                            ),
                                                      ),
                                                    const SizedBox(height: 8),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          _role = picked;
                                          _rememberMe =
                                              picked == 'BOSS' ||
                                              picked == 'PERSONAL';
                                          _errorMsg = null;
                                        });
                                      }
                                    },
                                    child: TmgNotchField(
                                      label: 'Account Type',
                                      child: Container(
                                        height: 56,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            TmgAuthTokens.radiusField,
                                          ),
                                          border: Border.all(
                                            color: TmgAuthTokens.fieldBorder,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.account_circle_outlined,
                                              size: 22,
                                              color: TmgAuthTokens.navy,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                switch (_role) {
                                                  'BOSS' =>
                                                    'Business Owner (BOSS)',
                                                  'PERSONAL' => 'Personal',
                                                  'SUPERVISOR' => 'Supervisor',
                                                  'WORKER' => 'Cashier POS',
                                                  'SUPPLIER' => 'Supplier',
                                                  'PARTNER' =>
                                                    'Network Partner',
                                                  'ADMIN' => 'Super Admin',
                                                  _ => _role,
                                                },
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                  color: TmgColors.primaryNavy,
                                                ),
                                              ),
                                            ),
                                            const Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              color: TmgColors.textSecondary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (_role != 'ADMIN') ...[
                                    CountryPhoneField(
                                      controller: _phoneCtrl,
                                      marketConfig: _marketCfg,
                                      labelText: _role == 'SUPPLIER'
                                          ? 'Supplier Phone or ID *'
                                          : (_role == 'PARTNER'
                                                ? 'Partner Phone or ID *'
                                                : 'Phone or ID'),
                                      unified: true,
                                      onChanged: (val) => setState(
                                        () => _fullSignInPhone = val,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  if ((_role == 'WORKER' ||
                                          _role == 'SUPERVISOR') &&
                                      activeBiz != null &&
                                      activeBiz.branches.isNotEmpty) ...[
                                    Builder(
                                      builder: (_) {
                                        final typed =
                                            (_fullSignInPhone.trim().length >=
                                                        _phoneCtrl.text
                                                            .trim()
                                                            .length
                                                    ? _fullSignInPhone.trim()
                                                    : _phoneCtrl.text.trim())
                                                .toLowerCase()
                                                .replaceAll(' ', '');
                                        final ownerPhone = activeBiz.phone
                                            .toLowerCase()
                                            .replaceAll(' ', '');
                                        final phoneMatches =
                                            typed.length >= 6 &&
                                            (ownerPhone == typed ||
                                                ownerPhone.endsWith(typed));
                                        if (!phoneMatches) {
                                          final searching = typed.length >= 6;
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  searching
                                                      ? Icons.search_off_rounded
                                                      : Icons
                                                            .storefront_outlined,
                                                  size: 16,
                                                  color: searching
                                                      ? TmgColors.statusRed
                                                      : TmgColors.textSecondary,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    searching
                                                        ? 'No workspace matches this number. Check the registered Owner phone.'
                                                        : 'Enter the registered Owner phone above to load workspace branches.',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: searching
                                                          ? FontWeight.w600
                                                          : FontWeight.w400,
                                                      color: searching
                                                          ? TmgColors.statusRed
                                                          : TmgColors
                                                                .textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 10,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  const Icon(
                                                    Icons.check_circle_rounded,
                                                    size: 16,
                                                    color: Color(0xFF15803D),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      'Workspace found: ${activeBiz.businessName}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Color(
                                                          0xFF15803D,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              DropdownButtonFormField(
                                                isExpanded: true,
                                                initialValue:
                                                    _selectedBranchId ??
                                                    activeBiz.branches.first.id,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText:
                                                          'Select Branch',
                                                      border:
                                                          OutlineInputBorder(),
                                                      isDense: true,
                                                    ),
                                                items: activeBiz.branches
                                                    .map(
                                                      (br) => DropdownMenuItem(
                                                        value: br.id,
                                                        child: Text(
                                                          br.name,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                                onChanged: (v) => setState(
                                                  () => _selectedBranchId = v,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                  TmgNotchField(
                                    label: _role == 'ADMIN'
                                        ? 'Super Admin Master PIN (6-Digit) *'
                                        : (_role == 'SUPPLIER'
                                              ? 'Secret 6-Digit Supplier PIN *'
                                              : 'PIN (4 digits)'),
                                    focused: _pinFocused,
                                    child: Container(
                                      height: 56,
                                      padding: const EdgeInsets.only(left: 12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(
                                          TmgAuthTokens.radiusField,
                                        ),
                                        border: Border.all(
                                          color: _pinFocused
                                              ? TmgAuthTokens.navy
                                              : TmgAuthTokens.fieldBorder,
                                          width: _pinFocused ? 2 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.lock_outline_rounded,
                                            size: 20,
                                            color: TmgAuthTokens.navy,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: TextField(
                                              controller: _pinCtrl,
                                              focusNode: _pinFocus,
                                              onChanged: (_) => setState(() {}),
                                              maxLength:
                                                  _role == 'SUPPLIER' ||
                                                      _role == 'ADMIN'
                                                  ? 6
                                                  : 4,
                                              keyboardType:
                                                  TextInputType.number,
                                              textInputAction:
                                                  TextInputAction.done,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly,
                                              ],
                                              obscureText: _obscureSignInPin,
                                              onSubmitted: (_) =>
                                                  _handleSignIn(),
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 2,
                                              ),
                                              decoration: const InputDecoration(
                                                counterText: '',
                                                constraints: BoxConstraints(
                                                  maxHeight: 34,
                                                ),
                                                hintText: 'Enter PIN',
                                                isDense: true,
                                                border: InputBorder.none,
                                                enabledBorder: InputBorder.none,
                                                focusedBorder: InputBorder.none,
                                                contentPadding: EdgeInsets.zero,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              _obscureSignInPin
                                                  ? Icons
                                                        .visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                              size: 20,
                                            ),
                                            tooltip: _obscureSignInPin
                                                ? 'Show PIN'
                                                : 'Hide PIN',
                                            onPressed: () => setState(
                                              () => _obscureSignInPin =
                                                  !_obscureSignInPin,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (_role == 'ADMIN') ...[
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: () =>
                                            _openCloudSuperAdminDialog(),
                                        icon: const Icon(
                                          Icons.verified_user_outlined,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Sign In with Super Admin Cloud Email',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                  ],
                                  Row(
                                    children: [
                                      Checkbox(
                                        value: _rememberMe,
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        activeColor: TmgAuthTokens.navy,
                                        onChanged: (v) => setState(
                                          () => _rememberMe = v ?? false,
                                        ),
                                      ),
                                      const Expanded(
                                        child: Text(
                                          'Remember me on this device',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: TmgAuthTokens.navy,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        onPressed: _openForgotPinDialog,
                                        child: const Text(
                                          'Forgot PIN?',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: TmgAuthTokens.navy,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TmgAuthTokens.navy,
                                      foregroundColor: TmgColors.onBrand,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          TmgAuthTokens.radiusField,
                                        ),
                                      ),
                                    ),
                                    onPressed: _handleSignIn,
                                    icon: const Icon(Icons.login, size: 20),
                                    label: const Text(
                                      'Sign In',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  if (_biometricAvailable &&
                                      _role == 'BOSS' &&
                                      widget.store.businesses.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              TmgColors.primaryNavy,
                                          side: const BorderSide(
                                            color: TmgColors.primaryNavy,
                                            width: 1.3,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        onPressed: _handleBiometricUnlock,
                                        icon: const Icon(
                                          Icons.fingerprint,
                                          size: 20,
                                        ),
                                        label: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _biometricLabel,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  const TmgOrDivider(),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: TmgAuthTokens.navy,
                                            side: const BorderSide(
                                              color: TmgAuthTokens.fieldBorder,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    TmgAuthTokens.radiusField,
                                                  ),
                                            ),
                                          ),
                                          onPressed: () => _handleEnterpriseSso(
                                            EnterpriseSsoProvider
                                                .googleWorkspace,
                                          ),
                                          icon: const TmgGoogleMark(),
                                          label: const Text(
                                            'Google',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: TmgAuthTokens.navy,
                                            side: const BorderSide(
                                              color: TmgAuthTokens.fieldBorder,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    TmgAuthTokens.radiusField,
                                                  ),
                                            ),
                                          ),
                                          onPressed: () => _handleEnterpriseSso(
                                            EnterpriseSsoProvider
                                                .microsoftEntraId,
                                          ),
                                          icon: const TmgMicrosoftMark(),
                                          label: const Text(
                                            'Microsoft',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TmgAuthTile(
                                          icon: Icons.person_add_alt_1_outlined,
                                          label: 'Create Account',
                                          onTap: () => setState(() => _tab = 1),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TmgAuthTile(
                                          icon: Icons.storefront_outlined,
                                          label: 'Explore Marketplace',
                                          onTap: _openMarketplace,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TmgAuthTile(
                                          icon: Icons.support_agent_outlined,
                                          label: 'Get Help',
                                          onTap: _openHelp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else ...[
                                  _buildWizardStepHeader(),
                                  const SizedBox(height: 12),
                                  if (_regStep == 0) ...[
                                    const Text(
                                      'Choose Account Type',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: TmgColors.primaryNavy,
                                      ),
                                    ),
                                    const Text(
                                      'Upgrade from Personal to Business anytime without losing data.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: TmgColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    LayoutBuilder(
                                      builder: (context, constraints) {
                                        final isNarrow =
                                            constraints.maxWidth < 360;
                                        final personalCard =
                                            _buildAccountTypeCard(
                                              type: TmgAccountType.personal,
                                              icon: Icons.person,
                                              title: 'PERSONAL',
                                              subtitle: 'Personal Finance',
                                              highlights: const [
                                                'Income & Expenses',
                                                'Savings & Debt Goals',
                                                'AI Finance Coach',
                                              ],
                                              expandInRow: !isNarrow,
                                            );
                                        final businessCard =
                                            _buildAccountTypeCard(
                                              type: TmgAccountType.business,
                                              icon: Icons.business,
                                              title: 'BUSINESS',
                                              subtitle: 'Commerce & Operations',
                                              highlights: const [
                                                'POS & Inventory',
                                                'Staff & Multi-Branch',
                                                'Marketplace & Analytics',
                                              ],
                                              expandInRow: !isNarrow,
                                            );
                                        if (isNarrow) {
                                          return Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              personalCard,
                                              const SizedBox(height: 8),
                                              businessCard,
                                            ],
                                          );
                                        }
                                        return Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            personalCard,
                                            const SizedBox(width: 8),
                                            businessCard,
                                          ],
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        const Expanded(
                                          child: Text(
                                            'Choose Subscription Plan *',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                              color: TmgColors.primaryNavy,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 118,
                                          child: DropdownButtonFormField(
                                            isExpanded: true,
                                            initialValue: _regCurrency,
                                            decoration: const InputDecoration(
                                              labelText: 'Currency',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 6,
                                                  ),
                                            ),
                                            items: availableCurrencies
                                                .map(
                                                  (c) => DropdownMenuItem(
                                                    value: c,
                                                    child: Text(
                                                      c,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (v) {
                                              if (v != null) {
                                                setState(
                                                  () => _regCurrency = v,
                                                );
                                                _persistDraft();
                                              }
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    for (final plan in availablePlans) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 7,
                                        ),
                                        child: InkWell(
                                          onHover: (h) => setState(
                                            () => _hoveredPlanId = h
                                                ? plan.planId
                                                : null,
                                          ),
                                          hoverColor: Colors.transparent,
                                          onTap: () {
                                            setState(() {
                                              _selectedPlanId = plan.planId;
                                              if (plan.monthlyUsd <= 0) {
                                                _regPayNow = false;
                                              }
                                              _errorMsg = null;
                                            });
                                            _persistDraft();
                                          },
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 140,
                                            ),
                                            padding: const EdgeInsets.all(11),
                                            decoration: BoxDecoration(
                                              color: TmgColors.onBrand,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color:
                                                    _selectedPlanId ==
                                                        plan.planId
                                                    ? TmgColors.primaryNavy
                                                    : (_hoveredPlanId ==
                                                              plan.planId
                                                          ? TmgColors.statusGrey
                                                          : TmgColors
                                                                .borderControl),
                                                width:
                                                    _selectedPlanId ==
                                                        plan.planId
                                                    ? 1.8
                                                    : (_hoveredPlanId ==
                                                              plan.planId
                                                          ? 1.5
                                                          : 1.0),
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    Icon(
                                                      _selectedPlanId ==
                                                              plan.planId
                                                          ? Icons
                                                                .radio_button_checked
                                                          : Icons
                                                                .radio_button_off,
                                                      size: 16,
                                                      color:
                                                          _selectedPlanId ==
                                                              plan.planId
                                                          ? TmgColors
                                                                .primaryNavy
                                                          : TmgColors
                                                                .textSecondary,
                                                    ),
                                                    Text(
                                                      plan.name,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 13,
                                                        color: TmgColors
                                                            .primaryNavy,
                                                      ),
                                                    ),
                                                    if (plan.planId ==
                                                        'business')
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 5,
                                                              vertical: 2,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              TmgColors.onBrand,
                                                          border: Border.all(
                                                            color: TmgColors
                                                                .primaryNavy,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                        ),
                                                        child: const Text(
                                                          'POPULAR',
                                                          style: TextStyle(
                                                            color: TmgColors
                                                                .primaryNavy,
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    Text(
                                                      plan.monthlyUsd <= 0
                                                          ? '${CurrencyService.format(0, _regCurrency)} / mo'
                                                          : '${CurrencyService.format(_planPriceInSelectedCurrency(plan), _regCurrency)} / mo',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 12,
                                                        color: Color(
                                                          0xFF0F2942,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  _planEntitlementSummary(plan),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        TmgColors.textPrimary,
                                                    height: 1.3,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TmgColors.primaryNavy,
                                        foregroundColor: TmgColors.onBrand,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                      ),
                                      onPressed: () {
                                        _persistDraft();
                                        setState(() {
                                          _errorMsg = null;
                                          _regStep = 1;
                                        });
                                      },
                                      icon: const Icon(
                                        Icons.arrow_forward,
                                        size: 20,
                                      ),
                                      label: const Text(
                                        'CONTINUE TO PROFILE & SECURITY',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ] else if (_regStep == 1) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            isPersonalReg
                                                ? '1. Personal Profile & Security'
                                                : '1. Account Identity & Region',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                              color: TmgColors.primaryNavy,
                                            ),
                                          ),
                                        ),
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed: () => setState(
                                            () => _obscureRegPins =
                                                !_obscureRegPins,
                                          ),
                                          icon: Icon(
                                            _obscureRegPins
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            _obscureRegPins
                                                ? 'Show PINs'
                                                : 'Hide PINs',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _regOwnerCtrl,
                                      onChanged: (_) => setState(() {}),
                                      decoration: InputDecoration(
                                        labelText: isPersonalReg
                                            ? 'Your Full Name *'
                                            : 'Owner Full Name *',
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                    const SizedBox(height: 9),
                                    CountryPhoneField(
                                      controller: _regPhoneCtrl,
                                      marketConfig: _marketCfg,
                                      externalDialCode: regCountry.dialCode,
                                      labelText: 'Mobile Phone / WhatsApp *',
                                      onCountryChanged: (c) => setState(() {
                                        _regCountryIso = c.isoCode;
                                        if (CurrencyService.allCurrencies.any(
                                          (x) => x.code == c.currencyCode,
                                        )) {
                                          _regCurrency = c.currencyCode;
                                        }
                                      }),
                                      onChanged: (val) =>
                                          setState(() => _fullRegPhone = val),
                                    ),
                                    const SizedBox(height: 9),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: TmgNotchField(
                                            label: 'Country',
                                            child: SizedBox(
                                              height: 56,
                                              child: OutlinedButton(
                                                onPressed: () async {
                                                  final picked =
                                                      await showEnterpriseCountryPicker(
                                                        context: context,
                                                        selectedCountry:
                                                            regCountry,
                                                      );
                                                  if (picked != null &&
                                                      mounted) {
                                                    setState(() {
                                                      _regCountryIso =
                                                          picked.isoCode;
                                                      if (CurrencyService
                                                          .allCurrencies
                                                          .any(
                                                            (x) =>
                                                                x.code ==
                                                                picked
                                                                    .currencyCode,
                                                          )) {
                                                        _regCurrency =
                                                            picked.currencyCode;
                                                      }
                                                    });
                                                  }
                                                },
                                                style: OutlinedButton.styleFrom(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                      ),
                                                  side: const BorderSide(
                                                    color: Color(0xFF94A3B8),
                                                  ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                  ),
                                                  backgroundColor: const Color(
                                                    0xFFF8FAFC,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        regCountry
                                                            .fullDisplayLabel,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: TmgColors
                                                              .primaryNavy,
                                                        ),
                                                      ),
                                                    ),
                                                    const Icon(
                                                      Icons
                                                          .keyboard_arrow_down_rounded,
                                                      size: 20,
                                                      color: Color(0xFF475569),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 2,
                                          child: DropdownButtonFormField(
                                            isExpanded: true,
                                            initialValue: _regCurrency,
                                            decoration: const InputDecoration(
                                              labelText: 'Billing Currency',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                            items: availableCurrencies.map((c) {
                                              return DropdownMenuItem(
                                                value: c,
                                                child: Text(
                                                  c,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (v) {
                                              if (v != null) {
                                                setState(
                                                  () => _regCurrency = v,
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!isPersonalReg) ...[
                                      const SizedBox(height: 11),
                                      const Text(
                                        '2. Business Profile & Operating Hours',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: TmgColors.primaryNavy,
                                        ),
                                      ),
                                      const SizedBox(height: 7),
                                      TextField(
                                        controller: _regBizCtrl,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Business / Company Name *',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                      ),
                                      const SizedBox(height: 9),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: DropdownButtonFormField(
                                              isExpanded: true,
                                              initialValue: _regSector,
                                              decoration: const InputDecoration(
                                                labelText: 'Business Sector *',
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                              items: BusinessType.values
                                                  .map(
                                                    (bt) => DropdownMenuItem(
                                                      value: bt,
                                                      child: Text(
                                                        _sectorTitle(bt),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),
                                              onChanged: (v) {
                                                if (v != null) {
                                                  setState(
                                                    () => _regSector = v,
                                                  );
                                                }
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _regBranchCtrl,
                                              onChanged: (_) => setState(() {}),
                                              decoration: const InputDecoration(
                                                labelText: 'Main Branch Name *',
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 9),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _regOpenTimeCtrl,
                                              decoration: const InputDecoration(
                                                labelText: 'Opens (08:00)',
                                                prefixIcon: Icon(
                                                  Icons.schedule_rounded,
                                                  size: 16,
                                                ),
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _regCloseTimeCtrl,
                                              decoration: const InputDecoration(
                                                labelText: 'Closes (21:00)',
                                                prefixIcon: Icon(
                                                  Icons.nightlight_round,
                                                  size: 16,
                                                ),
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 11),
                                    Text(
                                      isPersonalReg
                                          ? '2. Workspace Security PIN'
                                          : '3. Role Security PINs (Owner & Cashier)',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: TmgColors.primaryNavy,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    if (isPersonalReg)
                                      TextField(
                                        controller: _regOwnerPinCtrl,
                                        maxLength: 4,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                        obscureText: _obscureRegPins,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Create Your 4-Digit PIN *',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                      )
                                    else
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _regOwnerPinCtrl,
                                              maxLength: 4,
                                              keyboardType:
                                                  TextInputType.number,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly,
                                              ],
                                              obscureText: _obscureRegPins,
                                              decoration: const InputDecoration(
                                                labelText:
                                                    'Owner PIN (4-Digit) *',
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _regCashierPinCtrl,
                                              maxLength: 4,
                                              keyboardType:
                                                  TextInputType.number,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly,
                                              ],
                                              obscureText: _obscureRegPins,
                                              decoration: const InputDecoration(
                                                labelText:
                                                    'Cashier PIN (4-Digit) *',
                                                border: OutlineInputBorder(),
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: () => setState(() {
                                            _errorMsg = null;
                                            _regStep = 0;
                                          }),
                                          icon: const Icon(
                                            Icons.arrow_back,
                                            size: 16,
                                          ),
                                          label: const Text('Back'),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  TmgColors.primaryNavy,
                                              foregroundColor:
                                                  TmgColors.onBrand,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 13,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: _advanceFromStep2,
                                            icon: const Icon(
                                              Icons.arrow_forward,
                                              size: 20,
                                            ),
                                            label: const Text(
                                              'REVIEW & LAUNCH',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else ...[
                                    if (selectedPlan.monthlyUsd <= 0)
                                      Container(
                                        padding: const EdgeInsets.all(11),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF24A148)
                                              .withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF24A148),
                                          ),
                                        ),
                                        child: Text(
                                          '\u2713 ${selectedPlan.name} (${CurrencyService.format(0, _regCurrency)} due today) \u2022 Instant Free Activation \u2022 Upgrade anytime without losing data.',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: TmgColors.primaryNavy,
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: TmgColors.bgLight,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: TmgColors.bgLight,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'ACTIVATION & BILLING (${selectedPlan.name.toUpperCase()})',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: TmgColors.primaryNavy,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            SegmentedButton(
                                              segments: [
                                                ButtonSegment(
                                                  value: false,
                                                  label: Text(
                                                    CurrencyService.activationLabelForPlan(
                                                      planKey:
                                                          selectedPlan.planId,
                                                      currencyCode:
                                                          _regCurrency,
                                                      isPaidNow: false,
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                                ButtonSegment(
                                                  value: true,
                                                  label: Text(
                                                    'Pay Now ($selectedPlanPriceText)',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              selected: {_regPayNow},
                                              onSelectionChanged: (s) =>
                                                  setState(
                                                    () => _regPayNow = s.first,
                                                  ),
                                            ),
                                            const SizedBox(height: 6),
                                            if (!_regPayNow)
                                              Text(
                                                '\u2713 ${selectedPlan.trialDays}-Day Full Access Trial (${CurrencyService.format(0, _regCurrency)} due today) \u2022 Automated renewal reminders before expiry \u2022 Zero data loss after trial.',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: TmgColors.textPrimary,
                                                  height: 1.3,
                                                ),
                                              )
                                            else ...[
                                              Text(
                                                'Available Gateways for $_regCurrency ($selectedPlanPriceText / mo):',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: TmgColors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: gatewayOptions
                                                    .map(
                                                      (opt) => Chip(
                                                        avatar: Icon(
                                                          opt.gateway ==
                                                                  GlobalGatewayType
                                                                      .mobileMoney
                                                              ? Icons
                                                                    .phone_android
                                                              : opt.gateway ==
                                                                    GlobalGatewayType
                                                                        .paypal
                                                              ? Icons
                                                                    .account_balance_wallet
                                                              : opt.gateway ==
                                                                    GlobalGatewayType
                                                                        .bankTransfer
                                                              ? Icons
                                                                    .account_balance
                                                              : Icons
                                                                    .credit_card,
                                                          size: 14,
                                                        ),
                                                        label: Text(
                                                          opt.title,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 11,
                                                              ),
                                                        ),
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                    )
                                                    .toList(),
                                              ),
                                              const SizedBox(height: 6),
                                              TextField(
                                                controller: _regPaymentRefCtrl,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText: 'Payment Transaction Reference *',
                                                      hintText: 'Enter Stripe / PayPal / Bank / Mobile Money Ref',
                                                      border:
                                                          OutlineInputBorder(),
                                                      isDense: true,
                                                    ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: TmgColors.background,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: TmgColors.primaryNavy
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'LIVE WORKSPACE PREVIEW',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: TmgColors.primaryNavy,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            isPersonalReg
                                                ? '\u{1F464} Personal Workspace \u2022 ${_regOwnerCtrl.text.trim().isEmpty ? 'Your Name' : '${_regOwnerCtrl.text.trim()} Personal'}'
                                                : '\u{1F3E2} Business Workspace \u2022 ${_regBizCtrl.text.trim().isEmpty ? 'Your Business' : _regBizCtrl.text.trim()} (${_sectorTitle(_regSector)})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: TmgColors.primaryNavy,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Plan: ${selectedPlan.name} ($selectedPlanPriceText/mo) \u2022 Country: ${regCountry.flagEmoji} ${regCountry.name} \u2022 Currency: $_regCurrency',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: TmgColors.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            isPersonalReg
                                                ? 'Scope: Personal Wallet & AI Finance Coach'
                                                : 'Main Branch: ${_regBranchCtrl.text.trim().isEmpty ? 'Main Branch' : _regBranchCtrl.text.trim()} (${_regOpenTimeCtrl.text.trim()} - ${_regCloseTimeCtrl.text.trim()})',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: TmgColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    CheckboxListTile(
                                      value: _regAcceptedTerms,
                                      onChanged: (v) => setState(
                                        () => _regAcceptedTerms = v ?? true,
                                      ),
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      title: const Text(
                                        'I agree to TMG Terms of Service & Privacy Policy',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: () => setState(() {
                                            _errorMsg = null;
                                            _regStep = 1;
                                          }),
                                          icon: const Icon(
                                            Icons.arrow_back,
                                            size: 16,
                                          ),
                                          label: const Text('Back'),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  TmgColors.primaryNavy,
                                              foregroundColor:
                                                  TmgColors.onBrand,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 14,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                            ),
                                            onPressed: _handleRegister,
                                            icon: const Icon(
                                              Icons.rocket_launch,
                                              size: 20,
                                            ),
                                            label: const Text(
                                              'CREATE WORKSPACE',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: TmgSkylineFooter(
                      version:
                          'TMG Enterprise v${AppReleaseConfig.installedVersion}',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
