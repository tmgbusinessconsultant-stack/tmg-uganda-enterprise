import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../offline/tmg_store.dart';
import 'audit_log_service.dart';

enum EnterpriseSsoProvider { googleWorkspace, microsoftEntraId }

class EnterpriseSsoResult {
  final bool success;
  final String message;
  final String? email;
  final String? displayName;
  final bool needsOnboarding;

  const EnterpriseSsoResult({
    required this.success,
    required this.message,
    this.email,
    this.displayName,
    this.needsOnboarding = false,
  });
}

class EnterpriseSsoService {
  static bool get isFirebaseAuthAvailable => Firebase.apps.isNotEmpty;

  static String providerDisplayName(EnterpriseSsoProvider provider) {
    switch (provider) {
      case EnterpriseSsoProvider.googleWorkspace:
        return 'Google Workspace';
      case EnterpriseSsoProvider.microsoftEntraId:
        return 'Microsoft Entra ID';
    }
  }

  static Future<EnterpriseSsoResult> signInWithSso({
    required TmgStore store,
    required EnterpriseSsoProvider provider,
  }) async {
    final label = providerDisplayName(provider);
    if (!isFirebaseAuthAvailable) {
      return EnterpriseSsoResult(
        success: false,
        message:
            '$label SSO requires active Firebase Cloud Auth on this device.',
      );
    }

    try {
      final auth = FirebaseAuth.instance;
      final UserCredential cred;
      if (provider == EnterpriseSsoProvider.googleWorkspace) {
        final googleProvider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile');
        cred = kIsWeb
            ? await auth.signInWithPopup(googleProvider)
            : await auth.signInWithProvider(googleProvider);
      } else {
        final msProvider = OAuthProvider('microsoft.com')
          ..addScope('email')
          ..addScope('profile');
        cred = kIsWeb
            ? await auth.signInWithPopup(msProvider)
            : await auth.signInWithProvider(msProvider);
      }

      final user = cred.user;
      final email = (user?.email ?? '').trim();
      final displayName = (user?.displayName ?? '').trim();
      final actorLabel = displayName.isNotEmpty ? displayName : email;

      // 1. Check Super Admin custom claims or HQ admin email
      Map<String, dynamic> claims = const {};
      try {
        final tokenRes = await user?.getIdTokenResult();
        claims = tokenRes?.claims ?? const {};
      } catch (_) {}

      final rawRoles = claims['roles'];
      final claimRoles = <String>{
        if (rawRoles is List)
          ...rawRoles.map((r) => r.toString().toLowerCase()),
        if (claims['role'] is String) (claims['role'] as String).toLowerCase(),
      };
      final isSuperAdmin =
          claims['admin'] == true ||
          claimRoles.contains('admin') ||
          claimRoles.contains('super_admin') ||
          email.toLowerCase() == 'info@tmgbusinessconsulting.com';

      if (isSuperAdmin && store.loginAsAdmin(store.adminMasterPin)) {
        AuditLogService.record(
          businessId: 'ADMIN_GLOBAL',
          actorName: actorLabel,
          actorRole: 'ADMIN',
          action: 'ENTERPRISE_SSO_ADMIN_LOGIN',
          details: 'Super Admin signed in via $label ($email)',
        );
        return EnterpriseSsoResult(
          success: true,
          message: 'Signed in via $label as TMG Super Admin',
          email: email,
          displayName: displayName,
        );
      }

      // 2. Strict Business Owner (BOSS) match � no shared-device fallback
      final lowerEmail = email.toLowerCase();
      final lowerName = displayName.toLowerCase();
      for (final b in store.businesses) {
        final bossLower = b.bossName.trim().toLowerCase();
        final phoneLower = b.phone.trim().toLowerCase();
        final isBossMatch =
            (lowerEmail.isNotEmpty &&
                (phoneLower == lowerEmail || bossLower == lowerEmail)) ||
            (lowerName.isNotEmpty && bossLower == lowerName);
        if (isBossMatch) {
          final ok = store.loginAsBossWithTrustedAuth(
            businessId: b.id,
            authMethod: 'enterprise_sso_${provider.name}',
          );
          if (ok) {
            AuditLogService.record(
              businessId: b.id,
              actorName: actorLabel,
              actorRole: 'BOSS',
              action: 'ENTERPRISE_SSO_LOGIN',
              details: 'Owner signed in via $label ($email)',
            );
            return EnterpriseSsoResult(
              success: true,
              message: 'Signed in via $label as $actorLabel',
              email: email,
              displayName: displayName,
            );
          }
        }
      }

      // 3. Verified Staff / Supervisor / Manager match -> route to assigned branch terminal
      for (final b in store.businesses) {
        for (final br in b.branches) {
          for (final w in br.workers) {
            final workerLower = w.name.trim().toLowerCase();
            final isWorkerMatch =
                (lowerName.isNotEmpty && workerLower == lowerName) ||
                (lowerEmail.isNotEmpty && workerLower == lowerEmail);
            if (isWorkerMatch) {
              final staffRole =
                  const {
                    'WORKER',
                    'SUPERVISOR',
                    'MANAGER',
                  }.contains(w.role.trim().toUpperCase())
                  ? w.role.trim().toUpperCase()
                  : 'WORKER';
              store.loginAsServerActor(
                businessId: b.id,
                branchId: br.id,
                workerId: w.id,
                role: staffRole,
                displayName: w.name,
              );
              AuditLogService.record(
                businessId: b.id,
                actorName: w.name,
                actorRole: staffRole,
                action: 'ENTERPRISE_SSO_STAFF_LOGIN',
                details:
                    'Staff ($staffRole) signed in via $label ($email) at ${br.name}',
              );
              return EnterpriseSsoResult(
                success: true,
                message: 'Signed in via $label as ${w.name} (${br.name})',
                email: email,
                displayName: displayName,
              );
            }
          }
        }
      }

      // 4. New user with no linked workspace -> trigger workspace onboarding
      return EnterpriseSsoResult(
        success: false,
        needsOnboarding: true,
        email: email,
        displayName: displayName,
        message:
            'Welcome${displayName.isNotEmpty ? ", $displayName" : ""}! Complete your Business or Personal workspace setup below to activate your account.',
      );
    } on FirebaseAuthException catch (e) {
      if (kIsWeb &&
          (e.code == 'popup-blocked' ||
              e.code == 'operation-not-supported-in-this-environment')) {
        try {
          final auth = FirebaseAuth.instance;
          if (provider == EnterpriseSsoProvider.googleWorkspace) {
            await auth.signInWithRedirect(GoogleAuthProvider());
          } else {
            await auth.signInWithRedirect(OAuthProvider('microsoft.com'));
          }
          return EnterpriseSsoResult(
            success: true,
            message: 'Redirecting to $label...',
          );
        } catch (_) {}
      }
      final hint = e.code == 'unauthorized-domain'
          ? 'Add this domain (e.g. 127.0.0.1 / tmgbusinessconsulting.com) in Firebase Console -> Authentication -> Settings -> Authorized domains.'
          : e.code == 'operation-not-allowed'
          ? 'Enable $label in Firebase Console -> Authentication -> Sign-in method.'
          : (e.message ?? e.code);
      return EnterpriseSsoResult(
        success: false,
        message: '$label sign-in failed (${e.code}): $hint',
      );
    } catch (e) {
      return EnterpriseSsoResult(
        success: false,
        message: '$label sign-in unavailable: $e',
      );
    }
  }

  static Future<UserCredential> signInWithApple() async {
    final provider = OAuthProvider('apple.com')
      ..addScope('email')
      ..addScope('name');
    if (kIsWeb) {
      return FirebaseAuth.instance.signInWithPopup(provider);
    }
    return FirebaseAuth.instance.signInWithProvider(provider);
  }
}
