// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ganda Luganda (`lg`).
class AppLocalizationsLg extends AppLocalizations {
  AppLocalizationsLg([String locale = 'lg']) : super(locale);

  @override
  String get appTitle => 'TMG Enterprise';

  @override
  String get receiptTitle => 'LISIITI ENTONGOLE EY\'OKUTUNDA';

  @override
  String get receiptNumberLabel => 'Ennamba ya Lisiiti';

  @override
  String get dateLabel => 'Ennaku z\'omwezi';

  @override
  String get customerLabel => 'Kasitoma';

  @override
  String get subtotalLabel => 'Omuwendo Omutono';

  @override
  String get totalPaidLabel => 'OMUWENDO GWONNA OGUSASUDDWA';

  @override
  String get paymentMethodLabel => 'Engeri y\'Okusasula';

  @override
  String get refundPolicyVerified =>
      'Okuzzaayo oba okukyusa ebintu kukkirizibwa mu nnaku 7 nga olina lisiiti entongole era nga ebintu tebisumuluddwa.';

  @override
  String get paymentReminderVerified =>
      'Okujjukiza mu mukwano okusasula ebbanja lyo eryasigala ng\'oyita mu makubo ga kkampuni amakkirize.';
}
