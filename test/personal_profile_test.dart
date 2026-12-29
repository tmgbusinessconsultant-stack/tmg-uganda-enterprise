import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/personal_profile.dart';

void main() {
  test('personal profile usable only with identity + contact', () {
    expect(
      const PersonalProfile(
        uid: 'u1',
        displayName: 'Amina',
        phone: '+256700000000',
      ).isUsableForOrder,
      isTrue,
    );
    expect(
      const PersonalProfile(
        uid: '',
        displayName: 'Amina',
        phone: '+256700000000',
      ).isUsableForOrder,
      isFalse,
    );
    expect(const PersonalProfile(uid: 'u1').isUsableForOrder, isFalse);
  });
  test('bare phone/email match is not a verified link method', () {
    expect(isVerifiedLinkMethod('phone_match'), isFalse);
    expect(isVerifiedLinkMethod('email_match'), isFalse);
    expect(isVerifiedLinkMethod('phone_otp_verified'), isTrue);
  });
  test('profile round trip', () {
    const p = PersonalProfile(
      uid: 'u1',
      displayName: 'Amina',
      email: 'A@B.COM',
      countryCode: 'ug',
    );
    final back = PersonalProfile.fromMap('u1', p.toMap());
    expect(back.email, 'a@b.com');
    expect(back.countryCode, 'UG');
  });
}
