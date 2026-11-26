import '../../services/security/device_session_service.dart';
import '../platform_v2/domain/platform_v2_models.dart';
import '../platform_v2/services/tmg_platform_v2_service.dart';
import '../ecosystem/tmg_ecosystem_hub_screen.dart';
import '../../widgets/outcome_marketplace_widgets.dart';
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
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
  // STATE - Phase 3
  int _regStep = 0; // 0..3 (4-Step Stripe/Revolut Wizard)
  final bool _isSubmittingAuth = false;
  bool _showSuccessScreen = false;
  String _createdWorkspaceSummary = '';
  String? _inlineAuthError;
  final _regCompanyCtrl = TextEditingController();
  final _regBossPinConfirmCtrl = TextEditingController();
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

  String _nameForPlanKey(String key) {
    switch (key) {
      case 'FREE':
        return 'Free Plan';
      case 'PERSONAL':
        return 'Personal Plan';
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
      case 'PERSONAL':
        return 'Unlimited Documents • 20 AI Generations/mo • PDF & DOCX Export • Personal Vault';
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: Text(isWorker ? 'Reset Forgotten Worker PIN' : 'Reset Forgotten Owner PIN'),
        content: Text(
          isWorker
              ? 'Worker POS PINs are controlled by your Business Owner / Manager. Please ask your Business Owner / Manager to open Executive Dashboard → Branches & Team → "Change PIN / Replace" to assign you a new 4-digit PIN immediately.'
              : 'For security, contact TMG Business Suite HQ on WhatsApp () from your registered phone number to verify ownership and reset your 4-digit Owner PIN.',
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
                _openWhatsApp('Hello TMG Support, I need help resetting my 4-digit Owner PIN.');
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Row(
          children: [
            Icon(Icons.play_circle_filled, color: TmgColors.statusGreen),
            SizedBox(width: 8),
            Expanded(child: Text('Launch Interactive Live Demo')),
          ],
        ),
        content: Text(
          widget.marketConfig.isGlobal ? 'Explore TMG Business Suite with sample international retail data—no registration required. Choose which workspace you want to preview:' : 'Explore TMG Business Suite with sample multi-branch retail data—no registration required. Choose which workspace you want to preview:',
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
            label: const Text('Executive Dashboard Demo'),
          ),
        ],
      ),
    );
  }

  void _showInstallAppGuideDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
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
    _regStep = 0;
    _showSuccessScreen = false;
    _inlineAuthError = null;
    _regCurrencyCode = widget.marketConfig.currencyCode;
    _regDialCode = CountryDialService.detectDefaultCountry(widget.marketConfig).dialCode;
    _regCloseCtrl.text = widget.marketConfig.isGlobal ? '23:00' : '21:00';
    _pinCtrl.clear();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final businesses = widget.store.businesses;
          final stepTitles = ['Owner', 'Business & Currency', 'Plan & Branch', 'Team & Launch'];
          final timezoneLabel =
              _regCurrencyCode == 'UGX' ? 'Africa/Kampala (EAT)' : 'Asia/Qatar (AST)';

          double currentPlanFee(String key) {
            return CurrencyService.planFeeForCurrency(
              key == 'GROWTH' ? 'business' : key.toLowerCase(),
              _regCurrencyCode,
            );
          }

          String formatRegMoney(double amount) =>
              CurrencyService.format(amount, _regCurrencyCode);

          void syncCurrency(String code) {
            setModalState(() {
              _regCurrencyCode = code;
              _regDialCode = CountryDialService.byCurrency(code).dialCode;
              _regCloseCtrl.text = code == 'UGX' ? '21:00' : '23:00';
              _inlineAuthError = null;
            });
          }

          Future<void> saveDraftNow() async {
            await widget.store.saveAuthDraft({
              'bossName': _regBossCtrl.text.trim(),
              'companyName': _regCompanyCtrl.text.trim(),
              'phone': _regPhoneCtrl.text.trim(),
              'currencyCode': _regCurrencyCode,
              'dialCode': _regDialCode,
              'planKey': _regPlanKey,
              'branchName': _regBranchCtrl.text.trim(),
              'step': _regStep,
            });
            if (!ctx.mounted) return;
            ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(
                backgroundColor: TmgColors.primaryNavy,
                content: Text('Registration draft saved offline. Resume anytime.'),
              ),
            );
          }

          final authCard = Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                              style: const TextStyle(
                                color: TmgColors.statusRed,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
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
                            '${_regCurrencyCode == 'UGX' ? 'East Africa' : 'Global Region'} • $_regCurrencyCode ($_regDialCode)',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_inlineAuthError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: TmgColors.statusRed),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: TmgColors.statusRed, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_inlineAuthError!, style: const TextStyle(color: TmgColors.statusRed, fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Text('HOW WILL YOU USE TMG?', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                  const SizedBox(height: 6),
                  SegmentedButton<TmgAccountType>(
                    segments: const [
                      ButtonSegment(value: TmgAccountType.business, icon: Icon(Icons.business, size: 15), label: Text('I AM A BUSINESS', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                      ButtonSegment(value: TmgAccountType.personal, icon: Icon(Icons.person, size: 15), label: Text('I AM AN INDIVIDUAL', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                    ],
                    selected: {TmgPlatformV2Service.instance.pendingAccountType},
                    onSelectionChanged: (s) => setModalState(() {
                      TmgPlatformV2Service.instance.pendingAccountType = s.first;
                      _inlineAuthError = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, icon: Icon(Icons.login, size: 16), label: Text('Sign In')),
                      ButtonSegment(value: 1, icon: Icon(Icons.app_registration, size: 16), label: Text('Register', overflow: TextOverflow.ellipsis)),
                    ],
                    selected: {_authMode},
                    onSelectionChanged: (s) => setModalState(() {
                      _authMode = s.first;
                      _inlineAuthError = null;
                      _showSuccessScreen = false;
                      _pinCtrl.clear();
                    }),
                  ),
                  const SizedBox(height: 16),
                  // TAB 0: SIGN-IN (3 FIELDS, ROLE-REACTIVE)
                  if (_authMode == 0) ...[
                    const Text('SELECT YOUR ROLE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final roleEntry in const [
                          ('BOSS', 'Owner', Icons.admin_panel_settings),
                          ('SUPERVISOR', 'Supervisor', Icons.verified_user),
                          ('WORKER', 'Cashier', Icons.point_of_sale),
                          ('SUPPLIER', 'Supplier', Icons.local_shipping),
                        ])
                          ChoiceChip(
                            avatar: Icon(roleEntry.$3, size: 15, color: _loginRole == roleEntry.$1 ? Colors.white : TmgColors.primaryNavy),
                            label: Text(
                              roleEntry.$2,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _loginRole == roleEntry.$1 ? Colors.white : TmgColors.primaryNavy,
                              ),
                            ),
                            selected: _loginRole == roleEntry.$1,
                            selectedColor: TmgColors.primaryNavy,
                            backgroundColor: Colors.grey.shade100,
                            showCheckmark: false,
                            onSelected: (_) => setModalState(() {
                              _loginRole = roleEntry.$1;
                              _inlineAuthError = null;
                              _pinCtrl.clear();
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_loginRole == 'SUPPLIER')
                      TextField(
                        controller: _bossPhoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Supplier Code (e.g. SUP-001) or Phone *',
                          prefixIcon: Icon(Icons.local_shipping),
                          border: OutlineInputBorder(),
                        ),
                      )
                    else
                      CountryPhoneField(
                        controller: _loginRole == 'BOSS' ? _bossPhoneCtrl : _workerCompanyPhoneCtrl,
                        marketConfig: widget.marketConfig,
                        externalDialCode: _regDialCode,
                        onCountryChanged: (c) => setModalState(() {
                          _regDialCode = c.dialCode;
                          _regCurrencyCode = c.currencyCode;
                        }),
                        labelText: _loginRole == 'BOSS'
                            ? 'Registered Owner Phone ($_regDialCode) or Name *'
                            : 'Company Registered Phone ($_regDialCode) *',
                      ),
                    if (_loginRole == 'WORKER' || _loginRole == 'SUPERVISOR') ...[
                      const SizedBox(height: 10),
                      Builder(
                        builder: (_) {
                          final cleanQuery = _workerCompanyPhoneCtrl.text.trim().toLowerCase().replaceAll(' ', '');
                          BusinessModel? matchedBiz;
                          if (cleanQuery.length >= 6) {
                            for (final b in businesses) {
                              final bPhone = b.phone.toLowerCase().replaceAll(' ', '');
                              if (bPhone == cleanQuery || bPhone.endsWith(cleanQuery)) { matchedBiz = b; break; }
                            }
                          }
                          final branches = matchedBiz?.branches ?? [];
                          if (branches.isEmpty) {
                            return Text('Enter employer phone ($_regDialCode...) to load assigned branches.', style: const TextStyle(fontSize: 11, color: Colors.black54));
                          }
                          final currentBranch = branches.firstWhere((br) => br.id == _selectedBranchId, orElse: () => branches.first);
                          return DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: currentBranch.id,
                            decoration: const InputDecoration(labelText: 'Assigned Branch *', border: OutlineInputBorder(), isDense: true),
                            items: branches.map((br) => DropdownMenuItem(value: br.id, child: Text(br.name))).toList(),
                            onChanged: (v) { if (v != null) setModalState(() => _selectedBranchId = v); },
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pinCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: _loginRole == 'SUPPLIER' ? 6 : 4,
                      obscureText: !_showLoginPin,
                      decoration: InputDecoration(
                        labelText: _loginRole == 'SUPPLIER' ? 'Secret 6-Digit Supplier PIN *' : (_loginRole == 'BOSS' ? 'Secret 4-Digit Owner PIN *' : 'Secret 4-Digit Cashier PIN *'),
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
                        onPressed: () async { if (_loginRole == 'SUPPLIER') { showDialog(context: context, builder: (ctx) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),title: const Text('Reset Forgotten Supplier PIN'), content: const Text('Suppliers cannot self-reset PINs. Contact the Business Owner to issue a new temporary 6-digit PIN from Operations -> Suppliers.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got It'))])); } else { _showForgotPinDialog(isWorker: _loginRole == 'WORKER'); } },
                        icon: const Icon(Icons.lock_reset, size: 16),
                        label: Text(_loginRole == 'SUPPLIER' ? 'Forgot Supplier PIN?' : (_loginRole == 'BOSS' ? 'Forgot Owner PIN?' : 'Forgot Cashier PIN?'), style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: _isSubmittingAuth ? null : () async {
                        setModalState(() => _inlineAuthError = null);
                        if (widget.store.isLoginLockedOut) {
                          setModalState(() => _inlineAuthError = 'Too many failed attempts. Wait ${widget.store.loginLockoutSecondsLeft}s.');
                          return;
                        }
                        if (_loginRole == 'SUPPLIER') {
                          if (_pinCtrl.text.trim().length != 6) {
                            setModalState(() => _inlineAuthError = 'Enter your 6-digit Supplier PIN to continue.');
                            return;
                          }
                          final res = widget.store.loginAsSupplier(phoneOrCode: _bossPhoneCtrl.text.trim(), plainPin: _pinCtrl.text.trim());
                          if (res.success) { Navigator.of(context).maybePop(); return; }
                          setModalState(() => _inlineAuthError = res.error ?? 'Invalid Supplier Code/Phone or 6-digit PIN.');
                          return;
                        }
                        if (_pinCtrl.text.trim().length != 4) {
                          setModalState(() => _inlineAuthError = 'Enter your 4-digit PIN to continue.');
                          return;
                        }
                        if (_loginRole == 'BOSS') {
                          final v2Res = await TmgPlatformV2Service.instance.signInUser(
                            identifier: _bossPhoneCtrl.text,
                            pin: _pinCtrl.text,
                          );
                          if (!mounted) return;
                          if (v2Res.error != null) {
                            setModalState(() => _inlineAuthError = v2Res.error);
                            return;
                          }
                          if (v2Res.user != null) {
                            Navigator.of(context).maybePop();
                            return;
                          }
                          final ok = widget.store.loginAsBoss(phoneOrName: _bossPhoneCtrl.text, pin: _pinCtrl.text);
                          if (ok) {
                            final biz = widget.store.activeBusiness;
                            DeviceSessionService.registerCurrentDevice(businessId: biz.id, actorName: biz.bossName, actorRole: 'BOSS', branchId: 'ALL');
                            TmgPlatformV2Service.instance.bindLegacyBusinessUser(
                              businessId: biz.id,
                              fullName: biz.bossName,
                              phone: biz.phone,
                              planName: biz.planName,
                              currencyCode: biz.currencyCode,
                              countryCode: biz.countryCode,
                            );
                            Navigator.of(context).maybePop();
                            return;
                          }
                          setModalState(() {
                            _inlineAuthError = widget.store.isLoginLockedOut
                                ? '5 failed attempts! Login locked for 15 minutes.'
                                : 'Phone/Email or PIN not found. Try again or Register.';
                          });
                        } else {
                          final cleanQuery = _workerCompanyPhoneCtrl.text.trim().toLowerCase().replaceAll(' ', '');
                          BusinessModel? matchedBiz;
                          for (final b in businesses) {
                            final bPhone = b.phone.toLowerCase().replaceAll(' ', '');
                            if (cleanQuery.length >= 6 && (bPhone == cleanQuery || bPhone.endsWith(cleanQuery))) { matchedBiz = b; break; }
                          }
                          if (matchedBiz == null) {
                            setModalState(() => _inlineAuthError = 'Company phone not found. Check number with your Owner / Manager.');
                            return;
                          }
                          final branchId = _selectedBranchId ?? matchedBiz.branches.first.id;
                          final ok = widget.store.loginAsWorker(businessId: matchedBiz.id, branchId: branchId, pin: _pinCtrl.text);
                          if (ok) { DeviceSessionService.registerCurrentDevice(businessId: matchedBiz.id, actorName: _loginRole, actorRole: _loginRole, branchId: branchId); Navigator.of(context).maybePop(); return; }
                          setModalState(() => _inlineAuthError = 'Invalid Cashier PIN for ${matchedBiz!.bossName}.');
                        }
                      },
                      icon: Icon(_loginRole == 'SUPPLIER' ? Icons.local_shipping : (_loginRole == 'BOSS' ? Icons.dashboard : Icons.point_of_sale)),
                      label: Text(_loginRole == 'SUPPLIER' ? 'SIGN IN TO SUPPLIER PORTAL' : (_loginRole == 'BOSS' ? 'SIGN IN TO EXECUTIVE DASHBOARD' : 'SIGN IN TO CASHIER POS')),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => setModalState(() { _authMode = 1; _regStep = 0; _inlineAuthError = null; }),
                        child: const Text('New here? Create Workspace \u2192', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ]
                  // TAB 1A: PERSONAL ACCOUNT REGISTRATION (RECOMMENDATION #3)
                  else if (_authMode == 1 && TmgPlatformV2Service.instance.pendingAccountType == TmgAccountType.personal) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
                      child: const Text(
                        'Personal Workspace: Create CVs, Contracts, Proposals & AI Documents with PDF/DOCX export (No POS/Inventory clutter).',
                        style: TextStyle(fontSize: 11.5, color: TmgColors.primaryNavy, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _regCompanyCtrl,
                      decoration: const InputDecoration(labelText: 'Full Name *', prefixIcon: Icon(Icons.person), border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _regPhoneCtrl,
                      decoration: const InputDecoration(labelText: 'Phone Number or Email *', prefixIcon: Icon(Icons.contact_mail), border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _regBossPinCtrl,
                      obscureText: true,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Create 4-6 Digit Security PIN *', prefixIcon: Icon(Icons.lock), border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
                      onPressed: () async {
                        final res = await TmgPlatformV2Service.instance.registerPersonalAccount(
                          fullName: _regCompanyCtrl.text,
                          phoneOrEmail: _regPhoneCtrl.text,
                          pin: _regBossPinCtrl.text,
                          countryCode: (widget.marketConfig.isGlobal ? 'US' : 'UG'),
                          currencyCode: _regCurrencyCode,
                        );
                        if (!mounted) return;
                        if (res.error != null) {
                          setModalState(() => _inlineAuthError = res.error);
                        } else {
                          Navigator.of(context).maybePop();
                        }
                      },
                      icon: const Icon(Icons.rocket_launch),
                      label: const Text('CREATE PERSONAL ACCOUNT (FREE)', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ]
                  // SUCCESS SCREEN
                  else if (_showSuccessScreen) ...[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(14), border: Border.all(color: TmgColors.statusGreen, width: 1.5)),
                      child: Column(
                        children: [
                          const Icon(Icons.check_circle, color: TmgColors.statusGreen, size: 48),
                          const SizedBox(height: 10),
                          const Text('Workspace Created!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: TmgColors.primaryNavy)),
                          const SizedBox(height: 6),
                          Text('Welcome, ${_regBossCtrl.text.trim()}!', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(_createdWorkspaceSummary, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Colors.black87, height: 1.45)),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13)),
                            onPressed: () {
                            widget.store.loginAsBoss(phoneOrName: _regPhoneCtrl.text.trim(), pin: _regBossPinCtrl.text.trim());
                            Navigator.of(context).maybePop();
                          },
                            icon: const Icon(Icons.dashboard),
                            label: const Text('GO TO EXECUTIVE DASHBOARD', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                  ]
                  // TAB 1: 4-STEP REGISTER WIZARD
                  else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text('Step ${_regStep + 1} of 4 \u2022 ${stepTitles[_regStep]}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: TmgColors.primaryNavy))),
                        TextButton.icon(onPressed: saveDraftNow, icon: const Icon(Icons.save_outlined, size: 15), label: const Text('Save Draft', style: TextStyle(fontSize: 11.5))),
                      ],
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(value: (_regStep + 1) / 4.0, minHeight: 6, backgroundColor: Colors.grey.shade200, color: TmgColors.statusGreen),
                    ),
                    const SizedBox(height: 14),
                    if (_regStep == 0) ...[
                      TextField(controller: _regBossCtrl, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Owner / Executive Full Name *', hintText: 'Example: Kato Musa', border: OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 10),
                      CountryPhoneField(
                        controller: _regPhoneCtrl,
                        marketConfig: widget.marketConfig,
                        externalDialCode: _regDialCode,
                        onCountryChanged: (c) => setModalState(() {
                          _regDialCode = c.dialCode;
                          _regCurrencyCode = c.currencyCode;
                          _regCloseCtrl.text = _regCurrencyCode == 'UGX' ? '21:00' : '23:00';
                        }),
                        labelText: 'Owner Phone Number *',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: _regBossPinCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: !_showRegBossPin, decoration: InputDecoration(labelText: 'Owner 4-Digit PIN *', counterText: '', suffixIcon: IconButton(icon: Icon(_showRegBossPin ? Icons.visibility_off : Icons.visibility, size: 18), onPressed: () => setModalState(() => _showRegBossPin = !_showRegBossPin)), border: const OutlineInputBorder(), isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: _regBossPinConfirmCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: !_showRegBossPin, decoration: const InputDecoration(labelText: 'Confirm Owner PIN *', counterText: '', border: OutlineInputBorder(), isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
                        onPressed: () {
                          final name = _regBossCtrl.text.trim();
                          final phone = _regPhoneCtrl.text.trim();
                          final pin = _regBossPinCtrl.text.trim();
                          final confirm = _regBossPinConfirmCtrl.text.trim();
                          if (name.length < 3) { setModalState(() => _inlineAuthError = 'Enter Owner Full Name (at least 3 characters).'); return; }
                          final phoneErr = CountryDialService.validatePhone(phone, dialCodeHint: _regDialCode);
                          if (phoneErr != null) { setModalState(() => _inlineAuthError = phoneErr); return; }
                          if (!TmgStore.isStrongPin(pin)) { setModalState(() => _inlineAuthError = 'Choose a strong 4-digit Owner PIN (avoid 1234 or 0000).'); return; }
                          if (confirm.isNotEmpty && pin != confirm) { setModalState(() => _inlineAuthError = 'Owner PIN and Confirm PIN do not match.'); return; }
                          setModalState(() { _inlineAuthError = null; _regStep = 1; });
                        },
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: const Text('Continue \u2192 Step 2'),
                      ),
                      const SizedBox(height: 6),
                      Center(child: TextButton(onPressed: () => setModalState(() { _authMode = 0; _inlineAuthError = null; }), child: const Text('Already have an account? Sign In'))),
                    ],
                    if (_regStep == 1) ...[
                      DropdownButtonFormField<BusinessType>(
                        isExpanded: true,
                        initialValue: _regSector,
                        decoration: const InputDecoration(labelText: 'Business Sector *', border: OutlineInputBorder(), isDense: true),
                        items: BusinessType.values.map((t) => DropdownMenuItem(value: t, child: Text(BusinessTypeConfig.configs[t]!.title))).toList(),
                        onChanged: (v) { if (v != null) setModalState(() => _regSector = v); },
                      ),
                      const SizedBox(height: 10),
                      CurrencyPickerDropdown(value: _regCurrencyCode, labelText: 'Select Your Currency *', onChanged: syncCurrency),
                      const SizedBox(height: 10),
                      TextField(controller: _regCompanyCtrl, decoration: const InputDecoration(labelText: 'Business / Company Name *', hintText: 'Example: Nile Horizon Supermarket', border: OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.indigo.shade200)),
                        child: Text('Selected: ${BusinessTypeConfig.configs[_regSector]!.title} • Currency: $_regCurrencyCode • Phone: $_regDialCode', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: TmgColors.primaryNavy)),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          OutlinedButton.icon(onPressed: () => setModalState(() { _inlineAuthError = null; _regStep = 0; }), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back')),
                          const SizedBox(width: 10),
                          Expanded(child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
                            onPressed: () {
                              if (_regCompanyCtrl.text.trim().isEmpty) { setModalState(() => _inlineAuthError = 'Enter your Business / Company Name.'); return; }
                              setModalState(() { _inlineAuthError = null; _regStep = 2; });
                            },
                            icon: const Icon(Icons.arrow_forward, size: 18),
                            label: const Text('Continue \u2192 Step 3'),
                          )),
                        ],
                      ),
                    ],
                    if (_regStep == 2) ...[
                      const Text('Choose Subscription Package *', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry in [['FREE', 'Free'], ['STARTER', 'Starter'], ['GROWTH', 'Business'], ['ENTERPRISE', 'Enterprise']])
                            ChoiceChip(
                              selected: _regPlanKey == entry[0],
                              label: Text('${entry[1]} (${formatRegMoney(currentPlanFee(entry[0]))}/mo)', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                              onSelected: (_) => setModalState(() { _regPlanKey = entry[0]; if (_regPlanKey == 'FREE') _regActivationMode = 0; }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8)),
                        child: Text(_featuresForPlanKey(_regPlanKey), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TmgColors.primaryNavy)),
                      ),
                      const SizedBox(height: 10),
                      TextField(controller: _regBranchCtrl, decoration: InputDecoration(labelText: 'First ${BusinessTypeConfig.configs[_regSector]!.branchLabel} Name *', border: const OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: TextField(controller: _regOpenCtrl, decoration: const InputDecoration(labelText: 'Open Time', border: OutlineInputBorder(), isDense: true))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: _regCloseCtrl, decoration: const InputDecoration(labelText: 'Close Time', border: OutlineInputBorder(), isDense: true))),
                      ]),
                      const SizedBox(height: 6),
                      Text('Auto-Detected Timezone: $timezoneLabel', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                      const SizedBox(height: 12),
                      Row(children: [
                        OutlinedButton.icon(onPressed: () => setModalState(() { _inlineAuthError = null; _regStep = 1; }), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back')),
                        const SizedBox(width: 10),
                        Expanded(child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
                          onPressed: () {
                            if (_regBranchCtrl.text.trim().isEmpty) { setModalState(() => _inlineAuthError = 'Enter your First Branch Name.'); return; }
                            setModalState(() { _inlineAuthError = null; _regStep = 3; });
                          },
                          icon: const Icon(Icons.arrow_forward, size: 18),
                          label: const Text('Continue \u2192 Step 4'),
                        )),
                      ]),
                    ],
                    if (_regStep == 3) ...[
                      TextField(controller: _regWorkerNameCtrl, decoration: InputDecoration(labelText: 'First ${BusinessTypeConfig.configs[_regSector]!.staffLabel} Name (Optional \u2014 Add Later)', hintText: _regSector == BusinessType.water ? 'Example: Musa (defaults to Collector 1)' : 'Example: Amina (defaults to Cashier 1)', border: const OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 10),
                      TextField(controller: _regWorkerPinCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: !_showRegWorkerPin, decoration: InputDecoration(labelText: 'Cashier 4-Digit PIN *', counterText: '', suffixIcon: IconButton(icon: Icon(_showRegWorkerPin ? Icons.visibility_off : Icons.visibility, size: 18), onPressed: () => setModalState(() => _showRegWorkerPin = !_showRegWorkerPin)), border: const OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 8),
                      const Text('CHOOSE ACTIVATION METHOD', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                      const SizedBox(height: 6),
                      const Text('HOW WILL YOU USE TMG?', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                  const SizedBox(height: 6),
                  SegmentedButton<TmgAccountType>(
                    segments: const [
                      ButtonSegment(value: TmgAccountType.business, icon: Icon(Icons.business, size: 15), label: Text('I AM A BUSINESS', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                      ButtonSegment(value: TmgAccountType.personal, icon: Icon(Icons.person, size: 15), label: Text('I AM AN INDIVIDUAL', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                    ],
                    selected: {TmgPlatformV2Service.instance.pendingAccountType},
                    onSelectionChanged: (s) => setModalState(() {
                      TmgPlatformV2Service.instance.pendingAccountType = s.first;
                      _inlineAuthError = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<int>(
                        segments: [
                          ButtonSegment(value: 0, icon: const Icon(Icons.timer, size: 16), label: Text(CurrencyService.activationLabelForPlan(planKey: _regPlanKey == 'GROWTH' ? 'business' : _regPlanKey.toLowerCase(), currencyCode: _regCurrencyCode, isPaidNow: false), style: const TextStyle(fontSize: 11))),
                          ButtonSegment(value: 1, icon: const Icon(Icons.payments, size: 16), label: Text(CurrencyService.activationLabelForPlan(planKey: _regPlanKey == 'GROWTH' ? 'business' : _regPlanKey.toLowerCase(), currencyCode: _regCurrencyCode, isPaidNow: true), style: const TextStyle(fontSize: 11))),
                        ],
                        selected: {_regActivationMode},
                        onSelectionChanged: (s) => setModalState(() => _regActivationMode = s.first),
                      ),
                      if (_regActivationMode == 1) ...[
                        const SizedBox(height: 8),
                        TextField(controller: _regMomoRefCtrl, decoration: InputDecoration(labelText: _regCurrencyCode == 'UGX' ? 'MTN MoMo / Airtel Money Transaction ID *' : 'PayPal / Stripe Transaction Reference *', border: const OutlineInputBorder(), isDense: true)),
                      ],
                      CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, dense: true, value: _agreedToTerms, onChanged: (v) => setModalState(() => _agreedToTerms = v ?? false), title: const Text('I agree to TMG Terms, View-Only Trial Lock policy & 30-Day Price Notice.', style: TextStyle(fontSize: 11))),
                      Row(children: [
                        OutlinedButton.icon(onPressed: () => setModalState(() { _inlineAuthError = null; _regStep = 2; }), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Back')),
                        const SizedBox(width: 8),
                        Expanded(child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
                          onPressed: () {
                            final bossName = _regBossCtrl.text.trim();
                            final companyName = _regCompanyCtrl.text.trim();
                            final displayBizName = companyName.isNotEmpty ? '$companyName ($bossName)' : bossName;
                            final phone = _regPhoneCtrl.text.trim();
                            final bossPin = _regBossPinCtrl.text.trim();
                            final branchName = _regBranchCtrl.text.trim();
                            final workerName = _regWorkerNameCtrl.text.trim().isEmpty ? 'Cashier 1' : _regWorkerNameCtrl.text.trim();
                            final workerPin = _regWorkerPinCtrl.text.trim();
                            if (!TmgStore.isStrongPin(workerPin)) { setModalState(() => _inlineAuthError = 'Choose a strong 4-digit Cashier PIN (avoid 1234 or 0000).'); return; }
                            if (bossPin == workerPin) { setModalState(() => _inlineAuthError = 'Owner PIN and Cashier PIN must be different.'); return; }
                            if (_regActivationMode == 1 && _regMomoRefCtrl.text.trim().length < 5) { setModalState(() => _inlineAuthError = 'Enter a valid payment reference ID to activate.'); return; }
                            if (!_agreedToTerms) { setModalState(() => _inlineAuthError = 'Tick the TMG Terms & 30-Day Price Notice checkbox to continue.'); return; }
                            final planTitle = _nameForPlanKey(_regPlanKey);
                            final planFee = currentPlanFee(_regPlanKey);
                            final isPaidSignup = _regActivationMode == 1;
                            final momoRefClean = _regMomoRefCtrl.text.trim().toUpperCase();
                            final err = widget.store.tryRegisterAndLoginBoss(
                              bossName: displayBizName,
                              phone: phone,
                              bossPin: bossPin,
                              type: _regSector,
                              planName: planTitle,
                              feeUGX: planFee,
                              currencyCode: _regCurrencyCode,
                              countryCode: CountryDialService.byDialCode(_regDialCode).isoCode,
                              dialCode: _regDialCode,
                              branchName: branchName,
                              openTime: _regOpenCtrl.text.trim().isEmpty ? '08:00' : _regOpenCtrl.text.trim(),
                              closeTime: _regCloseCtrl.text.trim().isEmpty ? '21:00' : _regCloseCtrl.text.trim(),
                              workerName: workerName,
                              workerPin: workerPin,
                              payNowWithMoMo: isPaidSignup,
                              momoTransactionRef: momoRefClean,
                              deferAutoLogin: true,
                            );
                            if (err != null) { setModalState(() => _inlineAuthError = err); return; }
                            widget.store.clearAuthDraft();
                            setModalState(() {
                              _inlineAuthError = null;
                              _showSuccessScreen = true;
                              _createdWorkspaceSummary = 'Your $planTitle workspace is ready.\nBusiness: $displayBizName • Branch: $branchName\nCurrency: $_regCurrencyCode • Phone: $phone';
                            });
                          },
                          icon: const Icon(Icons.rocket_launch, size: 17),
                          label: Text(_regActivationMode == 1 ? 'PAY & ACTIVATE WORKSPACE' : 'CREATE ACCOUNT & START TRIAL', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        )),
                      ]),
                    ],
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
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.accentGold,
        onPressed: () => showHelpMeDecideWizard(context: context, store: widget.store, marketConfig: widget.marketConfig, onOpenTools: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => TmgEcosystemHubScreen(initialSection: 'tools', marketConfig: widget.marketConfig, onBackToGate: () => Navigator.pop(ctx))))),
        icon: const Icon(Icons.explore),
        label: const Text('Help Me Decide', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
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
                  // SECTION 1.1: AFRICA & MIDDLE EAST SECTOR TRUST STRIP
                  Container(
                    color: const Color(0xFF0B1C34),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'BUILT FOR BUSINESSES ACROSS AFRICA & THE MIDDLE EAST',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: TmgColors.accentGold, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 0.9),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 14,
                              runSpacing: 6,
                              children: const [
                                Text('Retailers', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('•', style: TextStyle(color: Colors.white38)),
                                Text('Pharmacies', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('•', style: TextStyle(color: Colors.white38)),
                                Text('Cafes', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('•', style: TextStyle(color: Colors.white38)),
                                Text('Water Companies', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('•', style: TextStyle(color: Colors.white38)),
                                Text('Distributors', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('•', style: TextStyle(color: Colors.white38)),
                                Text('SACCOs', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                                Text('•', style: TextStyle(color: Colors.white38)),
                                Text('Service Businesses', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // SECTION 1.2: 6 OUTCOME CARDS (SELF-SERVICE TOOLS VS PROFESSIONAL SERVICES)
                  Container(
                    color: const Color(0xFFF8FAFC),
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 34),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          children: [
                            const Text(
                              'OUTCOME-DRIVEN BUSINESS LAUNCH MARKETPLACE',
                              style: TextStyle(
                                color: TmgColors.statusGreen,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'What Outcome Do You Want to Achieve?',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: TmgColors.primaryNavy,
                                fontWeight: FontWeight.w900,
                                fontSize: 25,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Pick any business milestone to generate documents yourself or request done-for-you execution.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.black54, fontSize: 13.5),
                            ),
                            const SizedBox(height: 22),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 960
                                    ? 3
                                    : (constraints.maxWidth >= 560 ? 2 : 1);
                                final cardW = cols == 1
                                    ? constraints.maxWidth
                                    : (constraints.maxWidth - (16.0 * (cols - 1))) / cols;
                                return Wrap(
                                  spacing: 16,
                                  runSpacing: 16,
                                  children: kSixOutcomeCards.map((o) {
                                    return SizedBox(
                                      width: cardW,
                                      child: Container(
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: Colors.black12),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                CircleAvatar(
                                                  backgroundColor: TmgColors.primaryNavy.withValues(alpha: 0.08),
                                                  child: Icon(o.icon, color: TmgColors.primaryNavy, size: 20),
                                                ),
                                                Text(o.badge, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: TmgColors.statusGreen)),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Text(o.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: TmgColors.primaryNavy)),
                                            const SizedBox(height: 6),
Text(o.subtitle, style: const TextStyle(fontSize: 12.5, color: Colors.black87, height: 1.4)),
const SizedBox(height: 12),
Align(
alignment: Alignment.centerRight,
child: TextButton.icon(
onPressed: () => showOutcomeActionSheet(
context: context,
outcome: o,
store: widget.store,
marketConfig: widget.marketConfig,
onUseTool: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => TmgEcosystemHubScreen(initialSection: 'tools', marketConfig: widget.marketConfig, onBackToGate: () => Navigator.pop(context)))),
),
icon: const Icon(Icons.arrow_forward, size: 16),
label: const Text('Learn More \u2192', style: TextStyle(fontWeight: FontWeight.w800)),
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
                                ' TMG replaces everything with one platform.',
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
                                'Yes. In addition to automatic local storage and cloud sync, Owner accounts can create AES-256 encrypted .tmgbackup files with SHA-256 tamper verification under Data Management.',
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
                              '\u2192 2026 TMG Business Consulting • Kampala, Uganda | Doha, Qatar • tmgbusinessconsulting.com',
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
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 18, vertical: 16),
                textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, letterSpacing: 0.3),
              ),
              onPressed: _showDemoPickerDialog,
              icon: const Icon(Icons.play_circle_filled, size: 21),
              label: const Text('Live Interactive Demo'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.accentGold,
                foregroundColor: TmgColors.primaryNavy,
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 18, vertical: 16),
                textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
              ),
              onPressed: () => _openAuthModal(initialMode: 1),
              icon: const Icon(Icons.rocket_launch, size: 19),
              label: const Text('Start Free'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
                padding: EdgeInsets.symmetric(horizontal: isWide ? 18 : 14, vertical: 16),
              ),
              onPressed: () => showServiceRequestDialog(
                context: context,
                store: widget.store,
                marketConfig: widget.marketConfig,
              ),
              icon: const Icon(Icons.handshake, size: 19),
              label: const Text('Request Professional Service', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.greenAccent,
                padding: EdgeInsets.symmetric(horizontal: isWide ? 14 : 10, vertical: 16),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => TmgEcosystemHubScreen(initialSection: 'tools', marketConfig: widget.marketConfig, onBackToGate: () => Navigator.pop(context)))),
              icon: const Icon(Icons.auto_awesome, size: 18),
              label: const Text('Use Tools Myself', style: TextStyle(fontWeight: FontWeight.w800)),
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





























































































