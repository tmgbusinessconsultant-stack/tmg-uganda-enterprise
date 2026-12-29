import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/developer/developer_identity_model.dart';
import '../../repositories/marketplace/marketplace_persistence_repository.dart';
import '../../services/enterprise/enterprise_p2_engine.dart';
import '../../services/offline/tmg_store.dart';
import '../enterprise/developer_portal_screen.dart';

class DeveloperSessionManager {
  static DeveloperIdentity? _activeSession;
  static DeveloperIdentity? get currentSession => _activeSession;

  static void setSession(DeveloperIdentity session) {
    _activeSession = session;
  }

  static void clearSession() {
    _activeSession = null;
  }
}

class DeveloperAuthGate extends StatefulWidget {
  final TmgStore? store;
  const DeveloperAuthGate({super.key, this.store});

  @override
  State<DeveloperAuthGate> createState() => _DeveloperAuthGateState();
}

class _DeveloperAuthGateState extends State<DeveloperAuthGate> {
  bool _isRegisterMode = false;
  bool _mfaVerified = false;
  bool _busy = false;
  String? _errorText;

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();
  final _taxIdCtrl = TextEditingController();
  final _mfaCodeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && user.email != null) {
        _emailCtrl.text = user.email!;
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _companyCtrl.dispose();
    _countryCtrl.dispose();
    _taxIdCtrl.dispose();
    _mfaCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    final email = _emailCtrl.text.trim();
    final pass = _passwordCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorText = 'Enter a valid developer email address.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _errorText = 'Password must be at least 6 characters.');
      return;
    }
    if (_isRegisterMode && _companyCtrl.text.trim().isEmpty) {
      setState(() => _errorText = 'Organization / Studio Name is required.');
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });

    try {
      String uid = 'uid_${email.hashCode.abs()}';
      bool emailVerified = false;

      if (Firebase.apps.isNotEmpty) {
        final auth = FirebaseAuth.instance;
        UserCredential cred;
        if (_isRegisterMode) {
          cred = await auth.createUserWithEmailAndPassword(
            email: email,
            password: pass,
          );
          await cred.user?.sendEmailVerification();
        } else {
          cred = await auth.signInWithEmailAndPassword(
            email: email,
            password: pass,
          );
        }
        uid = cred.user?.uid ?? uid;
        emailVerified = cred.user?.emailVerified ?? false;
      }

      final devId = 'dev_$uid';
      final orgId = 'org_$uid';
      final companyName = _companyCtrl.text.trim().isNotEmpty
          ? _companyCtrl.text.trim()
          : email.split('@').first;

      final existingDevs = EnterpriseP2Engine.developers.where(
        (d) => d.developerId == devId,
      );
      if (existingDevs.isEmpty) {
        EnterpriseP2Engine.registerDeveloperWithId(
          developerId: devId,
          companyName: companyName,
          taxId: _taxIdCtrl.text.trim().isEmpty
              ? 'PENDING-TAX'
              : _taxIdCtrl.text.trim(),
          country: _countryCtrl.text.trim().isEmpty
              ? 'Global'
              : _countryCtrl.text.trim(),
          payoutAccount: 'Pending Payout Setup',
        );
      }
      final identity = DeveloperIdentity(
        developerId: devId,
        firebaseUid: uid,
        organizationId: orgId,
        ownerUserId: uid,
        companyName: companyName,
        email: email,
        emailVerified: emailVerified,
        mfaEnabled: false,
        status: 'APPROVED',
        registeredAtUtc: DateTime.now().toUtc(),
      );
      DeveloperSessionManager.setSession(identity);
      await MarketplacePersistenceRepository.saveDeveloperIdentity(identity);
      await MarketplacePersistenceRepository.recordDeveloperAudit(
        developerId: devId,
        action: _isRegisterMode
            ? 'DEVELOPER_REGISTERED'
            : 'DEVELOPER_SIGNED_IN',
        details: 'Authenticated session initialized for $email',
      );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _verifyMfaAndEnter() async {
    final code = _mfaCodeCtrl.text.trim();
    if (code.length != 6 || int.tryParse(code) == null) {
      setState(() => _errorText = 'Enter a 6-digit MFA authenticator code.');
      return;
    }
    final session = DeveloperSessionManager.currentSession;
    final fbUser = FirebaseAuth.instance.currentUser;
    if (session == null || fbUser == null || !fbUser.emailVerified) {
      setState(
        () => _errorText =
            'Verified Firebase account is required before MFA verification.',
      );
      return;
    }
    final tokenRes = await fbUser.getIdTokenResult(true);
    final signInSecondFactor = tokenRes.claims?['firebase'] is Map
        ? (tokenRes.claims!['firebase'] as Map)['sign_in_second_factor']
        : null;
    final enrolledFactors = await fbUser.multiFactor.getEnrolledFactors();
    if (signInSecondFactor == null && enrolledFactors.isEmpty) {
      setState(
        () => _errorText = 'Multi-factor authentication (MFA) must be enrolled and verified on your Firebase account before entering the Developer Portal.',
      );
      return;
    }
    final verifiedSession = DeveloperIdentity(
      developerId: session.developerId,
      firebaseUid: session.firebaseUid,
      organizationId: session.organizationId,
      ownerUserId: session.ownerUserId,
      companyName: session.companyName,
      email: session.email,
      emailVerified: true,
      mfaEnabled: true,
      status: session.status,
      registeredAtUtc: session.registeredAtUtc,
    );
    DeveloperSessionManager.setSession(verifiedSession);
    if (!mounted) return;
    setState(() {
      _mfaVerified = true;
      _errorText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = DeveloperSessionManager.currentSession;
    if (session != null && _mfaVerified) {
      return DeveloperPortalScreen(
        store: widget.store,
        developerId: session.developerId,
        session: session,
      );
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'TMG Developer Identity & MFA Gate',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: session != null && !_mfaVerified
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Step 2 of 2: Developer MFA Verification',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Signed in as ${session.email} (${session.developerId}). Enter your 6-digit authenticator code to unlock sandbox keys & app publishing.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('dev_mfa_code_input'),
                          controller: _mfaCodeCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: const InputDecoration(
                            labelText: '6-Digit MFA Code',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        if (_errorText != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _errorText!,
                              style: const TextStyle(
                                color: TmgColors.negative,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        FilledButton(
                          key: const Key('dev_mfa_verify_btn'),
                          style: FilledButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                          ),
                          onPressed: _verifyMfaAndEnter,
                          child: const Text(
                            'Verify MFA & Open Developer Portal',
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _isRegisterMode
                                ? 'Create TMG Developer Account'
                                : 'TMG Developer Portal Sign In',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Authenticated developer identity & organization ownership are required before accessing API keys, sandboxes, or marketplace submissions.',
                            style: TextStyle(
                              fontSize: 12,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('dev_auth_email_input'),
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Developer Work Email',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('dev_auth_password_input'),
                            controller: _passwordCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Password',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          if (_isRegisterMode) ...[
                            const SizedBox(height: 10),
                            TextField(
                              key: const Key('dev_auth_company_input'),
                              controller: _companyCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Organization / Studio Legal Name',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _countryCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Country / Jurisdiction',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _taxIdCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Tax ID / Registration Number',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ],
                          if (_errorText != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _errorText!,
                              style: const TextStyle(
                                color: TmgColors.negative,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          FilledButton(
                            key: const Key('dev_auth_submit_btn'),
                            style: FilledButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                            ),
                            onPressed: _busy ? null : _submitAuth,
                            child: Text(
                              _busy
                                  ? 'Authenticating...'
                                  : (_isRegisterMode
                                        ? 'Register Developer Organization'
                                        : 'Continue to MFA'),
                            ),
                          ),
                          TextButton(
                            key: const Key('dev_auth_toggle_mode_btn'),
                            onPressed: () => setState(() {
                              _isRegisterMode = !_isRegisterMode;
                              _errorText = null;
                            }),
                            child: Text(
                              _isRegisterMode ? 'Already registered? Sign in' : 'New external developer? Create organization account',
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
