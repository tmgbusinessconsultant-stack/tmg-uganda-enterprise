// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swahili (`sw`).
class AppLocalizationsSw extends AppLocalizations {
  AppLocalizationsSw([String locale = 'sw']) : super(locale);

  @override
  String get appTitle => 'TMG Enterprise';

  @override
  String get receiptTitle => 'RISITI RASMI YA MAUZO';

  @override
  String get receiptNumberLabel => 'Nambari ya Risiti';

  @override
  String get dateLabel => 'Tarehe';

  @override
  String get customerLabel => 'Mteja';

  @override
  String get subtotalLabel => 'Jumla Ndogo';

  @override
  String get totalPaidLabel => 'JUMLA ILIYOLIPWA';

  @override
  String get paymentMethodLabel => 'Njia ya Malipo';

  @override
  String get refundPolicyVerified =>
      'Marejesho au kubadilisha bidhaa hukubaliwa ndani ya siku 7 ukiwa na risiti halisi na bidhaa ikiwa haijafunguliwa.';

  @override
  String get paymentReminderVerified =>
      'Ukumbusho wa kirafiki wa kulipa salio la ankara yako kupitia njia rasmi zilizoidhinishwa na kampuni.';
}
