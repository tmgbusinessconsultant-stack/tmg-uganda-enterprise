import '../../core/utils/country_dial_service.dart';
import '../../widgets/country_phone_field.dart';
import '../../widgets/currency_picker_dropdown.dart';
import '../../core/utils/currency_service.dart';
import '../onboarding/first_run_wizard_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/market_config.dart';
import '../../widgets/tmg_brand_logo.dart';
import 'package:intl/intl.dart';
import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../models/business_model.dart';
import '../../services/offline/tmg_store.dart';
class TmgAuthGateScreen extends StatefulWidget {
  final TmgStore store;
  final MarketConfig marketConfig;
  final VoidCallback? onSwitchMarket;
  const TmgAuthGateScreen({
    super.key,
    required this.store,
    this.marketConfig = MarketConfig.ugandaConfig,
    this.onSwitchMarket,
  });

  @override
  State<TmgAuthGateScreen> createState() => _TmgAuthGateScreenState();
}

class _TmgAuthGateScreenState extends State<TmgAuthGateScreen> {
  int _galleryTab = 0;
  final ScrollController _pageScrollCtrl = ScrollController();
  final GlobalKey _heroKey = GlobalKey();
  final GlobalKey _howItWorksKey = GlobalKey();
  final GlobalKey _featuresKey = GlobalKey();
  final GlobalKey _modulesKey = GlobalKey();
  final GlobalKey _pricingKey = GlobalKey();
  final GlobalKey _testimonialsKey = GlobalKey();
  final GlobalKey _paymentsKey = GlobalKey();
  final GlobalKey _contactKey = GlobalKey();

    Future<void> _launchExternalUri(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!launched && mounted) {
        Clipboard.setData(const ClipboardData(text: '+256 762 491 484'));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Copied TMG WhatsApp/Phone (+256 762 491 484) to clipboard!')),
        );
      }
    } catch (_) {
      if (mounted) {
        Clipboard.setData(const ClipboardData(text: '+256 762 491 484'));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('TMG WhatsApp/Phone copied: +256 762 491 484 • info@tmgbusinessconsulting.com')),
        );
      }
    }
  }

  Uri buildWhatsAppUri(String message) {
    return Uri.https('wa.me', '/${widget.marketConfig.whatsAppDigits}', {'text': message});
  }

  void _openWhatsApp([String message = 'Hello TMG Business Suite, I would like to book a live demo and get started.']) {
    _launchExternalUri(buildWhatsAppUri(message));
  }

  void _showBookDemoOrSalesDialog({required bool isEnterpriseSales}) {
    final nameCtrl = TextEditingController();
    final bizCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final noteCtrl = TextEditingController(
      text: isEnterpriseSales
          ? 'Interested in Enterprise Custom Plan (SACCO / Rentals / Multi-Branch).'
          : 'Would like a 15-minute live walkthrough of TMG Business Suite.',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          isEnterpriseSales ? 'Contact Enterprise Sales' : 'Book a Live 1-on-1 Demo',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEnterpriseSales
                  ? widget.marketConfig.isGlobal ? 'Tell us about your organization or chat directly with our Global Enterprise Team:' : 'Tell us about your organization or chat directly with our Kampala Enterprise Team:'
                  : 'Enter your details below or connect instantly with a TMG specialist on WhatsApp or Email:',
              style: const TextStyle(fontSize: 12, color: Colors.black87, height: 1.35),
            ),
            const SizedBox(height: 10),
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'Your Name *', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: bizCtrl, decoration: InputDecoration(labelText: 'Business / Organization Name', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            CountryPhoneField(controller: phoneCtrl, marketConfig: widget.marketConfig, labelText: 'Your Phone / WhatsApp *'),
                const SizedBox(height: 8),
                TextField(controller: noteCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Preferred Time or Modules Needed', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              onPressed: () {
                final summary = isEnterpriseSales
                    ? 'Hello TMG Enterprise Sales, my name is ${nameCtrl.text.trim()} (${bizCtrl.text.trim()}, ${phoneCtrl.text.trim()}). ${noteCtrl.text.trim()}'
                    : 'Hello TMG Business Suite, I would like to book a live demo. Name: ${nameCtrl.text.trim()}, Business: ${bizCtrl.text.trim()}, Phone: ${phoneCtrl.text.trim()}. ${noteCtrl.text.trim()}';
                Navigator.pop(ctx);
                _openWhatsApp(summary);
              },
              icon: const Icon(Icons.chat, size: 18),
              label: Text('Send & Open WhatsApp (${widget.marketConfig.supportPhoneDisplay})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openEmail();
              },
              icon: const Icon(Icons.email_outlined, size: 17),
              label: const Text('Email: info@tmgbusinessconsulting.com', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _downloadWindowsZip() {
    _launchExternalUri(Uri.https('tmgbusinessconsulting.com', '/downloads/TMG_Uganda_Enterprise_Windows_v1.0.zip'));
  }

  void _downloadAndroidApk() {
    _launchExternalUri(Uri.https('tmgbusinessconsulting.com', '/downloads/TMG_Uganda_Enterprise_v1.0.apk'));
  }

  void _openEmail() {
    _launchExternalUri(Uri(scheme: 'mailto', path: 'info@tmgbusinessconsulting.com'));
  }

  void _callPhone() {
    _launchExternalUri(Uri.parse('tel:+${widget.marketConfig.whatsAppDigits}'));
  }

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
    }
  }

  void _showPolicyDialog({required String title, required String body}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(body, style: const TextStyle(fontSize: 12.5, height: 1.45)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  int _authMode = 0; // 0 = Sign In, 1 = Register
  String _loginRole = 'BOSS';
  bool _showLoginPin = false;
  bool _showRegBossPin = false;
  bool _showRegWorkerPin = false;
  int _logoTaps = 0;
  bool _agreedToTerms = true;
  String _regPlanKey = 'GROWTH';
  int _regActivationMode = 0; // 0 = Free Trial, 1 = Pay Now
  BusinessType _regSector = BusinessType.retail;
  String? _selectedBranchId;

  final _bossPhoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _workerCompanyPhoneCtrl = TextEditingController();
  final _regBossCtrl = TextEditingController();
  final _regPhoneCtrl = TextEditingController();
  final _regBossPinCtrl = TextEditingController();
  final _regBranchCtrl = TextEditingController(text: 'Main Branch');
  final _regOpenCtrl = TextEditingController(text: '08:00');
  final _regCloseCtrl = TextEditingController(text: '21:00');
  final _regWorkerNameCtrl = TextEditingController();
  final _regWorkerPinCtrl = TextEditingController();
  final _regMomoRefCtrl = TextEditingController();
  late String _regCurrencyCode = widget.marketConfig.currencyCode;
  late String _regDialCode = CountryDialService.detectDefaultCountry(widget.marketConfig).dialCode;

  bool _isValidUgandaPhone(String input) {
    final clean = input.trim().replaceAll(' ', '');
    if (widget.marketConfig.isGlobal) return RegExp(r'^\+?[1-9][0-9]{7,14}$').hasMatch(clean); return RegExp(r'^(\+256|0)(7[0-9]{8})$').hasMatch(clean);
  }

  double _feeForPlanKey(String key) {
    switch (key) {
      case 'FREE':
        return 0;
      case 'STARTER':
        return widget.marketConfig.isGlobal ? 9.0 : widget.store.starterFeeUGX;
      case 'ENTERPRISE':
        return widget.marketConfig.isGlobal ? 49.0 : widget.store.enterpriseFeeUGX;
      default:
        return widget.marketConfig.isGlobal ? 19.0 : widget.store.growthFeeUGX;
    }
  }

  String _nameForPlanKey(String key) {
    switch (key) {
      case 'FREE':
        return 'Free Plan';
      case 'STARTER':
        return 'Starter Plan';
      case 'ENTERPRISE':
        return 'Enterprise Plan';
      default:
        return 'Business Plan';
    }
  }

  String _featuresForPlanKey(String key) {
    switch (key) {
      case 'FREE':
        return '1 Business • Up to 100 Products • Basic Reports';
      case 'STARTER':
        return '1 Business • Unlimited Products • Customers & Expenses';
      case 'ENTERPRISE':
        return 'Unlimited Branches • SACCO • Rentals • School/Pharmacy/Kitchen';
      default:
        return 'Multi-Branch (Up to 5) • Staff Payroll • Advanced Power BI Reports';
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: TmgColors.statusRed, content: Text(msg)),
    );
  }

  void _showForgotPinDialog({bool isWorker = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(isWorker ? 'Reset Forgotten Worker PIN' : 'Reset Forgotten Boss PIN'),
        content: Text(
          isWorker
              ? 'Worker POS PINs are controlled by your Business Owner / Manager. Please ask your Boss to open Boss Dashboard → Branches & Team → "Change PIN / Replace" to assign you a new 4-digit PIN immediately.'
              : 'For security, contact TMG Business Suite HQ on WhatsApp () from your registered phone number to verify ownership and reset your 4-digit Boss PIN.',
          style: const TextStyle(fontSize: 12.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isWorker ? 'Got It' : 'Close'),
          ),
          if (!isWorker)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(ctx);
                _openWhatsApp('Hello TMG Support, I need help resetting my 4-digit Boss PIN.');
              },
              icon: const Icon(Icons.chat, size: 17),
              label: const Text('Contact Support on WhatsApp'),
            ),
        ],
      ),
    );
  }

  void _handleLogoTap() {
    _logoTaps++;
    if (_logoTaps >= 5) {
      _logoTaps = 0;
      final pinCtrl = TextEditingController();
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('TMG Super Admin Access'),
          content: TextField(
            controller: pinCtrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Super Admin PIN', border: OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                if (widget.store.loginAsAdmin(pinCtrl.text.trim())) {
                  Navigator.pop(ctx);
                } else {
                  _showError('Invalid Super Admin PIN.');
                }
              },
              child: const Text('Unlock HQ'),
            ),
          ],
        ),
      );
    }
  }

  void _showDemoPickerDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Row(
          children: [
            Icon(Icons.play_circle_filled, color: TmgColors.statusGreen),
            SizedBox(width: 8),
            Expanded(child: Text('Launch Interactive Live Demo')),
          ],
        ),
        content: Text(
          widget.marketConfig.isGlobal ? 'Explore TMG Business Suite with sample international retail data—no registration required. Choose which workspace you want to preview:' : 'Explore TMG Business Suite with sample Kampala retail data—no registration required. Choose which workspace you want to preview:',
          style: TextStyle(fontSize: 12.5, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              widget.store.enterDemoWorkspace(market: widget.marketConfig.market, role: 'WORKER');
            },
            icon: const Icon(Icons.point_of_sale, size: 17),
            label: const Text('Cashier POS Demo'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              widget.store.enterDemoWorkspace(market: widget.marketConfig.market, role: 'BOSS');
            },
            icon: const Icon(Icons.admin_panel_settings, size: 17),
            label: const Text('Boss Dashboard Demo'),
          ),
        ],
      ),
    );
  }

  void _showInstallAppGuideDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Row(
          children: [
            Icon(Icons.install_mobile, color: TmgColors.primaryNavy),
            SizedBox(width: 8),
            Expanded(child: Text('Install TMG Business Suite on Any Device')),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1. Android Phones & Tablets (.apk):', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: TmgColors.primaryNavy)),
            SizedBox(height: 4),
            Text('Tap "Download Android APK" below to open Google Drive, download TMG_Uganda_Enterprise_v1.0.apk, and tap the file to install.', style: TextStyle(fontSize: 12, height: 1.35)),
            SizedBox(height: 10),
            Text('2. Windows Laptops & Desktops (.zip / .exe):', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: TmgColors.primaryNavy)),
            SizedBox(height: 4),
            Text('Tap "Download Windows PC (.zip)" below, extract the downloaded folder on your PC, and run tmg_app.exe — or click the Install icon in Chrome/Edge.', style: TextStyle(fontSize: 12, height: 1.35)),
            SizedBox(height: 10),
            Text('3. iPhone, iPad & Mac:', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: TmgColors.primaryNavy)),
            SizedBox(height: 4),
            Text('Open https://tmgbusinessconsulting.com in Safari or Chrome, tap Share (or browser menu), and choose "Add to Home Screen" / "Install App".', style: TextStyle(fontSize: 12, height: 1.35)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _downloadWindowsZip();
            },
            icon: const Icon(Icons.desktop_windows, size: 17),
            label: const Text('Download Windows PC (.zip)'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _downloadAndroidApk();
            },
            icon: const Icon(Icons.android, size: 18),
            label: const Text('Download Android APK'),
          ),
        ],
      ),
    );
  }
  void _openAuthModal({required int initialMode, String? preselectedPlanKey}) {
    _authMode = initialMode;
    if (preselectedPlanKey != null) {
      _regPlanKey = preselectedPlanKey;
    }
    _pinCtrl.clear();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final fmt = NumberFormat('#,##0', 'en_US');
          final businesses = widget.store.businesses;
          final authCard =Card(
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
child: Padding(
padding: const EdgeInsets.all(18),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
if (widget.store.isLoginLockedOut) ...[
Container(
padding: const EdgeInsets.all(10),
margin: const EdgeInsets.only(bottom: 12),
decoration: BoxDecoration(
color: Colors.red.shade50,
borderRadius: BorderRadius.circular(8),
border: Border.all(color: TmgColors.statusRed),
),
child: Row(
children: [
const Icon(Icons.gpp_bad, color: TmgColors.statusRed),
const SizedBox(width: 8),
Expanded(
child: Text(
'SECURITY LOCKOUT: Too many failed PIN attempts. Try again in ${widget.store.loginLockoutSecondsLeft}s.',
style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12),
),
),
],
),
),
],
Container(
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  decoration: BoxDecoration(
    color: const Color(0xFF0A192F),
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
  ),
  child: Row(
    children: [
      const Icon(Icons.public, color: Color(0xFFD4AF37), size: 17),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          widget.marketConfig.isGlobal
              ? 'Global Region () • Starter  • Business '
              : 'East Africa () • Starter  • Business ',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5),
        ),
      ),
    ],
  ),
),
SegmentedButton(
segments: const [
ButtonSegment(value: 0, icon: Icon(Icons.login), label: Text('Sign In')),
ButtonSegment(value: 1, icon: Icon(Icons.app_registration), label: Text('Register', overflow: TextOverflow.ellipsis)),
],
selected: {_authMode},
onSelectionChanged: (s) => setModalState(() {
_authMode = s.first;
_pinCtrl.clear();
}),
),
const SizedBox(height: 16),
// =====================================================
// TAB 0: PUBLIC ROLE-BASED SIGN IN (BOSS & WORKER ONLY)
// =====================================================
if (_authMode == 0) ...[
const Text('SELECT YOUR ROLE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
const SizedBox(height: 6),
SegmentedButton<String>(
segments: const [
ButtonSegment(value: 'BOSS', icon: Icon(Icons.admin_panel_settings, size: 16), label: Text('Boss')),
ButtonSegment(value: 'WORKER', icon: Icon(Icons.point_of_sale, size: 16), label: Text('Cashier POS')),
],
selected: {_loginRole},
onSelectionChanged: (s) => setModalState(() {
_loginRole = s.first;
_pinCtrl.clear();
}),
),
const SizedBox(height: 14),
if (_loginRole == 'BOSS') ...[
TextField(
controller: _bossPhoneCtrl,
decoration: InputDecoration(
labelText: widget.marketConfig.isGlobal ? 'Registered Boss Phone (+974 / +1...) or Name' : 'Registered Boss Phone (+256...) or Name',
hintText: widget.marketConfig.isGlobal ? 'e.g. +97470454450 or Business Name' : 'e.g. +256772123456',
prefixIcon: Icon(Icons.person),
border: OutlineInputBorder(),
),
),
const SizedBox(height: 10),
TextField(
controller: _pinCtrl,
keyboardType: TextInputType.number,
maxLength: 4,
obscureText: !_showLoginPin,
decoration: InputDecoration(
labelText: 'Secret 4-Digit Boss PIN',
counterText: '',
prefixIcon: const Icon(Icons.lock),
suffixIcon: IconButton(
tooltip: _showLoginPin ? 'Hide PIN' : 'Show PIN',
icon: Icon(_showLoginPin ? Icons.visibility_off : Icons.visibility),
onPressed: () => setModalState(() => _showLoginPin = !_showLoginPin),
),
border: const OutlineInputBorder(),
),
),
Align(
alignment: Alignment.centerRight,
child: TextButton.icon(
onPressed: _showForgotPinDialog,
icon: const Icon(Icons.lock_reset, size: 16),
label: const Text('Forgot Boss PIN?', style: TextStyle(fontSize: 12)),
),
),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.primaryNavy,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 14),
),
onPressed: () {
if (widget.store.isLoginLockedOut) {
_showError('Too many failed attempts. Wait ${widget.store.loginLockoutSecondsLeft}s.');
return;
}
final ok = widget.store.loginAsBoss(
phoneOrName: _bossPhoneCtrl.text,
pin: _pinCtrl.text,
);
if (ok) {
Navigator.of(context).maybePop();
return;
}
if (!ok) {
setModalState(() {});
_showError(
widget.store.isLoginLockedOut
? '5 failed attempts! Login locked for 60 seconds.'
: 'Invalid Boss Phone/Name or PIN (${5 - widget.store.failedLoginAttempts} attempts left).',
);
}
},
icon: const Icon(Icons.dashboard),
label: const Text('SIGN IN TO BOSS DASHBOARD'),
),
] else ...[
Builder(
                              builder: (context) {
                                final cleanQuery = _workerCompanyPhoneCtrl.text.trim().toLowerCase().replaceAll(' ', '');
                                BusinessModel? matchedBiz;
                                if (cleanQuery.length >= 9) {
                                  for (final b in businesses) {
                                    final bPhone = b.phone.toLowerCase().replaceAll(' ', '');
                                    if (bPhone == cleanQuery || bPhone.endsWith(cleanQuery)) {
                                      matchedBiz = b;
                                      break;
                                    }
                                  }
                                }
                                final matchedBranches = matchedBiz?.branches ?? <BranchModel>[];
                                final currentBranch = matchedBranches.isEmpty
                                    ? null
                                    : matchedBranches.firstWhere(
                                        (br) => br.id == _selectedBranchId,
                                        orElse: () => matchedBranches.first,
                                      );

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    TextField(
                                      controller: _workerCompanyPhoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      onChanged: (_) => setModalState(() {}),
                                      decoration: InputDecoration(
                                        labelText: widget.marketConfig.isGlobal ? 'Company Registered Phone (+974 / +1...) *' : 'Company Registered Phone (+256...) *',
                                        hintText: 'Enter employer phone to load branches',
                                        prefixIcon: const Icon(Icons.business),
                                        suffixIcon: IconButton(
                                          tooltip: 'Verify Company',
                                          icon: const Icon(Icons.search),
                                          onPressed: () => setModalState(() {}),
                                        ),
                                        border: const OutlineInputBorder(),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    if (matchedBiz == null)
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.grey.shade300),
                                        ),
                                        child: Text(
                                          cleanQuery.isEmpty
                                              ? 'Privacy Lock: Enter your company\'s registered Uganda phone number (+256...) to unlock branch selection.'
                                              : 'No registered company found for "${_workerCompanyPhoneCtrl.text.trim()}". Check the number with your Boss.',
                                          style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                                        ),
                                      )
                                    else ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        margin: const EdgeInsets.only(bottom: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: TmgColors.statusGreen),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.verified, color: TmgColors.statusGreen, size: 16),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Workspace Found: ${matchedBiz.bossName} (${matchedBranches.length} branch${matchedBranches.length == 1 ? '' : 'es'})',
                                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: TmgColors.statusGreen),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      DropdownButtonFormField<String>(
isExpanded: true,
                                        initialValue: currentBranch!.id,
                                        decoration: InputDecoration(
                                          labelText: 'Assigned Branch',
                                          border: OutlineInputBorder(),
                                        ),
                                        items: matchedBranches
                                            .map((br) => DropdownMenuItem(value: br.id, child: Text(br.name)))
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) setState(() => _selectedBranchId = v);
                                        },
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _pinCtrl,
                                      keyboardType: TextInputType.number,
                                      maxLength: 4,
                                      obscureText: !_showLoginPin,
                                      decoration: InputDecoration(
                                        labelText: 'Assigned Worker 4-Digit PIN',
                                        counterText: '',
                                        prefixIcon: const Icon(Icons.pin),
                                        suffixIcon: IconButton(
                                          tooltip: _showLoginPin ? 'Hide PIN' : 'Show PIN',
                                          icon: Icon(_showLoginPin ? Icons.visibility_off : Icons.visibility),
                                          onPressed: () => setModalState(() => _showLoginPin = !_showLoginPin),
                                        ),
                                        border: const OutlineInputBorder(),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: () => _showForgotPinDialog(isWorker: true),
                                        icon: const Icon(Icons.help_outline, size: 16),
                                        label: const Text('Forgot Worker PIN?', style: TextStyle(fontSize: 12)),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TmgColors.statusGreen,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                      ),
                                      onPressed: () {
                                        if (widget.store.isLoginLockedOut) {
                                          _showError('Too many failed attempts. Wait ${widget.store.loginLockoutSecondsLeft}s.');
                                          return;
                                        }
                                        if (matchedBiz == null || currentBranch == null) {
                                          _showError('Enter your company\'s registered phone number (+256...) first.');
                                          return;
}
final ok = widget.store.loginAsWorker(
businessId: matchedBiz.id,
branchId: currentBranch.id,
pin: _pinCtrl.text,
);
if (!ok) {
setModalState(() {});
_showError(
widget.store.isLoginLockedOut
? '5 failed attempts! Login locked for 60 seconds.'
: 'Wrong Worker PIN for ${currentBranch.name} (${5 - widget.store.failedLoginAttempts} attempts left).',
);
}
},
icon: const Icon(Icons.point_of_sale),
label: const Text('OPEN WORKER POS TERMINAL'),
),
],
);
},
),
],
]
// =====================================================
// TAB 1: SECURE BUSINESS REGISTRATION + TRIAL / PAID CHECKOUT
// =====================================================
else ...[
const Text(
'CREATE YOUR BUSINESS WORKSPACE',
style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
),
const SizedBox(height: 4),
Text(widget.marketConfig.isGlobal ? '1 controlled free trial per account, or pay via PayPal / Card. Data is never deleted.' : '1 controlled free trial per phone & device, or pay now via MTN MoMo. Data is never deleted.',
style: TextStyle(fontSize: 11, color: Colors.black54),
),
const SizedBox(height: 10),
TextField(
controller: _regBossCtrl,
decoration: InputDecoration(
labelText: 'Owner / Boss Full Name *',
hintText: 'Example: Kato Musa',
border: OutlineInputBorder(),
isDense: true,
),
),
const SizedBox(height: 8),
Row(
children: [
Expanded(
flex: 2,
child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [CurrencyPickerDropdown(value: _regCurrencyCode, labelText: 'Select Your Currency *', onChanged: (c) { setModalState(() { _regCurrencyCode = c; _regDialCode = CountryDialService.byCurrency(c).dialCode; }); }), const SizedBox(height: 8), CountryPhoneField(controller: _regPhoneCtrl, marketConfig: widget.marketConfig, externalDialCode: _regDialCode, labelText: 'Phone Number *')])
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _regBossPinCtrl,
keyboardType: TextInputType.number,
maxLength: 4,
obscureText: !_showRegBossPin,
decoration: InputDecoration(
labelText: 'Boss PIN *',
counterText: '',
suffixIcon: IconButton(
icon: Icon(_showRegBossPin ? Icons.visibility_off : Icons.visibility, size: 18),
onPressed: () => setState(() => _showRegBossPin = !_showRegBossPin),
),
border: const OutlineInputBorder(),
isDense: true,
),
),
),
],
),
const SizedBox(height: 8),
DropdownButtonFormField(
isExpanded: true,
initialValue: _regSector,
decoration: InputDecoration(
labelText: 'Business Sector *',
border: OutlineInputBorder(),
isDense: true,
),
items: BusinessType.values
.map((t) => DropdownMenuItem(value: t, child: Text(BusinessTypeConfig.configs[t]!.title)))
.toList(),
onChanged: (v) {
if (v != null) setState(() => _regSector = v);
},
),
const SizedBox(height: 8),
DropdownButtonFormField(
isExpanded: true,
initialValue: _regPlanKey,
decoration: InputDecoration(
labelText: 'Subscription Package *',
border: OutlineInputBorder(),
isDense: true,
),
items: [
DropdownMenuItem(
value: 'FREE',
child: Text(CurrencyService.planPriceForCurrency('free', _regCurrencyCode), overflow: TextOverflow.ellipsis),
),
DropdownMenuItem(
value: 'STARTER',
child: Text(widget.marketConfig.isGlobal ? 'Starter Plan - USD 9/mo' : 'Starter Plan - ${fmt.format(widget.store.starterFeeUGX)} UGX/mo'),
),
DropdownMenuItem(
value: 'GROWTH',
child: Text(widget.marketConfig.isGlobal ? 'Business Plan - USD 19/mo' : 'Business Plan - ${fmt.format(widget.store.growthFeeUGX)} UGX/mo'),
),
DropdownMenuItem(
value: 'ENTERPRISE',
child: Text(widget.marketConfig.isGlobal ? 'Enterprise Plan - USD 49+/mo' : 'Enterprise Plan - ${fmt.format(widget.store.enterpriseFeeUGX)} UGX/mo'),
),
],
onChanged: (v) {
if (v != null) setState(() => _regPlanKey = v);
},
),
const SizedBox(height: 4),
Container(
padding: const EdgeInsets.all(8),
decoration: BoxDecoration(
color: Colors.indigo.shade50,
borderRadius: BorderRadius.circular(8),
),
child: Text(
_featuresForPlanKey(_regPlanKey),
style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TmgColors.primaryNavy),
),
),
const SizedBox(height: 8),
TextField(
controller: _regBranchCtrl,
decoration: InputDecoration(
labelText: 'First Branch / Shop Name *',
hintText: 'Example: Nansana Supermarket',
border: OutlineInputBorder(),
isDense: true,
),
),
const SizedBox(height: 8),
Row(
children: [
Expanded(
child: TextField(
controller: _regOpenCtrl,
decoration: InputDecoration(labelText: 'Open Time', border: OutlineInputBorder(), isDense: true),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _regCloseCtrl,
decoration: InputDecoration(labelText: 'Close Time', border: OutlineInputBorder(), isDense: true),
),
),
],
),
const SizedBox(height: 8),
Row(
children: [
Expanded(
flex: 2,
child: TextField(
controller: _regWorkerNameCtrl,
decoration: InputDecoration(
labelText: 'First Cashier Name *',
hintText: 'Example: Amina',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
controller: _regWorkerPinCtrl,
keyboardType: TextInputType.number,
maxLength: 4,
obscureText: !_showRegWorkerPin,
decoration: InputDecoration(
labelText: 'Cashier PIN *',
counterText: '',
suffixIcon: IconButton(
icon: Icon(_showRegWorkerPin ? Icons.visibility_off : Icons.visibility, size: 18),
onPressed: () => setState(() => _showRegWorkerPin = !_showRegWorkerPin),
),
border: const OutlineInputBorder(),
isDense: true,
),
),
),
],
),
const SizedBox(height: 10),
const Text(
'CHOOSE ACTIVATION METHOD',
style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
),
const SizedBox(height: 6),
SegmentedButton(
segments: [
ButtonSegment(
value: 0,
icon: const Icon(Icons.timer, size: 16),
label: Text(
'Free Trial (${widget.store.computeTrialDaysForPlan(_nameForPlanKey(_regPlanKey))}d)',
style: const TextStyle(fontSize: 11),
),
),
ButtonSegment(
value: 1,
icon: const Icon(Icons.payments, size: 16),
label: Text(
widget.marketConfig.isGlobal ? 'Pay Now (USD ${_feeForPlanKey(_regPlanKey).toStringAsFixed(0)})' : 'Pay Now (${fmt.format(_feeForPlanKey(_regPlanKey))} UGX)',
style: const TextStyle(fontSize: 11),
),
),
],
selected: {_regActivationMode},
onSelectionChanged: (s) => setState(() => _regActivationMode = s.first),
),
if (_regActivationMode == 1) ...[
const SizedBox(height: 8),
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: Colors.amber.shade50,
borderRadius: BorderRadius.circular(8),
border: Border.all(color: TmgColors.accentGold),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Send ${fmt.format(_feeForPlanKey(_regPlanKey))} UGX via MTN Mobile Money to TMG Merchant Code, then enter your Transaction ID below:',
style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
),
const SizedBox(height: 8),
TextField(
controller: _regMomoRefCtrl,
decoration: InputDecoration(
labelText: widget.marketConfig.isGlobal ? 'PayPal / Stripe Transaction Reference *' : 'MTN MoMo Transaction ID *',
hintText: widget.marketConfig.isGlobal ? 'e.g. PAYID-9X421 / ch_3P89...' : 'e.g. MP261117.1425',
border: OutlineInputBorder(),
isDense: true,
),
),
],
),
),
],
const SizedBox(height: 6),
CheckboxListTile(
contentPadding: EdgeInsets.zero,
controlAffinity: ListTileControlAffinity.leading,
dense: true,
value: _agreedToTerms,
onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
title: const Text(
'I agree to TMG Terms, View-Only Trial Lock policy & 30-Day Price Notice.',
style: TextStyle(fontSize: 11),
),
),
const SizedBox(height: 8),
ElevatedButton.icon(
style: ElevatedButton.styleFrom(
backgroundColor: TmgColors.statusGreen,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 14),
),
onPressed: () {
final bossName = _regBossCtrl.text.trim();
final phone = _regPhoneCtrl.text.trim();
final bossPin = _regBossPinCtrl.text.trim();
final branchName = _regBranchCtrl.text.trim();
final workerName = _regWorkerNameCtrl.text.trim();
final workerPin = _regWorkerPinCtrl.text.trim();
if (bossName.isEmpty || branchName.isEmpty || workerName.isEmpty) {
_showError('Please fill Boss Name, First Branch Name, and First Cashier Name.');
return;
}
if (!_isValidUgandaPhone(phone)) {
_showError(widget.marketConfig.isGlobal ? 'Enter a valid international phone number with country code (e.g. +97470454450).' : 'Enter a valid Uganda phone number (e.g. +256772123456).');
return;
}
if (!TmgStore.isStrongPin(bossPin)) {
_showError('Choose a strong 4-digit Boss PIN (do not use 1234, 0000, or repeated digits).');
return;
}
if (!TmgStore.isStrongPin(workerPin)) {
_showError('Choose a strong 4-digit Cashier PIN (do not use 1234, 0000, or repeated digits).');
return;
}
if (bossPin == workerPin) {
_showError('Boss PIN and Cashier PIN must be different for security!');
return;
}
if (_regActivationMode == 1 && _regMomoRefCtrl.text.trim().length < 5) {
_showError(widget.marketConfig.isGlobal ? 'Enter your PayPal or Card payment reference ID to activate.' : 'Enter your valid MTN MoMo Transaction ID to register as a Paid Plan.');
return;
}
if (!_agreedToTerms) {
_showError('Please tick the TMG Terms & 30-Day Price Notice checkbox to continue.');
return;
}
final planTitle = _nameForPlanKey(_regPlanKey);
final planFee = _feeForPlanKey(_regPlanKey);
final trialDays = widget.store.computeTrialDaysForPlan(planTitle);
final isPaidSignup = _regActivationMode == 1;
final momoRefClean = _regMomoRefCtrl.text.trim().toUpperCase();
final err = widget.store.tryRegisterAndLoginBoss(
bossName: bossName,
phone: phone,
bossPin: bossPin,
type: _regSector,
planName: planTitle,
feeUGX: planFee,
branchName: branchName,
openTime: _regOpenCtrl.text.trim().isEmpty ? '08:00' : _regOpenCtrl.text.trim(),
closeTime: _regCloseCtrl.text.trim().isEmpty ? '21:00' : _regCloseCtrl.text.trim(),
workerName: workerName,
workerPin: workerPin,
payNowWithMoMo: isPaidSignup,
momoTransactionRef: momoRefClean,
);
if (err != null) {
_showError(err);
return;
}
showDialog(
context: context,
builder: (ctx) => AlertDialog(
title: Row(
children: [
Icon(
isPaidSignup ? Icons.verified : Icons.check_circle,
color: TmgColors.statusGreen,
),
const SizedBox(width: 8),
Expanded(
child: Text(
isPaidSignup
? 'PAID SUBSCRIPTION SUBMITTED!'
: 'WELCOME TO TMG BUSINESS SUITE!',
style: const TextStyle(fontSize: 16),
),
),
],
),
content: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 460),
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
isPaidSignup
? 'Your $planTitle workspace is unlocked and your MTN MoMo receipt (${fmt.format(planFee)} UGX • Ref: $momoRefClean) has been submitted for verification.'
: 'Your $planTitle workspace is active ($trialDays-Day Controlled Launch Trial — 0 UGX today).',
),
const SizedBox(height: 10),
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: Colors.green.shade50,
borderRadius: BorderRadius.circular(8),
border: Border.all(color: TmgColors.statusGreen),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text('• Boss Login: $phone (PIN: ****)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
Text('• First Cashier ($workerName) PIN: $workerPin — share with cashier only.', style: const TextStyle(fontSize: 12)),
Text(
isPaidSignup
? '• Payment Status: PENDING ADMIN CHECK (turns ACTIVE 30d once verified).'
: '• Monthly Plan Rate: ${fmt.format(planFee)} UGX/mo after $trialDays days.',
style: const TextStyle(fontSize: 12),
),
],
),
),
const SizedBox(height: 8),
Text(
isPaidSignup
? 'You can track your receipt verification status anytime under Dashboard → Chat & Billing.'
: widget.marketConfig.isGlobal ? 'Note: When your trial ends, your data is NEVER deleted — POS locks to View-Only until you pay via PayPal or Card in Chat & Billing.' : 'Note: When your trial ends, your data is NEVER deleted — POS locks to View-Only until you pay via MTN MoMo in Chat & Billing.',
style: const TextStyle(fontSize: 11, color: Colors.black54),
),
],
),
),
actions: [
ElevatedButton(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
onPressed: () => Navigator.pop(ctx),
child: const Text('START USING MY WORKSPACE'),
),
],
),
);
},
icon: const Icon(Icons.rocket_launch),
label: Text(_regActivationMode == 1 ? 'PAY & ACTIVATE PAID WORKSPACE' : 'CREATE ACCOUNT & START TRIAL'),
),
],
],
),
),
);
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: TmgColors.primaryNavy),
                        onPressed: () => Navigator.pop(dialogCtx),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                    const SizedBox(height: 4),
                    authCard,
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroDashboardPreview({required bool isWide}) {
    return Container(
      padding: EdgeInsets.all(isWide ? 22 : 16),
      decoration: BoxDecoration(
        color: const Color(0xFF13263B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TmgColors.accentGold.withValues(alpha: 0.55), width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 9, height: 9, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Container(width: 9, height: 9, decoration: const BoxDecoration(color: Colors.amberAccent, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Container(width: 9, height: 9, decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'TMG DEMO SUPERMARKET • LIVE VIEW',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                child: const Text('● OFFLINE + CLOUD', style: TextStyle(color: Colors.lightGreenAccent, fontSize: 9, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("TODAY'S SALES", style: TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text(widget.marketConfig.isGlobal ? 'USD 24,500' : 'UGX 2,450,000', style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                      SizedBox(height: 2),
                      Text(widget.marketConfig.isGlobal ? '▲ POS + Card Synced' : '▲ POS + MoMo Synced', style: TextStyle(color: Colors.lightGreenAccent, fontSize: 10)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TmgColors.accentGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: TmgColors.accentGold.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('NET PROFIT', style: TextStyle(color: Colors.amberAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text(widget.marketConfig.isGlobal ? 'USD 7,800' : 'UGX 780,000', style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                      SizedBox(height: 2),
                      Text('31.8% Net Margin', style: TextStyle(color: Colors.amberAccent, fontSize: 10)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('LOW STOCK ALERTS', style: TextStyle(color: Colors.orangeAccent, fontSize: 9.5, fontWeight: FontWeight.bold)),
                      SizedBox(height: 2),
                      Text('12 Items Reorder', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.cyan.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('OUTSTANDING DEBTS', style: TextStyle(color: Colors.cyanAccent, fontSize: 9.5, fontWeight: FontWeight.bold)),
                      SizedBox(height: 2),
                      Text(widget.marketConfig.isGlobal ? 'USD 1,200' : 'UGX 1,200,000', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.statusGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: _showDemoPickerDialog,
              icon: const Icon(Icons.play_circle_fill, size: 19),
              label: const Text('OPEN INTERACTIVE DEMO NOW'),
            ),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth >= 920;
    final padH = isWide ? 48.0 : 16.0;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      body: Column(
        children: [
          // ===================================================================
          // LANDING PAGE NAVBAR (TMG LOGO + LINKS + SIGN IN + [START FREE])
          // ===================================================================
          Container(
            color: TmgColors.primaryNavy,
            padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 12, vertical: 10),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _handleLogoTap,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const TmgGlobeEmblem(size: 40, darkBackground: true),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              screenWidth >= 460 ? widget.marketConfig.brandTitle.toUpperCase() : 'TMG',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: isWide ? 16 : 13.5,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.onSwitchMarket != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFDBA74),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      ),
                      onPressed: widget.onSwitchMarket,
                      icon: const Icon(Icons.public, size: 15),
                      label: Text(
                        '${widget.marketConfig.currencyCode} • Switch',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                      ),
                    ),
                  if (isWide) ...[
                    TextButton(
                      onPressed: () => _scrollToSection(_heroKey),
                      child: const Text('Home', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: () => _scrollToSection(_featuresKey),
                      child: const Text('Features', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: () => _scrollToSection(_modulesKey),
                      child: const Text('Modules', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: () => _scrollToSection(_pricingKey),
                      child: const Text('Pricing', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: () => _scrollToSection(_paymentsKey),
                      child: const Text('Payments', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: _showDemoPickerDialog,
                      child: const Text('Demo', style: TextStyle(color: Colors.lightGreenAccent, fontWeight: FontWeight.bold)),
                    ),
                    TextButton(
                      onPressed: () => _scrollToSection(_contactKey),
                      child: const Text('Contact', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      padding: EdgeInsets.symmetric(horizontal: isWide ? 15 : 10, vertical: 10),
                    ),
                    onPressed: () => _openAuthModal(initialMode: 0),
                    child: const Text('Sign In', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.accentGold,
                      foregroundColor: TmgColors.primaryNavy,
                      padding: EdgeInsets.symmetric(horizontal: isWide ? 18 : 11, vertical: 10),
                    ),
                    onPressed: () => _openAuthModal(initialMode: 1),
                    child: const Text('Start Free', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
          // ===================================================================
          // SCROLLABLE SPRINT 1 CORE CONVERSION PAGE
          // ===================================================================
          Expanded(
            child: SingleChildScrollView(
              controller: _pageScrollCtrl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // SECTION 1: FULL HERO SECTION WITH BIG GREEN [VIEW LIVE DEMO]
                  Container(
                    key: _heroKey,
                    color: TmgColors.primaryNavy,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: isWide ? 46 : 26),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 6,
                                    child: _buildHeroLeftColumn(isWide: true),
                                  ),
                                  const SizedBox(width: 36),
                                  Expanded(
                                    flex: 5,
                                    child: _buildHeroDashboardPreview(isWide: true),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildHeroLeftColumn(isWide: false),
                                  const SizedBox(height: 20),
                                  _buildHeroDashboardPreview(isWide: false),
                                ],
                              ),
                      ),
                    ),
                  ),
                  // SECTION 1.4: WHY BUSINESSES CHOOSE TMG (4 TRUST CARDS)
                  Container(
                    color: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'BUILT FOR RELIABILITY & SCALE',
                              style: TextStyle(
                                color: TmgColors.statusGreen,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Why Businesses Choose TMG',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: TmgColors.primaryNavy,
                                fontWeight: FontWeight.w900,
                                fontSize: 25,
                              ),
                            ),
                            const SizedBox(height: 22),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 960
                                    ? 4
                                    : (constraints.maxWidth >= 560 ? 2 : 1);
                                final cardW = cols == 1
                                    ? constraints.maxWidth
                                    : (constraints.maxWidth - (16.0 * (cols - 1))) / cols;
                                final pillars = [
                                  (
                                    Icons.offline_bolt_rounded,
                                    'Works Offline',
                                    'Continue operating even without internet access.',
                                  ),
                                  (
                                    Icons.payments_rounded,
                                    widget.marketConfig.isGlobal ? 'Global Payments Ready' : 'Mobile Money Ready',
                                    widget.marketConfig.isGlobal ? 'Accept PayPal, Visa/Mastercard, and Mobile Money payments instantly.' : 'Accept MTN MoMo and Airtel Money payments instantly.',
                                  ),
                                  (
                                    Icons.layers_rounded,
                                    'Multi-Business Platform',
                                    'Retail, pharmacy, SACCO, rentals, payroll and inventory in one system.',
                                  ),
                                  (
                                    Icons.insights_rounded,
                                    'AI Business Intelligence',
                                    'Discover trends, forecasts and performance insights automatically.',
                                  ),
                                ];
                                return Wrap(
                                  spacing: 16,
                                  runSpacing: 16,
                                  children: pillars
                                      .map(
                                        (p) => SizedBox(
                                          width: cardW,
                                          child: Container(
                                            padding: const EdgeInsets.all(18),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8FAFC),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: Colors.blueGrey.shade100),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.all(10),
                                                  decoration: BoxDecoration(
                                                    color: TmgColors.primaryNavy.withValues(alpha: 0.08),
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  child: Icon(p.$1, color: TmgColors.primaryNavy, size: 22),
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  p.$2,
                                                  style: const TextStyle(
                                                    color: TmgColors.primaryNavy,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  p.$3,
                                                  style: const TextStyle(
                                                    color: Colors.black87,
                                                    fontSize: 12.5,
                                                    height: 1.45,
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
                        ),
                      ),
                    ),
                  ),
                  // SECTION 2: THE 6 PROBLEMS -> ONE PLATFORM
                  Container(
                    color: const Color(0xFFF8FAFC),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'Running a business shouldn\'t require:',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 23),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 12,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final pain in [
                                  'Paper Books',
                                  'Multiple Apps',
                                  'Excel Sheets',
                                  'Manual Reporting',
                                  'Lost Inventory',
                                  'Untracked Debts',
                                ])
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.red.shade200),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.cancel, color: TmgColors.statusRed, size: 17),
                                        const SizedBox(width: 7),
                                        Text(pain, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              decoration: BoxDecoration(
                                color: TmgColors.primaryNavy,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                '✓ TMG replaces everything with one platform.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w900, fontSize: 15),
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13)),
                              onPressed: () => FirstRunOnboardingWizard.show(context, store: widget.store, marketConfig: widget.marketConfig),
                              icon: const Icon(Icons.flash_on, size: 18),
                              label: const Text('Launch 3-Minute Setup Wizard', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 2.5: HOW IT WORKS IN 60 SECONDS (1. SIGN UP -> 2. ADD PRODUCTS -> 3. START SELLING)
                  Container(
                    key: _howItWorksKey,
                    color: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'ZERO COMPLEX SETUP',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'How It Works in 60 Seconds',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 16,
                              runSpacing: 14,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final step in [
                                  ('1', 'Sign Up Free', 'Create your business account in seconds — no credit card needed.', Icons.person_add_alt_1),
                                  ('2', 'Add Products', 'Scan barcodes or enter your stock items and prices quickly.', Icons.qr_code_scanner),
                                  ('3', 'Start Selling', widget.marketConfig.isGlobal ? 'Issue receipts, track PayPal / Card & monitor profit anywhere.' : 'Issue receipts, track MTN MoMo & monitor profit anywhere.', Icons.point_of_sale),
                                ])
                                  Container(
                                    width: isWide ? 350 : double.infinity,
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF5F7FB),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: Colors.blueGrey.shade100),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        CircleAvatar(
                                          radius: 18,
                                          backgroundColor: TmgColors.primaryNavy,
                                          child: Text(step.$1, style: const TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.w900)),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(step.$4, size: 17, color: TmgColors.statusGreen),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      step.$2,
                                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TmgColors.primaryNavy),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 5),
                                              Text(step.$3, style: const TextStyle(fontSize: 12.5, color: Colors.black87, height: 1.35)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 3: 6 CORE FEATURE CARDS
                  Padding(
                    key: _featuresKey,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'ALL-IN-ONE BUSINESS SUITE',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Everything Your Business Needs in One App',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 22),
                            LayoutBuilder(
                              builder: (ctx, box) {
                                final cols = box.maxWidth >= 900 ? 3 : (box.maxWidth >= 560 ? 2 : 1);
                                final cardW = (box.maxWidth - (cols - 1) * 14) / cols;
                                final items = [
                                  ('Retail POS', Icons.point_of_sale, const Color(0xFF0D1B2A), ['Fast sales', 'Barcode scanning', 'Receipts', 'Returns']),
                                  ('Inventory', Icons.inventory_2, const Color(0xFF0B5D3B), ['Stock tracking', 'Low inventory alerts', 'Transfers', 'Expiry alerts']),
                                  ('Customers', Icons.people_alt, const Color(0xFF1D4ED8), ['Customer history', 'Debt tracking', 'Loyalty records', 'Credit limits']),
                                  ('Finance', Icons.account_balance_wallet, const Color(0xFF7C2D12), ['Expenses', 'Profit & Loss', 'Cash Flow', 'Mobile Money']),
                                  ('Payroll', Icons.badge, const Color(0xFF4C1D95), ['Attendance', 'Salary management', 'Payslips', 'Advances']),
                                  ('Analytics', Icons.bar_chart, const Color(0xFF0F766E), ['Live Dashboard', 'Sales Trends', 'Performance Reports', 'AI Insights']),
                                ];
                                return Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: items.map((f) {
                                    return Container(
                                      width: cardW,
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: Colors.blueGrey.shade100),
                                        boxShadow: [
                                          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4)),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(9),
                                                decoration: BoxDecoration(
                                                  color: f.$3.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Icon(f.$2, color: f.$3, size: 22),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  f.$1,
                                                  style: TextStyle(color: f.$3, fontWeight: FontWeight.w900, fontSize: 16),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          for (final bullet in f.$4)
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 5),
                                              child: Row(
                                                children: [
                                                  const Icon(Icons.check_circle, size: 15, color: TmgColors.statusGreen),
                                                  const SizedBox(width: 7),
                                                  Expanded(child: Text(bullet, style: const TextStyle(fontSize: 12.5, color: Colors.black87))),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // SECTION 4: WHO USES TMG? (9 SCROLLING BUSINESS TYPES)
                  Container(
                    key: _modulesKey,
                    color: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 30),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'ONE APP → MULTIPLE INDUSTRIES',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Who Uses TMG?',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 16),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final bizType in [
                                    ('Retail Stores', Icons.storefront),
                                    ('Pharmacies', Icons.local_pharmacy),
                                    ('Supermarkets', Icons.shopping_cart),
                                    ('Hardware Shops', Icons.hardware),
                                    ('Restaurants', Icons.restaurant),
                                    ('SACCOs', Icons.account_balance),
                                    ('Rental Properties', Icons.apartment),
                                    ('Schools', Icons.school),
                                    ('Fuel Stations', Icons.local_gas_station),
                                  ])
                                    Container(
                                      margin: const EdgeInsets.only(right: 12),
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF5F7FB),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: Colors.blueGrey.shade100),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(bizType.$2, color: TmgColors.primaryNavy, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            bizType.$1,
                                            style: const TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 5: SEE TMG IN ACTION (INTERACTIVE 6-TAB GALLERY)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'INTERACTIVE PRODUCT TOUR',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'See TMG in Action',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final tab in [
                                  (0, 'Dashboard'),
                                  (1, 'POS Screen'),
                                  (2, 'Inventory'),
                                  (3, 'Payroll'),
                                  (4, 'Analytics'),
                                  (5, 'Reports'),
                                ])
                                  ChoiceChip(
                                    label: Text(tab.$2, style: TextStyle(fontWeight: FontWeight.bold, color: _galleryTab == tab.$1 ? Colors.white : TmgColors.primaryNavy)),
                                    selected: _galleryTab == tab.$1,
                                    selectedColor: TmgColors.primaryNavy,
                                    onSelected: (_) => setState(() => _galleryTab = tab.$1),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: const Color(0xFF13263B),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: TmgColors.accentGold.withValues(alpha: 0.5)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    [
                                      'OWNER DASHBOARD — Live Sales, True Net Profit & Branch Ranking',
                                      widget.marketConfig.isGlobal ? 'POS TERMINAL — Fast Barcode Scan, Discounts, PayPal / Card & WhatsApp Receipts' : 'POS TERMINAL — Fast Barcode Scan, Discounts, MTN MoMo & WhatsApp Receipts',
                                      'INVENTORY CONTROL — Real-Time Stock Levels, Reorder & Expiry Alerts',
                                      'PAYROLL & ATTENDANCE — Staff Clock-In/Out, Advances & Instant Payslips',
                                      'POWER BI ANALYTICS — Peak Rush Hours, Margin Waterfall & AI Co-Pilot',
                                      'ACCOUNTING REPORTS — Daily Closing, Cash Flow, Debt & Tax Summaries',
                                    ][_galleryTab],
                                    style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w900, fontSize: 15),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    const [
                                      'Track every shilling across all branches in real time. Spot cashier anomalies before they become losses.',
                                      'Ring up customers in seconds even without internet. Print 80mm thermal receipts or share via WhatsApp.',
                                      'Get instant alerts when fast-moving items like Sugar, Soap, or medicines drop below reorder level.',
                                      'Workers clock in from POS; salaries and advances auto-calculate and sync straight into your expense ledger.',
                                      'Ask TMG AI any business question in plain English and get instant insights grounded in your live numbers.',
                                      'Export audit-ready PDF & CSV statements for partners, banks, or URA compliance in one tap.',
                                    ][_galleryTab],
                                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
                                  ),
                                  const SizedBox(height: 16),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                                    onPressed: _showDemoPickerDialog,
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: const Text('Test This Live in Demo Mode', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 6: WHY BUSINESSES CHOOSE TMG (6 ADVANTAGES)
                  Container(
                    color: const Color(0xFFEEF3FA),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'Why Businesses Choose TMG',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final why in [
                                  ('Offline First', Icons.wifi_off),
                                  ('Cloud Backup', Icons.cloud_done),
                                  ('Multi Branch', Icons.hub),
                                  ('Fast Setup', Icons.bolt),
                                  ('Affordable Pricing', Icons.savings),
                                  ('Made For Africa', Icons.public),
                                ])
                                  Container(
                                    width: isWide ? 180 : 155,
                                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: Colors.blueGrey.shade100),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(why.$2, color: TmgColors.statusGreen, size: 26),
                                        const SizedBox(height: 8),
                                        Text(
                                          why.$1,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w800, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),                  // SECTION 7: UNIFIED SIMPLE 4-TIER UGX PRICING
                  Container(
                    key: _pricingKey,
                    color: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 36),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            Text(widget.marketConfig.isGlobal ? 'SIMPLE, TRANSPARENT USD PRICING' : 'SIMPLE, TRANSPARENT UGX PRICING',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Start Free — Upgrade Anytime as You Grow',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 22),
                            LayoutBuilder(
                              builder: (ctx, box) {
                                final cols = box.maxWidth >= 960 ? 4 : (box.maxWidth >= 560 ? 2 : 1);
                                final cardW = (box.maxWidth - (cols - 1) * 14) / cols;
                                final tiers = [
                                  (
                                    'FREE',
                                    CurrencyService.pricingLabel(market: widget.marketConfig, plan: 'free'),
                                    'Forever Free Tier',
                                    ['1 Business', '100 Products', 'Basic Reports', 'Offline POS'],
                                    false,
                                    'Start Free',
                                    () => _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE'),
                                  ),
                                  (
                                    'STARTER',
                                    CurrencyService.pricingLabel(market: widget.marketConfig, plan: 'starter'),
                                    'per month',
                                    ['Unlimited Products', 'Customers & Debt Ledger', 'Suppliers & Expenses', 'WhatsApp Receipts'],
                                    false,
                                    'Choose Starter',
                                    () => _openAuthModal(initialMode: 1, preselectedPlanKey: 'STARTER'),
                                  ),
                                  (
                                    'BUSINESS',
                                    CurrencyService.pricingLabel(market: widget.marketConfig, plan: 'business'),
                                    'per month • MOST POPULAR',
                                    ['Everything in Starter', 'Staff Payroll & Attendance', 'Multi-Branch Control', 'Advanced Power BI Reports'],
                                    true,
                                    'Choose Business',
                                    () => _openAuthModal(initialMode: 1, preselectedPlanKey: 'GROWTH'),
                                  ),
                                  (
                                    'ENTERPRISE',
                                    'Custom',
                                    'Tailored Deployment',
                                    ['Everything Included', 'SACCO & Rental Modules', 'School, Pharmacy & Fuel', 'Dedicated HQ Support'],
                                    false,
                                    'Contact Sales',
                                    () => _showBookDemoOrSalesDialog(isEnterpriseSales: true),
                                  ),
                                ];
                                return Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: tiers.map((t) {
                                    final hi = t.$5;
                                    return Container(
                                      width: cardW,
                                      padding: const EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        color: hi ? TmgColors.primaryNavy : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: hi ? TmgColors.accentGold : Colors.blueGrey.shade200,
                                          width: hi ? 2 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            t.$1,
                                            style: TextStyle(
                                              color: hi ? Colors.amberAccent : TmgColors.primaryNavy,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            t.$2,
                                            style: TextStyle(
                                              color: hi ? Colors.white : TmgColors.primaryNavy,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 24,
                                            ),
                                          ),
                                          Text(
                                            t.$3,
                                            style: TextStyle(color: hi ? Colors.lightGreenAccent : Colors.black54, fontSize: 11.5, fontWeight: FontWeight.w600),
                                          ),
                                          const Divider(height: 22),
                                          for (final b in t.$4)
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 7),
                                              child: Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Icon(Icons.check_circle, size: 16, color: hi ? Colors.lightGreenAccent : TmgColors.statusGreen),
                                                  const SizedBox(width: 7),
                                                  Expanded(
                                                    child: Text(b, style: TextStyle(color: hi ? Colors.white : Colors.black87, fontSize: 12)),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          const SizedBox(height: 12),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: hi ? TmgColors.accentGold : TmgColors.primaryNavy,
                                                foregroundColor: hi ? TmgColors.primaryNavy : Colors.white,
                                                padding: const EdgeInsets.symmetric(vertical: 13),
                                                textStyle: const TextStyle(fontWeight: FontWeight.bold),
                                              ),
                                              onPressed: t.$7,
                                              child: Text(t.$6),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 8: TESTIMONIALS
                  Padding(
                    key: _testimonialsKey,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            Text(
                              widget.marketConfig.isGlobal ? 'PROVEN ACROSS GLOBAL SMEs' : 'PROVEN ACROSS UGANDA & EAST AFRICA',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'What Business Owners Say About TMG',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 20),
                            LayoutBuilder(
                              builder: (ctx, box) {
                                final cols = box.maxWidth >= 860 ? 3 : 1;
                                final cardW = (box.maxWidth - (cols - 1) * 14) / cols;
                                final reviews = [
                                  ('"TMG reduced stock losses dramatically."', 'Retail Shop Owner', 'Kampala'),
                                  ('"Payroll and attendance became easy."', 'Factory Manager', 'Industrial Area'),
                                  ('"Best offline POS we\'ve used."', 'Pharmacy Owner', 'Entebbe Road'),
                                ];
                                return Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: reviews.map((r) {
                                    return Container(
                                      width: cardW,
                                      padding: const EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: Colors.blueGrey.shade100),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Row(
                                            children: [
                                              Icon(Icons.star, color: TmgColors.accentGold, size: 18),
                                              Icon(Icons.star, color: TmgColors.accentGold, size: 18),
                                              Icon(Icons.star, color: TmgColors.accentGold, size: 18),
                                              Icon(Icons.star, color: TmgColors.accentGold, size: 18),
                                              Icon(Icons.star, color: TmgColors.accentGold, size: 18),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            r.$1,
                                            style: const TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 15.5, height: 1.35),
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            '${r.$2} • ${r.$3}',
                                            style: const TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),                  // SECTION 8.2: FREQUENTLY ASKED QUESTIONS (5 REQUIRED FAQS)
                  Container(
                    color: const Color(0xFFF8FAFC),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Column(
                          children: [
                            const Text(
                              'ANSWERS FOR BUSINESS OWNERS',
                              style: TextStyle(color: TmgColors.statusGreen, fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 1),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Frequently Asked Questions',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w900, fontSize: 24),
                            ),
                            const SizedBox(height: 18),
                            for (final faq in [
                              (
                                'How does offline mode work?',
                                'Every sale, stock adjustment, receipt, and payroll entry is saved immediately to encrypted local device storage (Hive). You can sell all day with zero internet and sync automatically when connectivity returns.',
                              ),
                              (
                                'Is my data backed up?',
                                'Yes. In addition to automatic local storage and cloud sync, Boss accounts can create AES-256 encrypted .tmgbackup files with SHA-256 tamper verification under Data Management.',
                              ),
                              (
                                widget.marketConfig.isGlobal ? 'What payment methods are supported?' : 'Can I use Mobile Money?',
                                'Yes. TMG Business Suite supports MTN MoMo and Airtel Money payment tracking on every POS sale and subscription renewal, alongside Cash, Bank Transfer, PayPal, and Card.',
                              ),
                              (
                                'How many branches can I add?',
                                'Start with 1 branch on the Free Plan, scale up to 3 branches on the Starter Plan, or manage unlimited branches with consolidated reporting on the Business Plan.',
                              ),
                              (
                                'Can I migrate from Excel?',
                                'Yes. You can import existing product lists and customer records or export your catalog, sales, payroll, and audit logs to Excel/PDF/JSON anytime.',
                              ),
                            ])
                              Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: Colors.blueGrey.shade100),
                                ),
                                child: ExpansionTile(
                                  tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                                  title: Text(
                                    faq.$1,
                                    style: const TextStyle(color: TmgColors.primaryNavy, fontWeight: FontWeight.w800, fontSize: 14),
                                  ),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        faq.$2,
                                        style: const TextStyle(color: Colors.black87, fontSize: 13, height: 1.45),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 8.5: PAYMENT METHODS TRUST STRIP (MTN MoMo • Airtel Money • Cash • Bank)
                  Container(
                    key: _paymentsKey,
                    color: const Color(0xFFEEF3FA),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 22),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            Text(
                              widget.marketConfig.isGlobal ? 'BUILT FOR GLOBAL & LOCAL PAYMENTS' : 'BUILT FOR UGANDA & EAST AFRICA PAYMENTS',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: TmgColors.primaryNavy, letterSpacing: 0.8),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 12,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                _paymentBadge(widget.marketConfig.isGlobal ? 'PayPal' : 'MTN MoMo', const Color(0xFFFFCC00), Colors.black),
                                _paymentBadge(widget.marketConfig.isGlobal ? 'Stripe / Card' : 'Airtel Money', widget.marketConfig.isGlobal ? const Color(0xFF635BFF) : const Color(0xFFE40000), Colors.white),
                                _paymentBadge('Cash Drawer', TmgColors.statusGreen, Colors.white),
                                _paymentBadge('Bank & Card', TmgColors.primaryNavy, Colors.white),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 9: FINAL CTA SECTION ([Start Free] + [Book Demo])
                  Container(
                    color: const Color(0xFF13263B),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 40),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          children: [
                            const Text(
                              'Ready to Grow Your Business?',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 30),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Start Managing Inventory, Sales, Payroll and Reports Today.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.4),
                            ),
                            const SizedBox(height: 22),
                            Wrap(
                              spacing: 14,
                              runSpacing: 12,
                              alignment: WrapAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.accentGold,
                                    foregroundColor: TmgColors.primaryNavy,
                                    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
                                    textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                                  ),
                                  onPressed: () => _openAuthModal(initialMode: 1),
                                  icon: const Icon(Icons.rocket_launch, size: 19),
                                  label: const Text('Start Free'),
                                ),
            OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(color: Colors.lightGreenAccent, width: 1.5),
                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
                                    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  onPressed: () => _showBookDemoOrSalesDialog(isEnterpriseSales: false),
                                  icon: const Icon(Icons.calendar_month, color: Colors.lightGreenAccent, size: 19),
                                  label: const Text('Book Demo'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // FOOTER WITH CLICKABLE WHATSAPP, EMAIL, CALL & APP LINKS
                  Container(
                    key: _contactKey,
                    color: TmgColors.primaryNavy,
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 30),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 32,
                              runSpacing: 18,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                SizedBox(
                                  width: isWide ? 360 : double.infinity,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TmgBrandLogo(size: 38, variant: TmgBrandVariant.suiteDark, wordmarkFontSize: 15),
                                      SizedBox(height: 6),
                                      Text(
                                        widget.marketConfig.isGlobal ? 'GLOBAL BUSINESS OPERATING SYSTEM' : 'BUSINESS OPERATING SYSTEM FOR EAST AFRICA',
                                        style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('CONTACT & SUPPORT', style: TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.bold, fontSize: 11)),
                                    const SizedBox(height: 4),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: () => _openWhatsApp(),
                                      icon: const Icon(Icons.chat, color: Colors.lightGreenAccent, size: 16),
                                      label: Text('WhatsApp: ${widget.marketConfig.supportPhoneDisplay}', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: _openEmail,
                                      icon: const Icon(Icons.email_outlined, color: Colors.amberAccent, size: 16),
                                      label: const Text('Email: info@tmgbusinessconsulting.com', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: _callPhone,
                                      icon: const Icon(Icons.phone_in_talk, color: Colors.cyanAccent, size: 16),
                                      label: Text('Phone: ${widget.marketConfig.supportPhoneDisplay}', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('APP & LEGAL', style: TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.bold, fontSize: 11)),
                                    const SizedBox(height: 4),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: _downloadAndroidApk,
                                      icon: const Icon(Icons.android, color: Colors.lightGreenAccent, size: 17),
                                      label: const Text('Download Android App (.apk)', style: TextStyle(color: Colors.lightGreenAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: _downloadWindowsZip,
                                      icon: const Icon(Icons.desktop_windows, color: Colors.cyanAccent, size: 17),
                                      label: const Text('Download Windows PC App (.zip)', style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: _showInstallAppGuideDialog,
                                      icon: const Icon(Icons.install_mobile, color: Colors.white70, size: 16),
                                      label: const Text('Download App (Android / iOS / PC)', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: () => _showPolicyDialog(
                                        title: 'Privacy Policy',
                                        body: 'Every TMG workspace is strictly isolated. You retain 100% ownership of your sales, customer, inventory, and payroll records.',
                                      ),
                                      icon: const Icon(Icons.privacy_tip_outlined, color: Colors.white70, size: 16),
                                      label: const Text('Privacy Policy', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                                      onPressed: () => _showPolicyDialog(
                                        title: 'Terms of Service',
                                        body: 'Start free with zero credit card required. Your business records are never deleted when a trial period ends.',
                                      ),
                                      icon: const Icon(Icons.gavel_outlined, color: Colors.white70, size: 16),
                                      label: const Text('Terms', style: TextStyle(color: Colors.white, fontSize: 12)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(color: Colors.white12, height: 24),
                            const Text(
                              '© 2026 TMG Business Consulting • Kampala, Uganda | Doha, Qatar • tmgbusinessconsulting.com',
                              style: TextStyle(color: Colors.white54, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildHeroLeftColumn({required bool isWide}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: TmgColors.accentGold.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: TmgColors.accentGold.withValues(alpha: 0.65)),
          ),
          child: Text(
            widget.marketConfig.isGlobal ? 'GLOBAL BUSINESS OPERATING SYSTEM' : 'BUSINESS OPERATING SYSTEM FOR EAST AFRICA',
            style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 10.5, letterSpacing: 0.6),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.marketConfig.heroHeadline,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: isWide ? 42 : 28,
            height: 1.14,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Sales • Inventory • Payroll • Debt Tracking • Analytics • Multi-Branch • SACCO • Rentals',
          style: TextStyle(color: Colors.white70, fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: isWide ? 26 : 20, vertical: 16),
                textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, letterSpacing: 0.4),
              ),
              onPressed: _showDemoPickerDialog,
              icon: const Icon(Icons.play_circle_filled, size: 22),
              label: const Text('VIEW LIVE DEMO'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.accentGold,
                foregroundColor: TmgColors.primaryNavy,
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 18, vertical: 16),
                textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
              ),
              onPressed: () => _openAuthModal(initialMode: 1),
              icon: const Icon(Icons.rocket_launch, size: 19),
              label: const Text('Start Free'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Trusted by Retailers, Pharmacies, Cafes and SACCOs',
          style: TextStyle(color: Colors.lightGreenAccent, fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final badge in ['1 App', '10+ Business Modules', 'Offline First', 'Works Anywhere'])
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ],
    );
  }
  Widget _paymentBadge(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 12.5)),
    );
  }
}









































































