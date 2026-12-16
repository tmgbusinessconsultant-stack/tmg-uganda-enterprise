import 'package:flutter_test/flutter_test.dart';

String quoteFor(String currency, bool needsBattery) {
  return switch (currency) {
    'UGX' => needsBattery ? '145,000 UGX' : '45,000 UGX',
    'KES' => needsBattery ? '6,500 KES' : '2,000 KES',
    'TZS' => needsBattery ? '130,000 TZS' : '40,000 TZS',
    'RWF' => needsBattery ? '68,000 RWF' : '22,000 RWF',
    'QAR' => needsBattery ? '180 QAR' : '60 QAR',
    'AED' => needsBattery ? '185 AED' : '65 AED',
    'SAR' => needsBattery ? '190 SAR' : '65 SAR',
    'EUR' => needsBattery ? '46 EUR' : '16 EUR',
    'GBP' => needsBattery ? '40 GBP' : '14 GBP',
    'INR' => needsBattery ? '4,200 INR' : '1,400 INR',
    'ZAR' => needsBattery ? '920 ZAR' : '320 ZAR',
    _ => needsBattery ? '50 USD' : '18 USD',
  };
}

String normalizePhone(String raw, String dialCode) {
  final digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('+')) return digits;
  if (digits.startsWith('00')) return '+${digits.substring(2)}';
  if (digits.startsWith('0')) return '$dialCode${digits.substring(1)}';
  if (digits.length <= 8) return '$dialCode$digits';
  return '+$digits';
}

double cafeTotal(int elapsedSeconds, double hourlyRate, int pages, double pageRate) {
  return (elapsedSeconds / 3600.0 * hourlyRate) + (pages * pageRate);
}

String formatDuration(int totalSec) {
  final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
  final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
  final s = (totalSec % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

String oemFor(String combined) {
  final c = combined.toLowerCase();
  if (c.contains('samsung') || c.contains('sm-')) return 'Samsung Galaxy';
  if (c.contains('apple') || c.contains('iphone') || c.contains('ipad')) return 'Apple iPhone / iPad';
  if (c.contains('tecno') || c.contains('infinix') || c.contains('itel') || c.contains('transsion')) return 'TECNO / Infinix / itel (Transsion)';
  if (c.contains('xiaomi') || c.contains('redmi') || c.contains('poco')) return 'Xiaomi / Redmi / POCO';
  if (c.contains('pixel') || c.contains('google')) return 'Google Pixel';
  if (c.contains('oppo') || c.contains('oneplus') || c.contains('realme')) return 'OPPO / OnePlus / Realme';
  if (c.contains('huawei') || c.contains('honor')) return 'Huawei / Honor';
  if (c.contains('vivo') || c.contains('iqoo')) return 'vivo / iQOO';
  if (c.contains('nokia') || c.contains('motorola') || c.contains('moto ')) return 'Nokia / Motorola';
  return 'Samsung Galaxy';
}

void main() {
  test('Quote math - battery vs no-battery across currencies', () {
    expect(quoteFor('UGX', true), '145,000 UGX');
    expect(quoteFor('UGX', false), '45,000 UGX');
    expect(quoteFor('QAR', true), '180 QAR');
    expect(quoteFor('QAR', false), '60 QAR');
    expect(quoteFor('USD', true), '50 USD');
    expect(quoteFor('KES', true), '6,500 KES');
    expect(quoteFor('AED', false), '65 AED');
    expect(quoteFor('EUR', true), '46 EUR');
  });
  test('Phone normalize - Qatar 0-prefix, 00-prefix, plus-prefix', () {
    expect(normalizePhone('055123456', '+974'), '+97455123456');
    expect(normalizePhone('0097455123456', '+974'), '+97455123456');
    expect(normalizePhone('+256772123456', '+974'), '+256772123456');
    expect(normalizePhone('55123456', '+974'), '+97455123456');
    expect(normalizePhone('', '+974'), '');
  });
  test('Cafe total - 1hr + 3 pages', () {
    expect(cafeTotal(3600, 15, 3, 1), 18.0);
    expect(cafeTotal(1800, 15, 0, 1), 7.5);
    expect(cafeTotal(0, 15, 5, 2), 10.0);
  });
  test('Duration format', () {
    expect(formatDuration(3661), '01:01:01');
    expect(formatDuration(0), '00:00:00');
    expect(formatDuration(90), '00:01:30');
  });
  test('OEM auto-detect - Transsion, Pixel, Huawei, Nokia', () {
    expect(oemFor('TECNO Spark 10'), 'TECNO / Infinix / itel (Transsion)');
    expect(oemFor('Infinix Note 30'), 'TECNO / Infinix / itel (Transsion)');
    expect(oemFor('Google Pixel 8'), 'Google Pixel');
    expect(oemFor('Huawei P60'), 'Huawei / Honor');
    expect(oemFor('Nokia G22'), 'Nokia / Motorola');
    expect(oemFor('Samsung Galaxy S24'), 'Samsung Galaxy');
    expect(oemFor('Xiaomi Redmi Note 13'), 'Xiaomi / Redmi / POCO');
    expect(oemFor('vivo V29'), 'vivo / iQOO');
  });
}