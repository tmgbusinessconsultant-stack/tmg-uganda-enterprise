import '../../services/payments/payment_provider.dart';
import 'app_lock_entry_screen.dart';
import 'landing/unified_landing_sections.dart';
import '../../services/security/device_session_service.dart';
import '../platform_v2/domain/platform_v2_models.dart';
import '../platform_v2/services/tmg_platform_v2_service.dart';
import '../ecosystem/tmg_ecosystem_hub_screen.dart';
import '../../widgets/outcome_marketplace_widgets.dart';
import '../../core/utils/country_dial_service.dart';
import '../../widgets/country_phone_field.dart';
import '../../widgets/currency_picker_dropdown.dart';
import '../../core/utils/currency_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/market_config.dart';
import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../models/business_model.dart';
import '../../services/offline/tmg_store.dart';
class TmgAuthGateScreen extends StatefulWidget {
  final TmgStore store;
  final MarketConfig marketConfig;
  final VoidCallback? onSwitchMarket;
  final void Function(String section)? onOpenEcosystemSection;
  const TmgAuthGateScreen({
    super.key,
    required this.store,
    this.marketConfig = MarketConfig.globalConfig,
    this.onSwitchMarket,
    this.onOpenEcosystemSection,
  });

  @override
  State<TmgAuthGateScreen> createState() => _TmgAuthGateScreenState();
}

class _TmgAuthGateScreenState extends State<TmgAuthGateScreen> {
String _displayCurrency = CurrencyService.activeCompanyCurrencyCode;

  @override
  void initState() {
    super.initState();
    if (widget.store.openRegisterOnExitDemo) {
      widget.store.openRegisterOnExitDemo = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE');
        }
      });
    }
  }
  final ScrollController _pageScrollCtrl = ScrollController();
  final GlobalKey _heroKey = GlobalKey();
  final GlobalKey _featuresKey = GlobalKey();
  final GlobalKey _modulesKey = GlobalKey();
  final GlobalKey _pricingKey = GlobalKey();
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
          const SnackBar(content: Text('TMG WhatsApp/Phone copied: +256 762 491 484 | info@tmgbusinessconsulting.com')),
        );
      }
    }
  }

  Uri buildWhatsAppUri(String message) {
    return Uri.https('wa.me', '/${widget.marketConfig.whatsAppDigits}', {'text': message});
  }

  void _showPartnerApplicationDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final countryCtrl = TextEditingController();
    String tier = 'Affiliate (20% Yr 1 + 10% Renewals)';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          title: const Text('TMG Partner Program Application', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: TmgColors.primaryNavy)),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Earn recurring commissions by referring businesses, managing client workspaces, or offering TMG under your brand.',
                    style: TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: tier,
                    decoration: const InputDecoration(labelText: 'Partner Track *', border: OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'Affiliate (20% Yr 1 + 10% Renewals)', child: Text('Affiliate (20% Yr 1 + 10% Renewals)')),
                      DropdownMenuItem(value: 'Reseller (Multi-Client Workspaces)', child: Text('Reseller (Multi-Client Workspaces)')),
                      DropdownMenuItem(value: 'White-Label (Your Brand & Domain)', child: Text('White-Label (Your Brand & Domain)')),
                    ],
                    onChanged: (v) { if (v != null) setD(() => tier = v); },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name / Agency Name *', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: contactCtrl,
                    decoration: const InputDecoration(labelText: 'WhatsApp Number or Email *', border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: countryCtrl,
                    decoration: const InputDecoration(labelText: 'Country / Region', border: OutlineInputBorder(), isDense: true),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty || contactCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(backgroundColor: TmgColors.statusRed, content: Text('Enter your name and WhatsApp/email to apply.')),
                  );
                  return;
                }
                Navigator.pop(ctx);
                _openWhatsApp(
                  'Hello TMG Partner Team, I want to apply for the TMG Partner Program.\n'
                  'Track: $tier\n'
                  'Name/Agency: ${nameCtrl.text.trim()}\n'
                  'Contact: ${contactCtrl.text.trim()}\n'
                  'Region: ${countryCtrl.text.trim()}',
                );
              },
              icon: const Icon(Icons.handshake, size: 16),
              label: const Text('Submit & Connect on WhatsApp'),
            ),
          ],
        ),
      ),
    );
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
                  ? 'Tell us about your organization or chat directly with our Global Enterprise Team:'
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
  String _regPlanKey = 'FREE';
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
  final _regLocationCtrl = TextEditingController();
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
        return '1 Business \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 Up to 100 Products \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 Basic Reports';
      case 'PERSONAL':
        return 'Unlimited Documents \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 20 AI Generations/mo \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 PDF & DOCX Export \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 Personal Vault';
      case 'ENTERPRISE':
        return 'Unlimited Branches \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 SACCO \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 Rentals \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 School/Pharmacy/Kitchen';
      default:
        return 'Multi-Branch (Up to 5) \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 Staff Payroll \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 Advanced Power BI Reports';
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
              ? 'Worker POS PINs are controlled by your Business Owner / Manager. Please ask your Business Owner / Manager to open Executive Dashboard \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u201A\u00C2\u00A0\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u00A2\u00E2\u20AC\u017E\u00C2\u00A2 Branches & Team \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u201A\u00C2\u00A0\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u00A2\u00E2\u20AC\u017E\u00C2\u00A2 "Change PIN / Replace" to assign you a new 4-digit PIN immediately.'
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
          widget.marketConfig.isGlobal ? 'Explore TMG Business Suite with sample international retail data\u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u201A\u00C2\u009Dno registration required. Choose which workspace you want to preview:' : 'Explore TMG Business Suite with sample multi-branch retail data\u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u201A\u00C2\u009Dno registration required. Choose which workspace you want to preview:',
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
            Text('Tap "Download Windows PC (.zip)" below, extract the downloaded folder on your PC, and run tmg_app.exe \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u201A\u00C2\u009D or click the Install icon in Chrome/Edge.', style: TextStyle(fontSize: 12, height: 1.35)),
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
    final cleanKey = (preselectedPlanKey ?? '').trim().toLowerCase();
    final isPersonalPlan = cleanKey.startsWith('personal');
    final mappedPlanId = cleanKey.isEmpty
        ? null
        : (cleanKey == 'personal' ? 'personal_premium' : (cleanKey == 'growth' ? 'business' : cleanKey));
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (routeCtx) => ListenableBuilder(listenable: widget.store, builder: (_, __) { if (widget.store.currentUserRole != null) { WidgetsBinding.instance.addPostFrameCallback((_) { if (Navigator.of(routeCtx).canPop()) Navigator.of(routeCtx).pop(); }); } return TmgAppLockEntryScreen(
          store: widget.store,
          initialMarketConfig: widget.marketConfig,
          initialTab: initialMode,
          initialAccountType: mappedPlanId == null ? null : (isPersonalPlan ? TmgAccountType.personal : TmgAccountType.business),
          initialPlanId: mappedPlanId,
          initialCurrencyCode: _displayCurrency,
        ); }),
      ),
    );
    return;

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
                  'TMG DEMO SUPERMARKET \u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u00A1\u00C3\u201A\u00C2\u00AC\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00A2 LIVE VIEW',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                  child: const Text('\u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u00A2\u00E2\u201A\u00AC\u00C2\u009D\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u008F OFFLINE + CLOUD', overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.lightGreenAccent, fontSize: 9, fontWeight: FontWeight.bold)),
                ),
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
                      Text(widget.marketConfig.isGlobal ? '\u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u201C\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00B2 POS + Card Synced' : '\u00C3\u0192\u00C6\u2019\u00C3\u201A\u00C2\u00A2\u00C3\u0192\u00C2\u00A2\u00C3\u00A2\u00E2\u20AC\u0161\u00C2\u00AC\u00C3\u00A2\u00E2\u201A\u00AC\u00C5\u201C\u00C3\u0192\u00E2\u20AC\u0161\u00C3\u201A\u00C2\u00B2 POS + MoMo Synced', style: TextStyle(color: Colors.lightGreenAccent, fontSize: 10)),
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
    final isWide = MediaQuery.of(context).size.width >= 920;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.accentGold,
        onPressed: () => showHelpMeDecideWizard(
          context: context,
          store: widget.store,
          marketConfig: widget.marketConfig,
          onOpenTools: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (ctx) => TmgEcosystemHubScreen(
                initialSection: 'tools',
                marketConfig: widget.marketConfig,
                onBackToGate: () => Navigator.pop(ctx),
              ),
            ),
          ),
        ),
        icon: const Icon(Icons.explore),
        label: const Text('Help Me Decide', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: Column(
        children: [
          UnifiedTopNavBar(
            displayCurrency: _displayCurrency,
            onCurrencyChanged: (code) {
              setState(() {
                _displayCurrency = code;
                CurrencyService.setActiveCompanyCurrency(code);
              });
            },
            onLogoTap: _handleLogoTap,
            onTapPlatform: () => _scrollToSection(_featuresKey),
            onTapIndustries: () => _scrollToSection(_modulesKey),
            onTapAiTools: () => _openAuthModal(initialMode: 0),
            onTapPricing: () => _scrollToSection(_pricingKey),
            onTapPartners: () => _showPartnerApplicationDialog(context),
            onTapContact: () => _scrollToSection(_contactKey),
            onTapSignIn: () => _openAuthModal(initialMode: 0),
            onTapStartFree: () => _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE'),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _pageScrollCtrl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KeyedSubtree(
                    key: _heroKey,
                    child: UnifiedHeroSection(
                      displayCurrency: _displayCurrency,
                      onStartFreeToday: () => _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE'),
                      onTryLiveDemo: _showDemoPickerDialog,
                      onWatchDemo: () => _showBookDemoOrSalesDialog(isEnterpriseSales: false),
                      previewCard: _buildHeroDashboardPreview(isWide: isWide),
                    ),
                  ),
                  KeyedSubtree(
                    key: _featuresKey,
                    child: UnifiedOverviewModulesSection(
                      onTryLiveDemo: _showDemoPickerDialog,
                      onOpenAiTools: () => _openAuthModal(initialMode: 0),
                      onBecomePartner: () => _showPartnerApplicationDialog(context),
                      onStartFree: () => _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE'),                       onBookDemo: () => _showBookDemoOrSalesDialog(isEnterpriseSales: false),                       onOpenPolicy: (title) => _showPolicyDialog(                         title: title,                         body: '$title \u2014 Every TMG workspace is isolated, encrypted, and 100% owned by your organization. Contact info@tmgbusinessconsulting.com for compliance requests.',                       ),                     ),                   ),                   KeyedSubtree(                     key: _pricingKey,                     child: UnifiedPricingSection(                       displayCurrency: _displayCurrency,                       onSelectPlanKey: (planKey) => _openAuthModal(initialMode: 1, preselectedPlanKey: planKey),                       onContactSales: () => _showBookDemoOrSalesDialog(isEnterpriseSales: true),                     ),                   ),                   Container(                     key: _contactKey,                     color: const Color(0xFF071120),                     padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),                     child: Center(                       child: ConstrainedBox(                         constraints: const BoxConstraints(maxWidth: 1180),                         child: Wrap(                           spacing: 16,                           runSpacing: 8,                           alignment: WrapAlignment.spaceBetween,                           crossAxisAlignment: WrapCrossAlignment.center,                           children: [                             TextButton.icon(                               onPressed: () => _openWhatsApp(),                               icon: const Icon(Icons.chat, color: Colors.lightGreenAccent, size: 16),                               label: Text('WhatsApp: ${widget.marketConfig.supportPhoneDisplay}', style: const TextStyle(color: Colors.white, fontSize: 12)),                             ),                             TextButton.icon(                               onPressed: _callPhone, icon: const Icon(Icons.phone_in_talk, color: Colors.lightGreenAccent, size: 16), label: Text(widget.marketConfig.supportPhoneDisplay, style: const TextStyle(color: Colors.white, fontSize: 12))), TextButton.icon(onPressed: _openEmail,                               icon: const Icon(Icons.email_outlined, color: Colors.amberAccent, size: 16),                               label: const Text('info@tmgbusinessconsulting.com', style: TextStyle(color: Colors.white, fontSize: 12)),                             ),                             TextButton.icon(                               onPressed: _showInstallAppGuideDialog,                               icon: const Icon(Icons.install_mobile, color: Colors.cyanAccent, size: 16),
                              label: const Text('Install App (Android / Windows / iOS)', style: TextStyle(color: Colors.cyanAccent, fontSize: 12, fontWeight: FontWeight.bold)),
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
}


