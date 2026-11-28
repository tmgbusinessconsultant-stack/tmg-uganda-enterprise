import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/market_config.dart';
import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_dial_service.dart';
import '../../core/utils/currency_service.dart';
import '../../models/business_model.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/country_phone_field.dart';
import '../../widgets/tmg_brand_logo.dart';
import '../platform_v2/domain/platform_v2_models.dart';
import '../platform_v2/services/tmg_platform_v2_service.dart';

class TmgAppLockEntryScreen extends StatefulWidget {
  final TmgStore store;
  final MarketConfig initialMarketConfig;

  const TmgAppLockEntryScreen({
    super.key,
    required this.store,
    required this.initialMarketConfig,
  });

  @override
  State<TmgAppLockEntryScreen> createState() => _TmgAppLockEntryScreenState();
}

class _TmgAppLockEntryScreenState extends State<TmgAppLockEntryScreen> {
  int _tab = 0; // 0 = Sign In, 1 = Create Workspace
  String _role = 'BOSS'; // 'BOSS', 'SUPERVISOR', 'WORKER', 'SUPPLIER', 'ADMIN'
  late final MarketConfig _marketCfg = widget.initialMarketConfig;
  String? _errorMsg;
  bool _showSuperAdminChip = false;
  bool _biometricAvailable = false;
  final LocalAuthentication _localAuth = LocalAuthentication();

  // Adaptive Registration State
  TmgAccountType _regAccountType = TmgAccountType.business;
  BusinessType _regSector = BusinessType.retail;
  bool _regPayNow = false;
  bool _regAcceptedTerms = true;
  bool _showSuccessCard = false;
  String _createdPhone = '';
  String _createdPin = '';
  String _createdWorkspaceName = '';
  String _createdCurrency = 'USD';
  String _createdBranchOrWallet = '';
  TmgAccountType _createdType = TmgAccountType.business;

  // Sign In controllers
  final _phoneCtrl = TextEditingController();
  String _fullSignInPhone = '';
  final _pinCtrl = TextEditingController();
  String? _selectedBranchId;

  // Register controllers
  final _regBizCtrl = TextEditingController();
  final _regOwnerCtrl = TextEditingController();
  final _regPhoneCtrl = TextEditingController();
  String _fullRegPhone = '';
  final _regBranchCtrl = TextEditingController(text: 'Main Branch');
  final _regOpenTimeCtrl = TextEditingController(text: '08:00');
  final _regCloseTimeCtrl = TextEditingController(text: '21:00');
  final _regLocationCtrl = TextEditingController();
  final _regOwnerPinCtrl = TextEditingController();
  final _regCashierPinCtrl = TextEditingController();
  final _regPaymentRefCtrl = TextEditingController();
  late String _regCurrency = widget.initialMarketConfig.currencyCode;

  String _sectorTitle(BusinessType bt) {
    final n = bt.name; return n[0].toUpperCase() + n.substring(1);
  }

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    if (kIsWeb) return;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (mounted && (supported || canCheck)) {
        setState(() => _biometricAvailable = true);
      }
    } catch (_) {}
  }

  Future<void> _handleBiometricUnlock() async {
    setState(() => _errorMsg = null);
    if (widget.store.businesses.isEmpty) {
      setState(() => _errorMsg = 'Register or sign in once with your PIN before using Biometric Unlock.');
      return;
    }
    try {
      final didAuth = await _localAuth.authenticate(
        localizedReason: 'Verify your identity to unlock TMG Executive Workspace',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!didAuth || !mounted) return;
      final cleanPhone = (_fullSignInPhone.trim().isNotEmpty ? _fullSignInPhone.trim() : _phoneCtrl.text.trim())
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
      final ok = widget.store.loginAsBoss(phoneOrName: target.phone, pin: target.bossPin);
      if (!ok && mounted) {
        setState(() => _errorMsg = 'Biometric verified, please enter your PIN to complete sign-in.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMsg = 'Biometric unlock unavailable on this device. Please use your PIN.');
      }
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    _regBizCtrl.dispose();
    _regOwnerCtrl.dispose();
    _regPhoneCtrl.dispose();
    _regBranchCtrl.dispose();
    _regOpenTimeCtrl.dispose();
    _regCloseTimeCtrl.dispose();
    _regLocationCtrl.dispose();
    _regOwnerPinCtrl.dispose();
    _regCashierPinCtrl.dispose();
    _regPaymentRefCtrl.dispose();
    super.dispose();
  }

  void _handleSignIn() {
    setState(() => _errorMsg = null);
    if (widget.store.isLoginLockedOut) {
      setState(() => _errorMsg = 'Too many failed PIN attempts. Wait ${widget.store.loginLockoutSecondsLeft}s.');
      return;
    }

    final pin = _pinCtrl.text.trim();
    final phoneInput = _fullSignInPhone.trim().isNotEmpty ? _fullSignInPhone.trim() : _phoneCtrl.text.trim();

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
      final res = widget.store.loginAsSupplier(phoneOrCode: phoneInput, plainPin: pin);
      if (!res.success) {
        setState(() => _errorMsg = res.error ?? 'Invalid Supplier phone/code or 6-digit PIN.');
      }
      return;
    }

    if (pin.length != 4) {
      setState(() => _errorMsg = 'Enter your 4-digit PIN.');
      return;
    }

    if (_role == 'BOSS') {
      final ok = widget.store.loginAsBoss(phoneOrName: phoneInput, pin: pin);
      if (!ok) {
        setState(() => _errorMsg = widget.store.isLoginLockedOut
            ? '5 failed attempts! Locked for 60 seconds.'
            : 'Phone or 4-digit Owner PIN not matched. Try again or Create Workspace.');
      }
      return;
    }

    // WORKER / SUPERVISOR (Cashier POS)
    if (widget.store.businesses.isEmpty) {
      setState(() => _errorMsg = 'No workspace registered on this device yet. Tap Create Workspace first.');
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
      setState(() => _errorMsg = 'Personal accounts do not have staff/cashier logins. Sign in as Owner.');
      return;
    }
    final branchId = _selectedBranchId ?? (matchedBiz.branches.isNotEmpty ? matchedBiz.branches.first.id : 'br_001');
    final ok = widget.store.loginAsWorker(businessId: matchedBiz.id, branchId: branchId, pin: pin);
    if (!ok) {
      setState(() => _errorMsg = 'Invalid 4-digit Cashier PIN for ${matchedBiz!.bossName}.');
    }
  }

  void _handleRegister() {
    setState(() => _errorMsg = null);
    final isPersonal = _regAccountType == TmgAccountType.personal;
    final bizName = _regBizCtrl.text.trim();
    final ownerName = _regOwnerCtrl.text.trim();
    final phone = _fullRegPhone.trim().isNotEmpty ? _fullRegPhone.trim() : _regPhoneCtrl.text.trim();
    final ownerPin = _regOwnerPinCtrl.text.trim();
    final cashierPin = _regCashierPinCtrl.text.trim();
    final branchName = _regBranchCtrl.text.trim().isEmpty ? 'Main Branch' : _regBranchCtrl.text.trim();

    if (!_regAcceptedTerms) {
      setState(() => _errorMsg = 'Please accept the Terms of Service & Privacy Policy.');
      return;
    }
    if (ownerName.length < 2) {
      setState(() => _errorMsg = isPersonal ? 'Enter your Full Name.' : 'Enter the Owner Full Name.');
      return;
    }
    if (!isPersonal && bizName.length < 2) {
      setState(() => _errorMsg = 'Enter your Business / Company Name.');
      return;
    }
    if (!TmgStore.isStrongPin(ownerPin)) {
      setState(() => _errorMsg = 'Use a strong 4-digit PIN (avoid 1234, 1111, or 0000).');
      return;
    }
    if (!isPersonal) {
      if (!TmgStore.isStrongPin(cashierPin)) {
        setState(() => _errorMsg = 'Use a strong 4-digit Cashier PIN (avoid 1234, 1111, or 0000).');
        return;
      }
      if (ownerPin == cashierPin) {
        setState(() => _errorMsg = 'Owner PIN and Cashier PIN must be different.');
        return;
      }
      if (_regPayNow && _regPaymentRefCtrl.text.trim().length < 4) {
        setState(() => _errorMsg = 'Enter your payment transaction reference to activate paid plan.');
        return;
      }
    }

    final country = CountryDialService.byCurrency(_regCurrency);
    final fee = isPersonal ? 0.0 : CurrencyService.planFeeForCurrency('business', _regCurrency);
    final workspaceDisplayName = isPersonal ? '$ownerName Personal' : '$bizName ($ownerName)';

    final err = widget.store.tryRegisterAndLoginBoss(
      accountType: _regAccountType,
      bossName: workspaceDisplayName,
      phone: phone,
      bossPin: ownerPin,
      type: isPersonal ? BusinessType.retail : _regSector,
      planName: isPersonal ? 'Personal Free' : (_regPayNow ? 'Business Active' : 'Business Trial'),
      feeUGX: fee,
      currencyCode: _regCurrency,
countryCode: country.isoCode,
dialCode: country.dialCode,
branchName: isPersonal ? 'My Wallet' : branchName,
openTime: _regOpenTimeCtrl.text.trim().isEmpty ? '08:00' : _regOpenTimeCtrl.text.trim(),
closeTime: _regCloseTimeCtrl.text.trim().isEmpty ? '21:00' : _regCloseTimeCtrl.text.trim(),
workerName: isPersonal ? '' : 'Cashier 1',
workerPin: isPersonal ? '8391' : cashierPin,
payNowWithMoMo: !isPersonal && _regPayNow,
momoTransactionRef: !isPersonal && _regPayNow ? _regPaymentRefCtrl.text.trim() : null,
deferAutoLogin: true,
);
if (err != null) {
setState(() => _errorMsg = err);
return;
}
TmgPlatformV2Service.instance.pendingAccountType = _regAccountType;
setState(() {
_createdPhone = phone;
_createdPin = ownerPin;
_createdWorkspaceName = isPersonal ? '$ownerName Personal' : bizName;
_createdCurrency = _regCurrency;
_createdBranchOrWallet = isPersonal ? 'My Wallet (wallet_001)' : branchName;
_createdType = _regAccountType;
_showSuccessCard = true;
});
}
void _enterCreatedWorkspace() {
widget.store.loginAsBoss(phoneOrName: _createdPhone, pin: _createdPin);
}
void _openForgotPinDialog() {
final recPhoneCtrl = TextEditingController();
final recBranchCtrl = TextEditingController(text: 'Main Branch');
final recNewPinCtrl = TextEditingController();
String? recErr;
showDialog(
context: context,
builder: (ctx) => StatefulBuilder(
builder: (ctx, setD) => AlertDialog(
insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
title: const Text('Recover Owner 4-Digit PIN'),
content: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 420),
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
const Text('Verify your registered Phone and First Branch Name (or My Wallet) to set a new 4-digit PIN offline.', style: TextStyle(fontSize: 12, color: Colors.black54)),
const SizedBox(height: 10),
if (recErr != null)
Padding(
padding: const EdgeInsets.only(bottom: 8),
child: Text(recErr!, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12)),
),
TextField(controller: recPhoneCtrl, decoration: const InputDecoration(labelText: 'Registered Phone *', border: OutlineInputBorder(), isDense: true)),
const SizedBox(height: 8),
TextField(controller: recBranchCtrl, decoration: const InputDecoration(labelText: 'First Branch Name / My Wallet *', border: OutlineInputBorder(), isDense: true)),
const SizedBox(height: 8),
TextField(controller: recNewPinCtrl, maxLength: 4, keyboardType: TextInputType.number, obscureText: true, decoration: const InputDecoration(labelText: 'New Strong 4-Digit PIN *', border: OutlineInputBorder(), isDense: true)),
],
),
),
actions: [
TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
ElevatedButton(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
onPressed: () {
final err = widget.store.recoverBossPin(
phone: recPhoneCtrl.text.trim(),
firstBranchName: recBranchCtrl.text.trim(),
newPin: recNewPinCtrl.text.trim(),
);
if (err != null) {
setD(() => recErr = err);
} else {
Navigator.pop(ctx);
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(backgroundColor: TmgColors.statusGreen, content: Text('PIN reset successfully! Sign in with your new 4-digit PIN.')),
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
required TmgAccountType type,
required IconData icon,
required String title,
required String subtitle,
required List highlights,
}) {
final selected = _regAccountType == type;
return Expanded(
child: InkWell(
onTap: () => setState(() {
_regAccountType = type;
_errorMsg = null;
}),
borderRadius: BorderRadius.circular(16),
child: AnimatedContainer(
duration: const Duration(milliseconds: 180),
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
color: selected ? const Color(0xFF0F62FE).withValues(alpha: 0.06) : Colors.white,
borderRadius: BorderRadius.circular(16),
border: Border.all(
color: selected ? const Color(0xFF0F62FE) : Colors.grey.shade300,
width: selected ? 2.0 : 1.0,
),
boxShadow: selected
? [BoxShadow(color: const Color(0xFF0F62FE).withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 4))]
: null,
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
Icon(icon, size: 18, color: selected ? const Color(0xFF0F62FE) : TmgColors.primaryNavy),
const Spacer(),
if (selected)
const Icon(Icons.check_circle, size: 17, color: Color(0xFF0F62FE)),
],
),
const SizedBox(height: 6),
Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: selected ? const Color(0xFF0F62FE) : TmgColors.primaryNavy)),
Text(subtitle, style: const TextStyle(fontSize: 10.5, color: Colors.black54, fontWeight: FontWeight.w600)),
const SizedBox(height: 6),
for (final item in highlights)
Padding(
padding: const EdgeInsets.only(bottom: 2),
child: Text('\u2713 $item', style: const TextStyle(fontSize: 10.5, color: Colors.black87)),
),
],
),
),
),
);
}
Widget _buildSuccessConfirmationCard() {
final isPersonal = _createdType == TmgAccountType.personal;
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
const Icon(Icons.verified, color: Color(0xFF24A148), size: 22),
const SizedBox(width: 8),
Expanded(
child: Text(
isPersonal ? 'Personal Workspace Created' : 'Business Workspace Ready',
style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy),
),
),
],
),
const SizedBox(height: 6),
Text(
'$_createdWorkspaceName \u2022 $_createdCurrency \u2022 $_createdBranchOrWallet',
style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black87),
),
const SizedBox(height: 10),
Text(
isPersonal
? 'Unlocked Now: \u2713 Income & Expense Tracking \u2713 Savings Goals \u2713 Debt & Budget Planner \u2713 AI Personal Finance Coach'
: 'Unlocked Now: \u2713 POS Terminal \u2713 Inventory Control \u2713 Staff & Cashier PINs \u2713 Marketplace Seller \u2713 Analytics & PDF Reports',
style: const TextStyle(fontSize: 11.5, color: Colors.black87, height: 1.35),
),
if (isPersonal) ...[
const SizedBox(height: 8),
const Text(
'Available Anytime After 1-Tap Business Upgrade: \u{1F512} POS \u{1F512} Inventory \u{1F512} Staff \u{1F512} Marketplace Seller \u{1F512} Payroll',
style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600),
),
],
],
),
),
const SizedBox(height: 12),
Container(
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
color: const Color(0xFF0A192F),
borderRadius: BorderRadius.circular(14),
border: Border.all(color: TmgColors.accentGold),
),
child: Row(
children: [
Icon(isPersonal ? Icons.savings : Icons.inventory_2, color: TmgColors.accentGold, size: 22),
const SizedBox(width: 10),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text('RECOMMENDED FIRST ACTION', style: TextStyle(color: TmgColors.accentGold, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
const SizedBox(height: 2),
Text(
isPersonal ? 'Set your first savings goal in My Wallet' : 'Add your first product or service to your catalog',
style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
backgroundColor: const Color(0xFF0F62FE),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 14),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
),
onPressed: _enterCreatedWorkspace,
icon: const Icon(Icons.arrow_forward, size: 19),
label: Text(
isPersonal ? 'START: SET FIRST SAVINGS GOAL' : 'START SETUP & ADD FIRST PRODUCT',
style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
),
),
],
);
}
@override
Widget build(BuildContext context) {
final activeBiz = widget.store.businesses.isNotEmpty ? widget.store.activeBusiness : null;
final availableCurrencies = CurrencyService.allCurrencies.map((c) => c.code).toList();
if (!availableCurrencies.contains(_regCurrency)) {
_regCurrency = availableCurrencies.first;
}
final isPersonalReg = _regAccountType == TmgAccountType.personal;
final regCountry = CountryDialService.byCurrency(_regCurrency);
final businessPlanFee = CurrencyService.planFeeForCurrency('business', _regCurrency);
final businessPlanPriceFormatted = CurrencyService.format(businessPlanFee, _regCurrency);
return Scaffold(
backgroundColor: TmgColors.primaryNavy,
body: SafeArea(
child: Center(
child: SingleChildScrollView(
padding: const EdgeInsets.all(16),
child: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 500),
child: Card(
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
elevation: 8,
child: Padding(
padding: const EdgeInsets.all(20),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
GestureDetector(
onLongPress: () => setState(() {
_showSuperAdminChip = !_showSuperAdminChip;
if (!_showSuperAdminChip && _role == 'ADMIN') _role = 'BOSS';
}),
child: const Center(
child: TmgBrandLogo(
variant: TmgBrandVariant.consultingLight,
size: 40,
subtitle: 'Finance. Commerce. Growth.',
wordmarkFontSize: 15,
),
),
),
const SizedBox(height: 12),
Container(
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
decoration: BoxDecoration(
color: const Color(0xFF0A192F),
borderRadius: BorderRadius.circular(12),
border: Border.all(color: TmgColors.accentGold, width: 1.2),
),
child: const Row(
children: [
Icon(Icons.public, color: TmgColors.accentGold, size: 17),
SizedBox(width: 8),
Expanded(
child: Text(
'Worldwide Edition \u2022 Multi-Currency & All Countries',
style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
),
),
Icon(Icons.verified_user, color: TmgColors.accentGold, size: 15),
],
),
),
const SizedBox(height: 14),
if (_showSuccessCard)
_buildSuccessConfirmationCard()
else ...[
SegmentedButton(
segments: const [
ButtonSegment(value: 0, icon: Icon(Icons.lock_open, size: 16), label: Text('Sign In')),
ButtonSegment(value: 1, icon: Icon(Icons.add_business, size: 16), label: Text('Create Workspace')),
],
selected: {_tab},
onSelectionChanged: (s) => setState(() {
_tab = s.first;
_errorMsg = null;
}),
),
if (_errorMsg != null) ...[
const SizedBox(height: 10),
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: TmgColors.statusRed)),
child: Text(_errorMsg!, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12)),
),
],
const SizedBox(height: 14),
if (_tab == 0) ...[
const Text('Select Your Role', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: TmgColors.primaryNavy)),
const SizedBox(height: 6),
Wrap(
spacing: 6,
runSpacing: 6,
children: [
ChoiceChip(label: const Text('Owner'), selected: _role == 'BOSS', onSelected: (_) => setState(() { _role = 'BOSS'; _errorMsg = null; })),
ChoiceChip(label: const Text('Supervisor'), selected: _role == 'SUPERVISOR', onSelected: (_) => setState(() { _role = 'SUPERVISOR'; _errorMsg = null; })),
ChoiceChip(label: const Text('Cashier POS'), selected: _role == 'WORKER', onSelected: (_) => setState(() { _role = 'WORKER'; _errorMsg = null; })),
ChoiceChip(label: const Text('Supplier'), selected: _role == 'SUPPLIER', onSelected: (_) => setState(() { _role = 'SUPPLIER'; _errorMsg = null; })),
if (_showSuperAdminChip || _role == 'ADMIN')
ChoiceChip(label: const Text('Super Admin'), selected: _role == 'ADMIN', onSelected: (_) => setState(() { _role = 'ADMIN'; _errorMsg = null; })),
],
),
const SizedBox(height: 12),
if (_role != 'ADMIN') ...[
CountryPhoneField(
controller: _phoneCtrl,
marketConfig: _marketCfg,
labelText: _role == 'SUPPLIER' ? 'Supplier Phone or ID *' : 'Registered Phone *',
onChanged: (val) => setState(() => _fullSignInPhone = val),
),
const SizedBox(height: 10),
],
if ((_role == 'WORKER' || _role == 'SUPERVISOR') && activeBiz != null && activeBiz.branches.isNotEmpty) ...[
Builder(
builder: (_) {
final typed = (_fullSignInPhone.trim().isNotEmpty ? _fullSignInPhone.trim() : _phoneCtrl.text.trim())
.toLowerCase()
.replaceAll(' ', '');
final ownerPhone = activeBiz.phone.toLowerCase().replaceAll(' ', '');
final phoneMatches = typed.length >= 6 && (ownerPhone == typed || ownerPhone.endsWith(typed));
if (!phoneMatches) {
return const Padding(
padding: EdgeInsets.only(bottom: 10),
child: Text(
'Enter the registered Owner phone above to load workspace branches.',
style: TextStyle(fontSize: 11.5, color: Colors.black54),
),
);
}
return Padding(
padding: const EdgeInsets.only(bottom: 10),
child: DropdownButtonFormField(
isExpanded: true,
initialValue: _selectedBranchId ?? activeBiz.branches.first.id,
decoration: const InputDecoration(labelText: 'Select Branch', border: OutlineInputBorder(), isDense: true),
items: activeBiz.branches.map((br) => DropdownMenuItem(value: br.id, child: Text(br.name, overflow: TextOverflow.ellipsis))).toList(),
onChanged: (v) => setState(() => _selectedBranchId = v),
),
);
},
),
],
TextField(
controller: _pinCtrl,
maxLength: _role == 'SUPPLIER' || _role == 'ADMIN' ? 6 : 4,
keyboardType: TextInputType.number,
obscureText: true,
decoration: InputDecoration(
labelText: _role == 'ADMIN'
? 'Super Admin Master PIN (6-Digit) *'
: (_role == 'SUPPLIER' ? 'Secret 6-Digit Supplier PIN *' : 'Secret 4-Digit PIN *'),
border: const OutlineInputBorder(),
isDense: true,
),
),
if (_role == 'BOSS')
Align(
alignment: Alignment.centerRight,
child: TextButton(
onPressed: _openForgotPinDialog,
child: const Text('Forgot PIN?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
),
),
const SizedBox(height: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.executiveGreen,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 14),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
),
onPressed: _handleSignIn,
icon: const Icon(Icons.login, size: 19),
label: const Text('SIGN IN TO EXECUTIVE DASHBOARD', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
),
if (_biometricAvailable && _role == 'BOSS' && widget.store.businesses.isNotEmpty) ...[
const SizedBox(height: 8),
OutlinedButton.icon(
style: OutlinedButton.styleFrom(
foregroundColor: TmgColors.primaryNavy,
side: const BorderSide(color: TmgColors.primaryNavy, width: 1.3),
padding: const EdgeInsets.symmetric(vertical: 12),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
),
onPressed: _handleBiometricUnlock,
icon: const Icon(Icons.fingerprint, size: 20),
label: const Text('UNLOCK WITH FINGERPRINT / FACEID', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
),
],
const SizedBox(height: 8),
TextButton(
onPressed: () => setState(() { _tab = 1; _errorMsg = null; }),
child: const Text('New here? Create Workspace \u2192', style: TextStyle(fontWeight: FontWeight.bold)),
),
] else ...[
const Text('Create Your Digital Workspace', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy)),
const Text('Choose how you will use TMG. Upgrade anytime without losing data.', style: TextStyle(fontSize: 11.5, color: Colors.black54)),
const SizedBox(height: 10),
Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
_buildAccountTypeCard(
type: TmgAccountType.personal,
icon: Icons.person,
title: 'PERSONAL',
subtitle: 'Personal Finance',
highlights: const ['Track Income & Expenses', 'Savings & Debt Goals', 'AI Finance Coach'],
),
const SizedBox(width: 8),
_buildAccountTypeCard(
type: TmgAccountType.business,
icon: Icons.business,
title: 'BUSINESS',
subtitle: 'Business Operations',
highlights: const ['POS & Inventory', 'Staff & Multi-Branch', 'Marketplace & Analytics'],
),
],
),
const SizedBox(height: 12),
TextField(
controller: _regOwnerCtrl,
onChanged: (_) => setState(() {}),
decoration: InputDecoration(
labelText: isPersonalReg ? 'Your Full Name *' : 'Owner Full Name *',
border: const OutlineInputBorder(),
isDense: true,
),
),
const SizedBox(height: 10),
CountryPhoneField(
controller: _regPhoneCtrl,
marketConfig: _marketCfg,
labelText: 'Mobile Phone / WhatsApp *',
onChanged: (val) => setState(() => _fullRegPhone = val),
),
const SizedBox(height: 10),
DropdownButtonFormField(
isExpanded: true,
initialValue: _regCurrency,
decoration: InputDecoration(
labelText: 'Country & Currency (${regCountry.name})',
border: const OutlineInputBorder(),
isDense: true,
),
items: availableCurrencies.map((c) {
final info = CountryDialService.byCurrency(c);
return DropdownMenuItem(value: c, child: Text('$c \u2022 ${info.name} (${info.dialCode})', overflow: TextOverflow.ellipsis));
}).toList(),
onChanged: (v) { if (v != null) setState(() => _regCurrency = v); },
),
if (!isPersonalReg) ...[
const SizedBox(height: 10),
TextField(
controller: _regBizCtrl,
onChanged: (_) => setState(() {}),
decoration: const InputDecoration(labelText: 'Business / Company Name *', border: OutlineInputBorder(), isDense: true),
),
const SizedBox(height: 10),
Row(
children: [
Expanded(
child: DropdownButtonFormField(
isExpanded: true,
initialValue: _regSector,
decoration: const InputDecoration(labelText: 'Business Sector *', border: OutlineInputBorder(), isDense: true),
items: BusinessType.values
.map((bt) => DropdownMenuItem(value: bt, child: Text(_sectorTitle(bt), overflow: TextOverflow.ellipsis)))
.toList(),
onChanged: (v) { if (v != null) setState(() => _regSector = v); },
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _regBranchCtrl,
onChanged: (_) => setState(() {}),
decoration: const InputDecoration(labelText: 'Main Branch Name *', border: OutlineInputBorder(), isDense: true),
),
),
],
),
const SizedBox(height: 10),
Row(
children: [
Expanded(
child: TextField(
controller: _regOpenTimeCtrl,
decoration: const InputDecoration(labelText: 'Opens (e.g. 08:00)', border: OutlineInputBorder(), isDense: true),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _regCloseTimeCtrl,
decoration: const InputDecoration(labelText: 'Closes (e.g. 21:00)', border: OutlineInputBorder(), isDense: true),
),
),
],
),
],
const SizedBox(height: 10),
if (isPersonalReg)
TextField(
controller: _regOwnerPinCtrl,
maxLength: 4,
keyboardType: TextInputType.number,
obscureText: true,
decoration: const InputDecoration(labelText: 'Create Your 4-Digit PIN *', border: OutlineInputBorder(), isDense: true),
)
else
Row(
children: [
Expanded(
child: TextField(
controller: _regOwnerPinCtrl,
maxLength: 4,
keyboardType: TextInputType.number,
obscureText: true,
decoration: const InputDecoration(labelText: 'Owner PIN (4-Digit) *', border: OutlineInputBorder(), isDense: true),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _regCashierPinCtrl,
maxLength: 4,
keyboardType: TextInputType.number,
obscureText: true,
decoration: const InputDecoration(labelText: 'Cashier PIN (4-Digit) *', border: OutlineInputBorder(), isDense: true),
),
),
],
),
if (!isPersonalReg) ...[
const SizedBox(height: 6),
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: Colors.blueGrey.shade50,
borderRadius: BorderRadius.circular(12),
border: Border.all(color: Colors.blueGrey.shade200),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text('ACTIVATION & BILLING PLAN', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: TmgColors.primaryNavy)),
const SizedBox(height: 6),
SegmentedButton(
segments: [
const ButtonSegment(value: false, label: Text('Free Trial (30d)', style: TextStyle(fontSize: 11.5))),
ButtonSegment(value: true, label: Text('Pay Now ($businessPlanPriceFormatted)', style: const TextStyle(fontSize: 11.5))),
],
selected: {_regPayNow},
onSelectionChanged: (s) => setState(() => _regPayNow = s.first),
),
const SizedBox(height: 6),
if (!_regPayNow)
const Text(
'\u2713 30-Day Full Access Trial (0.00 due today) \u2022 Automated renewal notices on Day 25, Day 28 & Day 30 \u2022 Zero data loss if trial expires.',
style: TextStyle(fontSize: 11, color: Colors.black87, height: 1.3),
)
else ...[
Text(
'\u2713 Instant Paid Plan ($businessPlanPriceFormatted / mo) \u2022 Enter your PayPal, Card, Bank, or Mobile Money reference below:',
style: const TextStyle(fontSize: 11, color: Colors.black87, height: 1.3),
),
const SizedBox(height: 6),
TextField(
controller: _regPaymentRefCtrl,
decoration: const InputDecoration(
labelText: 'Payment Transaction Reference *',
hintText: 'e.g. PP-948271 or MOMO-77219',
border: OutlineInputBorder(),
isDense: true,
),
),
],
],
),
),
],
const SizedBox(height: 10),
// LIVE WORKSPACE PREVIEW CARD
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: const Color(0xFFF8FAFC),
borderRadius: BorderRadius.circular(12),
border: Border.all(color: const Color(0xFF0F62FE).withValues(alpha: 0.35)),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text('WORKSPACE PREVIEW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF0F62FE), letterSpacing: 0.6)),
const SizedBox(height: 4),
Text(
isPersonalReg
? '\u{1F464} Personal Workspace \u2022 ${_regOwnerCtrl.text.trim().isEmpty ? 'Your Name' : '${_regOwnerCtrl.text.trim()} Personal'}'
: '\u{1F3E2} Business Workspace \u2022 ${_regBizCtrl.text.trim().isEmpty ? 'Your Business' : _regBizCtrl.text.trim()} (${_sectorTitle(_regSector)})',
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: TmgColors.primaryNavy),
),
Text(
'Country: ${regCountry.name} \u2022 Currency: $_regCurrency \u2022 ${isPersonalReg ? 'Wallet: My Wallet' : 'Branch: ${_regBranchCtrl.text.trim().isEmpty ? 'Main Branch' : _regBranchCtrl.text.trim()}'}',
style: const TextStyle(fontSize: 11, color: Colors.black54),
),
],
),
),
const SizedBox(height: 6),
CheckboxListTile(
value: _regAcceptedTerms,
onChanged: (v) => setState(() => _regAcceptedTerms = v ?? true),
controlAffinity: ListTileControlAffinity.leading,
contentPadding: EdgeInsets.zero,
dense: true,
title: const Text('I agree to TMG Terms of Service & Privacy Policy', style: TextStyle(fontSize: 11.5)),
),
const SizedBox(height: 4),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: const Color(0xFF0F62FE),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 14),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
),
onPressed: _handleRegister,
icon: const Icon(Icons.rocket_launch, size: 19),
label: const Text('CREATE WORKSPACE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
),
],
const Divider(height: 22),
TextButton.icon(
onPressed: () => widget.store.enterDemoWorkspace(market: _marketCfg.market, role: 'BOSS'),
icon: const Icon(Icons.play_circle_outline, size: 17),
label: const Text('Try Guest Demo Sandbox (No Real Data)', style: TextStyle(fontSize: 12)),
),
],
],
),
),
),
),
),
),
),
);
}
}