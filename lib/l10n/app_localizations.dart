import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_lg.dart';
import 'app_localizations_sw.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('lg'),
    Locale('sw'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'TMG Enterprise'**
  String get appTitle;

  /// No description provided for @receiptTitle.
  ///
  /// In en, this message translates to:
  /// **'BUSINESS RECEIPT'**
  String get receiptTitle;

  /// No description provided for @receiptNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Receipt #'**
  String get receiptNumberLabel;

  /// No description provided for @dateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @customerLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customerLabel;

  /// No description provided for @subtotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get subtotalLabel;

  /// No description provided for @totalPaidLabel.
  ///
  /// In en, this message translates to:
  /// **'TOTAL PAID'**
  String get totalPaidLabel;

  /// No description provided for @paymentMethodLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethodLabel;

  /// No description provided for @refundPolicyVerified.
  ///
  /// In en, this message translates to:
  /// **'Approved returns and exchanges are accepted within 7 days with original receipt in unopened condition.'**
  String get refundPolicyVerified;

  /// No description provided for @paymentReminderVerified.
  ///
  /// In en, this message translates to:
  /// **'Friendly payment reminder for your open invoice balance. Please settle via approved company channels.'**
  String get paymentReminderVerified;

  /// No description provided for @shellNavHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get shellNavHome;

  /// No description provided for @shellNavStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get shellNavStock;

  /// No description provided for @shellNavAiCenter.
  ///
  /// In en, this message translates to:
  /// **'AI Center'**
  String get shellNavAiCenter;

  /// No description provided for @shellNavMarket.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get shellNavMarket;

  /// No description provided for @shellNavPointOfSale.
  ///
  /// In en, this message translates to:
  /// **'Point of sale'**
  String get shellNavPointOfSale;

  /// No description provided for @shellNavAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get shellNavAdmin;

  /// No description provided for @shellNavClients.
  ///
  /// In en, this message translates to:
  /// **'Clients'**
  String get shellNavClients;

  /// No description provided for @shellNavOperations.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get shellNavOperations;

  /// No description provided for @shellNavAiStudio.
  ///
  /// In en, this message translates to:
  /// **'AI Studio'**
  String get shellNavAiStudio;

  /// No description provided for @shellNavLedgerTax.
  ///
  /// In en, this message translates to:
  /// **'Ledger & tax'**
  String get shellNavLedgerTax;

  /// No description provided for @shellNavReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get shellNavReports;

  /// No description provided for @shellNavDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get shellNavDocuments;

  /// No description provided for @shellNavMyDocs.
  ///
  /// In en, this message translates to:
  /// **'My documents'**
  String get shellNavMyDocs;

  /// No description provided for @shellNavTeamChat.
  ///
  /// In en, this message translates to:
  /// **'Team Chat'**
  String get shellNavTeamChat;

  /// No description provided for @posNoAssignedBranch.
  ///
  /// In en, this message translates to:
  /// **'No authorized branch is assigned to this session. Contact your supervisor.'**
  String get posNoAssignedBranch;

  /// No description provided for @posActionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This action is unavailable for {terminal}.'**
  String posActionUnavailable(String terminal);

  /// No description provided for @posShowPin.
  ///
  /// In en, this message translates to:
  /// **'Show PIN'**
  String get posShowPin;

  /// No description provided for @posHidePin.
  ///
  /// In en, this message translates to:
  /// **'Hide PIN'**
  String get posHidePin;

  /// No description provided for @posClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get posClearSearch;

  /// No description provided for @posDeleteHeldOrder.
  ///
  /// In en, this message translates to:
  /// **'Delete held order'**
  String get posDeleteHeldOrder;

  /// No description provided for @posDecreaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity'**
  String get posDecreaseQuantity;

  /// No description provided for @posIncreaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity'**
  String get posIncreaseQuantity;

  /// No description provided for @shellWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get shellWorkspace;

  /// No description provided for @shellSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get shellSearch;

  /// No description provided for @shellSearchShortcut.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+K'**
  String get shellSearchShortcut;

  /// No description provided for @shellSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search destinations'**
  String get shellSearchTitle;

  /// No description provided for @shellSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a destination name'**
  String get shellSearchHint;

  /// No description provided for @shellNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching destinations'**
  String get shellNoSearchResults;

  /// No description provided for @shellNoAccessibleDestinations.
  ///
  /// In en, this message translates to:
  /// **'No destinations are available'**
  String get shellNoAccessibleDestinations;

  /// No description provided for @shellPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Your current access does not allow workspace navigation.'**
  String get shellPermissionRequired;

  /// No description provided for @shellBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get shellBusiness;

  /// No description provided for @shellSelectBusiness.
  ///
  /// In en, this message translates to:
  /// **'Switch business'**
  String get shellSelectBusiness;

  /// No description provided for @shellNoBusiness.
  ///
  /// In en, this message translates to:
  /// **'No business selected'**
  String get shellNoBusiness;

  /// No description provided for @shellBranchContext.
  ///
  /// In en, this message translates to:
  /// **'Branch context'**
  String get shellBranchContext;

  /// No description provided for @shellAllBranches.
  ///
  /// In en, this message translates to:
  /// **'All branches'**
  String get shellAllBranches;

  /// No description provided for @shellBranchSwitchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Branch switching is not available here.'**
  String get shellBranchSwitchUnavailable;

  /// No description provided for @shellNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get shellNotifications;

  /// No description provided for @shellNotificationsCount.
  ///
  /// In en, this message translates to:
  /// **'Notifications ({count})'**
  String shellNotificationsCount(int count);

  /// No description provided for @shellAiCopilot.
  ///
  /// In en, this message translates to:
  /// **'AI Copilot'**
  String get shellAiCopilot;

  /// No description provided for @shellAccountStatus.
  ///
  /// In en, this message translates to:
  /// **'Account status: {status}'**
  String shellAccountStatus(String status);

  /// No description provided for @shellProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get shellProfile;

  /// No description provided for @shellSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get shellSettings;

  /// No description provided for @shellLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get shellLogout;

  /// No description provided for @shellTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get shellTheme;

  /// No description provided for @shellSwitchToLightMode.
  ///
  /// In en, this message translates to:
  /// **'Switch to light mode'**
  String get shellSwitchToLightMode;

  /// No description provided for @shellSwitchToDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark mode'**
  String get shellSwitchToDarkMode;

  /// No description provided for @shellExpandSidebar.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get shellExpandSidebar;

  /// No description provided for @shellCollapseSidebar.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get shellCollapseSidebar;

  /// No description provided for @shellSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get shellSync;

  /// No description provided for @shellSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get shellSyncing;

  /// No description provided for @shellSynced.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync complete'**
  String get shellSynced;

  /// No description provided for @shellSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync could not finish. Changes remain saved locally.'**
  String get shellSyncFailed;

  /// TODO: translate into Luganda and Swahili; those locales currently use the English template fallback.
  ///
  /// In en, this message translates to:
  /// **'Offline · {count} queued'**
  String shellOfflineQueued(int count);

  /// No description provided for @shellOfflineNoQueue.
  ///
  /// In en, this message translates to:
  /// **'Offline · changes remain saved locally'**
  String get shellOfflineNoQueue;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'lg', 'sw'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'lg':
      return AppLocalizationsLg();
    case 'sw':
      return AppLocalizationsSw();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
