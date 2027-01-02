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

  @override
  String get shellNavHome => 'الرئيسية';

  @override
  String get shellNavStock => 'المخزون';

  @override
  String get shellNavAiCenter => 'مركز الذكاء الاصطناعي';

  @override
  String get shellNavMarket => 'السوق';

  @override
  String get shellNavPointOfSale => 'نقطة البيع';

  @override
  String get shellNavAdmin => 'الإدارة';

  @override
  String get shellNavClients => 'العملاء';

  @override
  String get shellNavOperations => 'العمليات';

  @override
  String get shellNavAiStudio => 'استوديو الذكاء الاصطناعي';

  @override
  String get shellNavLedgerTax => 'دفتر الأستاذ والضرائب';

  @override
  String get shellNavReports => 'التقارير';

  @override
  String get shellNavDocuments => 'المستندات';

  @override
  String get shellNavMyDocs => 'مستنداتي';

  @override
  String get shellNavTeamChat => 'دردشة الفريق';

  @override
  String get posNoAssignedBranch =>
      'لا يوجد فرع مصرح به لهذه الجلسة. يرجى التواصل مع المشرف.';

  @override
  String posActionUnavailable(String terminal) {
    return 'هذا الإجراء غير متاح في $terminal.';
  }

  @override
  String get posShowPin => 'إظهار الرقم السري';

  @override
  String get posHidePin => 'إخفاء الرقم السري';

  @override
  String get posClearSearch => 'مسح البحث';

  @override
  String get posDeleteHeldOrder => 'حذف الطلب المحفوظ';

  @override
  String get posDecreaseQuantity => 'تقليل الكمية';

  @override
  String get posIncreaseQuantity => 'زيادة الكمية';

  @override
  String get shellWorkspace => 'مساحة العمل';

  @override
  String get shellSearch => 'بحث';

  @override
  String get shellSearchShortcut => 'Ctrl+K';

  @override
  String get shellSearchTitle => 'البحث عن وجهة';

  @override
  String get shellSearchHint => 'اكتب اسم الوجهة';

  @override
  String get shellNoSearchResults => 'لا توجد وجهات مطابقة';

  @override
  String get shellNoAccessibleDestinations => 'لا توجد وجهات متاحة';

  @override
  String get shellPermissionRequired =>
      'لا تسمح صلاحياتك الحالية بالتنقل في مساحة العمل.';

  @override
  String get shellBusiness => 'النشاط التجاري';

  @override
  String get shellSelectBusiness => 'تبديل النشاط التجاري';

  @override
  String get shellNoBusiness => 'لم يتم اختيار نشاط تجاري';

  @override
  String get shellBranchContext => 'الفرع الحالي';

  @override
  String get shellAllBranches => 'كل الفروع';

  @override
  String get shellBranchSwitchUnavailable => 'تبديل الفرع غير متاح هنا.';

  @override
  String get shellNotifications => 'الإشعارات';

  @override
  String shellNotificationsCount(int count) {
    return 'الإشعارات ($count)';
  }

  @override
  String get shellAiCopilot => 'مساعد الذكاء الاصطناعي';

  @override
  String shellAccountStatus(String status) {
    return 'حالة الحساب: $status';
  }

  @override
  String get shellProfile => 'الملف الشخصي';

  @override
  String get shellSettings => 'الإعدادات';

  @override
  String get shellLogout => 'تسجيل الخروج';

  @override
  String get shellTheme => 'السمة';

  @override
  String get shellSwitchToLightMode => 'التبديل إلى الوضع الفاتح';

  @override
  String get shellSwitchToDarkMode => 'التبديل إلى الوضع الداكن';

  @override
  String get shellExpandSidebar => 'توسيع الشريط الجانبي';

  @override
  String get shellCollapseSidebar => 'طي الشريط الجانبي';

  @override
  String get shellSync => 'مزامنة';

  @override
  String get shellSyncing => 'جارٍ المزامنة';

  @override
  String get shellSynced => 'اكتملت المزامنة السحابية';

  @override
  String get shellSyncFailed => 'تعذرت المزامنة. تم حفظ التغييرات محليًا.';

  @override
  String shellOfflineQueued(int count) {
    return 'غير متصل · $count في قائمة الانتظار';
  }

  @override
  String get shellOfflineNoQueue => 'غير متصل · تبقى التغييرات محفوظة محليًا';
}
