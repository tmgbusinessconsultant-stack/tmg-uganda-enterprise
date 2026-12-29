import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/personal_profile.dart';

class IdentityLinkService {
  IdentityLinkService._();
  static String? get currentUid => FirebaseAuth.instance.currentUser?.uid;

  /// Creates/updates users/{uid}.personalProfile for the signed-in person.
  /// Returns null for guests (guest RFQ stays allowed, claimed on signup).
  static Future<PersonalProfile?> ensurePersonalProfile({
    String displayName = '',
    String phone = '',
    String defaultAddress = '',
    String countryCode = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final profile = PersonalProfile(
      uid: user.uid,
      displayName: displayName.trim().isNotEmpty
          ? displayName
          : (user.displayName ?? ''),
      email: user.email ?? '',
      phone: phone.trim().isNotEmpty ? phone : (user.phoneNumber ?? ''),
      defaultAddress: defaultAddress,
      countryCode: countryCode,
    );
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'personalProfile': profile.toMap(),
      'personalProfileUpdatedAtUtc': DateTime.now().toUtc().toIso8601String(),
    }, SetOptions(merge: true));
    return profile;
  }

  static Future<PersonalProfile?> loadPersonalProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final raw = snap.data()?['personalProfile'];
    if (raw is! Map) return null;
    return PersonalProfile.fromMap(user.uid, Map<String, dynamic>.from(raw));
  }
}
