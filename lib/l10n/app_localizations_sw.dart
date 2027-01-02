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

  @override
  String get shellNavHome => 'Home';

  @override
  String get shellNavStock => 'Stock';

  @override
  String get shellNavAiCenter => 'AI Center';

  @override
  String get shellNavMarket => 'Market';

  @override
  String get shellNavPointOfSale => 'Point of sale';

  @override
  String get shellNavAdmin => 'Admin';

  @override
  String get shellNavClients => 'Clients';

  @override
  String get shellNavOperations => 'Operations';

  @override
  String get shellNavAiStudio => 'AI Studio';

  @override
  String get shellNavLedgerTax => 'Ledger & tax';

  @override
  String get shellNavReports => 'Reports';

  @override
  String get shellNavDocuments => 'Documents';

  @override
  String get shellNavMyDocs => 'My documents';

  @override
  String get shellNavTeamChat => 'Team Chat';

  @override
  String get posNoAssignedBranch =>
      'No authorized branch is assigned to this session. Contact your supervisor.';

  @override
  String posActionUnavailable(String terminal) {
    return 'This action is unavailable for $terminal.';
  }

  @override
  String get posShowPin => 'Show PIN';

  @override
  String get posHidePin => 'Hide PIN';

  @override
  String get posClearSearch => 'Clear search';

  @override
  String get posDeleteHeldOrder => 'Delete held order';

  @override
  String get posDecreaseQuantity => 'Decrease quantity';

  @override
  String get posIncreaseQuantity => 'Increase quantity';

  @override
  String get shellWorkspace => 'Workspace';

  @override
  String get shellSearch => 'Search';

  @override
  String get shellSearchShortcut => 'Ctrl+K';

  @override
  String get shellSearchTitle => 'Search destinations';

  @override
  String get shellSearchHint => 'Type a destination name';

  @override
  String get shellNoSearchResults => 'No matching destinations';

  @override
  String get shellNoAccessibleDestinations => 'No destinations are available';

  @override
  String get shellPermissionRequired =>
      'Your current access does not allow workspace navigation.';

  @override
  String get shellBusiness => 'Business';

  @override
  String get shellSelectBusiness => 'Switch business';

  @override
  String get shellNoBusiness => 'No business selected';

  @override
  String get shellBranchContext => 'Branch context';

  @override
  String get shellAllBranches => 'All branches';

  @override
  String get shellBranchSwitchUnavailable =>
      'Branch switching is not available here.';

  @override
  String get shellNotifications => 'Notifications';

  @override
  String shellNotificationsCount(int count) {
    return 'Notifications ($count)';
  }

  @override
  String get shellAiCopilot => 'AI Copilot';

  @override
  String shellAccountStatus(String status) {
    return 'Account status: $status';
  }

  @override
  String get shellProfile => 'Profile';

  @override
  String get shellSettings => 'Settings';

  @override
  String get shellLogout => 'Log out';

  @override
  String get shellTheme => 'Theme';

  @override
  String get shellSwitchToLightMode => 'Switch to light mode';

  @override
  String get shellSwitchToDarkMode => 'Switch to dark mode';

  @override
  String get shellExpandSidebar => 'Expand sidebar';

  @override
  String get shellCollapseSidebar => 'Collapse sidebar';

  @override
  String get shellSync => 'Sync';

  @override
  String get shellSyncing => 'Syncing';

  @override
  String get shellSynced => 'Cloud sync complete';

  @override
  String get shellSyncFailed =>
      'Sync could not finish. Changes remain saved locally.';

  @override
  String shellOfflineQueued(int count) {
    return 'Offline · $count queued';
  }

  @override
  String get shellOfflineNoQueue => 'Offline · changes remain saved locally';
}
