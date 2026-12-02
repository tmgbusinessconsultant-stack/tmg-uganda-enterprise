import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../offline/tmg_store.dart';
import 'audit_log_service.dart';

enum EnterpriseSsoProvider {
  googleWorkspace,
  microsoftEntraId,
}

class EnterpriseSsoResult {
  final bool success;
  final String message;
  final String? email;

  const EnterpriseSsoResult({
    required this.success,
    required this.message,
    this.email,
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
        message: '$label SSO requires active Firebase Cloud Auth on this device.',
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

      if (store.businesses.isNotEmpty) {
        final matched = store.businesses.firstWhere(
          (b) =>
              (email.isNotEmpty &&
                  (b.bossName.toLowerCase() == displayName.toLowerCase() ||
                      b.phone.toLowerCase() == email.toLowerCase())) ||
              (displayName.isNotEmpty &&
                  b.bossName.toLowerCase() == displayName.toLowerCase()),
          orElse: () => store.activeBusiness,
        );
        final ok = store.loginAsBossWithTrustedAuth(
          businessId: matched.id,
          authMethod: 'enterprise_sso_${provider.name}',
        );
        if (ok) {
          AuditLogService.record(
            businessId: matched.id,
            actorName: displayName.isNotEmpty ? displayName : email,
            actorRole: 'BOSS',
            action: 'ENTERPRISE_SSO_LOGIN',
            details: 'Signed in via $label ($email)',
          );
          return EnterpriseSsoResult(
            success: true,
            message: 'Signed in via $label as ${email.isNotEmpty ? email : displayName}',
            email: email,
          );
        }
      }

      return EnterpriseSsoResult(
        success: false,
        message:
            'Authenticated with $label ($email), but no workspace is linked yet. Create a workspace first.',
        email: email,
      );
    } on FirebaseAuthException catch (e) {
      return EnterpriseSsoResult(
        success: false,
        message: '$label sign-in cancelled or failed (${e.code}).',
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