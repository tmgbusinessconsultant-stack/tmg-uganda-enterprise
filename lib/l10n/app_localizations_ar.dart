// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'تي إم جي إنتربرايز';

  @override
  String get receiptTitle => 'إيصال مبيعات رسمي';

  @override
  String get receiptNumberLabel => 'رقم الإيصال';

  @override
  String get dateLabel => 'التاريخ';

  @override
  String get customerLabel => 'العميل';

  @override
  String get subtotalLabel => 'المجموع الفرعي';

  @override
  String get totalPaidLabel => 'الإجمالي المدفوع';

  @override
  String get paymentMethodLabel => 'طريقة الدفع';

  @override
  String get refundPolicyVerified =>
      'يُقبل الاسترجاع أو الاستبدال خلال 7 أيام من تاريخ الشراء بشرط إحضار الإيصال الأصلي وبحالة سليمة.';

  @override
  String get paymentReminderVerified =>
      'تذكير ودي بسداد الرصيد المستحق على الفاتورة عبر قنوات الدفع المعتمدة لدى الشركة.';
}
