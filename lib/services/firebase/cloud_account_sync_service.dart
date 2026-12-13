import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import '../../models/business_model.dart';
import 'firebase_auth_guard.dart';

class CloudAccountSyncService {
  static const String _boxName = 'tmg_cloud_identity_v1';
  static const String defaultBackendBaseUrl = 'https://tmg-render-backend.onrender.com';
  static String? savedCloudEmail;
  static String? savedCloudUid;
  static String? savedCloudBusinessId;
  static bool savedEmailVerified = false;

  static Future<void> ensureLoaded() async {
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      savedCloudEmail = box.get('email')?.toString();
      savedCloudUid = box.get('uid')?.toString();
      savedCloudBusinessId = box.get('businessId')?.toString();
      savedEmailVerified = box.get('emailVerified') == true;
    } catch (e) {
      debugPrint('CloudAccountSyncService load warning: $e');
    }
  }

  static Future<void> persistIdentity({ required String email, String? uid, String? businessId, bool? emailVerified }) async {
    savedCloudEmail = email.trim();
    if (uid != null && uid.isNotEmpty) savedCloudUid = uid;
    if (businessId != null && businessId.isNotEmpty) savedCloudBusinessId = businessId;
    if (emailVerified != null) savedEmailVerified = emailVerified;
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      await box.put('email', savedCloudEmail);
      if (savedCloudUid != null) await box.put('uid', savedCloudUid);
      if (savedCloudBusinessId != null) await box.put('businessId', savedCloudBusinessId);
      await box.put('emailVerified', savedEmailVerified);
    } catch (e) {
      debugPrint('CloudAccountSyncService persist warning: $e');
    }
  }

  // FIX 1: FULL method restored
  static Future<({bool ok, bool emailVerified, String message})> registerAndSendActivation({
    required String email,
    required String password,
    required BusinessModel business,
  }) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || password.trim().length < 6) {
      return (ok: false, emailVerified: false, message: 'Enter a valid email and a password of at least 6 characters.');
    }
    if (!FirebaseAuthGuard.isFirebaseReady) {
      return (ok: false, emailVerified: false, message: 'Cloud is offline. Your workspace is saved locally — try cloud activation when online.');
    }
    try {
      await FirebaseAuthGuard.createOrLinkEmailAccount(email: cleanEmail, password: password.trim());
      await FirebaseAuthGuard.sendEmailVerification();
      await persistIdentity(email: cleanEmail, uid: FirebaseAuthGuard.currentUser?.uid, businessId: business.id, emailVerified: false);
      return (ok: true, emailVerified: false, message: 'Activation link sent to $cleanEmail. Click it, then tap Check Activation.');
    } on FirebaseAuthException catch (e) {
      return (ok: false, emailVerified: false, message: e.message ?? 'Registration failed (${e.code}).');
    } catch (e) {
      return (ok: false, emailVerified: false, message: 'Registration failed: $e');
    }
  }

  static Future<({bool ok, bool emailVerified, String message})> verifyEmailAndProvisionTenant({ required BusinessModel business }) async {
    if (!FirebaseAuthGuard.isFirebaseReady || FirebaseAuthGuard.currentUser == null) {
      return (ok: false, emailVerified: false, message: 'Sign in with your email and password first, then verify activation.');
    }
    try {
      final verified = await FirebaseAuthGuard.reloadAndCheckEmailVerification();
      final user = FirebaseAuthGuard.currentUser;
      await persistIdentity(email: user?.email ?? savedCloudEmail ?? '', uid: user?.uid, businessId: business.id, emailVerified: verified);
      if (!verified) {
        return (ok: false, emailVerified: false, message: 'Email is not verified yet. Check your inbox (and spam folder) for the verification link, then tap Check Activation again.');
      }
      final prov = await provisionVerifiedTenant(business: business);
      return (ok: prov.ok, emailVerified: true, message: prov.message);
    } catch (e) {
      return (ok: false, emailVerified: false, message: 'Verification check failed: $e');
    }
  }

  static Future<({bool ok, String message})> provisionVerifiedTenant({ required BusinessModel business, String backendBaseUrl = defaultBackendBaseUrl }) async {
    try {
      final user = FirebaseAuthGuard.currentUser;
      final token = await user?.getIdToken(true);
      if (token == null || token.isEmpty) return (ok: false, message: 'Missing verified session token.');
      final res = await http.post(
        Uri.parse('$backendBaseUrl/provisionTenantOwner'),
        headers: { 'Authorization': 'Bearer $token', 'Content-Type': 'application/json' },
        body: jsonEncode({ 'businessId': business.id, 'displayName': business.bossName, 'phone': business.phone, 'planName': business.planName, 'currencyCode': business.currencyCode, 'countryCode': business.countryCode, 'isPersonal': business.isPersonal }),
      ).timeout(const Duration(seconds: 18));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 201 || res.statusCode == 200) {
        await persistIdentity(email: user?.email ?? savedCloudEmail ?? '', uid: user?.uid, businessId: business.id, emailVerified: true);
        return (ok: true, message: 'Cloud workspace activated & backed up for cross-device login.');
      }
      return (ok: false, message: (data['error'] ?? 'Cloud tenant sync failed (${res.statusCode})').toString());
    } catch (e) {
      return (ok: false, message: 'Cloud sync network error: $e');
    }
  }

  static Future<({bool ok, bool emailVerified, String message, List<Map<String, dynamic>> tenants})> signInAndFetchTenants({ required String email, required String password, String backendBaseUrl = defaultBackendBaseUrl }) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || password.trim().isEmpty) {
      return (ok: false, emailVerified: false, message: 'Enter your registered email and password.', tenants: const <Map<String, dynamic>>[]);
    }
    if (!FirebaseAuthGuard.isFirebaseReady) {
      return (ok: false, emailVerified: false, message: 'Offline mode active — use your 4-digit PIN to sign in locally.', tenants: const <Map<String, dynamic>>[]);
    }
    try {
      final cred = await FirebaseAuthGuard.signInWithEmail(email: cleanEmail, password: password.trim());
      final verified = await FirebaseAuthGuard.reloadAndCheckEmailVerification();
      final user = FirebaseAuthGuard.currentUser ?? cred.user;
      await persistIdentity(email: cleanEmail, uid: user?.uid, emailVerified: verified);
      if (!verified) {
        await FirebaseAuthGuard.sendEmailVerification();
        return (ok: false, emailVerified: false, message: 'Your email is not activated yet. We just re-sent the verification link to $cleanEmail — click it and tap Check Activation.', tenants: const <Map<String, dynamic>>[]);
      }
      final token = await user?.getIdToken(true);
      if (token == null || token.isEmpty) return (ok: false, emailVerified: true, message: 'Unable to retrieve cloud session token.', tenants: const <Map<String, dynamic>>[]);
      final res = await http.get(Uri.parse('$backendBaseUrl/api/my-tenants'), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 18));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return (ok: false, emailVerified: true, message: (data['error'] ?? 'Failed to load cloud workspaces').toString(), tenants: const <Map<String, dynamic>>[]);
      }
      final rawList = (data['tenants'] as List<dynamic>? ?? const <dynamic>[]).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      if (rawList.isNotEmpty) {
        await persistIdentity(email: cleanEmail, uid: user?.uid, businessId: (rawList.first['id'] ?? '').toString(), emailVerified: true);
      }
      return (
        ok: true,
        emailVerified: true,
        message: rawList.isEmpty ? 'Signed in as $cleanEmail! Your cloud account is verified.' : 'Welcome back! Restored ${rawList.length} cloud workspace(s) for $cleanEmail.',
        tenants: rawList,
      );
    } on FirebaseAuthException catch (e) {
      return (ok: false, emailVerified: false, message: e.message ?? 'Email login failed (${e.code}).', tenants: const <Map<String, dynamic>>[]);
    } catch (e) {
      return (ok: false, emailVerified: false, message: 'Cloud sign-in error: $e', tenants: const <Map<String, dynamic>>[]);
    }
  }
}