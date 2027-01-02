import 'features/enterprise/role_tailored_workspace_screen.dart';

import 'package:media_kit/media_kit.dart';

import 'core/localization/language_governance_engine.dart';

import 'services/analytics/p3_ai_governance_rag_engine.dart';
import 'services/analytics/tmg_ai_gateway_client.dart';
import 'widgets/proactive_daily_briefing_banner.dart';
import 'widgets/tmg_language_switcher_button.dart';
import 'widgets/demo_workspace_banner.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/app_localizations.dart';
import 'features/developer_auth/developer_auth_gate.dart';

import 'dart:async';

import 'services/governance/governance_automation_engine.dart';
import 'services/governance/platform_governance_control_service.dart';
import 'features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'features/ai_center/domain/document_permissions.dart';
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
import 'core/navigation/tmg_app_shell.dart';
import 'core/theme/app_theme.dart';
import 'services/firebase/firebase_auth_guard.dart';

import 'services/offline/tmg_store.dart';
import 'features/communications/presentation/communications_hub_screen.dart';
import 'core/constants/business_types.dart';
import 'widgets/tmg_ai_copilot_sheet.dart';
import 'widgets/tmg_role_settings_sheet.dart';
import 'features/authentication/auth_gate_screen.dart';
import 'features/ecosystem/tmg_ecosystem_hub_screen.dart';
import 'features/dashboard/boss_dashboard_screen.dart';
import 'features/enterprise/executive_governance_center_screen.dart';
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
  final ValueNotifier<ThemeMode> _themeMode = ValueNotifier(ThemeMode.system);
  final TmgMarket? _selectedMarket = MarketConfig.initialWebMarket;
  String? _activeEcosystemSection = MarketConfig.initialWebSection;

  @override
  void dispose() {
    _themeMode.dispose();
    super.dispose();
  }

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
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: _themeMode,
          builder: (context, themeMode, _) => MaterialApp(
            title: 'TMG Enterprise - POS, Inventory, Payroll & AI Consulting',
            debugShowCheckedModeBanner: false,
            locale: () {
              final code = _store.preferredLanguageCode.trim().toLowerCase();
              if (code.isEmpty) return null;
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
            theme: TmgTheme.light(),
            darkTheme: TmgTheme.dark(),
            themeMode: themeMode,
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

  Future<void> _syncWorkspace(BuildContext context) async {
    if (_store.isSyncing) return;
    final isOnline = await _store.checkNetworkAndSyncNow();
    if (!isOnline || !_store.isCloudConnected) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _store.pendingSyncCount > 0
                ? l10n.shellOfflineQueued(_store.pendingSyncCount)
                : l10n.shellOfflineNoQueue,
          ),
        ),
      );
      return;
    }

    if (_store.isSyncing) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).shellSyncing)),
      );
      return;
    }

    await _store.syncToFirebaseCloud();
    if (!context.mounted) return;
    final result = _store.lastSyncResult;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result != null && result.success
              ? l10n.shellSynced
              : l10n.shellSyncFailed,
        ),
      ),
    );
  }

  Widget _buildRoleWorkspace(BuildContext context, String role) {
    final l10n = AppLocalizations.of(context);
    final isAdmin = role == 'ADMIN';
    final isWorker = role == 'WORKER';
    final isSupervisor = role == 'SUPERVISOR';
    final isDepartmentalEnterpriseRole = const {
      'HR_MANAGER',
      'DOCUMENT_CONTROLLER',
      'ACCOUNTING_MANAGER',
      'PROCUREMENT_MANAGER',
      'COMPLIANCE_OFFICER',
      'AUDITOR',
    }.contains(role);
    final isAccountant =
        role == 'ACCOUNTANT' ||
        role == 'FINANCE' ||
        role == 'ACCOUNTING_MANAGER';
    final marketTab = P3MarketplaceGrowthTab(
      store: _store,
      user: TmgUserContext.fromStore(_store),
      market: _store.marketConfig,
      onDocumentCloned: () {},
    );

    final List<TmgShellDestination> destinations;
    if (isDepartmentalEnterpriseRole) {
      destinations = [
        TmgShellDestination(
          id: 'departmental-workplace',
          routePath: '/workplace',
          label: 'Department Workplace',
          icon: Icons.work_outline,
          page: RoleTailoredWorkspaceScreen(
            businessId: _store.activeBusiness.id,
            actorName: _store.loggedInUserName.isEmpty
                ? 'Enterprise Staff'
                : _store.loggedInUserName,
            roleCode: role,
            currencyCode: _store.currencyCode,
            store: _store,
            currentUser: TmgUserContext.fromStore(_store),
          ),
        ),
        if (role == 'DOCUMENT_CONTROLLER' || role == 'COMPLIANCE_OFFICER')
          TmgShellDestination(
            id: 'controlled-vault',
            routePath: '/documents',
            label: l10n.shellNavDocuments,
            icon: Icons.folder_shared,
            page: TmgAiCenterScreen(store: _store),
          ),
        TmgShellDestination(
          id: 'communications',
          routePath: '/communications',
          label: l10n.shellNavTeamChat,
          icon: Icons.forum_outlined,
          page: CommunicationsHubScreen(store: _store),
        ),
      ];
    } else if (isWorker) {
      final activeSectorCfg =
          BusinessTypeConfig.configs[_store.activeBusiness.businessType];
      destinations = [
        TmgShellDestination(
          id: 'pos',
          routePath: '/pos',
          label: activeSectorCfg?.terminalName ?? l10n.shellNavPointOfSale,
          icon: Icons.point_of_sale,
          page: WorkerTerminalScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'my-documents',
          routePath: '/documents',
          label: l10n.shellNavMyDocs,
          icon: Icons.menu_book,
          page: TmgAiCenterScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'communications',
          routePath: '/communications',
          label: l10n.shellNavTeamChat,
          icon: Icons.forum_outlined,
          page: CommunicationsHubScreen(store: _store),
        ),
      ];
    } else if (isSupervisor) {
      destinations = [
        TmgShellDestination(
          id: 'operations',
          routePath: '/inventory',
          label: l10n.shellNavOperations,
          icon: Icons.inventory_2,
          page: CatalogInventoryScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'documents',
          routePath: '/documents',
          label: l10n.shellNavDocuments,
          icon: Icons.folder_shared,
          page: TmgAiCenterScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'market',
          routePath: '/marketplace',
          label: l10n.shellNavMarket,
          icon: Icons.storefront,
          page: marketTab,
        ),
        TmgShellDestination(
          id: 'pos',
          routePath: '/pos',
          label: l10n.shellNavPointOfSale,
          icon: Icons.point_of_sale,
          page: WorkerTerminalScreen(store: _store),
        ),
      ];
    } else if (isAccountant) {
      destinations = [
        TmgShellDestination(
          id: 'ledger',
          routePath: '/reports',
          label: l10n.shellNavLedgerTax,
          icon: Icons.account_balance,
          page: ExecutiveGovernanceCenterScreen(
            store: _store,
            branchId: 'ALL',
            initialSection: 'finance',
          ),
        ),
        TmgShellDestination(
          id: 'reports',
          routePath: '/reports',
          label: l10n.shellNavReports,
          icon: Icons.analytics,
          page: BossDashboardScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'documents',
          routePath: '/documents',
          label: l10n.shellNavDocuments,
          icon: Icons.folder_shared,
          page: TmgAiCenterScreen(store: _store),
        ),
      ];
    } else if (isAdmin) {
      destinations = [
        TmgShellDestination(
          id: 'admin',
          routePath: '/admin',
          label: l10n.shellNavAdmin,
          icon: Icons.admin_panel_settings,
          page: TmgAdminPanelScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'clients',
          routePath: '/clients',
          label: l10n.shellNavClients,
          icon: Icons.analytics,
          page: BossDashboardScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'operations',
          routePath: '/inventory',
          label: l10n.shellNavOperations,
          icon: Icons.inventory_2,
          page: CatalogInventoryScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'ai-studio',
          routePath: '/ai',
          label: l10n.shellNavAiStudio,
          icon: Icons.auto_awesome_mosaic,
          page: TmgAiCenterScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'pos',
          routePath: '/pos',
          label: l10n.shellNavPointOfSale,
          icon: Icons.point_of_sale,
          page: WorkerTerminalScreen(store: _store),
        ),
      ];
    } else {
      final ownerSectorCfg = _store.activeBusiness.isPersonal
          ? null
          : BusinessTypeConfig.configs[_store.activeBusiness.businessType];
      destinations = [
        TmgShellDestination(
          id: 'home',
          routePath: '/dashboard',
          label: ownerSectorCfg?.ownerHomeTitle ?? l10n.shellNavHome,
          icon: Icons.analytics,
          page: BossDashboardScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'stock',
          routePath: '/inventory',
          label: ownerSectorCfg?.stockLabel ?? l10n.shellNavStock,
          icon: Icons.inventory_2,
          page: CatalogInventoryScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'ai-center',
          routePath: '/ai',
          label: l10n.shellNavAiCenter,
          icon: Icons.auto_awesome_mosaic,
          page: TmgAiCenterScreen(store: _store),
        ),
        TmgShellDestination(
          id: 'market',
          routePath: '/marketplace',
          label: l10n.shellNavMarket,
          icon: Icons.storefront,
          page: marketTab,
        ),
        TmgShellDestination(
          id: 'pos',
          routePath: '/pos',
          label: ownerSectorCfg?.terminalName ?? l10n.shellNavPointOfSale,
          icon: Icons.point_of_sale,
          page: WorkerTerminalScreen(store: _store),
        ),
      ];
    }

    return TmgAppShell(
      store: _store,
      destinations: destinations,
      statusBanners: [
        ValueListenableBuilder<PlatformBroadcastState>(
          valueListenable: PlatformGovernanceControlService.stateNotifier,
          builder: (_, state, _) => state.bannerMessage == null
              ? const SizedBox.shrink()
              : Container(
                  width: double.infinity,
                  color: Colors.amber.shade800,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Text(
                    state.bannerMessage!,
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
      ],
      accessContextKey:
          '${_store.currentUserRole}|${_store.activeBusinessId}|'
          '${_store.activeBusiness.businessType.name}|${_store.loggedInBranchId ?? ''}',
      routeIsVisible: _store.canShowRouteInNavigation,
      onThemeModeChanged: (mode) => _themeMode.value = mode,
      onSync: () => _syncWorkspace(context),
      onOpenAiCopilot: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => TmgAiCopilotSheet(store: _store),
        );
      },
      onOpenSettings: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => TmgRoleSettingsSheet(store: _store),
        );
      },
      onLogout: _store.logout,
    );
  }
}
