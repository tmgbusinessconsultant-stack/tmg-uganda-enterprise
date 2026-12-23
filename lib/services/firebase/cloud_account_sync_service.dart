import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import '../../models/business_model.dart';
import 'firebase_auth_guard.dart';

class CloudAccountSyncService {
  static const String _boxName = 'tmg_cloud_identity_v1';

  /// Separated service endpoints by actual deployment target
  static const String defaultBackendBaseUrl = 'https://tmg-render-backend.onrender.com';
  static const String defaultFunctionsBaseUrl = String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: 'https://cloudfunctions.net',
  );

  static String? savedCloudEmail;
  static String? savedCloudUid;
  static String? savedCloudBusinessId;

  /// Display-only cached metadata. Never use alone to authorize cloud writes.
  static bool lastKnownEmailVerified = false;
  static bool get savedEmailVerified => lastKnownEmailVerified;

  static DateTime? _lastVerificationSentAt;
  static const Duration _resendCooldown = Duration(seconds: 60);

  static int get remainingResendCooldownSeconds {
    if (_lastVerificationSentAt == null) return 0;
    final elapsed = DateTime.now().difference(_lastVerificationSentAt!);
    final remaining = _resendCooldown - elapsed;
    return remaining.isNegative ? 0 : remaining.inSeconds;
  }

  static Future<void> ensureLoaded() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      savedCloudEmail = box.get('email')?.toString();
      savedCloudUid = box.get('uid')?.toString();
      if (savedCloudUid != null && savedCloudUid!.isNotEmpty) {
        savedCloudBusinessId =
            box.get('businessId_$savedCloudUid')?.toString() ??
                box.get('businessId')?.toString();
      } else {
        savedCloudBusinessId = box.get('businessId')?.toString();
      }
      lastKnownEmailVerified = box.get('emailVerified') == true;
    } catch (e) {
      debugPrint('CloudAccountSyncService load warning: $e');
    }
  }

  static Future<String?> getLastBusinessIdForUid(String uid) async {
    if (uid.isEmpty) return null;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      return box.get('businessId_$uid')?.toString();
    } catch (_) {
      return null;
    }
  }

  static Future<void> persistIdentity({
    required String email,
    String? uid,
    String? businessId,
    bool? emailVerified,
  }) async {
    savedCloudEmail = email.trim();
    if (uid != null && uid.isNotEmpty) savedCloudUid = uid;
    if (businessId != null && businessId.isNotEmpty) {
      savedCloudBusinessId = businessId;
    }
    if (emailVerified != null) lastKnownEmailVerified = emailVerified;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put('email', savedCloudEmail);
      if (savedCloudUid != null && savedCloudUid!.isNotEmpty) {
        await box.put('uid', savedCloudUid);
        if (savedCloudBusinessId != null && savedCloudBusinessId!.isNotEmpty) {
          await box.put('businessId_$savedCloudUid', savedCloudBusinessId);
        }
      }
      if (savedCloudBusinessId != null && savedCloudBusinessId!.isNotEmpty) {
        await box.put('businessId', savedCloudBusinessId);
      }
      await box.put('emailVerified', lastKnownEmailVerified);
    } catch (e) {
      debugPrint('CloudAccountSyncService persist warning: $e');
    }
  }

  static Future<void> clearCachedIdentity() async {
    savedCloudEmail = null;
    savedCloudUid = null;
    savedCloudBusinessId = null;
    lastKnownEmailVerified = false;
    _lastVerificationSentAt = null;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.delete('email');
      await box.delete('uid');
      await box.delete('businessId');
      await box.delete('emailVerified');
    } catch (e) {
      debugPrint('CloudAccountSyncService clear warning: $e');
    }
  }

  static Future<({bool ok, bool emailVerified, String message})>
      registerAndSendActivation({
    required String email,
    required String password,
    required BusinessModel business,
  }) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || password.trim().length < 6) {
      return (
        ok: false,
        emailVerified: false,
        message: 'Enter a valid email and a password of at least 6 characters.'
      );
    }
    if (!FirebaseAuthGuard.isFirebaseReady) {
      await persistIdentity(
        email: cleanEmail,
        businessId: business.id,
        emailVerified: false,
      );
      return (
        ok: false,
        emailVerified: false,
        message:
            'Cloud is offline. Your workspace is saved locally — tap Activate Cloud when reconnected.'
      );
    }
    try {
      await FirebaseAuthGuard.createOrLinkEmailAccount(
        email: cleanEmail,
        password: password.trim(),
      );
      await FirebaseAuthGuard.sendEmailVerification();
      _lastVerificationSentAt = DateTime.now();

      await persistIdentity(
        email: cleanEmail,
        uid: FirebaseAuthGuard.currentUser?.uid,
        businessId: business.id,
        emailVerified: false,
      );
      return (
        ok: true,
        emailVerified: false,
        message:
            'Activation link sent to $cleanEmail. Click the link in your inbox, then tap "I\'ve Verified, Continue".'
      );
    } on FirebaseAuthException catch (e) {
      return (
        ok: false,
        emailVerified: false,
        message: _friendlyAuthError(e),
      );
    } catch (e) {
      return (
        ok: false,
        emailVerified: false,
        message: 'Registration failed: $e'
      );
    }
  }

  static Future<({bool ok, String message})> resendVerificationEmail() async {
    final waitSeconds = remainingResendCooldownSeconds;
    if (waitSeconds > 0) {
      return (
        ok: false,
        message:
            'Please wait ${waitSeconds}s before requesting another verification link.'
      );
    }
    final user = FirebaseAuthGuard.currentUser;
    if (user == null || user.isAnonymous) {
      return (
        ok: false,
        message: 'Sign in with your email and password first.'
      );
    }
    try {
      final alreadyVerified =
          await FirebaseAuthGuard.reloadAndCheckEmailVerification();
      if (alreadyVerified) {
        return (
          ok: true,
          message:
              'Your email is already verified! Tap "I\'ve Verified, Continue".'
        );
      }
      await FirebaseAuthGuard.sendEmailVerification();
      _lastVerificationSentAt = DateTime.now();
      return (
        ok: true,
        message:
            'A fresh verification link was sent to ${user.email}. Check your inbox and spam folder.'
      );
    } on FirebaseAuthException catch (e) {
      return (ok: false, message: _friendlyAuthError(e));
    } catch (e) {
      return (ok: false, message: 'Could not resend verification email: $e');
    }
  }

  static Future<({bool ok, bool emailVerified, String message})>
      verifyEmailAndProvisionTenant({required BusinessModel business}) async {
    if (!FirebaseAuthGuard.isFirebaseReady ||
        FirebaseAuthGuard.currentUser == null) {
      return (
        ok: false,
        emailVerified: false,
        message:
            'Sign in with your email and password first, then verify activation.'
      );
    }
    try {
      final verified =
          await FirebaseAuthGuard.reloadAndCheckEmailVerification();
      final user = FirebaseAuthGuard.currentUser;
      await persistIdentity(
        email: user?.email ?? savedCloudEmail ?? '',
        uid: user?.uid,
        businessId: business.id,
        emailVerified: verified,
      );
      if (!verified) {
        return (
          ok: false,
          emailVerified: false,
          message:
              'Email is not verified yet. Open the link sent to ${user?.email ?? savedCloudEmail}, then tap "I\'ve Verified, Continue".'
        );
      }
      final prov = await provisionVerifiedTenant(business: business);
      return (ok: prov.ok, emailVerified: true, message: prov.message);
    } catch (e) {
      return (
        ok: false,
        emailVerified: false,
        message: 'Verification check failed: $e'
      );
    }
  }

  static Future<({bool ok, String message})> requestEmailChange({
    required String currentPassword,
    required String newEmail,
    required BusinessModel business,
  }) async {
    final cleanNew = newEmail.trim();
    if (!cleanNew.contains('@') || currentPassword.trim().isEmpty) {
      return (
        ok: false,
        message: 'Enter your current password and a valid new email address.'
      );
    }
    if (!FirebaseAuthGuard.isFirebaseReady ||
        FirebaseAuthGuard.currentUser == null ||
        FirebaseAuthGuard.currentUser!.isAnonymous) {
      return (
        ok: false,
        message: 'Sign in to your active cloud account before changing your email address.'
      );
    }
    try {
      await FirebaseAuthGuard.reauthenticateAndVerifyNewEmail(
        currentPassword: currentPassword,
        newEmail: cleanNew,
      );
      await persistIdentity(
        email: cleanNew,
        uid: FirebaseAuthGuard.currentUser?.uid,
        businessId: business.id,
        emailVerified: false,
      );
      return (
        ok: true,
        message:
            'Verification link sent to $cleanNew. Open the link in your new inbox to finalize the email change while keeping your existing workspace.'
      );
    } on FirebaseAuthException catch (e) {
      return (ok: false, message: _friendlyAuthError(e));
    } catch (e) {
      return (ok: false, message: 'Email change failed: $e');
    }
  }

  static Future<({bool ok, String message})> provisionVerifiedTenant({
    required BusinessModel business,
    String? backendBaseUrl,
  }) async {
    if (!FirebaseAuthGuard.hasVerifiedEmailIdentity) {
      return (
        ok: false,
        message: 'Email verification is required before cloud provisioning.'
      );
    }
    final resolvedBaseUrl = (backendBaseUrl != null &&
            backendBaseUrl.trim().isNotEmpty &&
            !backendBaseUrl.contains('cloudfunctions.net'))
        ? backendBaseUrl.trim()
        : defaultBackendBaseUrl;
    try {
      final user = FirebaseAuthGuard.currentUser;
      final token = await user?.getIdToken(true);
      if (token == null || token.isEmpty) {
        return (ok: false, message: 'Missing verified session token.');
      }
      final res = await http
          .post(
            Uri.parse('$resolvedBaseUrl/provisionTenantOwner'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'businessId': business.id,
              'displayName': business.bossName,
              'phone': business.phone,
              'planName': business.planName,
              'currencyCode': business.currencyCode,
              'countryCode': business.countryCode,
              'isPersonal': business.isPersonal,
            }),
          )
          .timeout(const Duration(seconds: 18));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 201 || res.statusCode == 200) {
        await persistIdentity(
          email: user?.email ?? savedCloudEmail ?? '',
          uid: user?.uid,
          businessId: business.id,
          emailVerified: true,
        );
        return (
          ok: true,
          message:
              'Cloud workspace activated & backed up for cross-device login.'
        );
      }
      return (
        ok: false,
        message:
            (data['error'] ?? 'Cloud tenant sync failed (${res.statusCode})')
                .toString()
      );
    } catch (e) {
      return (ok: false, message: 'Cloud sync network error: $e');
    }
  }

  static Future<
      ({
        bool ok,
        bool emailVerified,
        bool needsEmailVerification,
        String message,
        List<Map<String, dynamic>> tenants,
        String? preferredBusinessId,
      })> signInAndFetchTenants({
    required String email,
    required String password,
    String backendBaseUrl = defaultBackendBaseUrl,
  }) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || password.trim().isEmpty) {
      return (
        ok: false,
        emailVerified: false,
        needsEmailVerification: false,
        message: 'Enter your registered email and password.',
        tenants: const <Map<String, dynamic>>[],
        preferredBusinessId: null,
      );
    }
    if (!FirebaseAuthGuard.isFirebaseReady) {
      return (
        ok: false,
        emailVerified: false,
        needsEmailVerification: false,
        message:
            'Offline mode active — use your local device PIN or offline workspace.',
        tenants: const <Map<String, dynamic>>[],
        preferredBusinessId: null,
      );
    }
    try {
      final cred = await FirebaseAuthGuard.signInWithEmail(
        email: cleanEmail,
        password: password.trim(),
      );
      final verified =
          await FirebaseAuthGuard.reloadAndCheckEmailVerification();
      final user = FirebaseAuthGuard.currentUser ?? cred.user;
      final uid = user?.uid ?? '';
      await persistIdentity(
        email: cleanEmail,
        uid: uid,
        emailVerified: verified,
      );

      if (!verified) {
        return (
          ok: false,
          emailVerified: false,
          needsEmailVerification: true,
          message:
              'Email not verified yet for $cleanEmail. Click the link in your inbox, then tap "I\'ve Verified, Continue" or "Resend Verification".',
          tenants: const <Map<String, dynamic>>[],
          preferredBusinessId: null,
        );
      }

      final token = await user?.getIdToken(true);
      if (token == null || token.isEmpty) {
        return (
          ok: false,
          emailVerified: true,
          needsEmailVerification: false,
          message: 'Unable to retrieve cloud session token.',
          tenants: const <Map<String, dynamic>>[],
          preferredBusinessId: null,
        );
      }

      final res = await http
          .get(
            Uri.parse('$backendBaseUrl/api/my-tenants'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 18));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return (
          ok: false,
          emailVerified: true,
          needsEmailVerification: false,
          message:
              (data['error'] ?? 'Failed to load cloud workspaces').toString(),
          tenants: const <Map<String, dynamic>>[],
          preferredBusinessId: null,
        );
      }

      final rawList = (data['tenants'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();

      String? resolvedBusinessId;
      if (rawList.isNotEmpty) {
        final uidLastBiz = await getLastBusinessIdForUid(uid);
        final hasPrevious = uidLastBiz != null &&
            rawList.any((t) => (t['id'] ?? '').toString() == uidLastBiz);
        resolvedBusinessId = hasPrevious
            ? uidLastBiz
            : (rawList.first['id'] ?? '').toString();

        await persistIdentity(
          email: cleanEmail,
          uid: uid,
          businessId: resolvedBusinessId,
          emailVerified: true,
        );
      }

      return (
        ok: true,
        emailVerified: true,
        needsEmailVerification: false,
        message: rawList.isEmpty
            ? 'Signed in as $cleanEmail! Your cloud account is verified.'
            : 'Welcome back! Restored ${rawList.length} cloud workspace(s) for $cleanEmail.',
        tenants: rawList,
        preferredBusinessId: resolvedBusinessId,
      );
    } on FirebaseAuthException catch (e) {
      return (
        ok: false,
        emailVerified: false,
        needsEmailVerification: false,
        message: _friendlyAuthError(e),
        tenants: const <Map<String, dynamic>>[],
        preferredBusinessId: null,
      );
    } catch (e) {
      return (
        ok: false,
        emailVerified: false,
        needsEmailVerification: false,
        message: 'Cloud sign-in error: $e',
        tenants: const <Map<String, dynamic>>[],
        preferredBusinessId: null,
      );
    }
  }

  static String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'too-many-requests':
        return 'Too many attempts. Please wait a minute before trying again.';
      case 'user-not-found':
      case 'invalid-credential':
      case 'wrong-password':
        return 'Incorrect email or password. Use "Forgot Password" to recover your account.';
      case 'email-already-in-use':
        return 'An account already exists with this email. Sign in to restore your workspace.';
      case 'network-request-failed':
        return 'No internet connection. Use your local device PIN to work offline.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }
}
