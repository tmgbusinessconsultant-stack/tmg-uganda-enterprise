import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/config/buyer_backend_config.dart';
import 'core/config/market_config.dart';
import 'core/theme/app_theme.dart';
import 'features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'features/ai_marketing_studio/domain/contracts/marketing_workspace.dart';
import 'features/ai_marketing_studio/presentation/widgets/marketing_studio_tab.dart';
import 'firebase_options.dart';
import 'services/analytics/tmg_ai_gateway_client.dart';

const Set<String> _kApprovedBuyerModels = <String>{
  'gemini-2.5-flash',
  'gemini-2.5-pro',
};

Future<bool> evaluateBuyerAiGovernance({
  required String businessId,
  required String requestedModel,
}) async {
  if (businessId.trim().isEmpty) return false;
  if (!_kApprovedBuyerModels.contains(requestedModel.trim())) return false;
  return BuyerBackendConfig.validateForBuyerDeployment() == null;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();

  BuyerBackendConfig.enforceBuyerIsolation = true;
  TmgAiGatewayClient.policyEvaluatorOverride = evaluateBuyerAiGovernance;

  final backendErr = BuyerBackendConfig.validateForBuyerDeployment();
  if (backendErr == null && DefaultFirebaseOptions.isConfigured) {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (_) {}
  }

  runApp(const TmgByokMarketingApp());
}

class TmgByokMarketingApp extends StatelessWidget {
  final Widget? homeOverride;

  const TmgByokMarketingApp({super.key, this.homeOverride});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: BuyerBackendConfig.appBrandName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: TmgColors.primaryNavy,
      ),
      home: homeOverride ?? const BuyerAuthenticatedWorkspaceGate(),
    );
  }
}

class BuyerAuthenticatedWorkspaceGate extends StatefulWidget {
  final String? businessIdOverride;
  final String? backendBaseUrlOverride;
  final Future<BuyerMembershipResolution?> Function(String uid, String bizId)?
  membershipLoaderOverride;
  final Stream<User?>? authStateStreamOverride;
  final Future<void> Function(String email, String password)? signInOverride;
  final Future<void> Function()? signOutOverride;

  const BuyerAuthenticatedWorkspaceGate({
    super.key,
    this.businessIdOverride,
    this.backendBaseUrlOverride,
    this.membershipLoaderOverride,
    this.authStateStreamOverride,
    this.signInOverride,
    this.signOutOverride,
  });

  @override
  State<BuyerAuthenticatedWorkspaceGate> createState() =>
      _BuyerAuthenticatedWorkspaceGateState();
}

class BuyerMembershipResolution {
  final String uid;
  final String businessId;
  final String businessName;
  final String roleCode;
  final bool isActive;

  const BuyerMembershipResolution({
    required this.uid,
    required this.businessId,
    required this.businessName,
    required this.roleCode,
    required this.isActive,
  });

  bool get canGenerate =>
      isActive &&
      (roleCode == 'BOSS' || roleCode == 'MANAGER' || roleCode == 'STAFF');

  bool get canApprove =>
      isActive && (roleCode == 'BOSS' || roleCode == 'MANAGER');
}

class _BuyerAuthenticatedWorkspaceGateState
    extends State<BuyerAuthenticatedWorkspaceGate> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _bizCtrl = TextEditingController(
    text: const String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: ''),
  );
  bool _signingIn = false;
  String? _authError;

  @override
  void initState() {
    super.initState();
    if (widget.businessIdOverride != null &&
        widget.businessIdOverride!.trim().isNotEmpty) {
      _bizCtrl.text = widget.businessIdOverride!.trim();
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _bizCtrl.dispose();
    super.dispose();
  }

  Future<BuyerMembershipResolution?> _resolveMembership(
    String uid,
    String bizId,
  ) async {
    if (widget.membershipLoaderOverride != null) {
      return widget.membershipLoaderOverride!(uid, bizId);
    }
    if (Firebase.apps.isEmpty) return null;
    final snap = await FirebaseFirestore.instance
        .collection('businesses')
        .doc(bizId)
        .collection('members')
        .doc(uid)
        .get();
    if (!snap.exists || snap.data() == null) return null;
    final data = snap.data()!;
    final status = (data['status'] ?? '').toString().toUpperCase();
    final role = (data['role'] ?? 'WORKER').toString().toUpperCase();
    final bizName = (data['businessName'] ?? BuyerBackendConfig.appBrandName)
        .toString();
    return BuyerMembershipResolution(
      uid: uid,
      businessId: bizId,
      businessName: bizName,
      roleCode: role,
      isActive: status == 'ACTIVE',
    );
  }

  Future<void> _handleSignIn() async {
    setState(() {
      _signingIn = true;
      _authError = null;
    });
    try {
      final email = _emailCtrl.text.trim();
      final pass = _passCtrl.text;
      if (email.isEmpty || pass.isEmpty) {
        throw StateError('Email and password are required.');
      }
      if (widget.signInOverride != null) {
        await widget.signInOverride!(email, pass);
      } else {
        if (Firebase.apps.isEmpty) {
          throw StateError(
            'Buyer Firebase project is not initialized. Configure firebase_options.dart first.',
          );
        }
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: pass,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _authError = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _signingIn = false);
      }
    }
  }

  Future<void> _handleSignOut(String businessId) async {
    await MarketingRepository(enableCloudSync: false)
        .purgeTenantCache(businessId: businessId);
    if (widget.signOutOverride != null) {
      await widget.signOutOverride!();
    } else if (Firebase.apps.isNotEmpty) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final backendErr = BuyerBackendConfig.validateForBuyerDeployment(
      overrideUrl: widget.backendBaseUrlOverride,
    );
    if (backendErr != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('BYOK Configuration Required')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Fail-Closed Security Gate: $backendErr',
              style: const TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    final Stream<User?> authStream =
        widget.authStateStreamOverride ??
        (Firebase.apps.isEmpty
            ? Stream<User?>.value(null)
            : FirebaseAuth.instance.authStateChanges());

    return StreamBuilder<User?>(
      stream: authStream,
      builder: (context, authSnap) {
        final user = authSnap.data;
        if (user == null) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
              title: Text('${BuyerBackendConfig.appBrandName} — Sign In'),
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Verified Buyer Authentication Required',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('byok_login_business_id'),
                        controller: _bizCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Business Tenant ID',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('byok_login_email'),
                        controller: _emailCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Work Email',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('byok_login_password'),
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (_authError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _authError!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                      const SizedBox(height: 14),
                      ElevatedButton(
                        key: const Key('byok_login_submit_btn'),
                        onPressed: _signingIn ? null : _handleSignIn,
                        child: Text(
                          _signingIn ? 'Signing In...' : 'Sign In to Workspace',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final bizId = _bizCtrl.text.trim();
        return FutureBuilder<BuyerMembershipResolution?>(
          future: bizId.isEmpty
              ? Future<BuyerMembershipResolution?>.value(null)
              : _resolveMembership(user.uid, bizId),
          builder: (context, memSnap) {
            if (memSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final membership = memSnap.data;
            if (membership == null || !membership.isActive) {
              return Scaffold(
                appBar: AppBar(title: const Text('Access Denied')),
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Fail-Closed Security Gate: No active business membership verified for this account.',
                        style: TextStyle(color: Colors.red),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => _handleSignOut(bizId),
                        child: const Text('Sign Out'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final workspace = BuyerMarketingWorkspaceAdapter(
              businessId: membership.businessId,
              businessName: membership.businessName,
              currencyCode: BuyerBackendConfig.defaultCurrencyCode,
              userId: membership.uid,
              userRoleCode: membership.roleCode,
              canGenerateCampaign: membership.canGenerate,
              canApproveCampaign: membership.canApprove,
            );

            return Scaffold(
              appBar: AppBar(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: Colors.white,
                title: Text(membership.businessName),
                actions: [
                  IconButton(
                    key: const Key('byok_sign_out_btn'),
                    tooltip: 'Sign Out & Purge Tenant Cache',
                    icon: const Icon(Icons.logout),
                    onPressed: () => _handleSignOut(membership.businessId),
                  ),
                ],
              ),
              body: SingleChildScrollView(
                child: MarketingStudioTab(
                  workspace: workspace,
                  market: MarketConfig.globalConfig,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
