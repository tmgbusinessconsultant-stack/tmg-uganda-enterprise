import '../ai_center/domain/document_permissions.dart';
import '../platform_v2/presentation/p3_marketplace_growth_tab.dart';
import '../../config/app_release_config.dart';
import '../../services/firebase/cloud_account_sync_service.dart';
import '../developer_auth/developer_auth_gate.dart';
import '../../services/platform_core/international_demo_seeder.dart';
import '../enterprise/role_tailored_workspace_screen.dart';
// ignore_for_file: dead_code
import '../../services/payments/payment_provider.dart';
import 'app_lock_entry_screen.dart';
import 'landing/unified_landing_sections.dart';
import '../../services/security/biometric_auth_service.dart';
import '../../services/security/device_session_service.dart';
import '../../services/firebase/firebase_auth_guard.dart';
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
import 'package:flutter/material.dart';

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
  final TextEditingController _cloudEmailCtrl = TextEditingController();
  final TextEditingController _cloudPassCtrl = TextEditingController();
  bool _showCloudPass = false;
  bool _cloudBusy = false;
  String? _cloudStatusMsg;
  bool _cloudStatusError = false;
  String _displayCurrency = CurrencyService.activeCompanyCurrencyCode;

  @override
  void initState() {
    super.initState();
    CloudAccountSyncService.ensureLoaded().then((_) {
      if (mounted &&
          (CloudAccountSyncService.savedCloudEmail ?? '').isNotEmpty &&
          _cloudEmailCtrl.text.isEmpty) {
        setState(
          () => _cloudEmailCtrl.text = CloudAccountSyncService.savedCloudEmail!,
        );
      }
    });
    BiometricAuthService.ensureLoaded().then((_) {
      if (mounted) {
        setState(() {});
      }
    });
    if (widget.store.openRegisterOnExitDemo) {
      widget.store.openRegisterOnExitDemo = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE');
        }
      });
      return;
    }
    final initialSection = MarketConfig.initialWebSection;
    if (initialSection != null ||
        Uri.base.queryParameters['view'] == 'marketplace') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (initialSection == 'pricing') {
          _scrollToSection(_pricingKey);
        } else if (initialSection == 'contact') {
          _scrollToSection(_contactKey);
        } else if (initialSection == 'marketplace' ||
            Uri.base.queryParameters['view'] == 'marketplace') {
          _openPublicMarketplace();
        } else if (initialSection == 'partners') {
          _showPartnerApplicationDialog(context);
        } else if (initialSection == 'marketplace') {
          _scrollToSection(_modulesKey);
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
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!launched && mounted) {
        Clipboard.setData(const ClipboardData(text: '+256 762 491 484'));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Copied TMG WhatsApp/Phone (+256 762 491 484) to clipboard!',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        Clipboard.setData(const ClipboardData(text: '+256 762 491 484'));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'TMG WhatsApp/Phone copied: +256 762 491 484 | info@tmgbusinessconsulting.com',
            ),
          ),
        );
      }
    }
  }

  Uri buildWhatsAppUri(String message) {
    return Uri.https('wa.me', '/${widget.marketConfig.whatsAppDigits}', {
      'text': message,
    });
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
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text(
            'TMG Partner Program Application',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: TmgColors.primaryNavy,
            ),
          ),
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
                    decoration: const InputDecoration(
                      labelText: 'Partner Track *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Affiliate (20% Yr 1 + 10% Renewals)',
                        child: Text('Affiliate (20% Yr 1 + 10% Renewals)'),
                      ),
                      DropdownMenuItem(
                        value: 'Reseller (Multi-Client Workspaces)',
                        child: Text('Reseller (Multi-Client Workspaces)'),
                      ),
                      DropdownMenuItem(
                        value: 'White-Label (Your Brand & Domain)',
                        child: Text('White-Label (Your Brand & Domain)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setD(() => tier = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name / Agency Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: contactCtrl,
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp Number or Email *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: countryCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Country / Region',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty ||
                    contactCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      backgroundColor: TmgColors.statusRed,
                      content: Text(
                        'Enter your name and WhatsApp/email to apply.',
                      ),
                    ),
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

  void _openWhatsApp([
    String message = 'Hello TMG Business Suite, I would like to book a live demo and get started.',
  ]) {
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
          isEnterpriseSales
              ? 'Contact Enterprise Sales'
              : 'Book a Live 1-on-1 Demo',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: TmgColors.primaryNavy,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEnterpriseSales
                  ? 'Tell us about your organization or chat directly with our Global Enterprise Team:'
                  : 'Enter your details below or connect instantly with a TMG specialist on WhatsApp or Email:',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black87,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: 'Your Name *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: bizCtrl,
              decoration: InputDecoration(
                labelText: 'Business / Organization Name',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            CountryPhoneField(
              controller: phoneCtrl,
              marketConfig: widget.marketConfig,
              labelText: 'Your Phone / WhatsApp *',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Preferred Time or Modules Needed',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final summary = isEnterpriseSales
                    ? 'Hello TMG Enterprise Sales, my name is ${nameCtrl.text.trim()} (${bizCtrl.text.trim()}, ${phoneCtrl.text.trim()}). ${noteCtrl.text.trim()}'
                    : 'Hello TMG Business Suite, I would like to book a live demo. Name: ${nameCtrl.text.trim()}, Business: ${bizCtrl.text.trim()}, Phone: ${phoneCtrl.text.trim()}. ${noteCtrl.text.trim()}';
                Navigator.pop(ctx);
                _openWhatsApp(summary);
              },
              icon: const Icon(Icons.chat, size: 18),
              label: Text(
                'Send & Open WhatsApp (${widget.marketConfig.supportPhoneDisplay})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openEmail();
              },
              icon: const Icon(Icons.email_outlined, size: 17),
              label: const Text(
                'Email: info@tmgbusinessconsulting.com',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openPublicMarketplace() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (mCtx) => Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: Colors.white,
            title: const Text(
              'TMG Global B2B & B2C Marketplace',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.amberAccent,
                  ),
                  onPressed: () {
                    Navigator.pop(mCtx);
                    _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE');
                  },
                  icon: const Icon(Icons.add_business_rounded, size: 17),
                  label: const Text(
                    'Start Selling Free',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          body: P3MarketplaceGrowthTab(
            store: widget.store,
            user: TmgUserContext.fromStore(widget.store),
            market: widget.marketConfig,
            isPublicBuyerMode: true,
            initialQuery: Uri.base.queryParameters['q'],
            initialCity: Uri.base.queryParameters['city'],
            onDocumentCloned: () {},
            onStartSellingTap: () {
              Navigator.pop(mCtx);
              _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE');
            },
          ),
        ),
      ),
    );
  }

  void _downloadWindowsInstaller() {
    _launchExternalUri(Uri.parse(AppReleaseConfig.windowsSetupUrl));
  }


  void _downloadAndroidApk() {
    _launchExternalUri(Uri.parse(AppReleaseConfig.androidApkUrl));
  }

  void _openEmail() {
    _launchExternalUri(
      Uri(scheme: 'mailto', path: 'info@tmgbusinessconsulting.com'),
    );
  }

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    }
  }

  void _showEnterprisePolicySheet(String section) {
    final supportPhone = widget.marketConfig.supportPhoneDisplay;
    final (String title, String body) = switch (section) {
      'Privacy Policy' => (
        "Privacy Policy - Your Data Belongs 100% to You",
        "1. Data Ownership: Every product, receipt, customer record, financial ledger, and document you create in TMG Enterprise belongs exclusively to your business or personal account.\n\n2. Offline-First & Encrypted Cloud Sync: Your records are stored locally on your device for instant offline speed and synced over TLS encryption to isolated tenant collections in Cloud Firestore.\n\n3. Zero Data Selling: TMG never sells, rents, or shares your business sales, customer lists, or personal wallet data with third-party advertisers.\n\n4. Export & Deletion Rights: You can export your full catalog, receipts, and reports to CSV/Excel/PDF anytime or request full account deletion via info@tmgbusinessconsulting.com.",
      ),
      'Terms' => (
        "Terms of Service - Platform Usage Agreement",
        "1. Authorized Workspaces: Business Owners, Personal Users, Suppliers, and Service Partners agree to register accurate account details and safeguard staff PINs and device sessions.\n\n2. Multi-Role Accountability: Owners control branch permissions, approvals, and device revocation. Staff actions are logged in the immutable audit trail.\n\n3. Tax & Regulatory Compliance: TMG provides configurable VAT/tax calculators, receipt numbering, and financial exports; each organization remains responsible for filing local statutory returns.\n\n4. Service Uptime: Core POS, Inventory, and Personal Wallet features operate 100% offline even during internet outages and sync automatically once reconnected.",
      ),
      'Refund Policy' => (
        "Refund & Cancellation Policy - Transparent & Risk-Free",
        "1. 30-Day Free Trial: Every new Business workspace starts with a 30-day free trial before any subscription charge applies, and Personal Free remains \$0 forever.\n\n2. Cancel Anytime: You may downgrade or cancel your monthly or annual plan at any time with zero cancellation penalties. Your workspace retains read/export access to your historical records.\n\n3. 14-Day Refund Guarantee: If you are billed in error or unsatisfied within 14 days of a new paid subscription upgrade, contact info@tmgbusinessconsulting.com with your receipt ID for a full refund to your original payment method (Card, PayPal, or Mobile Money).",
      ),
      'Security Center' => (
        "TMG Security Center - Enterprise Protection Architecture",
        "1. Strict Tenant Isolation: Server-verified ownership rules ensure one business or personal account can never view or modify another tenant's records.\n\n2. Salted PINs & Hardware Biometrics: Staff and Owner PINs are protected with salted SHA-256 hashing and 5-attempt lockout protection, paired with OS-level Fingerprint & Face ID quick-unlock.\n\n3. Live Device & Location Monitoring: Every signed-in phone, desktop, or browser records its platform, region, and timezone in Active Devices & Security Center so Owners can revoke lost devices in 1 tap.\n\n4. Report a Security Issue: Contact info@tmgbusinessconsulting.com for priority security assistance.",
      ),
      _ => (
        "Contact Us - Global & Regional Support Desk",
        "Need onboarding help, custom enterprise deployment, or billing support? Reach our team directly:\n\n- Official Email: info@tmgbusinessconsulting.com\n- Phone & WhatsApp Support: $supportPhone\n- Regional Coverage: Middle East (Doha / GCC), East Africa (Kampala / EAC) & Global Remote Onboarding\n- Support Hours: Monday - Saturday, 08:00 - 20:00 (GMT+3)",
      ),
    };
    _showPolicyDialog(title: title, body: body);
  }

  void _showPolicyDialog({required String title, required String body}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Text(
          body,
          style: const TextStyle(fontSize: 12.5, height: 1.45),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
            ),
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
  String? _selectedWorkerId;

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
  late String _regDialCode = CountryDialService.detectDefaultCountry(
    widget.marketConfig,
  ).dialCode;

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
        return '1 Business \u2022 Up to 100 Products \u2022 Basic Reports';
      case 'PERSONAL':
        return 'Unlimited Documents \u2022 20 AI Generations/mo \u2022 PDF & DOCX Export \u2022 Personal Vault';
      case 'ENTERPRISE':
        return 'Unlimited Branches \u2022 SACCO \u2022 Rentals \u2022 School/Pharmacy/Kitchen';
      default:
        return 'Multi-Branch (Up to 5) \u2022 Staff Payroll \u2022 Advanced Power BI Reports';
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
        title: Text(
          isWorker ? 'Reset Forgotten Worker PIN' : 'Reset Forgotten Owner PIN',
        ),
        content: Text(
          isWorker
              ? 'Worker POS PINs are controlled by your Business Owner / Manager. Please ask your Business Owner / Manager to open Executive Dashboard \u2192 Branches & Team \u2192 "Change PIN / Replace" to assign you a new 4-digit PIN immediately.'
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
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _openWhatsApp(
                  'Hello TMG Support, I need help resetting my 4-digit Owner PIN.',
                );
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
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('TMG Super Admin Access'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Super Admin PIN',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    final hqCtrl = TextEditingController();
                    final newPinCtrl = TextEditingController();
                    showDialog<void>(
                      context: context,
                      builder: (rCtx) => AlertDialog(
                        title: const Text('Set / Reset Super Admin PIN'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: hqCtrl,
                              decoration: const InputDecoration(
                                labelText: 'HQ Master Recovery Code',
                                hintText: 'Enter HQ Master Recovery Code',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: newPinCtrl,
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              decoration: const InputDecoration(
                                labelText: 'New Super Admin PIN (4-6 digits)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(rCtx),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              final ok = widget.store.recoverAdminPinWithHqCode(
                                recoveryCode: hqCtrl.text,
                                newPin: newPinCtrl.text,
                              );
                              if (ok &&
                                  widget.store.loginAsAdmin(
                                    newPinCtrl.text.trim(),
                                  )) {
                                Navigator.pop(rCtx);
                              } else {
                                _showError(
                                  'Invalid HQ Recovery Code or PIN (must be 4-6 digits).',
                                );
                              }
                            },
                            child: const Text('Save & Unlock HQ'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.lock_reset, size: 16),
                  label: const Text(
                    'Set / Reset Admin PIN',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (widget.store.loginAsAdmin(pinCtrl.text.trim())) {
                  Navigator.pop(ctx);
                } else {
                  _showError(
                    'Invalid Super Admin PIN. Tap "Set / Reset Admin PIN" if not configured yet.',
                  );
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
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Explore the unified TMG Enterprise Business OS (v${AppReleaseConfig.installedVersion}) \u2014 built for Retail, Pharmacy, Restaurant, Construction, Chemical/Process, Logistics, Manufacturing, Education, Professional Services, Distribution, NGO & Government:',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '\u2022 Frontline POS & Barcode Checkout (Physical Stock + Services)',
              style: TextStyle(fontSize: 11.5),
            ),
            const Text(
              '\u2022 Double-Entry General Ledger, P&L, Balance Sheet & Financial Ratios',
              style: TextStyle(fontSize: 11.5),
            ),
            const Text(
              '\u2022 Procurement GRN 3-Way Match, HR Geofenced Attendance & Fixed Assets',
              style: TextStyle(fontSize: 11.5),
            ),
            const Text(
              '\u2022 Executive 360\u00B0 CEO Command, 12-Role RBAC, Legal Hold & Paymob/Flutterwave/WhatsApp',
              style: TextStyle(fontSize: 11.5),
            ),
            const SizedBox(height: 10),
            const Text(
              'Choose which role workspace to preview immediately (no registration required):',
              style: TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.store.enterDemoWorkspace(
                      market: widget.marketConfig.market,
                      role: 'WORKER',
                    );
                    InternationalDemoSeeder.ensureSeeded(
                      businessId: widget.store.activeBusiness.id,
                      businessName: widget.store.activeBusiness.businessName,
                      currencyCode: widget.store.currencyCode,
                    );
                  },
                  icon: const Icon(Icons.point_of_sale, size: 17),
                  label: const Text('Cashier POS Terminal'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    InternationalDemoSeeder.ensureSeeded(
                      businessId: widget.store.activeBusiness.id,
                      businessName: widget.store.activeBusiness.businessName,
                      currencyCode: widget.store.currencyCode,
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RoleTailoredWorkspaceScreen(
                          businessId: widget.store.activeBusiness.id,
                          actorName: 'Demo Financial Controller',
                          roleCode: 'ACCOUNTING_MANAGER',
                          currencyCode: widget.store.currencyCode,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.account_balance, size: 17),
                  label: const Text('Accountant GL Workspace'),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.store.enterDemoWorkspace(
                      market: widget.marketConfig.market,
                      role: 'BOSS',
                    );
                    InternationalDemoSeeder.ensureSeeded(
                      businessId: widget.store.activeBusiness.id,
                      businessName: widget.store.activeBusiness.businessName,
                      currencyCode: widget.store.currencyCode,
                    );
                  },
                  icon: const Icon(Icons.dashboard_customize, size: 17),
                  label: const Text('CEO & 12-Industry Command'),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
              ],
            ),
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
            Text(
              '1. Android Phones & Tablets (.apk):',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 13,
                color: TmgColors.primaryNavy,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Tap "Download Android APK" below to download the latest TMG-Business-Suite-Android.apk installer directly, then tap the file to install.',
              style: TextStyle(fontSize: 12, height: 1.35),
            ),
            SizedBox(height: 10),
            Text(
              '2. Windows Laptops & Desktops (.zip / .exe):',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 13,
                color: TmgColors.primaryNavy,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Tap "Download Windows Installer (.exe)" below and run TMG-Enterprise-Windows-Setup.exe (or use the Portable ZIP archive for manual extraction) \u2014 or click the Install icon in Chrome/Edge.',
              style: TextStyle(fontSize: 12, height: 1.35),
            ),
            SizedBox(height: 10),
            Text(
              '3. iPhone, iPad & Mac:',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 13,
                color: TmgColors.primaryNavy,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Open https://tmgbusinessconsulting.com in Safari or Chrome, tap Share (or browser menu), and choose "Add to Home Screen" / "Install App".',
              style: TextStyle(fontSize: 12, height: 1.35),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (kIsWeb ||
              (defaultTargetPlatform != TargetPlatform.android &&
                  defaultTargetPlatform != TargetPlatform.iOS)) ...[
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _downloadWindowsInstaller();
              },
              icon: const Icon(Icons.desktop_windows, size: 17),
              label: const Text('Download Windows Installer (.exe)'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _downloadAndroidApk();
              },
              icon: const Icon(Icons.android, size: 18),
              label: const Text('Download Android APK'),
            ),
          ],
        ],
      ),
    );
  }

  void _openAuthModal({required int initialMode, String? preselectedPlanKey}) {
    final cleanKey = (preselectedPlanKey ?? '').trim().toLowerCase();
    final isPersonalPlan = cleanKey.startsWith('personal');
    final mappedPlanId = cleanKey.isEmpty
        ? null
        : (cleanKey == 'personal'
              ? 'personal_premium'
              : (cleanKey == 'growth' ? 'business' : cleanKey));
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (routeCtx) => ListenableBuilder(
          listenable: widget.store,
          builder: (_, _) {
            if (widget.store.currentUserRole != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (Navigator.of(routeCtx).canPop()) {
                  Navigator.of(routeCtx).pop();
                }
              });
            }
            return TmgAppLockEntryScreen(
              store: widget.store,
              initialMarketConfig: widget.marketConfig,
              initialTab: initialMode,
              initialAccountType: mappedPlanId == null
                  ? null
                  : (isPersonalPlan
                        ? TmgAccountType.personal
                        : TmgAccountType.business),
              initialPlanId: mappedPlanId,
              initialCurrencyCode: _displayCurrency,
            );
          },
        ),
      ),
    );
    return;
    _authMode = initialMode;
    if (preselectedPlanKey != null) {
      _regPlanKey = preselectedPlanKey;
    }
    _regStep = 0;
    _showSuccessScreen = false;
    _inlineAuthError = null;
    _regCurrencyCode = widget.marketConfig.currencyCode;
    _regDialCode = CountryDialService.detectDefaultCountry(widget.marketConfig)
        .dialCode;
    _regCloseCtrl.text = widget.marketConfig.isGlobal ? '23:00' : '21:00';
    _pinCtrl.clear();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final businesses = widget.store.businesses;
          final stepTitles = [
            'Owner',
            'Business & Currency',
            'Plan & Branch',
            'Team & Launch',
          ];
          final timezoneLabel = ' ()';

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
              _regCloseCtrl.text = '22:00';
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
                content: Text(
                  'Registration draft saved offline. Resume anytime.',
                ),
              ),
            );
          }

          final authCard = Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A192F),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFD4AF37),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.public,
                          color: Color(0xFFD4AF37),
                          size: 17,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ' \u2022  ()',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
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
                          const Icon(
                            Icons.error_outline,
                            color: TmgColors.statusRed,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _inlineAuthError!,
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
                  const Text(
                    'HOW WILL YOU USE TMG?',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_authMode == 1) ...[
                    SegmentedButton<TmgAccountType>(
                      segments: const [
                        ButtonSegment(
                          value: TmgAccountType.business,
                          icon: Icon(Icons.business, size: 15),
                          label: Text(
                            'BUSINESS',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        ButtonSegment(
                          value: TmgAccountType.personal,
                          icon: Icon(Icons.person, size: 15),
                          label: Text(
                            'PERSONAL',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      selected: {
                        TmgPlatformV2Service.instance.pendingAccountType,
                      },
                      onSelectionChanged: (s) => setModalState(() {
                        TmgPlatformV2Service.instance.pendingAccountType =
                            s.first;
                        _inlineAuthError = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.login, size: 16),
                        label: Text(
                          'Sign In',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.app_registration, size: 16),
                        label: Text(
                          'Register',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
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
                    if (BiometricAuthService.savedProfile != null)
                      FutureBuilder<bool>(
                        future:
                            BiometricAuthService.isBiometricHardwareAvailable(),
                        builder: (context, bioSnap) {
                          if (bioSnap.data != true) {
                            return const SizedBox.shrink();
                          }
                          final saved = BiometricAuthService.savedProfile!;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: TmgColors.statusGreen.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const CircleAvatar(
                                  radius: 18,
                                  backgroundColor: TmgColors.statusGreen,
                                  child: Icon(
                                    Icons.fingerprint,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${saved.displayName} (${saved.role})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const Text(
                                        'Saved after last successful login - Tap Fingerprint / Face ID',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                  ),
                                  onPressed: () async {
                                    final ok =
                                        await BiometricAuthService.authenticateUser(
                                          reason:
                                              'Unlock ${saved.displayName} workspace',
                                        );
                                    if (!ok || !context.mounted) return;
                                    setModalState(() {
                                      _loginRole = saved.role;
                                      if (saved.role == 'WORKER' ||
                                          saved.role == 'SUPERVISOR') {
                                        _workerCompanyPhoneCtrl.text =
                                            saved.companyPhone;
                                        if (saved.branchId.isNotEmpty) {
                                          _selectedBranchId = saved.branchId;
                                        }
                                        if (saved.workerId.isNotEmpty) {
                                          _selectedWorkerId = saved.workerId;
                                        }
                                      } else {
                                        _bossPhoneCtrl.text = saved.identifier;
                                      }
                                      _pinCtrl.text = saved.pin;
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: TmgColors.statusGreen,
                                        content: Text(
                                          'Biometric verified! Tap Sign In button below to enter workspace.',
                                        ),
                                      ),
                                    );
                                  },
                                  child: const Text('Unlock'),
                                ),

                                IconButton(
                                  tooltip: 'Forget saved biometric profile',
                                  icon: const Icon(
                                    Icons.close,
                                    size: 16,
                                    color: Colors.black45,
                                  ),
                                  onPressed: () async {
                                    await BiometricAuthService.clearProfile();
                                    setModalState(() {});
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    const Text(
                      'SELECT YOUR ROLE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            [
                                  for (final roleEntry in const [
                                    (
                                      'BOSS',
                                      'Owner',
                                      Icons.admin_panel_settings,
                                    ),
                                    ('PERSONAL', 'Personal', Icons.person),
                                    (
                                      'SUPERVISOR',
                                      'Supervisor',
                                      Icons.verified_user,
                                    ),
                                    ('WORKER', 'Cashier', Icons.point_of_sale),
                                    (
                                      'SUPPLIER',
                                      'Supplier',
                                      Icons.local_shipping,
                                    ),
                                  ])
                                    ChoiceChip(
                                      avatar: Icon(
                                        roleEntry.$3,
                                        size: 15,
                                        color: _loginRole == roleEntry.$1
                                            ? Colors.white
                                            : TmgColors.primaryNavy,
                                      ),
                                      label: Text(
                                        roleEntry.$2,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _loginRole == roleEntry.$1
                                              ? Colors.white
                                              : TmgColors.primaryNavy,
                                        ),
                                      ),
                                      selected: _loginRole == roleEntry.$1,
                                      selectedColor: TmgColors.primaryNavy,
                                      backgroundColor: Colors.grey.shade100,
                                      showCheckmark: false,
                                      onSelected: (_) => setModalState(() {
                                        _loginRole = roleEntry.$1;
                                        _inlineAuthError = null;
                                        _selectedWorkerId = null;
                                        _pinCtrl.clear();
                                      }),
                                    ),
                                ]
                                .map(
                                  (w) => Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: w,
                                  ),
                                )
                                .toList(),
                      ),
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
                        controller:
                            (_loginRole == 'BOSS' || _loginRole == 'PERSONAL')
                            ? _bossPhoneCtrl
                            : _workerCompanyPhoneCtrl,
                        marketConfig: widget.marketConfig,
                        externalDialCode: _regDialCode,
                        onCountryChanged: (c) => setModalState(() {
                          _regDialCode = c.dialCode;
                          _regCurrencyCode = c.currencyCode;
                        }),
                        labelText: _loginRole == 'PERSONAL'
                            ? 'Registered Personal Phone ($_regDialCode) or Full Name *'
                            : (_loginRole == 'BOSS'
                                  ? 'Registered Owner Phone ($_regDialCode) or Name *'
                                  : 'Company Registered Phone ($_regDialCode) *'),
                      ),
                    if (_loginRole == 'WORKER' ||
                        _loginRole == 'SUPERVISOR') ...[
                      const SizedBox(height: 10),
                      Builder(
                        builder: (_) {
                          final cleanQuery = _workerCompanyPhoneCtrl.text
                              .trim()
                              .toLowerCase()
                              .replaceAll(' ', '');
                          BusinessModel? matchedBiz;
                          if (cleanQuery.length >= 6) {
                            for (final b in businesses) {
                              final bPhone = b.phone.toLowerCase().replaceAll(
                                ' ',
                                '',
                              );
                              if (bPhone == cleanQuery ||
                                  bPhone.endsWith(cleanQuery)) {
                                matchedBiz = b;
                                break;
                              }
                            }
                          }
                          final branches = matchedBiz?.branches ?? [];
                          if (branches.isEmpty) {
                            return Text(
                              'Enter employer phone ($_regDialCode...) to load assigned branches.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            );
                          }
                          final currentBranch = branches.firstWhere(
                            (br) => br.id == _selectedBranchId,
                            orElse: () => branches.first,
                          );
                          return DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: currentBranch.id,
                            decoration: const InputDecoration(
                              labelText: 'Assigned Branch *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: branches
                                .map(
                                  (br) => DropdownMenuItem(
                                    value: br.id,
                                    child: Text(br.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() {
                                  _selectedBranchId = v;
                                  _selectedWorkerId = null;
                                });
                              }
                            },
                          );
                        },
                      ),
                      Builder(
                        builder: (_) {
                          final cleanQuery = _workerCompanyPhoneCtrl.text
                              .trim()
                              .toLowerCase()
                              .replaceAll(' ', '');
                          BusinessModel? matchedBiz;
                          if (cleanQuery.length >= 6) {
                            for (final b in businesses) {
                              final bPhone = b.phone.toLowerCase().replaceAll(
                                ' ',
                                '',
                              );
                              if (bPhone == cleanQuery ||
                                  bPhone.endsWith(cleanQuery)) {
                                matchedBiz = b;
                                break;
                              }
                            }
                          }
                          final branches =
                              matchedBiz?.branches ?? const <BranchModel>[];
                          if (branches.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          final branch = branches.firstWhere(
                            (item) => item.id == _selectedBranchId,
                            orElse: () => branches.first,
                          );
                          final workers = branch.workers.where((worker) {
                            final role = worker.role.toUpperCase();
                            return _loginRole == 'SUPERVISOR'
                                ? const {'SUPERVISOR', 'MANAGER'}.contains(role)
                                : role == 'WORKER';
                          }).toList();
                          if (workers.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'No staff accounts are available for this role and branch.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),
                            );
                          }
                          final selected =
                              workers.any(
                                (worker) => worker.id == _selectedWorkerId,
                              )
                              ? _selectedWorkerId
                              : workers.first.id;
                          return DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: selected,
                            decoration: const InputDecoration(
                              labelText: 'Your staff account *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: workers
                                .map(
                                  (worker) => DropdownMenuItem(
                                    value: worker.id,
                                    child: Text(worker.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setModalState(() => _selectedWorkerId = value),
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
                        labelText: _loginRole == 'SUPPLIER'
                            ? 'Secret 6-Digit Supplier PIN *'
                            : (_loginRole == 'PERSONAL'
                                  ? 'Secret 4-Digit Personal PIN *'
                                  : (_loginRole == 'BOSS'
                                        ? 'Secret 4-Digit Owner PIN *'
                                        : 'Secret 4-Digit Cashier PIN *')),
                        counterText: '',
                        prefixIcon: const Icon(Icons.lock),
                        suffixIcon: IconButton(
                          tooltip: _showLoginPin ? 'Hide PIN' : 'Show PIN',
                          icon: Icon(
                            _showLoginPin
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () => setModalState(
                            () => _showLoginPin = !_showLoginPin,
                          ),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () async {
                          if (_loginRole == 'SUPPLIER') {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                insetPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 18,
                                ),
                                title: const Text(
                                  'Reset Forgotten Supplier PIN',
                                ),
                                content: const Text(
                                  'Suppliers cannot self-reset PINs. Contact the Business Owner to issue a new temporary 6-digit PIN from Operations -> Suppliers.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Got It'),
                                  ),
                                ],
                              ),
                            );
                          } else {
                            _showForgotPinDialog(
                              isWorker: _loginRole == 'WORKER',
                            );
                          }
                        },
                        icon: const Icon(Icons.lock_reset, size: 16),
                        label: Text(
                          _loginRole == 'SUPPLIER'
                              ? 'Forgot Supplier PIN?'
                              : (_loginRole == 'BOSS'
                                    ? 'Forgot Owner PIN?'
                                    : 'Forgot Cashier PIN?'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _isSubmittingAuth
                          ? null
                          : () async {
                              setModalState(() => _inlineAuthError = null);
                              if (widget.store.isLoginLockedOut) {
                                setModalState(
                                  () => _inlineAuthError =
                                      'Too many failed attempts. Wait ${widget.store.loginLockoutSecondsLeft}s.',
                                );
                                return;
                              }
                              if (_loginRole == 'SUPPLIER') {
                                if (_pinCtrl.text.trim().length != 6) {
                                  setModalState(
                                    () => _inlineAuthError = 'Enter your 6-digit Supplier PIN to continue.',
                                  );
                                  return;
                                }
                                final res = widget.store.loginAsSupplier(
                                  phoneOrCode: _bossPhoneCtrl.text.trim(),
                                  plainPin: _pinCtrl.text.trim(),
                                );
                                if (res.success) {
                                  await FirebaseAuthGuard.signOutCurrent();
                                  if (!mounted) return;
                                  Navigator.of(context).maybePop();
                                  return;
                                }
                                setModalState(
                                  () => _inlineAuthError = res.error ?? 'Invalid Supplier Code/Phone or 6-digit PIN.',
                                );
                                return;
                              }
                              if (_pinCtrl.text.trim().length != 4) {
                                setModalState(
                                  () => _inlineAuthError =
                                      'Enter your 4-digit PIN to continue.',
                                );
                                return;
                              }
                              if (_loginRole == 'BOSS' ||
                                  _loginRole == 'PERSONAL') {
                                final v2Res = await TmgPlatformV2Service
                                    .instance
                                    .signInUser(
                                      identifier: _bossPhoneCtrl.text,
                                      pin: _pinCtrl.text,
                                    );
                                if (!mounted) return;
                                if (v2Res.error != null) {
                                  setModalState(
                                    () => _inlineAuthError = v2Res.error,
                                  );
                                  return;
                                }
                                if (v2Res.user != null) {
                                  Navigator.of(context).maybePop();
                                  return;
                                }
                                final ok = widget.store.loginAsBoss(
                                  phoneOrName: _bossPhoneCtrl.text,
                                  pin: _pinCtrl.text,
                                );
                                if (ok) {
                                  final biz = widget.store.activeBusiness;
                                  var cloudSessionReady = false;
                                  try {
                                    final serverRole =
                                        await DeviceSessionService.registerCurrentDevice(
                                          businessId: biz.id,
                                          actorId: 'owner',
                                          actorPin: _pinCtrl.text,
                                          branchId: 'ALL',
                                        );
                                    await DeviceSessionService.syncTenantActors(
                                      businessId: biz.id,
                                      actors: [
                                        for (final branch in biz.branches)
                                          for (final worker in branch.workers)
                                            if (worker.pinHash.isNotEmpty &&
                                                worker.pinSalt.isNotEmpty)
                                              {
                                                'actorId': worker.id,
                                                'branchId': branch.id,
                                                'displayName': worker.name,
                                                'role': worker.role,
                                                'pinHash': worker.pinHash,
                                                'pinSalt': worker.pinSalt,
                                                'pinIterations':
                                                    worker.pinIterations,
                                              },
                                      ],
                                    );
                                    widget.store.applyServerActorRole(
                                      serverRole,
                                    );
                                    cloudSessionReady = true;
                                  } catch (error) {
                                    debugPrint(
                                      'Tenant device registration failed: $error',
                                    );
                                    await FirebaseAuthGuard.signOutCurrent();
                                  }
                                  if (!mounted) return;
                                  if (cloudSessionReady) {
                                    widget.store.startRealtimeCloudSync(biz.id);
                                  } else {
                                    widget.store.stopRealtimeCloudSync();
                                  }
                                  await BiometricAuthService.rememberProfile(
                                    SavedBiometricProfile(
                                      displayName: biz.bossName,
                                      role: biz.isPersonal
                                          ? 'PERSONAL'
                                          : 'BOSS',
                                      identifier: _bossPhoneCtrl.text.trim(),
                                      pin: _pinCtrl.text.trim(),
                                    ),
                                  );
                                  if (!mounted) {
                                    return;
                                  }
                                  TmgPlatformV2Service.instance
                                      .bindLegacyBusinessUser(
                                        businessId: biz.id,
                                        fullName: biz.bossName,
                                        phone: biz.phone,
                                        planName: biz.planName,
                                        currencyCode: biz.currencyCode,
                                        countryCode: biz.countryCode,
                                      );
                                  Navigator.of(context).maybePop();
                                  if (!cloudSessionReady) {
                                    ScaffoldMessenger.maybeOf(context)
                                        ?.showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Secure cloud access is unavailable; continuing offline.',
                                            ),
                                          ),
                                        );
                                  }
                                  return;
                                }
                                setModalState(() {
                                  _inlineAuthError =
                                      widget.store.isLoginLockedOut
                                      ? '5 failed attempts! Login locked for 15 minutes.'
                                      : 'Phone/Email or PIN not found. Try again or Register.';
                                });
                              } else {
                                final cleanQuery = _workerCompanyPhoneCtrl.text
                                    .trim()
                                    .toLowerCase()
                                    .replaceAll(' ', '');
                                BusinessModel? matchedBiz;
                                for (final b in businesses) {
                                  final bPhone = b.phone
                                      .toLowerCase()
                                      .replaceAll(' ', '');
                                  if (cleanQuery.length >= 6 &&
                                      (bPhone == cleanQuery ||
                                          bPhone.endsWith(cleanQuery))) {
                                    matchedBiz = b;
                                    break;
                                  }
                                }
                                if (matchedBiz == null) {
                                  setModalState(
                                    () => _inlineAuthError = 'Company phone not found. Check number with your Owner / Manager.',
                                  );
                                  return;
                                }
                                if (matchedBiz.branches.isEmpty) {
                                  setModalState(
                                    () => _inlineAuthError = 'No branch is available for this account.',
                                  );
                                  return;
                                }
                                final branch = matchedBiz.branches.firstWhere(
                                  (item) => item.id == _selectedBranchId,
                                  orElse: () => matchedBiz!.branches.first,
                                );
                                final eligibleWorkers = branch.workers.where((
                                  worker,
                                ) {
                                  final role = worker.role.toUpperCase();
                                  return _loginRole == 'SUPERVISOR'
                                      ? const {
                                          'SUPERVISOR',
                                          'MANAGER',
                                        }.contains(role)
                                      : role == 'WORKER';
                                }).toList();
                                if (eligibleWorkers.isEmpty) {
                                  setModalState(
                                    () => _inlineAuthError = 'No staff accounts are available for this role and branch.',
                                  );
                                  return;
                                }
                                final selectedWorker = eligibleWorkers
                                    .firstWhere(
                                      (worker) =>
                                          worker.id == _selectedWorkerId,
                                      orElse: () => eligibleWorkers.first,
                                    );
                                var cloudSessionReady = false;
                                var localSessionReady = false;
                                try {
                                  final serverRole =
                                      await DeviceSessionService.registerCurrentDevice(
                                        businessId: matchedBiz.id,
                                        actorId: selectedWorker.id,
                                        actorPin: _pinCtrl.text,
                                        branchId: branch.id,
                                      );
                                  widget.store.loginAsServerActor(
                                    businessId: matchedBiz.id,
                                    branchId: branch.id,
                                    workerId: selectedWorker.id,
                                    role: serverRole,
                                    displayName: selectedWorker.name,
                                  );
                                  cloudSessionReady = true;
                                } catch (error) {
                                  debugPrint(
                                    'Tenant actor session failed: $error',
                                  );
                                  await FirebaseAuthGuard.signOutCurrent();
                                  localSessionReady = widget.store
                                      .loginAsWorker(
                                        businessId: matchedBiz.id,
                                        branchId: branch.id,
                                        workerId: selectedWorker.id,
                                        pin: _pinCtrl.text,
                                      );
                                }
                                if (cloudSessionReady || localSessionReady) {
                                  if (!mounted) return;
                                  await BiometricAuthService.rememberProfile(
                                    SavedBiometricProfile(
                                      displayName: selectedWorker.name,
                                      role: _loginRole,
                                      identifier: selectedWorker.id,
                                      pin: _pinCtrl.text.trim(),
                                      companyPhone: _workerCompanyPhoneCtrl.text
                                          .trim(),
                                      branchId: branch.id,
                                      workerId: selectedWorker.id,
                                    ),
                                  );
                                  if (!mounted) {
                                    return;
                                  }
                                  if (cloudSessionReady) {
                                    widget.store.startRealtimeCloudSync(
                                      matchedBiz.id,
                                    );
                                  } else {
                                    widget.store.stopRealtimeCloudSync();
                                  }
                                  Navigator.of(context).maybePop();
                                  if (!cloudSessionReady) {
                                    ScaffoldMessenger.maybeOf(context)
                                        ?.showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Secure cloud access is unavailable; continuing offline.',
                                            ),
                                          ),
                                        );
                                  }
                                  return;
                                }
                                setModalState(
                                  () => _inlineAuthError = 'Invalid staff PIN or no secure actor account is available for this branch.',
                                );
                              }
                            },
                      icon: Icon(
                        _loginRole == 'SUPPLIER'
                            ? Icons.local_shipping
                            : (_loginRole == 'BOSS'
                                  ? Icons.dashboard
                                  : Icons.point_of_sale),
                      ),
                      label: Text(
                        _loginRole == 'SUPPLIER'
                            ? 'SIGN IN TO SUPPLIER PORTAL'
                            : (_loginRole == 'BOSS'
                                  ? 'SIGN IN TO EXECUTIVE DASHBOARD'
                                  : 'SIGN IN TO CASHIER POS'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.cloud_sync,
                                size: 17,
                                color: TmgColors.primaryNavy,
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'Cloud Email Activation & Multi-Device Login',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                              ),
                              if (CloudAccountSyncService.savedEmailVerified)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'VERIFIED',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.green.shade800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Verify your email so you can log in the next day on any phone, laptop, or browser while keeping 100% offline PIN access.',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _cloudEmailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Account Email Address *',
                              hintText: 'owner@company.com',
                              prefixIcon: Icon(Icons.email_outlined, size: 18),
                              border: OutlineInputBorder(),
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _cloudPassCtrl,
                            obscureText: !_showCloudPass,
                            decoration: InputDecoration(
                              labelText: 'Cloud Password (min 6 chars) *',
                              prefixIcon: const Icon(Icons.password, size: 18),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showCloudPass
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  size: 18,
                                ),
                                onPressed: () => setModalState(
                                  () => _showCloudPass = !_showCloudPass,
                                ),
                              ),
                              border: const OutlineInputBorder(),
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          if (_cloudStatusMsg != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _cloudStatusError
                                    ? Colors.red.shade50
                                    : Colors.green.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _cloudStatusError
                                      ? Colors.red.shade300
                                      : Colors.green.shade300,
                                ),
                              ),
                              child: Text(
                                _cloudStatusMsg!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _cloudStatusError
                                      ? Colors.red.shade800
                                      : TmgColors.statusGreen,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.primaryNavy,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                ),
                                onPressed: _cloudBusy
                                    ? null
                                    : () async {
                                        setModalState(() {
                                          _cloudBusy = true;
                                          _cloudStatusMsg = null;
                                        });
                                        final res =
                                            await CloudAccountSyncService.signInAndFetchTenants(
                                              email: _cloudEmailCtrl.text,
                                              password: _cloudPassCtrl.text,
                                            );
                                        if (!mounted) return;
                                        if (res.ok) {
                                          for (final t in res.tenants) {
                                            widget.store
                                                .hydrateCloudTenantToSession(t);
                                          }
                                          setModalState(() {
                                            _cloudBusy = false;
                                            _cloudStatusError = false;
                                            _cloudStatusMsg = res.message;
                                          });
                                          if (res.tenants.isNotEmpty) {
                                            Navigator.of(context).maybePop();
                                          }
                                        } else {
                                          setModalState(() {
                                            _cloudBusy = false;
                                            _cloudStatusError = true;
                                            _cloudStatusMsg = res.message;
                                          });
                                        }
                                      },
                                icon: const Icon(Icons.cloud_done, size: 15),
                                label: Text(
                                  _cloudBusy
                                      ? 'Syncing...'
                                      : 'Cloud Email Sign-In',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                ),
                                onPressed: _cloudBusy
                                    ? null
                                    : () async {
                                        setModalState(() {
                                          _cloudBusy = true;
                                          _cloudStatusMsg = null;
                                        });
                                        final res =
                                            await CloudAccountSyncService.registerAndSendActivation(
                                              email: _cloudEmailCtrl.text,
                                              password: _cloudPassCtrl.text,
                                              business:
                                                  widget.store.activeBusiness,
                                            );
                                        if (!mounted) return;
                                        setModalState(() {
                                          _cloudBusy = false;
                                          _cloudStatusError = !res.ok;
                                          _cloudStatusMsg = res.message;
                                        });
                                      },
                                icon: const Icon(
                                  Icons.mark_email_unread_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Send Activation Email',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                ),
                                onPressed: _cloudBusy
                                    ? null
                                    : () async {
                                        setModalState(() {
                                          _cloudBusy = true;
                                          _cloudStatusMsg = null;
                                        });
                                        final res =
                                            await CloudAccountSyncService.verifyEmailAndProvisionTenant(
                                              business:
                                                  widget.store.activeBusiness,
                                            );
                                        if (!mounted) return;
                                        setModalState(() {
                                          _cloudBusy = false;
                                          _cloudStatusError = !res.ok;
                                          _cloudStatusMsg = res.message;
                                        });
                                      },
                                icon: const Icon(
                                  Icons.verified_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Verify & Activate Cloud',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => setModalState(() {
                          _authMode = 1;
                          _regStep = 0;
                          _inlineAuthError = null;
                        }),
                        child: const Text(
                          'New here? Create Workspace \u2192',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ]
                  // TAB 1A: PERSONAL ACCOUNT REGISTRATION (RECOMMENDATION #3)
                  else if (_authMode == 1 &&
                      TmgPlatformV2Service.instance.pendingAccountType ==
                          TmgAccountType.personal) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Personal Workspace: Create CVs, Contracts, Proposals & AI Documents with PDF/DOCX export (No POS/Inventory clutter).',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TmgColors.primaryNavy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _regCompanyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Full Name *',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _regPhoneCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number or Email *',
                        prefixIcon: Icon(Icons.contact_mail),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _regBossPinCtrl,
                      obscureText: true,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Create 4-6 Digit Security PIN *',
                        prefixIcon: Icon(Icons.lock),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () async {
                        final res = await TmgPlatformV2Service.instance
                            .registerPersonalAccount(
                              fullName: _regCompanyCtrl.text,
                              phoneOrEmail: _regPhoneCtrl.text,
                              pin: _regBossPinCtrl.text,
                              countryCode: (widget.marketConfig.isGlobal
                                  ? 'US'
                                  : 'UG'),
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
                      label: const Text(
                        'CREATE PERSONAL ACCOUNT (FREE)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ]
                  // SUCCESS SCREEN
                  else if (_showSuccessScreen) ...[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: TmgColors.statusGreen,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: TmgColors.statusGreen,
                            size: 48,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Workspace Created!',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Welcome, ${_regBossCtrl.text.trim()}!',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _createdWorkspaceSummary,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black87,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.statusGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 13,
                              ),
                            ),
                            onPressed: () {
                              widget.store.loginAsBoss(
                                phoneOrName: _regPhoneCtrl.text.trim(),
                                pin: _regBossPinCtrl.text.trim(),
                              );
                              Navigator.of(context).maybePop();
                            },
                            icon: const Icon(Icons.dashboard),
                            label: const Text(
                              'GO TO EXECUTIVE DASHBOARD',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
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
                        Expanded(
                          child: Text(
                            'Step ${_regStep + 1} of 4 \u2022 ${stepTitles[_regStep]}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: saveDraftNow,
                          icon: const Icon(Icons.save_outlined, size: 15),
                          label: const Text(
                            'Save Draft',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (_regStep + 1) / 4.0,
                        minHeight: 6,
                        backgroundColor: Colors.grey.shade200,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_regStep == 0) ...[
                      TextField(
                        controller: _regBossCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Owner / Executive Full Name *',
                          hintText: 'Example: Kato Musa',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      CountryPhoneField(
                        controller: _regPhoneCtrl,
                        marketConfig: widget.marketConfig,
                        externalDialCode: _regDialCode,
                        onCountryChanged: (c) => setModalState(() {
                          _regDialCode = c.dialCode;
                          _regCurrencyCode = c.currencyCode;
                          _regCloseCtrl.text = _regCurrencyCode == 'UGX'
                              ? '21:00'
                              : '23:00';
                        }),
                        labelText: 'Owner Phone Number *',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _regBossPinCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              obscureText: !_showRegBossPin,
                              decoration: InputDecoration(
                                labelText: 'Owner 4-Digit PIN *',
                                counterText: '',
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _showRegBossPin
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    size: 18,
                                  ),
                                  onPressed: () => setModalState(
                                    () => _showRegBossPin = !_showRegBossPin,
                                  ),
                                ),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _regBossPinConfirmCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              obscureText: !_showRegBossPin,
                              decoration: const InputDecoration(
                                labelText: 'Confirm Owner PIN *',
                                counterText: '',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () {
                          final name = _regBossCtrl.text.trim();
                          final phone = _regPhoneCtrl.text.trim();
                          final pin = _regBossPinCtrl.text.trim();
                          final confirm = _regBossPinConfirmCtrl.text.trim();
                          if (name.length < 3) {
                            setModalState(
                              () => _inlineAuthError = 'Enter Owner Full Name (at least 3 characters).',
                            );
                            return;
                          }
                          final phoneErr = CountryDialService.validatePhone(
                            phone,
                            dialCodeHint: _regDialCode,
                          );
                          if (phoneErr != null) {
                            setModalState(() => _inlineAuthError = phoneErr);
                            return;
                          }
                          if (!TmgStore.isStrongPin(pin)) {
                            setModalState(
                              () => _inlineAuthError = 'Choose a strong 4-digit Owner PIN (avoid 1234 or 0000).',
                            );
                            return;
                          }
                          if (confirm.isNotEmpty && pin != confirm) {
                            setModalState(
                              () => _inlineAuthError =
                                  'Owner PIN and Confirm PIN do not match.',
                            );
                            return;
                          }
                          setModalState(() {
                            _inlineAuthError = null;
                            _regStep = 1;
                          });
                        },
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: const Text('Continue \u2192 Step 2'),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          onPressed: () => setModalState(() {
                            _authMode = 0;
                            _inlineAuthError = null;
                          }),
                          child: const Text('Already have an account? Sign In'),
                        ),
                      ),
                    ],
                    if (_regStep == 1) ...[
                      DropdownButtonFormField<BusinessType>(
                        isExpanded: true,
                        initialValue: _regSector,
                        decoration: const InputDecoration(
                          labelText: 'Business Sector *',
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
                          if (v != null) setModalState(() => _regSector = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      CurrencyPickerDropdown(
                        value: _regCurrencyCode,
                        labelText: 'Select Your Currency *',
                        onChanged: syncCurrency,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _regCompanyCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Business / Company Name *',
                          hintText: 'Example: Nile Horizon Supermarket',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Text(
                          'Selected: ${BusinessTypeConfig.configs[_regSector]!.title} \u2022 Currency: $_regCurrencyCode \u2022 Phone: $_regDialCode',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => setModalState(() {
                              _inlineAuthError = null;
                              _regStep = 0;
                            }),
                            icon: const Icon(Icons.arrow_back, size: 16),
                            label: const Text('Back'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.primaryNavy,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: () {
                                if (_regCompanyCtrl.text.trim().isEmpty) {
                                  setModalState(
                                    () => _inlineAuthError =
                                        'Enter your Business / Company Name.',
                                  );
                                  return;
                                }
                                widget.store.updateMarketplaceStorefront(
                                  isOnMarketplace: false,
                                  locationText: _regLocationCtrl.text.trim(),
                                  whatsappPhone: _regPhoneCtrl.text.trim(),
                                );
                                setModalState(() {
                                  _inlineAuthError = null;
                                  _regStep = 2;
                                });
                              },
                              icon: const Icon(Icons.arrow_forward, size: 18),
                              label: const Text('Continue \u2192 Step 3'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_regStep == 2) ...[
                      const Text(
                        'Choose Subscription Package *',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry in [
                            ['FREE', 'Free'],
                            ['STARTER', 'Starter'],
                            ['GROWTH', 'Business'],
                            ['ENTERPRISE', 'Enterprise'],
                          ])
                            ChoiceChip(
                              selected: _regPlanKey == entry[0],
                              label: Text(
                                '${entry[1]} (${formatRegMoney(currentPlanFee(entry[0]))}/mo)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onSelected: (_) => setModalState(() {
                                _regPlanKey = entry[0];
                                if (_regPlanKey == 'FREE') {
                                  _regActivationMode = 0;
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _featuresForPlanKey(_regPlanKey),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _regBranchCtrl,
                        decoration: InputDecoration(
                          labelText:
                              'First ${BusinessTypeConfig.configs[_regSector]!.branchLabel} Name *',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _regOpenCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Open Time',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _regCloseCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Close Time',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Auto-Detected Timezone: $timezoneLabel',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => setModalState(() {
                              _inlineAuthError = null;
                              _regStep = 1;
                            }),
                            icon: const Icon(Icons.arrow_back, size: 16),
                            label: const Text('Back'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.primaryNavy,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: () {
                                if (_regBranchCtrl.text.trim().isEmpty) {
                                  setModalState(
                                    () => _inlineAuthError =
                                        'Enter your First Branch Name.',
                                  );
                                  return;
                                }
                                setModalState(() {
                                  _inlineAuthError = null;
                                  _regStep = 3;
                                });
                              },
                              icon: const Icon(Icons.arrow_forward, size: 18),
                              label: const Text('Continue \u2192 Step 4'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_regStep == 3) ...[
                      TextField(
                        controller: _regWorkerNameCtrl,
                        decoration: InputDecoration(
                          labelText:
                              'First ${BusinessTypeConfig.configs[_regSector]!.staffLabel} Name (Optional \u2014 Add Later)',
                          hintText: _regSector == BusinessType.water
                              ? 'Example: Musa (defaults to Collector 1)'
                              : 'Example: Amina (defaults to Cashier 1)',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _regWorkerPinCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        obscureText: !_showRegWorkerPin,
                        decoration: InputDecoration(
                          labelText: 'Cashier 4-Digit PIN *',
                          counterText: '',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showRegWorkerPin
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 18,
                            ),
                            onPressed: () => setModalState(
                              () => _showRegWorkerPin = !_showRegWorkerPin,
                            ),
                          ),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'CHOOSE ACTIVATION METHOD',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'HOW WILL YOU USE TMG?',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<TmgAccountType>(
                        segments: const [
                          ButtonSegment(
                            value: TmgAccountType.business,
                            icon: Icon(Icons.business, size: 15),
                            label: Text(
                              'I AM A BUSINESS',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          ButtonSegment(
                            value: TmgAccountType.personal,
                            icon: Icon(Icons.person, size: 15),
                            label: Text(
                              'I AM AN INDIVIDUAL',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        selected: {
                          TmgPlatformV2Service.instance.pendingAccountType,
                        },
                        onSelectionChanged: (s) => setModalState(() {
                          TmgPlatformV2Service.instance.pendingAccountType =
                              s.first;
                          _inlineAuthError = null;
                        }),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<int>(
                        segments: [
                          ButtonSegment(
                            value: 0,
                            icon: const Icon(Icons.timer, size: 16),
                            label: Text(
                              CurrencyService.activationLabelForPlan(
                                planKey: _regPlanKey == 'GROWTH'
                                    ? 'business'
                                    : _regPlanKey.toLowerCase(),
                                currencyCode: _regCurrencyCode,
                                isPaidNow: false,
                              ),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          ButtonSegment(
                            value: 1,
                            icon: const Icon(Icons.payments, size: 16),
                            label: Text(
                              CurrencyService.activationLabelForPlan(
                                planKey: _regPlanKey == 'GROWTH'
                                    ? 'business'
                                    : _regPlanKey.toLowerCase(),
                                currencyCode: _regCurrencyCode,
                                isPaidNow: true,
                              ),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                        selected: {_regActivationMode},
                        onSelectionChanged: (s) =>
                            setModalState(() => _regActivationMode = s.first),
                      ),
                      if (_regActivationMode == 1) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children:
                              PaymentProviderRouter.optionsForCurrency(
                                    _regCurrencyCode,
                                  )
                                  .map(
                                    (opt) => Chip(
                                      avatar: Icon(
                                        opt.gateway ==
                                                GlobalGatewayType.mobileMoney
                                            ? Icons.phone_android
                                            : opt.gateway ==
                                                  GlobalGatewayType.paypal
                                            ? Icons.account_balance_wallet
                                            : opt.gateway ==
                                                  GlobalGatewayType.bankTransfer
                                            ? Icons.account_balance
                                            : Icons.credit_card,
                                        size: 14,
                                      ),
                                      label: Text(
                                        opt.title,
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  )
                                  .toList(),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _regMomoRefCtrl,
                          decoration: InputDecoration(
                            labelText:
                                PaymentProviderRouter.optionsForCurrency(
                                      _regCurrencyCode,
                                    ).first.gateway ==
                                    GlobalGatewayType.mobileMoney
                                ? 'MTN MoMo / Airtel Money Transaction ID *'
                                : 'Stripe / PayPal / Wire Transaction Reference *',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        value: _agreedToTerms,
                        onChanged: (v) =>
                            setModalState(() => _agreedToTerms = v ?? false),
                        title: const Text(
                          'I agree to TMG Terms, View-Only Trial Lock policy & 30-Day Price Notice.',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => setModalState(() {
                              _inlineAuthError = null;
                              _regStep = 2;
                            }),
                            icon: const Icon(Icons.arrow_back, size: 16),
                            label: const Text('Back'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.statusGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: () {
                                final bossName = _regBossCtrl.text.trim();
                                final companyName = _regCompanyCtrl.text.trim();
                                final displayBizName = companyName.isNotEmpty
                                    ? (companyName.toLowerCase() ==
                                                  bossName.toLowerCase() ||
                                              bossName.isEmpty
                                          ? companyName
                                          : '$companyName ($bossName)')
                                    : bossName;
                                final phone = _regPhoneCtrl.text.trim();
                                final bossPin = _regBossPinCtrl.text.trim();
                                final branchName = _regBranchCtrl.text.trim();
                                final workerName =
                                    _regWorkerNameCtrl.text.trim().isEmpty
                                    ? 'Cashier 1'
                                    : _regWorkerNameCtrl.text.trim();
                                final workerPin = _regWorkerPinCtrl.text.trim();
                                if (!TmgStore.isStrongPin(workerPin)) {
                                  setModalState(
                                    () => _inlineAuthError = 'Choose a strong 4-digit Cashier PIN (avoid 1234 or 0000).',
                                  );
                                  return;
                                }
                                if (bossPin == workerPin) {
                                  setModalState(
                                    () => _inlineAuthError = 'Owner PIN and Cashier PIN must be different.',
                                  );
                                  return;
                                }
                                if (_regActivationMode == 1 &&
                                    _regMomoRefCtrl.text.trim().length < 5) {
                                  setModalState(
                                    () => _inlineAuthError = 'Enter a valid payment reference ID to activate.',
                                  );
                                  return;
                                }
                                if (!_agreedToTerms) {
                                  setModalState(
                                    () => _inlineAuthError = 'Tick the TMG Terms & 30-Day Price Notice checkbox to continue.',
                                  );
                                  return;
                                }
                                final planTitle = _nameForPlanKey(_regPlanKey);
                                final planFee = currentPlanFee(_regPlanKey);
                                final isPaidSignup = _regActivationMode == 1;
                                final momoRefClean = _regMomoRefCtrl.text
                                    .trim()
                                    .toUpperCase();
                                final err = widget.store
                                    .tryRegisterAndLoginBoss(
                                      bossName: displayBizName,
                                      phone: phone,
                                      bossPin: bossPin,
                                      type: _regSector,
                                      planName: planTitle,
                                      feeUGX: planFee,
                                      currencyCode: _regCurrencyCode,
                                      countryCode:
                                          CountryDialService.byDialCode(
                                            _regDialCode,
                                          ).isoCode,
                                      dialCode: _regDialCode,
                                      branchName: branchName,
                                      openTime: _regOpenCtrl.text.trim().isEmpty
                                          ? '08:00'
                                          : _regOpenCtrl.text.trim(),
                                      closeTime:
                                          _regCloseCtrl.text.trim().isEmpty
                                          ? '21:00'
                                          : _regCloseCtrl.text.trim(),
                                      workerName: workerName,
                                      workerPin: workerPin,
                                      payNowWithMoMo: isPaidSignup,
                                      momoTransactionRef: momoRefClean,
                                      deferAutoLogin: true,
                                    );
                                if (err != null) {
                                  setModalState(() => _inlineAuthError = err);
                                  return;
                                }
                                widget.store.updateMarketplaceStorefront(
                                  isOnMarketplace: false,
                                  locationText: _regLocationCtrl.text.trim(),
                                  whatsappPhone: phone,
                                );
                                widget.store.clearAuthDraft();
                                setModalState(() {
                                  _inlineAuthError = null;
                                  _showSuccessScreen = true;
                                  _createdWorkspaceSummary =
                                      'Your $planTitle workspace is ready.\nBusiness: $displayBizName \u2022 Branch: $branchName\nCurrency: $_regCurrencyCode \u2022 Phone: $phone';
                                });
                              },
                              icon: const Icon(Icons.rocket_launch, size: 17),
                              label: Text(
                                _regActivationMode == 1
                                    ? 'PAY & ACTIVATE WORKSPACE'
                                    : 'CREATE ACCOUNT & START TRIAL',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          );
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 20,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: TmgColors.primaryNavy,
                        ),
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

  String _formatHeroMoney(double usdAmount) {
    const rates = <String, double>{
      'USD': 1.0,
      'QAR': 3.64,
      'AED': 3.67,
      'SAR': 3.75,
      'GBP': 0.79,
      'EUR': 0.92,
      'UGX': 3700.0,
      'KES': 129.0,
      'TZS': 2580.0,
      'RWF': 1350.0,
      'ZAR': 18.2,
      'INR': 84.0,
      'CAD': 1.38,
      'AUD': 1.52,
    };
    final code = _displayCurrency.trim().toUpperCase();
    final rate = rates[code] ?? 1.0;
    return CurrencyService.format(usdAmount * rate, code);
  }

  Widget _buildHeroDashboardPreview({required bool isWide}) {
    int previewMode =
        0; // 0 = Executive BI, 1 = Cashier POS, 2 = Personal Wallet
    return StatefulBuilder(
      builder: (ctx, setPreview) {
        final modeTitles = [
          'TMG EXECUTIVE BI \u2022 LIVE VIEW',
          'TMG FRONTLINE POS \u2022 COUNTER 01',
          'TMG PERSONAL SPACE \u2022 PRIVATE WALLET',
        ];
        final kpi1Label = previewMode == 0
            ? "TODAY'S SALES"
            : (previewMode == 1 ? 'SHIFT CHECKOUTS' : 'NET SAVINGS');
        final kpi1Val = previewMode == 0
            ? _formatHeroMoney(24500)
            : (previewMode == 1
                  ? _formatHeroMoney(8420)
                  : _formatHeroMoney(4200));
        final kpi1Sub = previewMode == 0
            ? '\u25B2 POS + Card Synced'
            : (previewMode == 1
                  ? '148 Receipts \u2022 1.8s Avg'
                  : '\u25B2 +18.4% This Month');

        final kpi2Label = previewMode == 0
            ? 'NET PROFIT'
            : (previewMode == 1 ? 'STOCK ACCURACY' : 'WELLNESS SCORE');
        final kpi2Val = previewMode == 0
            ? _formatHeroMoney(7800)
            : (previewMode == 1 ? '99.4%' : '92 / 100');
        final kpi2Sub = previewMode == 0
            ? '31.8% Net Margin'
            : (previewMode == 1 ? '1,420 Active SKUs' : 'Goals On Track');

        final kpi3Label = previewMode == 0
            ? 'LOW STOCK ALERTS'
            : (previewMode == 1 ? 'OFFLINE SYNC QUEUE' : 'AI STUDIO DOCS');
        final kpi3Val = previewMode == 0
            ? '12 Items Reorder'
            : (previewMode == 1
                  ? '0 Pending \u2022 Instant'
                  : 'CVs & Letters Ready');

        final kpi4Label = previewMode == 0
            ? 'OUTSTANDING DEBTS'
            : (previewMode == 1 ? 'PAYMENT RAILS' : 'ENCRYPTED VAULT');
        final kpi4Val = previewMode == 0
            ? _formatHeroMoney(1200)
            : (previewMode == 1
                  ? 'Cash \u2022 Card \u2022 MoMo'
                  : '14 Secured Files');

        Widget modeChip(int idx, String label) {
          final active = previewMode == idx;
          return GestureDetector(
            onTap: () => setPreview(() => previewMode = idx),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: active
                    ? TmgColors.accentGold
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: active ? Colors.black : Colors.white70,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
        }

        return Container(
          padding: EdgeInsets.all(isWide ? 18 : 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0E223D), Color(0xFF091629)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: TmgColors.accentGold.withValues(alpha: 0.55),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.amberAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.greenAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      modeTitles[previewMode],
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        '\u25CF OFFLINE + CLOUD',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.lightGreenAccent,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  modeChip(0, 'Executive BI'),
                  modeChip(1, 'Cashier POS'),
                  modeChip(2, 'Personal Wallet'),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kpi1Label,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            kpi1Val,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            kpi1Sub,
                            style: const TextStyle(
                              color: Colors.lightGreenAccent,
                              fontSize: 10,
                            ),
                          ),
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
                        border: Border.all(
                          color: TmgColors.accentGold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kpi2Label,
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            kpi2Val,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            kpi2Sub,
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 10,
                            ),
                          ),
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
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kpi3Label,
                            style: const TextStyle(
                              color: Colors.orangeAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            kpi3Val,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.cyan.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kpi4Label,
                            style: const TextStyle(
                              color: Colors.cyanAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            kpi4Val,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  onPressed: _showDemoPickerDialog,
                  icon: const Icon(Icons.play_circle_fill, size: 19),
                  label: const Text('OPEN INTERACTIVE DEMO NOW'),
                ),
              ),
            ],
          ),
        );
      },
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
        label: const Text(
          'Help Me Decide',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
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
            onTapMarketplace: _openPublicMarketplace,
            onTapPricing: () => _scrollToSection(_pricingKey),
            onTapPartners: () => _showPartnerApplicationDialog(context),
            onTapDevelopers: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DeveloperAuthGate(store: widget.store),
              ),
            ),
            onTapContact: () => _scrollToSection(_contactKey),
            onTapSignIn: () => _openAuthModal(initialMode: 0),
            onTapStartFree: () =>
                _openAuthModal(initialMode: 1, preselectedPlanKey: 'FREE'),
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
                      onStartFreeToday: () => _openAuthModal(
                        initialMode: 1,
                        preselectedPlanKey: 'FREE',
                      ),
                      onTryLiveDemo: _showDemoPickerDialog,
                      onWatchDemo: () =>
                          _showBookDemoOrSalesDialog(isEnterpriseSales: false),
                      onDownloadAndroid: _downloadAndroidApk,
                      onDownloadWindows: _downloadWindowsInstaller,
                      previewCard: _buildHeroDashboardPreview(isWide: isWide),
                    ),
                  ),
                  KeyedSubtree(
                    key: _featuresKey,
                    child: UnifiedOverviewModulesSection(
                      industriesKey: _modulesKey,
                      onTryLiveDemo: _showDemoPickerDialog,
                      onOpenAiTools: () => _openAuthModal(initialMode: 0),
                      onBecomePartner: () =>
                          _showPartnerApplicationDialog(context),
                      onStartFree: () => _openAuthModal(
                        initialMode: 1,
                        preselectedPlanKey: 'FREE',
                      ),
                      onBookDemo: () =>
                          _showBookDemoOrSalesDialog(isEnterpriseSales: false),
                      onOpenPolicy: (title) {
                        if (title == 'DOWNLOAD_ANDROID') {
                          _downloadAndroidApk();
                          return;
                        }
                        if (title == 'DOWNLOAD_WINDOWS') {
                          _downloadWindowsInstaller();
                          return;
                        }
                        _showEnterprisePolicySheet(title);
                      },
                    ),
                  ),
                  KeyedSubtree(
                    key: _pricingKey,
                    child: UnifiedPricingSection(
                      displayCurrency: _displayCurrency,
                      onSelectPlanKey: (planKey) => _openAuthModal(
                        initialMode: 1,
                        preselectedPlanKey: planKey,
                      ),
                      onContactSales: () =>
                          _showBookDemoOrSalesDialog(isEnterpriseSales: true),
                    ),
                  ),
                  Container(
                    key: _contactKey,
                    color: const Color(0xFF071120),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Wrap(
                              spacing: 16,
                              runSpacing: 8,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _openWhatsApp(),
                                  icon: const Icon(
                                    Icons.chat,
                                    color: Colors.lightGreenAccent,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'WhatsApp: ${widget.marketConfig.supportPhoneDisplay}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openEmail,
                                  icon: const Icon(
                                    Icons.email_outlined,
                                    color: Colors.amberAccent,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'info@tmgbusinessconsulting.com',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _showInstallAppGuideDialog,
                                  icon: const Icon(
                                    Icons.install_mobile,
                                    color: Colors.cyanAccent,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Install App (Android / Windows / iOS)',
                                    style: TextStyle(
                                      color: Colors.cyanAccent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(color: Colors.white12, height: 22),
                            Wrap(
                              spacing: 14,
                              runSpacing: 4,
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                for (final link in const [
                                  'Privacy Policy',
                                  'Terms',
                                  'Refund Policy',
                                  'Security Center',
                                  'Contact Us',
                                ])
                                  TextButton(
                                    onPressed: () =>
                                        _showEnterprisePolicySheet(link),
                                    child: Text(
                                      link,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white70,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                const Text(
                                  '\u00A9 2026 TMG Enterprise. All Rights Reserved.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white54,
                                  ),
                                ),
                              ],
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
