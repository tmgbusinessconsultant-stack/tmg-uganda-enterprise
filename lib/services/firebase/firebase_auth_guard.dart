import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class FirebaseAuthGuard {
  static String? get currentUid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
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
}
