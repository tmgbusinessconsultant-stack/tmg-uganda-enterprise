import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/core/localization/tmg_doc_labels.dart';

void main() {
  test('doc labels complete and distinct', () {
    final all = SupportedLanguage.values.map(TmgDocLabels.of).toList();
    for (final l in all) {
      expect(
        l.receipt.isNotEmpty && l.total.isNotEmpty && l.customer.isNotEmpty,
        isTrue,
      );
    }
    expect(all.map((l) => l.total).toSet().length, 4);
    expect(
      TmgDocLabels.of(SupportedLanguage.arabic).total.runes
          .any((r) => r >= 0x600 && r <= 0x6FF),
      isTrue,
    );
  });
  test('precedence customer beats staff beats business', () {
    expect(
      LanguagePrecedenceEngine.resolve(
        customerManualSelection: SupportedLanguage.arabic,
        staffManualSelection: SupportedLanguage.swahili,
        businessDefaultLanguage: SupportedLanguage.english,
      ),
      SupportedLanguage.arabic,
    );
    expect(
      LanguagePrecedenceEngine.resolve(
        staffManualSelection: SupportedLanguage.luganda,
        businessDefaultLanguage: SupportedLanguage.english,
      ),
      SupportedLanguage.luganda,
    );
    expect(LanguagePrecedenceEngine.resolve(), SupportedLanguage.english);
  });

  test('voucher PO water labels complete + translateKnown', () {
    for (final lang in SupportedLanguage.values) {
      final l = TmgDocLabels.of(lang);
      expect(l.supplier.isNotEmpty && l.tenant.isNotEmpty, isTrue);
      expect(l.purchaseOrder.isNotEmpty && l.deliverTo.isNotEmpty, isTrue);
      expect(l.waterBill.isNotEmpty && l.meterNumber.isNotEmpty, isTrue);
      expect(l.translateKnown('Unknown Name XYZ'), 'Unknown Name XYZ');
    }
    final ar = TmgDocLabels.of(SupportedLanguage.arabic);
    expect(ar.translateKnown('BALANCE OWED:'), endsWith(':'));
    expect(ar.translateKnown('Supplier'), isNot('Supplier'));
    expect(
      TmgDocLabels.of(SupportedLanguage.swahili)
          .translateKnown('Official Rent Receipt'),
      contains('KODI'),
    );
  });
}
