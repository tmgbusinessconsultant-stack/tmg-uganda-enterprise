import 'package:media_kit/media_kit.dart';

import 'core/localization/language_governance_engine.dart';

import 'services/analytics/p3_ai_governance_rag_engine.dart';
import 'services/analytics/tmg_ai_gateway_client.dart';
import 'widgets/proactive_daily_briefing_banner.dart';
import 'widgets/tmg_language_switcher_button.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/app_localizations.dart';
import 'features/developer_auth/developer_auth_gate.dart';

import 'dart:async';

import 'services/governance/governance_automation_engine.dart';
import 'features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'features/ai_center/domain/document_permissions.dart';
import 'widgets/demo_workspace_banner.dart';
import 'features/platform_v2/presentation/subscription_upgrade_dialog.dart';

import 'package:flutter_quill/flutter_quill.dart';

import 'features/platform_v2/services/tmg_platform_v2_service.dart';
import 'features/ai_center/presentation/tmg_ai_center_screen.dart';
import 'features/personal/personal_workspace_shell.dart';
import 'features/authentication/app_lock_entry_screen.dart';

import 'package:flutter/foundation.dart';

import 'features/supplier/supplier_home_screen.dart';
import 'features/partners/partner_hub_screen.dart';
import 'features/partners/partner_realtime_alert_overlay.dart';
import 'services/partners/partner_live_production_bridge.dart';
import 'services/monitoring/app_telemetry_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'models/ai_history_item.dart';

import 'package:flutter/material.dart';

import 'config/app_release_config.dart';

import 'firebase_options.dart';
import 'core/config/market_config.dart';
import 'core/config/country_profile.dart';
import 'core/config/device_context.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/tmg_breakpoints.dart';
import 'services/firebase/firebase_auth_guard.dart';

import 'services/offline/tmg_store.dart';
import 'widgets/tmg_ai_copilot_sheet.dart';
import 'widgets/tmg_role_settings_sheet.dart';
import 'features/authentication/auth_gate_screen.dart';
import 'features/ecosystem/tmg_ecosystem_hub_screen.dart';
import 'features/dashboard/boss_dashboard_screen.dart';
import 'features/enterprise/executive_governance_center_screen.dart';
import 'services/governance/platform_governance_control_service.dart';
import 'features/inventory/catalog_inventory_screen.dart';
import 'features/retail/worker_terminal_screen.dart';
import 'features/admin/admin_panel_screen.dart';

@pragma('vm:entry-point')
Future<void> _tmgFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  if (Firebase.apps.isEmpty && DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (_) {}
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppReleaseConfig.init();
  MediaKit.ensureInitialized();
  AppTelemetryService.installGlobalHandlers();
  TmgAiGatewayClient.policyEvaluatorOverride =
      ({required String businessId, required String requestedModel}) async {
        final res = await AiGovernancePolicyService.evaluateGatewayCall(
          businessId: businessId,
          requestedModel: requestedModel,
        );
        return res.allowed;
      };
  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      await FirebaseAuthGuard.ensureSilentSession();
      FirebaseMessaging.onBackgroundMessage(
        _tmgFirebaseMessagingBackgroundHandler,
      );
    } catch (_) {
      // Offline-first fallback when Firebase keys or internet are pending
    }
  }
  PartnerLiveProductionBridge.installLivePayoutExecutor();
  final store = TmgStore();
  unawaited(
    PartnerLiveProductionBridge.initializeFirebaseMessaging(
      activeBusinessIdProvider: () => store.activeBusinessId,
      activePartnerIdProvider: () => store.activePartnerSession?.partnerId,
    ),
  );
  await store.initOfflineStorage();
  // Country is detected, not chosen from a Uganda/Global toggle. An explicit
  // web route wins; otherwise timezone/locale decides, once.
  final detected = DeviceDetector.detect();
  final routeMarket = MarketConfig.initialWebMarket;
  if (routeMarket == TmgMarket.uganda) {
    store.seedDetectedLocale(CountryRegistry.byIso('UG'), lock: true);
  } else if (routeMarket == TmgMarket.global && detected.country.iso == 'UG') {
    store.seedDetectedLocale(CountryRegistry.byIso('US'), lock: true);
  } else {
    store.seedDetectedLocale(
      detected.country,
      lock: detected.source != 'fallback',
    );
  }
  final platform = TmgPlatformV2Service.instance;
  await platform.ensureHydrated();
  unawaited(platform.syncPlansFromCloud());
  await GovernanceAutomationEngine.hydrateOnStartup(
    businessId: store.activeBusiness.id,
    actorName: store.activeBusiness.bossName,
  );
  if (!Hive.isAdapterRegistered(40)) {
    Hive.registerAdapter(AiHistoryItemAdapter());
  }
  await Hive.openBox<AiHistoryItem>('ai_documents');
  runApp(TmgEnterpriseApp(store: store));
}

class TmgEnterpriseApp extends StatefulWidget {
  final TmgStore store;
  const TmgEnterpriseApp({super.key, required this.store});
  @override
  State<TmgEnterpriseApp> createState() => _TmgEnterpriseAppState();
}

class _TmgEnterpriseAppState extends State<TmgEnterpriseApp> {
  late final TmgStore _store = widget.store;
  late final TmgPlatformV2Service _platform = TmgPlatformV2Service.instance;
  late final Listenable _appState = Listenable.merge([_store, _platform]);
  int _selectedIndex = 0;
  final TmgMarket? _selectedMarket = MarketConfig.initialWebMarket;
  String? _activeEcosystemSection = MarketConfig.initialWebSection;
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        final v2 = _platform;
        final isPersonal =
            v2.isPersonalWorkspace ||
            (_store.currentUserRole != null && _store.isPersonalWorkspace);
        final role = _store.currentUserRole;
        final activeCfg = _store.marketConfig;
        return MaterialApp(
          title: 'TMG Enterprise - POS, Inventory, Payroll & AI Consulting',
          debugShowCheckedModeBanner: false,
          locale: () {
            final code = _store.preferredLanguageCode.trim().toLowerCase();
            if (code.isEmpty) return null;
            if (code == 'lg') return const Locale('en');
            return Locale(code);
          }(),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: TmgColors.primaryNavy)
                .copyWith(
                  primary: TmgColors.primaryNavy,
                  secondary: TmgColors.executiveGold,
                  surface: Colors.white,
                  onSurface: TmgColors.textDark,
                ),
            scaffoldBackgroundColor: TmgColors.bgLight,
            useMaterial3: true,
            appBarTheme: const AppBarTheme(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
            ),
            dividerTheme: const DividerThemeData(
              space: 1,
              thickness: 1,
              color: TmgColors.border,
            ),
            listTileTheme: const ListTileThemeData(
              contentPadding: EdgeInsets.symmetric(horizontal: 16),
              minVerticalPadding: 8,
            ),
            cardTheme: CardThemeData(
              margin: EdgeInsets.zero,
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: TmgColors.borderSubtle),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              isDense: true,
              labelStyle: const TextStyle(
                fontSize: 13,
                color: TmgColors.textMuted,
              ),
              hintStyle: const TextStyle(
                fontSize: 13,
                color: TmgColors.textMuted,
              ),
              helperStyle: const TextStyle(
                fontSize: 11,
                color: TmgColors.textMuted,
              ),
              errorStyle: const TextStyle(
                fontSize: 11,
                color: TmgColors.statusRed,
                fontWeight: FontWeight.w600,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: TmgColors.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: TmgColors.borderSubtle),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: TmgColors.statusRed),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: TmgColors.statusRed,
                  width: 1.5,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: TmgColors.primaryNavy,
                  width: 1.5,
                ),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              titleTextStyle: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: TmgColors.textDark,
              ),
              contentTextStyle: TextStyle(
                fontSize: 13,
                color: TmgColors.textDark,
                height: 1.35,
              ),
            ),
            bottomSheetTheme: BottomSheetThemeData(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              showDragHandle: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
            ),
            snackBarTheme: SnackBarThemeData(
              backgroundColor: TmgColors.primaryNavy,
              contentTextStyle: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              actionTextColor: TmgColors.executiveGold,
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                foregroundColor: TmgColors.primaryNavy,
                side: const BorderSide(color: TmgColors.borderSubtle),
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: TmgColors.primaryNavy,
                minimumSize: const Size(0, 44),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            navigationBarTheme: const NavigationBarThemeData(
              backgroundColor: Colors.white,
              indicatorColor: TmgColors.activeSurface,
              elevation: 0,
            ),
            navigationRailTheme: const NavigationRailThemeData(
              backgroundColor: TmgColors.bgLight,
              indicatorColor: TmgColors.activeSurface,
              selectedIconTheme: IconThemeData(color: TmgColors.primaryNavy),
              unselectedIconTheme: IconThemeData(color: TmgColors.textMuted),
              selectedLabelTextStyle: TextStyle(
                color: TmgColors.primaryNavy,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
              unselectedLabelTextStyle: TextStyle(
                color: TmgColors.textMuted,
                fontSize: 11,
              ),
            ),
          ),
          onGenerateRoute: (settings) {
            final name = settings.name ?? '/';
            final path = Uri.parse(name).path;
            if (!isPersonal &&
                (path == '/developers' || path == '/developer-portal')) {
              return MaterialPageRoute(
                builder: (_) => DeveloperAuthGate(store: _store),
              );
            }
            if (_store.activePartnerSession != null &&
                !_store.canAccessRoute(name)) {
              return MaterialPageRoute(
                builder: (_) => PartnerHubScreen(
                  store: _store,
                  partner: _store.activePartnerSession!,
                  onSignOut: _store.logoutPartner,
                ),
              );
            }
            if (role == 'SUPPLIER' && !_store.canAccessRoute(name)) {
              return MaterialPageRoute(
                builder: (_) => SupplierHomeScreen(store: _store),
              );
            }
            return null;
          },
          builder: (context, child) => PartnerRealtimeAlertOverlay(
            store: _store,
            child: child ?? const SizedBox.shrink(),
          ),
          home: _buildRemoteControlledHome(
            isPersonal: isPersonal,
            v2: v2,
            role: role,
            activeCfg: activeCfg,
          ),
        );
      },
    );
  }

  static const int _kCurrentAppBuild = 136;

  Widget _buildRemoteControlledHome({
    required bool isPersonal,
    required TmgPlatformV2Service v2,
    required String? role,
    required MarketConfig activeCfg,
  }) {
    final coreScreen = isPersonal
        ? Builder(
            builder: (personalCtx) {
              final isCompactPhone = MediaQuery.sizeOf(personalCtx).width < 430;
              final planTitle =
                  (_store.activeBusiness.planName.isNotEmpty
                          ? _store.activeBusiness.planName
                          : 'FREE')
                      .toUpperCase();
              Future<void> handlePersonalLogout() async {
                try {
                  await FirebaseAuthGuard.signOutCurrent();
                } catch (_) {}
                v2.clearActiveUser();
                _store.logout();
                if (mounted) {
                  setState(() => _selectedIndex = 0);
                }
              }

              void handlePersonalUpgrade() {
                showSubscriptionUpgradeDialog(
                  context: personalCtx,
                  currencyCode:
                      v2.activeUser?.currencyCode ?? _store.currencyCode,
                );
              }

              return Scaffold(
                appBar: AppBar(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: Colors.white,
                  titleSpacing: isCompactPhone ? 10 : 16,
                  title: Text(
                    isCompactPhone
                        ? 'TMG Personal'
                        : 'TMG PERSONAL \u2022 ${v2.activeUser?.fullName ?? "Workspace"}',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: isCompactPhone ? 13 : 14,
                    ),
                  ),
                  actions: [
                    TmgLanguageSwitcherButton(store: _store),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Center(
                        child: Material(
                          color: TmgColors.executiveGold,
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: handlePersonalUpgrade,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompactPhone ? 10 : 12,
                                vertical: 7,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.rocket_launch_rounded,
                                    size: 13,
                                    color: Colors.black,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isCompactPhone
                                        ? 'UPGRADE'
                                        : '$planTitle \u2022 UPGRADE',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Logout',
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Colors.amberAccent,
                      ),
                      onPressed: handlePersonalLogout,
                    ),
                  ],
                ),
                body: PersonalWorkspaceShell(
                  store: _store,
                  userId:
                      v2.activeUser?.email ??
                      (_store.loggedInUserName.isNotEmpty
                          ? _store.loggedInUserName
                          : 'local_user'),
                  onUpgradePressed: handlePersonalUpgrade,
                ),
              );
            },
          )
        : role == 'SUPPLIER'
        ? SupplierHomeScreen(store: _store)
        : (role != null
              ? Builder(builder: (appCtx) => _buildRoleWorkspace(appCtx, role))
              : (_activeEcosystemSection != null
                    ? TmgEcosystemHubScreen(
                        initialSection: _activeEcosystemSection!,
                        marketConfig: activeCfg,
                        language: SupportedLanguage.fromCode(
                          _store.preferredLanguageCode,
                        ),
                        onBackToGate: () =>
                            setState(() => _activeEcosystemSection = null),
                      )
                    : (!kIsWeb && _selectedMarket == null
                          ? TmgAppLockEntryScreen(
                              store: _store,
                              initialMarketConfig: activeCfg,
                            )
                          : TmgAuthGateScreen(
                              store: _store,
                              marketConfig: activeCfg,
                              onOpenEcosystemSection: (sec) =>
                                  setState(() => _activeEcosystemSection = sec),
                            ))));

    if (!DefaultFirebaseOptions.isConfigured ||
        Firebase.apps.isEmpty ||
        role == 'ADMIN') {
      return coreScreen;
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('tmg_platform_control')
          .doc('platform_control')
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData || !snap.data!.exists) {
          return coreScreen;
        }
        final data = snap.data!.data() ?? const <String, dynamic>{};
        final maintenanceMode = data['maintenanceMode'] == true;
        final minBuild = (data['minBuildNumber'] as num?)?.toInt() ?? 1;
        final suspendedIds = (data['suspendedBusinessIds'] is List)
            ? (data['suspendedBusinessIds'] as List)
                  .map((e) => e.toString())
                  .toSet()
            : const <String>{};
        final activeBizId = _store.activeBusinessId;
        final isWorkspaceSuspended =
            role != null && suspendedIds.contains(activeBizId);

        if (maintenanceMode ||
            _kCurrentAppBuild < minBuild ||
            isWorkspaceSuspended) {
          final title = isWorkspaceSuspended
              ? 'Workspace Access Suspended'
              : (_kCurrentAppBuild < minBuild
                    ? 'App Update Required'
                    : 'Scheduled Platform Upgrade');
          final message = isWorkspaceSuspended
              ? 'This workspace has been paused by TMG Global Platform Administration. Contact support@tmgbusinessconsulting.com.'
              : (data['maintenanceMessage']?.toString().trim().isNotEmpty ==
                        true
                    ? data['maintenanceMessage'].toString().trim()
                    : 'TMG Enterprise is applying a global security and performance update. Please check back shortly.');
          return Scaffold(
            backgroundColor: TmgColors.primaryNavy,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  margin: const EdgeInsets.all(20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.admin_panel_settings,
                          size: 48,
                          color: TmgColors.primaryNavy,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                          ),
                        ),
                        if (isWorkspaceSuspended) ...[
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => _store.logout(),
                            child: const Text('Sign Out'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return coreScreen;
      },
    );
  }

  Widget _buildRoleWorkspace(BuildContext context, String role) {
    final isAdmin = role == 'ADMIN';
    final isWorker = role == 'WORKER';
    final isSupervisor = role == 'SUPERVISOR';
    final isAccountant = role == 'ACCOUNTANT' || role == 'FINANCE';
    final marketTab = P3MarketplaceGrowthTab(
      store: _store,
      user: TmgUserContext.fromStore(_store),
      market: _store.marketConfig,
      onDocumentCloned: () {},
    );
    final pages = isWorker
        ? <Widget>[
            WorkerTerminalScreen(store: _store),
            TmgAiCenterScreen(store: _store),
          ]
        : isSupervisor
        ? <Widget>[
            CatalogInventoryScreen(store: _store),
            TmgAiCenterScreen(store: _store),
            marketTab,
            WorkerTerminalScreen(store: _store),
          ]
        : isAccountant
        ? <Widget>[
            ExecutiveGovernanceCenterScreen(
              store: _store,
              branchId: 'ALL',
              initialSection: 'finance',
            ),
            BossDashboardScreen(store: _store),
            TmgAiCenterScreen(store: _store),
          ]
        : isAdmin
        ? <Widget>[
            TmgAdminPanelScreen(store: _store),
            BossDashboardScreen(store: _store),
            CatalogInventoryScreen(store: _store),
            TmgAiCenterScreen(store: _store),
            WorkerTerminalScreen(store: _store),
          ]
        : <Widget>[
            BossDashboardScreen(store: _store),
            CatalogInventoryScreen(store: _store),
            TmgAiCenterScreen(store: _store),
            marketTab,
            WorkerTerminalScreen(store: _store),
          ];
    final navDestinations = isAdmin
        ? const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.admin_panel_settings),
              label: 'Admin',
            ),
            NavigationDestination(
              icon: Icon(Icons.analytics),
              label: 'Clients',
            ),
            NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Ops'),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_mosaic),
              label: 'AI Studio',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale),
              label: 'POS',
            ),
          ]
        : isSupervisor
        ? const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.inventory_2),
              label: 'Operations',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_shared),
              label: 'Documents',
            ),
            NavigationDestination(
              icon: Icon(Icons.storefront),
              label: 'Market',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale),
              label: 'POS',
            ),
          ]
        : isAccountant
        ? const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.account_balance),
              label: 'Ledger & Tax',
            ),
            NavigationDestination(
              icon: Icon(Icons.analytics),
              label: 'Reports',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_shared),
              label: 'Documents',
            ),
          ]
        : isWorker
        ? const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.point_of_sale),
              label: 'POS',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book),
              label: 'My Docs',
            ),
          ]
        : const <NavigationDestination>[
            NavigationDestination(icon: Icon(Icons.analytics), label: 'Home'),
            NavigationDestination(
              icon: Icon(Icons.inventory_2),
              label: 'Stock',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_mosaic),
              label: 'AI Center',
            ),
            NavigationDestination(
              icon: Icon(Icons.storefront),
              label: 'Market',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale),
              label: 'POS',
            ),
          ];
    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);
    String cleanProfileLabel(String raw) {
      final t = raw.trim();
      final m = RegExp(r'^(.+?)\s*\(\1\)$', caseSensitive: false).firstMatch(t);
      return m != null ? m.group(1)!.trim() : t;
    }

    final roleTitle = isAdmin
        ? 'TMG ADMIN'
        : isWorker
        ? 'POS TERMINAL \u2022 ${_store.loggedInUserName.toUpperCase()}'
        : isAccountant
        ? 'FINANCE & LEDGER'
        : 'TMG ${_store.activeCountry.name.toUpperCase()} ENTERPRISE';
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactToolbar = screenWidth < TmgBreakpoints.expanded;
    final minimalToolbar = screenWidth < TmgBreakpoints.medium;
    final useNavigationRail = screenWidth >= TmgBreakpoints.medium;
    final compactRoleTitle = isAdmin
        ? 'TMG ADMIN'
        : isWorker
        ? 'POS'
        : isAccountant
        ? 'FINANCE'
        : 'TMG ${_store.activeCountry.iso}';
    final paymentStatus = _store.activeBusiness.paymentStatusBadge;

    Future<void> syncWorkspace() async {
      if (_store.isSyncing) return;
      await _store.syncToFirebaseCloud();
      if (!context.mounted) return;
      final result = _store.lastSyncResult;
      final message = result != null && result.success
          ? 'Cloud Synced: ${result.branchesSynced} branches, ${result.recordsSynced} shifts, ${result.itemsSynced} items!'
          : 'Saved safely offline in Hive (Cloud sync will retry when online).';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: result != null && result.success
              ? TmgColors.statusGreen
              : TmgColors.primaryNavy,
          content: Text(message),
        ),
      );
    }

    void openAiCopilot() => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => TmgAiCopilotSheet(store: _store),
    );

    void openSettings() => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => TmgRoleSettingsSheet(store: _store),
    );

    void logout() {
      setState(() => _selectedIndex = 0);
      _store.logout();
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        titleSpacing: compactToolbar ? 8 : 16,
        title: Tooltip(
          message: roleTitle,
          child: Text(
            compactToolbar ? compactRoleTitle : roleTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: compactToolbar ? 13 : 14,
            ),
          ),
        ),
        actions: [
          if (compactToolbar)
            IconButton(
              tooltip: 'Ask AI Copilot',
              onPressed: openAiCopilot,
              icon: const Icon(
                Icons.auto_awesome,
                color: Colors.amberAccent,
                size: 20,
              ),
            )
          else
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.amberAccent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: openAiCopilot,
              icon: const Icon(
                Icons.auto_awesome,
                color: Colors.amberAccent,
                size: 20,
              ),
              label: const Text(
                'Ask AI',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
              ),
            ),
          if (compactToolbar)
            IconButton(
              tooltip: _store.isSyncing
                  ? 'Syncing to cloud...'
                  : !_store.isCloudConnected
                  ? 'Offline \u2022 Saved locally (${_store.pendingSyncCount} queued)'
                  : _store.pendingSyncCount == 0
                  ? 'Online \u2022 Synced to cloud'
                  : 'Online \u2022 ${_store.pendingSyncCount} pending sync',
              onPressed: _store.isSyncing
                  ? null
                  : () async {
                      await _store.checkNetworkAndSyncNow();
                      await syncWorkspace();
                    },
              icon: _store.isSyncing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.amberAccent,
                      ),
                    )
                  : Icon(
                      !_store.isCloudConnected
                          ? Icons.cloud_off
                          : _store.pendingSyncCount == 0
                          ? Icons.done_all
                          : Icons.cloud_upload,
                      color: !_store.isCloudConnected
                          ? Colors.orangeAccent
                          : _store.pendingSyncCount == 0
                          ? Colors.greenAccent
                          : Colors.amberAccent,
                      size: 20,
                    ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: !_store.isCloudConnected
                      ? Colors.orange.withValues(alpha: 0.18)
                      : _store.pendingSyncCount == 0
                      ? Colors.green.withValues(alpha: 0.18)
                      : Colors.amber.withValues(alpha: 0.18),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                    side: BorderSide(
                      color: !_store.isCloudConnected
                          ? Colors.orangeAccent
                          : _store.pendingSyncCount == 0
                          ? Colors.greenAccent
                          : Colors.amberAccent,
                      width: 0.8,
                    ),
                  ),
                ),
                onPressed: _store.isSyncing
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final online = await _store.checkNetworkAndSyncNow();
                        if (!online) {
                          messenger.showSnackBar(
                            SnackBar(
                              backgroundColor: Colors.orange.shade800,
                              content: Text(
                                _store.pendingSyncCount > 0
                                    ? 'Offline \u2022 ${_store.pendingSyncCount} items saved locally & queued for auto-sync.'
                                    : 'Offline \u2022 Working locally. Changes will sync automatically when reconnected.',
                              ),
                            ),
                          );
                          return;
                        }
                        await syncWorkspace();
                      },
                icon: _store.isSyncing
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.amberAccent,
                        ),
                      )
                    : Icon(
                        !_store.isCloudConnected
                            ? Icons.cloud_off
                            : _store.pendingSyncCount == 0
                            ? Icons.done_all
                            : Icons.cloud_upload,
                        color: !_store.isCloudConnected
                            ? Colors.orangeAccent
                            : _store.pendingSyncCount == 0
                            ? Colors.greenAccent
                            : Colors.amberAccent,
                        size: 16,
                      ),
                label: Text(
                  _store.isSyncing
                      ? 'SYNCING...'
                      : !_store.isCloudConnected
                      ? (_store.pendingSyncCount > 0
                            ? 'OFFLINE \u2022 ${_store.pendingSyncCount} QUEUED'
                            : 'OFFLINE \u2022 SAVED LOCAL')
                      : _store.pendingSyncCount == 0
                      ? 'ONLINE \u2022 SYNCED'
                      : 'ONLINE \u2022 SYNC (${_store.pendingSyncCount})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          if (!isWorker && !minimalToolbar)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Center(
                child: Chip(
                  backgroundColor: _badgeColor(paymentStatus),
                  label: Text(
                    paymentStatus,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
          if (minimalToolbar)
            PopupMenuButton<String>(
              tooltip: 'More workspace options',
              onSelected: (value) {
                if (value == 'settings') {
                  openSettings();
                }
                if (value == 'logout') {
                  logout();
                }
              },
              itemBuilder: (_) => [
                if (!isWorker)
                  PopupMenuItem<String>(
                    enabled: false,
                    child: Text('Status: $paymentStatus'),
                  ),
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings, size: 20),
                      SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'Role & App Settings',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout, size: 20),
                      SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'Logout / Switch Account',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else ...[
            IconButton(
              tooltip: 'Role & App Settings',
              icon: const Icon(Icons.settings, color: Colors.white),
              onPressed: openSettings,
            ),
            IconButton(
              tooltip: 'Logout / Switch Account',
              icon: const Icon(Icons.logout, color: Colors.amberAccent),
              onPressed: logout,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          ValueListenableBuilder<PlatformBroadcastState>(
            valueListenable: PlatformGovernanceControlService.stateNotifier,
            builder: (_, bState, _) => bState.bannerMessage == null
                ? const SizedBox.shrink()
                : Container(
                    width: double.infinity,
                    color: Colors.amber.shade800,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      bState.bannerMessage!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
          ),
          if (_store.isDemoSession) DemoWorkspaceBanner(store: _store),
          if (MediaQuery.sizeOf(context).height >= 680)
            ProactiveDailyBriefingBanner(store: _store),
          Expanded(
            child: useNavigationRail
                ? Row(
                    children: [
                      Material(
                        color: Colors.white,
                        child: SizedBox(
                          width: 224,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                margin: const EdgeInsets.all(12),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: TmgColors.primaryNavy,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cleanProfileLabel(
                                        _store.activeBusiness.bossName,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${(_store.currentUserRole ?? 'BOSS').toUpperCase()} \u2022 ${_store.currencyCode}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.amberAccent,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: ListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  itemCount: navDestinations.length,
                                  itemBuilder: (context, idx) {
                                    final dest = navDestinations[idx];
                                    final selected = idx == safeIndex;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 4),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? TmgColors.primaryNavy.withValues(
                                                alpha: 0.10,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border(
                                          left: BorderSide(
                                            color: selected
                                                ? TmgColors.primaryNavy
                                                : Colors.transparent,
                                            width: 3.5,
                                          ),
                                        ),
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: ListTile(
                                          dense: true,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          leading: IconTheme(
                                            data: IconThemeData(
                                              size: 20,
                                              color: selected
                                                  ? TmgColors.primaryNavy
                                                  : Colors.black54,
                                            ),
                                            child: dest.icon,
                                          ),
                                          title: Text(
                                            dest.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: selected
                                                  ? TmgColors.primaryNavy
                                                  : Colors.black87,
                                            ),
                                          ),
                                          onTap: () => setState(
                                            () => _selectedIndex = idx,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                dense: true,
                                leading: const Icon(
                                  Icons.auto_awesome,
                                  size: 20,
                                  color: TmgColors.executiveGold,
                                ),
                                title: const Text(
                                  'Ask Gemmie AI',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                onTap: openAiCopilot,
                              ),
                              ListTile(
                                dense: true,
                                leading: const Icon(
                                  Icons.settings,
                                  size: 20,
                                  color: Colors.black54,
                                ),
                                title: const Text(
                                  'Workspace Settings',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                onTap: openSettings,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: IndexedStack(index: safeIndex, children: pages),
                      ),
                    ],
                  )
                : LayoutBuilder(
                    builder: (context, bodyConstraints) {
                      final stack = IndexedStack(
                        index: safeIndex,
                        children: pages,
                      );
                      if (bodyConstraints.maxHeight < 360) {
                        return SingleChildScrollView(
                          child: SizedBox(height: 460, child: stack),
                        );
                      }
                      return stack;
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: useNavigationRail
          ? null
          : NavigationBar(
              selectedIndex: safeIndex,
              onDestinationSelected: (idx) =>
                  setState(() => _selectedIndex = idx),
              destinations: navDestinations,
            ),
    );
  }

  Color _badgeColor(String status) {
    if (status.startsWith('ACTIVE') || status == 'GREEN') {
      return TmgColors.statusGreen;
    }
    if (status.startsWith('PENDING') ||
        status.startsWith('PARTIAL') ||
        status == 'YELLOW') {
      return TmgColors.statusYellow;
    }
    if (status.startsWith('TRIAL (')) return Colors.blue.shade700;
    return TmgColors.statusRed;
  }
}
