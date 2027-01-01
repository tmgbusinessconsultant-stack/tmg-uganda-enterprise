import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('POS-SEC-001 counted cash is blind, not prefilled', () {
    final s = File('lib/features/retail/worker_terminal_screen.dart')
        .readAsStringSync();
    expect(s, contains('final countedCtrl = TextEditingController();'));
    expect(s, isNot(contains('text: expected.toStringAsFixed(0)')));
    expect(s, contains("Key('pos_counted_cash_field')"));
    expect(s, contains('onPressed: countedParsed == null'));
  });
}
