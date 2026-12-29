/// One Firebase UID, many workspaces. Personal (customer) profile lives
/// under users/{uid}; business/supplier/driver memberships stay in their
/// own collections and are linked, never auto-merged by phone/email.
class PersonalProfile {
  final String uid;
  final String displayName;
  final String email;
  final String phone;
  final String defaultAddress;
  final String countryCode;
  const PersonalProfile({
    required this.uid,
    this.displayName = '',
    this.email = '',
    this.phone = '',
    this.defaultAddress = '',
    this.countryCode = '',
  });
  bool get isUsableForOrder =>
      uid.trim().isNotEmpty &&
      displayName.trim().isNotEmpty &&
      (phone.trim().isNotEmpty || email.trim().isNotEmpty);
  Map<String, dynamic> toMap() => {
    'displayName': displayName.trim(),
    'email': email.trim().toLowerCase(),
    'phone': phone.trim(),
    'defaultAddress': defaultAddress.trim(),
    'countryCode': countryCode.trim().toUpperCase(),
  };
  factory PersonalProfile.fromMap(String uid, Map<String, dynamic> m) =>
      PersonalProfile(
        uid: uid,
        displayName: m['displayName']?.toString() ?? '',
        email: m['email']?.toString() ?? '',
        phone: m['phone']?.toString() ?? '',
        defaultAddress: m['defaultAddress']?.toString() ?? '',
        countryCode: m['countryCode']?.toString() ?? '',
      );
}

/// Link record shape (server-written only, see firestore.rules):
/// users/{uid}.identityLinks = { customer: {legacyId, linkedAtUtc, method},
///   supplier: {...}, driver: {...} }
/// method must be a verified proof, never a bare phone/email match.
bool isVerifiedLinkMethod(String method) => const {
  'firebase_email_verified',
  'phone_otp_verified',
  'pin_and_otp_verified',
  'admin_reviewed',
}.contains(method.trim());
