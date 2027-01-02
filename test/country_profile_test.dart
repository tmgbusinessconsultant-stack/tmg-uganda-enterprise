import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/country_profile.dart';

void main() {
  test('Qatar and Uganda are equal rows', () {
    final qa = CountryRegistry.byIso('QA');
    final ug = CountryRegistry.byIso('UG');
    expect(qa.currencyCode, 'QAR');
    expect(qa.dialCode, '+974');
    expect(qa.timezone, 'Asia/Qatar');
    expect(qa.rtl, isTrue);
    expect(ug.currencyCode, 'UGX');
    expect(ug.dialCode, '+256');
    expect(ug.paymentRails, contains('MTN MoMo'));
  });
  test('unknown country gets global defaults, never Uganda/Qatar', () {
    final p = CountryRegistry.byIso('AF');
    expect(p.iso, 'AF');
    expect(p.paymentRails, contains('Card'));
  });
  test('registry covers every dial country once', () {
    final isos = CountryRegistry.all.map((p) => p.iso).toList();
    expect(isos.toSet().length, isos.length);
    expect(isos.length, greaterThan(100));
  });
}
