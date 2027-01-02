import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseAuthGuard {
  static bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  static User? get currentUser {
    try {
      return isFirebaseReady ? FirebaseAuth.instance.currentUser : null;
    } catch (_) {
      return null;
    }
  }

  static bool get hasVerifiedEmailIdentity {
    final user = currentUser;
    return user != null && !user.isAnonymous && user.emailVerified;
  }

  static Future<bool> hasActiveLocalActor({String? businessId}) async {
    final user = currentUser;
    if (user == null || user.isAnonymous) return false;
    final claims =
        (await user.getIdTokenResult()).claims ?? const <String, dynamic>{};
    return claims['actorSession'] == true &&
        (businessId == null || claims['businessId'] == businessId) &&
        claims['role'] is String &&
        claims['branchId'] is String &&
        claims['deviceId'] is String;
  }

  static String? get currentUid {
    return currentUser?.uid;
  }

  static String? get currentEmail {
    return currentUser?.email;
  }

  static Future<void> signOutCurrent() async {
    if (!isFirebaseReady) return;
    await FirebaseAuth.instance.signOut();
  }

  static Future<UserCredential> createOrLinkEmailAccount({
    required String email,
    required String password,
  }) async {
    final auth = FirebaseAuth.instance;
    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );
    final user = auth.currentUser;
    if (user?.isAnonymous ?? false) {
      return user!.linkWithCredential(credential);
    }
    return auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) {
    return FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> sendEmailVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError(
        'Sign in with an email account before requesting verification.',
      );
    }
    if (!user.emailVerified) await user.sendEmailVerification();
  }

  static Future<bool> reloadAndCheckEmailVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return false;
    await user.reload();
    final refreshedUser = FirebaseAuth.instance.currentUser;
    await refreshedUser?.getIdToken(true);
    return refreshedUser?.emailVerified ?? false;
  }

  static Future<void> sendPasswordResetEmail(String email) {
    return FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  static Future<void> reauthenticateAndVerifyNewEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || (user.email ?? '').trim().isEmpty) {
      throw StateError(
        'Sign in with your verified email account before changing email.',
      );
    }
    final cred = EmailAuthProvider.credential(
      email: user.email!.trim(),
      password: currentPassword.trim(),
    );
    await user.reauthenticateWithCredential(cred);
    await user.verifyBeforeUpdateEmail(newEmail.trim());
  }

  /// Ensures the device has a valid Firebase Auth session in the background
  /// without blocking offline startup or requiring extra cashier passwords.
  static Future<String?> ensureSilentSession() async {
    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser != null) {
        return auth.currentUser!.uid;
      }
      final cred = await auth.signInAnonymously();
      return cred.user?.uid;
    } catch (e) {
      debugPrint('TMG Auth Guard offline/skipped: $e');
      return null;
    }
  }

  /// Resolves verified Firebase custom claims for the current signed-in actor.
  /// Returns null when offline, anonymous, or missing required actor claims.
  static Future<Map<String, dynamic>?> resolveVerifiedActorClaims({
    String? expectedBusinessId,
  }) async {
    final user = currentUser;
    if (user == null || user.isAnonymous) return null;
    try {
      final claims =
          (await user.getIdTokenResult()).claims ?? const <String, dynamic>{};
      if (claims['actorSession'] != true) return null;
      final bizId = (claims['businessId'] ?? '').toString().trim();
      final role = (claims['role'] ?? '').toString().trim().toUpperCase();
      final branchId = (claims['branchId'] ?? '').toString().trim();
      final deviceId = (claims['deviceId'] ?? '').toString().trim();
      if (bizId.isEmpty ||
          role.isEmpty ||
          branchId.isEmpty ||
          deviceId.isEmpty) {
        return null;
      }
      if (expectedBusinessId != null &&
          expectedBusinessId.trim().isNotEmpty &&
          bizId != expectedBusinessId.trim()) {
        return null;
      }

      // Permissions originate from the authenticated Firebase actor session.
      // Missing or malformed permissions never grant default authority.
      final rawPermissions = claims['permissions'];
      if (rawPermissions != null && rawPermissions is! List) {
        return null;
      }

      final permissions = <String>{};
      if (rawPermissions is List) {
        for (final permission in rawPermissions) {
          if (permission is! String || permission.trim().isEmpty) {
            return null;
          }
          permissions.add(permission.trim());
        }
      }

      return <String, dynamic>{
        'uid': user.uid,
        'email': user.email,
        'businessId': bizId,
        'role': role,
        'branchId': branchId,
        'deviceId': deviceId,
        'permissions': permissions.toList(growable: false),
      };
    } catch (_) {
      return null;
    }
  }
}
