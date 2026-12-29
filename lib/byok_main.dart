import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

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

class BuyerActorSessionResolution {
  final String uid;
  final String businessId;
  final String businessName;
  final String branchId;
  final String roleCode;
  final String deviceId;
  final List<String> permissions;
  final bool isCustomActorSession;

  const BuyerActorSessionResolution({
    required this.uid,
    required this.businessId,
    required this.businessName,
    required this.branchId,
    required this.roleCode,
    required this.deviceId,
    required this.permissions,
    required this.isCustomActorSession,
  });

  bool get canGenerate =>
      isCustomActorSession && permissions.contains('documents.write');

  bool get canApprove =>
      isCustomActorSession && permissions.contains('documents.approve');
}

class BuyerAuthenticatedWorkspaceGate extends StatefulWidget {
  final String? businessIdOverride;
  final String? backendBaseUrlOverride;
  final http.Client? httpClientOverride;
  final Future<BuyerActorSessionResolution?> Function(User user, String bizId)?
  sessionResolverOverride;
  final Stream<User?>? authStateStreamOverride;
  final Future<void> Function(
    String email,
    String password,
    String businessId,
    String deviceId,
  )?
  signInOverride;
  final Future<void> Function()? signOutOverride;

  const BuyerAuthenticatedWorkspaceGate({
    super.key,
    this.businessIdOverride,
    this.backendBaseUrlOverride,
    this.httpClientOverride,
    this.sessionResolverOverride,
    this.authStateStreamOverride,
    this.signInOverride,
    this.signOutOverride,
  });

  @override
  State<BuyerAuthenticatedWorkspaceGate> createState() =>
      _BuyerAuthenticatedWorkspaceGateState();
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
  String _deviceId = '';

  @override
  void initState() {
    super.initState();
    if (widget.businessIdOverride != null &&
        widget.businessIdOverride!.trim().isNotEmpty) {
      _bizCtrl.text = widget.businessIdOverride!.trim();
    }
    _initDeviceId();
  }

  Future<void> _initDeviceId() async {
    try {
      final box = await Hive.openBox<String>('tmg_byok_device_v1');
      var stored = box.get('device_id') ?? '';
      if (stored.trim().isEmpty) {
        final rnd = Random.secure();
        final suffix = List<int>.generate(
          12,
          (_) => rnd.nextInt(16),
        ).map((n) => n.toRadixString(16)).join();
        stored = 'byok_dev_$suffix';
        await box.put('device_id', stored);
      }
      if (mounted) {
        setState(() => _deviceId = stored);
      } else {
        _deviceId = stored;
      }
    } catch (_) {
      _deviceId = 'byok_dev_ephemeral';
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _bizCtrl.dispose();
    super.dispose();
  }

  String get _resolvedBackendBase {
    final override = (widget.backendBaseUrlOverride ?? '').trim();
    if (override.isNotEmpty) {
      return override.endsWith('/')
          ? override.substring(0, override.length - 1)
          : override;
    }
    return BuyerBackendConfig.normalizedBaseUrl;
  }

  Future<BuyerActorSessionResolution?> _verifyCustomActorClaims(
    User user,
    String expectedBizId,
  ) async {
    if (widget.sessionResolverOverride != null) {
      return widget.sessionResolverOverride!(user, expectedBizId);
    }
    final tokenResult = await user.getIdTokenResult();
    final claims = tokenResult.claims ?? const <String, dynamic>{};
    final isCustomProvider = tokenResult.signInProvider == 'custom';
    final actorSession = claims['actorSession'] == true;
    final claimBiz = (claims['businessId'] ?? '').toString().trim();
    final claimRole = (claims['role'] ?? '').toString().trim().toUpperCase();
    final claimBranch = (claims['branchId'] ?? '').toString().trim();
    final claimDevice = (claims['deviceId'] ?? '').toString().trim();

    if (!isCustomProvider ||
        !actorSession ||
        claimBiz.isEmpty ||
        claimBiz != expectedBizId ||
        claimRole.isEmpty ||
        claimBranch.isEmpty ||
        claimDevice.isEmpty) {
      return null;
    }

    final rawPerms = claims['permissions'];
    if (rawPerms is! List) {
      return null;
    }
    final perms = rawPerms
        .map((p) => p.toString().trim())
        .where((p) => p.isNotEmpty)
        .toList();

    return BuyerActorSessionResolution(
      uid: user.uid,
      businessId: claimBiz,
      businessName: BuyerBackendConfig.appBrandName,
      branchId: claimBranch,
      roleCode: claimRole,
      deviceId: claimDevice,
      permissions: perms,
      isCustomActorSession: true,
    );
  }

  Future<void> _handleSignIn() async {
    setState(() {
      _signingIn = true;
      _authError = null;
    });
    final client = widget.httpClientOverride ?? http.Client();
    final shouldClose = widget.httpClientOverride == null;
    try {
      final bizId = _bizCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final pass = _passCtrl.text;
      if (bizId.isEmpty || email.isEmpty || pass.isEmpty) {
        throw StateError('Business ID, email, and password are required.');
      }

      if (_deviceId.isEmpty) {
        await _initDeviceId();
      }

      if (widget.signInOverride != null) {
        await widget.signInOverride!(email, pass, bizId, _deviceId);
        return;
      }

      if (Firebase.apps.isEmpty) {
        throw StateError(
          'Buyer Firebase project is not initialized. Configure firebase_options.dart first.',
        );
      }

      // 1. Authenticate initial Firebase email/password identity
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );
      final initialUser = cred.user;
      final idToken = await initialUser?.getIdToken();
      if (initialUser == null || idToken == null || idToken.trim().isEmpty) {
        await FirebaseAuth.instance.signOut();
        throw StateError('Failed to obtain verified Firebase ID token.');
      }

      // 2. Exchange ID token on trusted buyer backend for custom actor session token
      final sessionUri = Uri.parse(
        '$_resolvedBackendBase/api/auth/establish-actor-session',
      );
      final resp = await client
          .post(
            sessionUri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${idToken.trim()}',
            },
            body: jsonEncode({'businessId': bizId, 'deviceId': _deviceId}),
          )
          .timeout(const Duration(seconds: 25));

      if (resp.statusCode != 200) {
        await FirebaseAuth.instance.signOut();
        String msg = 'Actor session denied (HTTP ${resp.statusCode}).';
        try {
          final parsed = jsonDecode(resp.body) as Map<String, dynamic>;
          if (parsed['error'] != null) msg = parsed['error'].toString();
        } catch (_) {}
        throw StateError(msg);
      }

      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final customToken = (decoded['customToken'] ?? '').toString().trim();
      if (customToken.isEmpty) {
        await FirebaseAuth.instance.signOut();
        throw StateError('Backend did not return a valid custom actor token.');
      }

      // 3. Establish custom actor session in FirebaseAuth
      await FirebaseAuth.instance.signInWithCustomToken(customToken);
    } catch (e) {
      // P0-05: Ensure failed session establishment never leaves a partial Firebase session
      if (widget.signInOverride == null && Firebase.apps.isNotEmpty) {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _authError = e.toString());
      }
    } finally {
      if (shouldClose) client.close();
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
                color: TmgColors.negative,
                fontWeight: FontWeight.w700,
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
              foregroundColor: TmgColors.onBrand,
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
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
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
                          style: const TextStyle(color: TmgColors.negative),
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
        return FutureBuilder<BuyerActorSessionResolution?>(
          future: bizId.isEmpty
              ? Future<BuyerActorSessionResolution?>.value(null)
              : _verifyCustomActorClaims(user, bizId),
          builder: (context, memSnap) {
            if (memSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final session = memSnap.data;
            if (session == null || !session.isCustomActorSession) {
              return Scaffold(
                appBar: AppBar(title: const Text('Actor Session Required')),
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Fail-Closed Security Gate: Verified custom actor session and trusted device claims are required.',
                        style: TextStyle(color: TmgColors.negative),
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
              businessId: session.businessId,
              businessName: session.businessName,
              branchId: session.branchId,
              currencyCode: BuyerBackendConfig.defaultCurrencyCode,
              userId: session.uid,
              userRoleCode: session.roleCode,
              canGenerateCampaign: session.canGenerate,
              canApproveCampaign: session.canApprove,
            );

            return Scaffold(
              appBar: AppBar(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
                title: Text(session.businessName),
                actions: [
                  IconButton(
                    key: const Key('byok_sign_out_btn'),
                    tooltip: 'Sign Out & Purge Tenant Cache',
                    icon: const Icon(Icons.logout),
                    onPressed: () => _handleSignOut(session.businessId),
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
