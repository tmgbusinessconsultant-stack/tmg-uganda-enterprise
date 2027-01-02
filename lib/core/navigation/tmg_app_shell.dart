import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../models/business_model.dart';
import '../../services/messaging/conversation_authorization_service.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/tmg_language_switcher_button.dart';
import '../../widgets/tmg_notification_center.dart';
import '../theme/app_theme.dart';
import '../theme/tmg_breakpoints.dart';
import '../widgets/tmg_state_views.dart';

typedef TmgRouteVisibility = bool Function(String routePath);

@immutable
class TmgShellDestination {
  const TmgShellDestination({
    required this.id,
    required this.routePath,
    required this.label,
    required this.icon,
    required this.page,
  });

  final String id;
  final String routePath;
  final String label;
  final IconData icon;
  final Widget page;
}

class TmgAppShell extends StatefulWidget {
  const TmgAppShell({
    super.key,
    required this.store,
    required this.destinations,
    this.statusBanners = const [],
    required this.accessContextKey,
    required this.routeIsVisible,
    required this.onThemeModeChanged,
    required this.onSync,
    required this.onOpenAiCopilot,
    required this.onOpenSettings,
    required this.onLogout,
  });

  final TmgStore store;
  final List<TmgShellDestination> destinations;
  final List<Widget> statusBanners;
  final String accessContextKey;
  final TmgRouteVisibility routeIsVisible;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function() onSync;
  final VoidCallback onOpenAiCopilot;
  final VoidCallback onOpenSettings;
  final VoidCallback onLogout;

  @override
  State<TmgAppShell> createState() => _TmgAppShellState();
}

class _TmgAppShellState extends State<TmgAppShell> {
  late List<TmgShellDestination> _visibleDestinations = _filterDestinations(
    widget.destinations,
  );
  String? _selectedId;
  bool _sidebarCollapsed = false;
  final ScrollController _sidebarScrollController = ScrollController();

  String get _destinationSignature => widget.destinations
      .map((destination) => '${destination.id}:${destination.routePath}')
      .join('|');

  List<TmgShellDestination> _filterDestinations(
    List<TmgShellDestination> destinations,
  ) => destinations
      .where((destination) => widget.routeIsVisible(destination.routePath))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _selectedId = _visibleDestinations.firstOrNull?.id;
  }

  @override
  void didUpdateWidget(covariant TmgAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.accessContextKey != oldWidget.accessContextKey ||
        _destinationSignature !=
            oldWidget.destinations
                .map(
                  (destination) => '${destination.id}:${destination.routePath}',
                )
                .join('|')) {
      _visibleDestinations = _filterDestinations(widget.destinations);
      if (!_visibleDestinations.any(
        (destination) => destination.id == _selectedId,
      )) {
        _selectedId = _visibleDestinations.firstOrNull?.id;
      }
    }
  }

  int get _selectedIndex => _visibleDestinations.indexWhere(
    (destination) => destination.id == _selectedId,
  );

  List<TmgShellDestination> get _mobileDestinations =>
      _visibleDestinations.take(5).toList(growable: false);

  TmgShellDestination? get _selectedDestination {
    final index = _selectedIndex;
    return index < 0 ? null : _visibleDestinations[index];
  }

  void _selectDestination(TmgShellDestination destination) {
    if (destination.id == _selectedId) return;
    setState(() => _selectedId = destination.id);
  }

  @override
  void dispose() {
    _sidebarScrollController.dispose();
    super.dispose();
  }

  void _openSearch() {
    if (_visibleDestinations.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => _DestinationPalette(
        destinations: _visibleDestinations,
        onSelected: (destination) {
          Navigator.of(dialogContext).pop();
          _selectDestination(destination);
        },
      ),
    );
  }

  String _branchContextLabel(AppLocalizations l10n) {
    final branchId = widget.store.loggedInBranchId?.trim();
    if (branchId == null || branchId.isEmpty) return l10n.shellAllBranches;
    for (final branch in widget.store.activeBusiness.branches) {
      if (branch.id == branchId) return branch.name;
    }
    return l10n.shellBranchContext;
  }

  List<BusinessModel> _switchableBusinesses() {
    final store = widget.store;
    return store.businesses
        .where(
          (business) =>
              business.id.isNotEmpty &&
              ConversationAuthorizationService.canSwitchBusiness(
                targetBusiness: business,
                currentUserRole: store.currentUserRole,
                activeWorkerId: store.activeWorkerId,
              ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < TmgBreakpoints.medium;
    final desktop = width >= TmgBreakpoints.large;
    final selectedIndex = _selectedIndex;
    final mobileDestinations = _mobileDestinations;
    final mobileSelectedIndex = mobileDestinations.indexWhere(
      (destination) => destination.id == _selectedId,
    );
    final isOffline = !widget.store.isCloudConnected;
    final offlineMessage = widget.store.pendingSyncCount > 0
        ? l10n.shellOfflineQueued(widget.store.pendingSyncCount)
        : l10n.shellOfflineNoQueue;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openSearch,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: _buildAppBar(
            context,
            l10n: l10n,
            compact: compact,
            desktop: desktop,
          ),
          body: Column(
            children: [
              ...widget.statusBanners,
              if (isOffline)
                TmgOfflineBanner(
                  message: offlineMessage,
                  actionLabel: widget.store.pendingSyncCount > 0
                      ? l10n.shellSync
                      : null,
                  onAction: widget.store.pendingSyncCount > 0
                      ? widget.onSync
                      : null,
                ),
              Expanded(
                child: _visibleDestinations.isEmpty
                    ? TmgPermissionDeniedState(
                        title: l10n.shellNoAccessibleDestinations,
                        message: l10n.shellPermissionRequired,
                      )
                    : desktop
                    ? Row(
                        children: [
                          _buildDesktopSidebar(context, l10n, selectedIndex),
                          VerticalDivider(
                            width: 1,
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          Expanded(child: _buildPageStack(selectedIndex)),
                        ],
                      )
                    : width >= TmgBreakpoints.medium
                    ? Row(
                        children: [
                          NavigationRail(
                            minWidth: 80,
                            selectedIndex: selectedIndex,
                            labelType: NavigationRailLabelType.none,
                            onDestinationSelected: (index) =>
                                _selectDestination(_visibleDestinations[index]),
                            destinations: _visibleDestinations
                                .map(
                                  (destination) => NavigationRailDestination(
                                    icon: Tooltip(
                                      message: destination.label,
                                      child: Icon(destination.icon),
                                    ),
                                    label: Text(destination.label),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                          VerticalDivider(
                            width: 1,
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          Expanded(child: _buildPageStack(selectedIndex)),
                        ],
                      )
                    : _buildPageStack(selectedIndex),
              ),
            ],
          ),
          bottomNavigationBar: !compact || _visibleDestinations.isEmpty
              ? null
              : NavigationBar(
                  selectedIndex: mobileSelectedIndex < 0
                      ? 0
                      : mobileSelectedIndex,
                  onDestinationSelected: (index) =>
                      _selectDestination(mobileDestinations[index]),
                  destinations: mobileDestinations
                      .map(
                        (destination) => NavigationDestination(
                          icon: Icon(destination.icon),
                          label: destination.label,
                        ),
                      )
                      .toList(growable: false),
                ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context, {
    required AppLocalizations l10n,
    required bool compact,
    required bool desktop,
  }) {
    final selected = _selectedDestination;
    final store = widget.store;
    final branchLabel = _branchContextLabel(l10n);
    final colorScheme = Theme.of(context).colorScheme;

    return AppBar(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      automaticallyImplyLeading: false,
      leadingWidth: 0,
      titleSpacing: compact ? 8 : 16,
      title: Row(
        children: [
          if (!compact) ...[
            Flexible(
              child: Text(
                l10n.shellWorkspace,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.chevron_right),
          ],
          Flexible(
            child: Text(
              selected?.label ?? l10n.shellWorkspace,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        if (!compact)
          _buildBusinessSwitcher(context, l10n, branchLabel, compact: !desktop)
        else
          _buildBusinessSwitcher(context, l10n, branchLabel, compact: true),
        if (desktop)
          Tooltip(
            message: l10n.shellBranchSwitchUnavailable,
            child: TextButton.icon(
              onPressed: null,
              icon: const Icon(Icons.account_tree_outlined),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(branchLabel, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        if (desktop)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.onSurface,
                side: BorderSide(color: colorScheme.outlineVariant),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _openSearch,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.search),
                  const SizedBox(width: TmgSpacing.sm),
                  Text(l10n.shellSearch),
                  const SizedBox(width: TmgSpacing.md),
                  Text(
                    l10n.shellSearchShortcut,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          )
        else
          IconButton(
            tooltip: l10n.shellSearch,
            onPressed: _openSearch,
            icon: const Icon(Icons.search),
          ),
        IconButton(
          tooltip: l10n.shellAiCopilot,
          onPressed: widget.onOpenAiCopilot,
          icon: const Icon(Icons.auto_awesome),
        ),
        TmgNotificationCenter(
          store: store,
          iconOnly: true,
          labelBuilder: l10n.shellNotificationsCount,
        ),
        SizedBox(
          height: TmgControlTokens.controlHeightMd,
          child: Center(
            child: TmgLanguageSwitcherButton(
              store: store,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        if (!compact)
          IconButton(
            tooltip: Theme.of(context).brightness == Brightness.dark
                ? l10n.shellSwitchToLightMode
                : l10n.shellSwitchToDarkMode,
            onPressed: _toggleTheme,
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
        _buildProfileMenu(context, l10n),
      ],
    );
  }

  Widget _buildBusinessSwitcher(
    BuildContext context,
    AppLocalizations l10n,
    String branchLabel, {
    required bool compact,
  }) {
    final businesses = _switchableBusinesses();
    final currentName = widget.store.activeBusiness.businessName.trim();
    final label = currentName.isEmpty ? l10n.shellNoBusiness : currentName;

    return PopupMenuButton<String>(
      tooltip: l10n.shellSelectBusiness,
      enabled: businesses.isNotEmpty,
      onSelected: widget.store.switchActiveBusiness,
      itemBuilder: (context) => [
        PopupMenuItem<String>(enabled: false, child: Text(l10n.shellBusiness)),
        ...businesses.map(
          (business) => PopupMenuItem<String>(
            value: business.id,
            child: Row(
              children: [
                if (business.id == widget.store.activeBusinessId)
                  const Icon(Icons.check, size: 20)
                else
                  const SizedBox(width: 20),
                const SizedBox(width: TmgSpacing.sm),
                Flexible(child: Text(business.businessName)),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          enabled: false,
          child: Text('${l10n.shellBranchContext}: $branchLabel'),
        ),
      ],
      child: SizedBox(
        height: TmgControlTokens.controlHeightMd,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.business_outlined),
              if (!compact) ...[
                const SizedBox(width: TmgSpacing.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(label, overflow: TextOverflow.ellipsis),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileMenu(BuildContext context, AppLocalizations l10n) {
    final name = widget.store.loggedInUserName.trim();
    return PopupMenuButton<String>(
      tooltip: l10n.shellProfile,
      onSelected: (value) {
        switch (value) {
          case 'theme':
            _toggleTheme();
            return;
          case 'settings':
            widget.onOpenSettings();
            return;
          case 'logout':
            widget.onLogout();
            return;
          case 'sync':
            unawaited(widget.onSync());
            return;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Text(
            name.isEmpty ? l10n.shellProfile : name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (widget.store.currentUserRole != null)
          PopupMenuItem<String>(
            enabled: false,
            child: Text(
              l10n.shellAccountStatus(
                widget.store.activeBusiness.paymentStatusBadge,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        PopupMenuItem<String>(
          value: 'sync',
          child: Row(
            children: [
              const Icon(Icons.sync, size: 20),
              const SizedBox(width: TmgSpacing.sm),
              Flexible(child: Text(l10n.shellSync)),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'theme',
          child: Row(
            children: [
              Icon(
                Theme.of(context).brightness == Brightness.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 20,
              ),
              const SizedBox(width: TmgSpacing.sm),
              Flexible(
                child: Text(
                  Theme.of(context).brightness == Brightness.dark
                      ? l10n.shellSwitchToLightMode
                      : l10n.shellSwitchToDarkMode,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'settings',
          child: Row(
            children: [
              const Icon(Icons.settings_outlined, size: 20),
              const SizedBox(width: TmgSpacing.sm),
              Flexible(child: Text(l10n.shellSettings)),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              const Icon(Icons.logout, size: 20),
              const SizedBox(width: TmgSpacing.sm),
              Flexible(child: Text(l10n.shellLogout)),
            ],
          ),
        ),
      ],
      child: SizedBox(
        width: TmgControlTokens.controlHeightMd,
        height: TmgControlTokens.controlHeightMd,
        child: Icon(
          Icons.account_circle_outlined,
          semanticLabel: l10n.shellProfile,
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar(
    BuildContext context,
    AppLocalizations l10n,
    int selectedIndex,
  ) {
    final width = _sidebarCollapsed ? 72.0 : 248.0;
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: width,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: BorderDirectional(
          end: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 64,
            child: Row(
              children: [
                if (!_sidebarCollapsed)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: TmgSpacing.md,
                      ),
                      child: Text(
                        l10n.shellWorkspace,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                IconButton(
                  tooltip: _sidebarCollapsed
                      ? l10n.shellExpandSidebar
                      : l10n.shellCollapseSidebar,
                  onPressed: () =>
                      setState(() => _sidebarCollapsed = !_sidebarCollapsed),
                  icon: Icon(
                    _sidebarCollapsed
                        ? Icons.chevron_right
                        : Icons.chevron_left,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Scrollbar(
              controller: _sidebarScrollController,
              thumbVisibility: true,
              child: ListView.builder(
                key: const ValueKey<String>('tmgDesktopSidebarDestinations'),
                controller: _sidebarScrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: TmgSpacing.xs,
                  vertical: TmgSpacing.sm,
                ),
                itemCount: _visibleDestinations.length,
                itemBuilder: (context, index) {
                  final destination = _visibleDestinations[index];
                  final selected = index == selectedIndex;
                  return Tooltip(
                    message: _sidebarCollapsed ? destination.label : '',
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: destination.label,
                      child: InkWell(
                        onTap: () => _selectDestination(destination),
                        borderRadius: BorderRadius.circular(TmgRadius.md),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: TmgControlTokens.controlHeightMd,
                          ),
                          margin: const EdgeInsets.only(bottom: TmgSpacing.xs),
                          padding: EdgeInsets.symmetric(
                            horizontal: _sidebarCollapsed
                                ? TmgSpacing.md
                                : TmgSpacing.smd,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? scheme.secondaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(TmgRadius.md),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                destination.icon,
                                color: selected
                                    ? scheme.onSecondaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                              if (!_sidebarCollapsed) ...[
                                const SizedBox(width: TmgSpacing.smd),
                                Expanded(
                                  child: Text(
                                    destination.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageStack(int selectedIndex) {
    if (selectedIndex < 0) {
      return const SizedBox.expand();
    }
    return IndexedStack(
      index: selectedIndex,
      children: _visibleDestinations
          .map(
            (destination) => KeyedSubtree(
              key: ValueKey<String>(destination.id),
              child: destination.page,
            ),
          )
          .toList(growable: false),
    );
  }

  void _toggleTheme() {
    widget.onThemeModeChanged(
      Theme.of(context).brightness == Brightness.dark
          ? ThemeMode.light
          : ThemeMode.dark,
    );
  }
}

class _DestinationPalette extends StatefulWidget {
  const _DestinationPalette({
    required this.destinations,
    required this.onSelected,
  });

  final List<TmgShellDestination> destinations;
  final ValueChanged<TmgShellDestination> onSelected;

  @override
  State<_DestinationPalette> createState() => _DestinationPaletteState();
}

class _DestinationPaletteState extends State<_DestinationPalette> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = _controller.text.trim().toLowerCase();
    final results = widget.destinations
        .where((destination) => destination.label.toLowerCase().contains(query))
        .toList(growable: false);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(TmgSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.shellSearchHint,
                  labelText: l10n.shellSearchTitle,
                ),
                textInputAction: TextInputAction.search,
              ),
              const SizedBox(height: TmgSpacing.sm),
              Flexible(
                child: results.isEmpty
                    ? TmgEmptyState(
                        icon: Icons.search_off,
                        title: l10n.shellNoSearchResults,
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final destination = results[index];
                          return ListTile(
                            minTileHeight: TmgControlTokens.controlHeightMd,
                            leading: Icon(destination.icon),
                            title: Text(destination.label),
                            onTap: () => widget.onSelected(destination),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
