// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'TMG Enterprise';

  @override
  String get receiptTitle => 'BUSINESS RECEIPT';

  @override
  String get receiptNumberLabel => 'Receipt #';

  @override
  String get dateLabel => 'Date';

  @override
  String get customerLabel => 'Customer';

  @override
  String get subtotalLabel => 'Subtotal';

  @override
  String get totalPaidLabel => 'TOTAL PAID';

  @override
  String get paymentMethodLabel => 'Payment Method';

  @override
  String get refundPolicyVerified =>
      'Approved returns and exchanges are accepted within 7 days with original receipt in unopened condition.';

  @override
  String get paymentReminderVerified =>
      'Friendly payment reminder for your open invoice balance. Please settle via approved company channels.';
}
