import 'platform_admin_navigation.dart';
import '../../services/governance/platform_admin_access_service.dart';
import '../../services/governance/platform_revenue_metrics_service.dart';
import '../device_intelligence/presentation/device_intelligence_admin_tab.dart';

import 'package:share_plus/share_plus.dart';

import '../partners/partner_admin_oversight_card.dart';
import '../platform_v2/presentation/admin_executive_quick_hub_card.dart';
import '../platform_v2/presentation/platform_v2_admin_tab.dart';
import '../../models/service_request_model.dart';
import '../../core/utils/country_dial_service.dart';
import '../../core/utils/currency_service.dart';
import '../../widgets/country_phone_field.dart';
import '../enterprise/release_packaging_screen.dart';
import '../../widgets/admin_audit_health_center.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../models/business_model.dart';
import '../../models/message_model.dart';
import '../../services/analytics/tmg_ai_analyst.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/tmg_chat_box.dart';
import '../../widgets/tmg_notification_center.dart';

class TmgAdminPanelScreen extends StatefulWidget {
  final TmgStore store;
  const TmgAdminPanelScreen({super.key, required this.store});
  @override
  State<TmgAdminPanelScreen> createState() => _TmgAdminPanelScreenState();
}

class _TmgAdminPanelScreenState extends State<TmgAdminPanelScreen> {
  String _search = '';
  String _filter = 'ALL';
  int _adminTab = 0; // Legacy tab index mapped via PlatformAdminNavigation
  PlatformAdminCategory _selectedCategory = PlatformAdminCategory.overview;
  bool _sidebarExpanded = true;

  void _selectCategory(PlatformAdminCategory category) {
    final nav = PlatformAdminNavigation.itemFor(category);
    setState(() {
      _selectedCategory = category;
      _adminTab = nav.legacyAdminTab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = PlatformAdminAccessService.evaluate(widget.store);
    if (!auth.allowed) {
      return const Center(
        child: Text(
          'ACCESS DENIED \u2014 TMG PLATFORM ADMIN ONLY',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: TmgColors.statusRed,
          ),
        ),
      );
    }
    final fmt = NumberFormat('#,##0', 'en_US');
    final clients = widget.store.adminVisibleBusinesses;
    final activeBiz = widget.store.activeBusiness;
    final filtered = clients.where((b) {
      if (_filter == 'BLOCKED' && !b.isBlocked) return false;
      if (_filter == 'DUE' && b.balanceRemainingUGX <= 0) return false;
      if (_filter == 'PAID' && b.balanceRemainingUGX > 0) return false;
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return b.bossName.toLowerCase().contains(q) ||
          b.phone.toLowerCase().contains(q) ||
          (BusinessTypeConfig.configs[b.businessType] ??
                  BusinessTypeConfig.configs[BusinessType.retail]!)
              .title
              .toLowerCase()
              .contains(q) ||
          b.branches.any((br) => br.name.toLowerCase().contains(q));
    }).toList();

    final allPendingMoMo = <Map<String, dynamic>>[];
    for (final b in clients) {
      for (final p in b.momoPayments.where(
        (x) => !x.isVerified && x.status != 'REJECTED',
      )) {
        allPendingMoMo.add({'business': b, 'payment': p});
      }
    }

    final isDesktop = MediaQuery.of(context).size.width >= 900;
    Widget buildNavMenu({bool inDrawer = false}) {
      return Material(
        color: TmgColors.deepNavy,
        child: SizedBox(
          width: inDrawer ? null : (_sidebarExpanded ? 232 : 68),
          child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              color: TmgColors.primaryNavy,
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings, color: Colors.amberAccent, size: 22),
                  if (inDrawer || _sidebarExpanded) ...[
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'TMG Command Center',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                  ],
                  if (!inDrawer)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(_sidebarExpanded ? Icons.chevron_left : Icons.chevron_right, color: Colors.white70, size: 18),
                      onPressed: () => setState(() => _sidebarExpanded = !_sidebarExpanded),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: PlatformAdminNavigation.items.map((item) {
                  final selected = _selectedCategory == item.category;
                  return ListTile(
                    dense: true,
                    selected: selected,
                    selectedTileColor: Colors.white.withValues(alpha: 0.14),
                    leading: Icon(item.icon, color: selected ? Colors.amberAccent : Colors.white70, size: 20),
                    title: (inDrawer || _sidebarExpanded)
                        ? Text(
                            item.label,
                            style: TextStyle(
                              color: selected ? Colors.white : Colors.white70,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                              fontSize: 12.5,
                            ),
                          )
                        : null,
                    onTap: () {
                      _selectCategory(item.category);
                      if (inDrawer) Navigator.pop(context);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        ),
      );
    }

    final mainWorkspace = Column(
      children: [
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  avatar: Icon(
                    Icons.storefront,
                    size: 15,
                    color: _adminTab == 0
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Client Fleet (${clients.length})',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 0
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 0,
                  onSelected: (_) => setState(() => _adminTab = 0),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.payments,
                    size: 15,
                    color: _adminTab == 1
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    '${widget.store.isGlobalMarket ? 'Billing' : 'MoMo'} (${allPendingMoMo.length}) & AI',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 1
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 1,
                  onSelected: (_) => setState(() => _adminTab = 1),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.support_agent,
                    size: 15,
                    color: _adminTab == 2
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Support',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 2
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 2,
                  onSelected: (_) => setState(() => _adminTab = 2),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.shield_outlined,
                    size: 15,
                    color: _adminTab == 3
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Audit & Health',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 3
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 3,
                  onSelected: (_) => setState(() => _adminTab = 3),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.handshake,
                    size: 15,
                    color: _adminTab == 4
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Services (${widget.store.serviceRequests.length})',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 4
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 4,
                  onSelected: (_) => setState(() => _adminTab = 4),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.tune,
                    size: 15,
                    color: _adminTab == 5
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Plans & Flags',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 5
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 5,
                  onSelected: (_) => setState(() => _adminTab = 5),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.verified_user,
                    size: 15,
                    color: _adminTab == 6
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Partners (${widget.store.allPartners.length})',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 6
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 6,
                  onSelected: (_) => setState(() => _adminTab = 6),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  avatar: Icon(
                    Icons.memory_rounded,
                    size: 15,
                    color: _adminTab == 7
                        ? Colors.white
                        : TmgColors.primaryNavy,
                  ),
                  label: Text(
                    'Device Intel',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _adminTab == 7
                          ? Colors.white
                          : TmgColors.primaryNavy,
                    ),
                  ),
                  selectedColor: TmgColors.primaryNavy,
                  selected: _adminTab == 7,
                  onSelected: (_) => setState(() => _adminTab = 7),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: widget.store.isPlatformGovernanceMode
                      ? const Color(0xFF0A1628)
                      : Colors.amber.shade900,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      widget.store.isPlatformGovernanceMode
                          ? Icons.admin_panel_settings
                          : Icons.business_center,
                      color: Colors.amberAccent,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.store.isPlatformGovernanceMode
                            ? 'PLATFORM GOVERNANCE MODE (HQ) - Controlling Global Licenses, Stations & Policies'
                            : 'CLIENT INSPECTION MODE: ${widget.store.activeBusiness.businessName} (${widget.store.activeBusiness.id})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (!widget.store.isPlatformGovernanceMode)
                      TextButton(
                        onPressed: () => setState(
                          () => widget.store.exitClientInspectionMode(),
                        ),
                        child: const Text(
                          'Return to HQ Governance',
                          style: TextStyle(
                            color: Colors.amberAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      )
                    else
                      TextButton(
                        onPressed: () async {
                          await widget.store.loadRealCloudBusinessesForAdmin();
                          if (mounted) setState(() {});
                        },
                        child: const Text(
                          'Sync Real Clients',
                          style: TextStyle(
                            color: Colors.amberAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              AdminExecutiveQuickHubCard(
                totalClients: clients.length,
                pendingMoMoCount: allPendingMoMo.length,
                activeFilter: _filter,
                onSelectFilter: (f) => setState(() => _filter = f),
                onSelectTab: (t) => setState(() => _adminTab = t),
                onCurrencyChanged: () => setState(() {}),
              ),
              const SizedBox(height: 8),
              if (_adminTab == 0 || _adminTab == 1)
                Builder(
                  builder: (context) {
final revSnap = PlatformRevenueMetricsService.compute(clients: clients);
                    final currency = revSnap.reportingCurrency;
                    final totalMrr = revSnap.contractedMrrUsd;
                    final totalArr = revSnap.projectedArrUsd;
                    final collected = revSnap.verifiedCollectedUsd;
                    final activeCount = revSnap.activePaidSubscriptions;
                    final blockedCount = revSnap.blockedTenants;
                    final churnPct = revSnap.blockedTenantRatioPercent;
                    final collectionPct = (totalMrr + revSnap.outstandingBalanceUsd) > 0
                        ? (collected / (totalMrr + revSnap.outstandingBalanceUsd)) * 100.0
                        : 0.0;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.analytics,
                                  color: TmgColors.primaryNavy,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'TMG HQ PLATFORM ANALYTICS (MRR / ARR)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TmgColors.primaryNavy.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    widget.store.isGlobalMarket
                                        ? 'REGION: GLOBAL'
                                        : 'REGION: AFRICA',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: TmgColors.primaryNavy,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                Text(
                                  "MRR: ${CurrencyService.format(totalMrr, currency)}",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                                Text(
                                  "ARR: ${CurrencyService.format(totalArr, currency)}",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: TmgColors.statusGreen,
                                  ),
                                ),
                                Text(
                                  "Active: $activeCount / ${clients.length}",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  "Collection: ${collectionPct.toStringAsFixed(1)}%",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  "Blocked Ratio: ${churnPct.toStringAsFixed(1)}%",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: churnPct > 15
                                        ? TmgColors.statusRed
                                        : Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  final hqSummary =
                                      'TMG HQ EXECUTIVE REPORT\n'
                                      'Region: ${widget.store.isGlobalMarket ? "GLOBAL" : "AFRICA"}\n'
                                      'MRR: ${CurrencyService.format(totalMrr, currency)} | ARR: ${CurrencyService.format(totalArr, currency)}\n'
                                      'Active Fleet: $activeCount / ${clients.length} (Blocked: $blockedCount)\n'
                                      'Collection: ${collectionPct.toStringAsFixed(1)}% | Blocked Ratio: ${churnPct.toStringAsFixed(1)}%';
                                  SharePlus.instance.share(
                                    ShareParams(text: hqSummary),
                                  );
                                },
                                icon: const Icon(
                                  Icons.share,
                                  size: 15,
                                  color: TmgColors.primaryNavy,
                                ),
                                label: const Text(
                                  'Share HQ Report',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              // SUB-TAB 3: AUDIT & HEALTH CENTER
              if (_adminTab == 3) ...[
                Card(
                  color: Colors.brown.shade50,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Icon(
                      Icons.install_mobile_outlined,
                      color: Colors.brown.shade800,
                    ),
                    title: const Text(
                      'Android & Windows Release Packaging',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: const Text(
                      'Manage APK, Play AAB, Windows EXE builds & release channels (Platform Owner Only)',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ReleasePackagingScreen(store: widget.store),
                      ),
                    ),
                  ),
                ),
                AdminAuditAndHealthCenter(store: widget.store),
              ],
              // SUB-TAB 5: PLATFORM v2.0 PLANS, FEATURE FLAGS & ENTERPRISE WATERMARKS
              if (_adminTab == 5) const PlatformV2AdminTab(),
              if (_adminTab == 6)
                PartnerAdminOversightCard(store: widget.store),

              if (_adminTab == 7)
                DeviceIntelligenceAdminTab(store: widget.store),

              // SUB-TAB 4: PROFESSIONAL SERVICE REQUESTS PIPELINE (6 STATES)
              if (_adminTab == 4) ...[
                Text(
                  'PROFESSIONAL SERVICE REQUESTS PIPELINE (${widget.store.serviceRequests.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.store.serviceRequests.isEmpty)
                  const Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.handshake,
                        color: TmgColors.primaryNavy,
                      ),
                      title: Text('No client service requests yet.'),
                      subtitle: Text(
                        'Requests submitted from the Outcome Marketplace appear here for quoting, assignment & delivery.',
                      ),
                    ),
                  )
                else
                  ...widget.store.serviceRequests.map((req) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${req.serviceCategory} \u2022 ${req.serviceTitle}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                Chip(
                                  backgroundColor:
                                      req.status ==
                                          ServiceRequestStatus.completed
                                      ? TmgColors.statusGreen
                                      : (req.status ==
                                                ServiceRequestStatus.cancelled
                                            ? TmgColors.statusRed
                                            : TmgColors.primaryNavy),
                                  label: Text(
                                    req.status.label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Client: ${req.clientName} (${req.clientPhone}) \u2022 Est. Quote: ${widget.store.formatMoneyForCurrency(req.quotedAmount, req.currencyCode)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Brief: ${req.businessDetails}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
                            ),
                            if (req.deliverableUrl.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Deliverable: ${req.deliverableUrl}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: TmgColors.statusGreen,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: ServiceRequestStatus.values.map((st) {
                                final isCurrent = req.status == st;
                                return ChoiceChip(
                                  label: Text(
                                    st.label,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  selected: isCurrent,
                                  onSelected: (_) {
                                    widget.store.updateServiceRequest(
                                      requestId: req.id,
                                      status: st,
                                    );
                                    setState(() {});
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],

              // SUB-TAB 0: CLIENT FLEET MANAGEMENT
              if (_adminTab == 0) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'TMG SUPER ADMIN \u2022 CLIENT FLEET',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    TmgNotificationCenter(store: widget.store),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () => _showRegisterClientDialog(context),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '+ REGISTER NEW CLIENT (ALL 12 GLOBAL SECTORS)',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Card(
                        color: Colors.blue,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              const Text(
                                'CLIENTS',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${clients.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Card(
                        color: Colors.green,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'COLLECTED',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${widget.store.currencyCode} ${fmt.format(widget.store.totalCollectedUGX)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Card(
                        color: Colors.orange,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            children: [
                              const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'BALANCE DUE',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${widget.store.currencyCode} ${fmt.format(widget.store.totalBalanceDueUGX)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search client by Owner name, phone, sector, or branch...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _search = ''),
                          )
                        : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in [
                        ['ALL', 'ALL (${clients.length})'],
                        ['PAID', 'PAID GREEN'],
                        ['DUE', 'BALANCE DUE'],
                        [
                          'BLOCKED',
                          'BLOCKED (${widget.store.blockedClientsCount})',
                        ],
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              f[1],
                              style: const TextStyle(fontSize: 11),
                            ),
                            selected: _filter == f[0],
                            onSelected: (_) => setState(() => _filter = f[0]),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ...filtered.map((b) {
                  final isSelected = b.id == activeBiz.id;
                  final sector =
                      (BusinessTypeConfig.configs[b.businessType] ??
                      BusinessTypeConfig.configs[BusinessType.retail]!);
                  final pendingCount = b.momoPayments
                      .where((p) => !p.isVerified && p.status != 'REJECTED')
                      .length;
                  final badgeColor = b.isBlocked
                      ? TmgColors.statusRed
                      : b.balanceRemainingUGX <= 0
                      ? TmgColors.statusGreen
                      : b.amountPaidUGX > 0
                      ? TmgColors.statusYellow
                      : TmgColors.statusRed;
                  return Card(
                    elevation: isSelected ? 3 : 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected
                            ? TmgColors.primaryNavy
                            : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            b.bossName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        if (isSelected) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: TmgColors.primaryNavy,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'ACTIVE VIEW',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      '${b.phone} \u2022 ${sector.title}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Flexible(
                                fit: FlexFit.loose,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Chip(
                                    backgroundColor: badgeColor,
                                    label: Text(
                                      b.paymentStatusBadge,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Plan: ${b.planName} (${widget.store.formatMoneyForCurrency(b.monthlyFeeUGX, widget.store.currencyCode)}/mo) \u2022 Branches: ${b.branches.length} / ${b.maxBranchesAllowed == 999 ? "\u221E" : b.maxBranchesAllowed}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Paid: ${widget.store.formatMoneyForCurrency(b.amountPaidUGX, widget.store.currencyCode)} \u2022 Balance Due: ${widget.store.formatMoneyForCurrency(b.balanceRemainingUGX, widget.store.currencyCode)}${pendingCount > 0 ? " \u2022 $pendingCount MoMo receipt(s) pending!" : ""}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: b.balanceRemainingUGX > 0
                                  ? Colors.deepOrange
                                  : TmgColors.statusGreen,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isSelected
                                        ? Colors.blueGrey
                                        : TmgColors.primaryNavy,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                  ),
                                  onPressed: () {
                                    widget.store.switchActiveBusiness(b.id);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Switched workspace to ${b.bossName} (${sector.title})',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.swap_horiz, size: 16),
                                  label: Text(
                                    isSelected
                                        ? 'Active Workspace'
                                        : 'Switch / Open',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: () =>
                                    _openClientControlSheet(context, b),
                                icon: const Icon(Icons.tune_rounded, size: 16),
                                label: const Text(
                                  'Manage Client',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
              // SUB-TAB 1: GLOBAL MOMO RECEIPTS QUEUE (VERIFY / REJECT + AUTO-UPGRADE) & AI FLEET ADVISOR
              if (_adminTab == 1) ...[
                Text(
                  '${widget.store.isGlobalMarket ? 'GLOBAL BILLING & PAYMENT' : 'MOBILE MONEY & BILLING'} QUEUE (${allPendingMoMo.length} PENDING)',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                if (allPendingMoMo.isEmpty)
                  const Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.verified,
                        color: TmgColors.statusGreen,
                      ),
                      title: Text(
                        'No pending payment receipts across all clients. All verified!',
                      ),
                    ),
                  )
                else
                  ...allPendingMoMo.map((entry) {
                    final b = entry['business'] as BusinessModel;
                    final p = entry['payment'] as MoMoPaymentModel;
                    final isUpgradeReq =
                        p.requestedPlanName != null &&
                        p.requestedPlanName != b.planName;
                    return Card(
                      color: Colors.amber.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${b.bossName} \u2022 ${widget.store.formatMoneyForCurrency(p.amountUGX, widget.store.currencyCode)} (Ref: ${p.transactionRef})',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'From: ${p.payerPhone} \u2022 Submitted: ${DateFormat('dd MMM HH:mm').format(p.submittedAt)}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            if (isUpgradeReq)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Chip(
                                  backgroundColor: TmgColors.primaryNavy,
                                  label: Text(
                                    'PLAN UPGRADE REQUEST: ${b.planName} \u00E2\u2020\u2019 ${p.requestedPlanName}',
                                    style: const TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () {
                                    widget.store.verifyMoMoPayment(
                                      p.id,
                                      businessId: b.id,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: TmgColors.statusGreen,
                                        content: Text(
                                          isUpgradeReq
                                              ? 'Verified & Auto-Promoted ${b.bossName} to ${p.requestedPlanName}!'
                                              : 'Verified ${widget.store.formatMoney(p.amountUGX)} for ${b.bossName}!',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.check_circle,
                                    size: 16,
                                  ),
                                  label: Text(
                                    isUpgradeReq
                                        ? 'VERIFY & UPGRADE'
                                        : 'VERIFY',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: TmgColors.statusRed,
                                  ),
                                  onPressed: () {
                                    widget.store.rejectMoMoPayment(
                                      p.id,
                                      businessId: b.id,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: TmgColors.statusRed,
                                        content: Text(
                                          'Rejected Ref ${p.transactionRef} for ${b.bossName}.',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.cancel, size: 16),
                                  label: const Text('REJECT'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 14),
                const Text(
                  'AI PLATFORM FLEET ADVISOR (ALL CLIENTS)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 6),
                ...TmgAiAnalyst.analyzePlatformFleet(
                  widget.store.adminVisibleBusinesses,
                ).map(
                  (ins) => Card(
                    color: ins.impactLevel == 'HIGH'
                        ? Colors.red.shade50
                        : Colors.indigo.shade50,
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.auto_awesome,
                        color: ins.impactLevel == 'HIGH'
                            ? TmgColors.statusRed
                            : TmgColors.primaryNavy,
                      ),
                      title: Text(
                        ins.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        '${ins.explanation}\nAction: ${ins.recommendedAction}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ],
              // SUB-TAB 2: DIRECT SUPPORT CHAT WITH ACTIVE CLIENT
              if (_adminTab == 2) ...[
                TmgChatBox(
                  store: widget.store,
                  channel: MessageChannel.adminToBoss,
                  branchId: 'ALL',
                  currentRole: 'TMG_ADMIN',
                  currentSenderName: 'TMG Admin',
                  title:
                      'DIRECT SUPPORT CHAT \u2022 ${activeBiz.bossName.toUpperCase()}',
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final activeNav = PlatformAdminNavigation.itemFor(_selectedCategory);
    return Scaffold(
      appBar: isDesktop
          ? null
          : AppBar(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
              title: Text(
                'TMG Command Center \u2022 ${activeNav.label}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
      drawer: isDesktop ? null : Drawer(child: buildNavMenu(inDrawer: true)),
      body: isDesktop
          ? Row(
              children: [
                buildNavMenu(inDrawer: false),
                Expanded(child: mainWorkspace),
              ],
            )
          : mainWorkspace,
    );
  }
  void _showPriceDialog(BuildContext context, BusinessModel targetBiz) {
    final priceCtrl = TextEditingController(
      text: targetBiz.monthlyFeeUGX.toStringAsFixed(0),
    );
    final dateCtrl = TextEditingController(text: '1st Next Month');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('30-Day Price Notice \u2022 ${targetBiz.bossName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'New Monthly Price (${widget.store.currencyCode})',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: dateCtrl,
              decoration: const InputDecoration(
                labelText: 'Effective Date Label',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = double.tryParse(priceCtrl.text) ?? 0;
              if (v <= 0) return;
              widget.store.adminUpdatePrice(
                v,
                dateCtrl.text.trim(),
                businessId: targetBiz.id,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Send 30-Day Notice'),
          ),
        ],
      ),
    );
  }

  void _showRegisterClientDialog(BuildContext context) {
    final bossCtrl = TextEditingController();
    final defaultCountry = CountryDialService.countries.firstWhere(
      (c) => c.isoCode == widget.store.defaultAdminCountryCode,
      orElse: () => CountryDialService.countries.first,
    );
    String selectedCountryCode = defaultCountry.isoCode;
    String selectedDialCode = defaultCountry.dialCode;
    String selectedCurrencyCode = widget.store.defaultAdminCurrencyCode;
    final phoneCtrl = TextEditingController(text: selectedDialCode);
    final branchCtrl = TextEditingController();
    final feeCtrl = TextEditingController(
      text: widget.store.growthFeeUGX.toStringAsFixed(0),
    );
    final paidCtrl = TextEditingController(text: '0');
    final managerCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    BusinessType selectedType = BusinessType.retail;
    String selectedPlan = 'Business Plan';
    String openTime = '08:00';
    String closeTime = '20:00';
    bool revealAdminClientPin = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text('+ REGISTER NEW CLIENT'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Onboard any of the 12 global business sectors with client-specific country, dial code & billing currency.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bossCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Owner / Executive Full Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CountryPhoneField(
                    controller: phoneCtrl,
                    marketConfig: widget.store.marketConfig,
                    initialDialCode: selectedDialCode,
                    labelText: 'Owner Phone / WhatsApp *',
                    onCountryChanged: (c) {
                      setD(() {
                        selectedCountryCode = c.isoCode;
                        selectedDialCode = c.dialCode;
                        selectedCurrencyCode = c.currencyCode;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField(
                    isExpanded: true,
                    initialValue:
                        CurrencyService.allCurrencies.any(
                          (c) => c.code == selectedCurrencyCode,
                        )
                        ? selectedCurrencyCode
                        : 'USD',
                    decoration: const InputDecoration(
                      labelText: 'Client Billing Currency *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: CurrencyService.allCurrencies
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.code,
                            child: Text(c.dropdownLabel),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setD(() => selectedCurrencyCode = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField(
                    isExpanded: true,
                    initialValue: selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Business Sector (12 Global Industries) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: BusinessType.values
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(BusinessTypeConfig.configs[t]!.title),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setD(() => selectedType = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField(
                    isExpanded: true,
                    initialValue: selectedPlan,
                    decoration: const InputDecoration(
                      labelText: 'Subscription Plan',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items:
                        [
                              'Free Plan',
                              'Starter Plan',
                              'Business Plan',
                              'Enterprise Plan',
                            ]
                            .map(
                              (p) => DropdownMenuItem(value: p, child: Text(p)),
                            )
                            .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setD(() {
                        selectedPlan = v;
                        if (v == 'Free Plan') feeCtrl.text = '0';
                        if (v == 'Starter Plan') {
                          feeCtrl.text = widget.store.starterFeeUGX
                              .toStringAsFixed(0);
                        }
                        if (v == 'Business Plan') {
                          feeCtrl.text = widget.store.growthFeeUGX
                              .toStringAsFixed(0);
                        }
                        if (v == 'Enterprise Plan') {
                          feeCtrl.text = widget.store.enterpriseFeeUGX
                              .toStringAsFixed(0);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: feeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Monthly Fee ($selectedCurrencyCode)',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: paidCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Initial Paid ($selectedCurrencyCode)',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: branchCtrl,
                    decoration: const InputDecoration(
                      labelText: 'First Branch / Site Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                            labelText: 'Open (08:00)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (v) => openTime = v,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                            labelText: 'Close (20:00)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (v) => closeTime = v,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: managerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'First Staff / Cashier Name *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pinCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          obscureText: !revealAdminClientPin,
                          decoration: InputDecoration(
                            labelText: 'Strong 4-Digit PIN *',
                            counterText: '',
                            suffixIcon: IconButton(
                              icon: Icon(
                                revealAdminClientPin
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                size: 18,
                              ),
                              onPressed: () => setD(
                                () => revealAdminClientPin =
                                    !revealAdminClientPin,
                              ),
                            ),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.statusGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (bossCtrl.text.trim().isEmpty ||
                    phoneCtrl.text.trim().isEmpty ||
                    branchCtrl.text.trim().isEmpty) {
                  return;
                }
                if (!TmgStore.isStrongPin(pinCtrl.text.trim())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: TmgColors.statusRed,
                      content: Text(
                        'Enter a strong 4-digit PIN (not 1234/0000).',
                      ),
                    ),
                  );
                  return;
                }
                widget.store.registerNewClient(
                  bossName: bossCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  type: selectedType,
                  planName: selectedPlan,
                  feeUGX:
                      double.tryParse(feeCtrl.text) ??
                      widget.store.growthFeeUGX,
                  initialPaidUGX: double.tryParse(paidCtrl.text) ?? 0,
                  branchName: branchCtrl.text.trim(),
                  openTime: openTime.trim().isEmpty ? '08:00' : openTime.trim(),
                  closeTime: closeTime.trim().isEmpty
                      ? '20:00'
                      : closeTime.trim(),
                  managerName: managerCtrl.text.trim().isEmpty
                      ? 'Cashier 1'
                      : managerCtrl.text.trim(),
                  managerPin: pinCtrl.text.trim(),
                  currencyCode: selectedCurrencyCode,
                  countryCode: selectedCountryCode,
                  dialCode: selectedDialCode,
                );
                Navigator.pop(ctx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: TmgColors.statusGreen,
                    content: Text(
                      'Client ${bossCtrl.text.trim()} ($selectedCountryCode / $selectedCurrencyCode) registered!',
                    ),
                  ),
                );
              },
              child: const Text('REGISTER CLIENT'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCustomPlanFeeDialog(BuildContext context, BusinessModel targetBiz) {
    final planCtrl = TextEditingController(text: targetBiz.planName);
    final feeCtrl = TextEditingController(
      text: targetBiz.monthlyFeeUGX.toStringAsFixed(0),
    );
    final branchLimitCtrl = TextEditingController(
      text: targetBiz.maxBranchesAllowed == 999
          ? '999'
          : targetBiz.maxBranchesAllowed.toString(),
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: Text('Custom Plan & Fee: ${targetBiz.bossName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Free (0)'),
                  onPressed: () {
                    planCtrl.text = 'Free Plan';
                    feeCtrl.text = '0';
                    branchLimitCtrl.text = '1';
                  },
                ),
                ActionChip(
                  label: const Text('Starter (20k)'),
                  onPressed: () {
                    planCtrl.text = 'Starter Plan';
                    feeCtrl.text = '20000';
                    branchLimitCtrl.text = '1';
                  },
                ),
                ActionChip(
                  label: const Text('Business (50k)'),
                  onPressed: () {
                    planCtrl.text = 'Business Plan';
                    feeCtrl.text = '50000';
                    branchLimitCtrl.text = '5';
                  },
                ),
                ActionChip(
                  label: const Text('Enterprise (\u221E)'),
                  onPressed: () {
                    planCtrl.text = 'Enterprise Custom';
                    feeCtrl.text = '250000';
                    branchLimitCtrl.text = '999';
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: planCtrl,
              decoration: const InputDecoration(
                labelText: 'Plan Title *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: feeCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText:
                    'Custom Monthly Fee (${widget.store.currencyCode}) *',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: branchLimitCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Max Branches Allowed (999 = Unlimited)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final fee =
                  double.tryParse(feeCtrl.text.trim()) ??
                  targetBiz.monthlyFeeUGX;
              final maxB =
                  int.tryParse(branchLimitCtrl.text.trim()) ??
                  targetBiz.maxBranchesAllowed;
              widget.store.setClientCustomPlanAndFee(
                businessId: targetBiz.id,
                newPlanName: planCtrl.text.trim().isEmpty
                    ? 'Enterprise Custom'
                    : planCtrl.text.trim(),
                newMonthlyFeeUGX: fee,
                customMaxBranches: maxB,
              );
              setState(() {});
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: TmgColors.statusGreen,
                  content: Text(
                    'Updated ${targetBiz.bossName} to ${planCtrl.text} (${widget.store.formatMoneyForCurrency(fee, widget.store.currencyCode)}/mo)!',
                  ),
                ),
              );
            },
            child: const Text('Save Custom Rate'),
          ),
        ],
      ),
    );
  }

  void _openClientControlSheet(BuildContext context, BusinessModel b) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MANAGE CLIENT \u2022 ${b.bossName.toUpperCase()}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.add_card,
                  color: TmgColors.statusGreen,
                ),
                title: Text(
                  widget.store.isGlobalMarket
                      ? 'Apply +50 Credit Payment'
                      : 'Apply +100,000 Credit Payment',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.store.recordMoMoPayment(100000, businessId: b.id);
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.tune, color: TmgColors.primaryNavy),
                title: const Text(
                  'Change Subscription Plan / Custom Fee',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCustomPlanFeeDialog(context, b);
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.price_change, color: Colors.orange),
                title: const Text(
                  'Send 30-Day Price Adjustment Notice',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showPriceDialog(context, b);
                },
              ),
              ListTile(
                dense: true,
                leading: Icon(
                  b.isBlocked ? Icons.lock_open : Icons.block,
                  color: b.isBlocked
                      ? TmgColors.statusGreen
                      : TmgColors.statusRed,
                ),
                title: Text(
                  b.isBlocked
                      ? 'Unblock & Restore POS Access'
                      : 'Suspend / Block POS Access',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.store.toggleBlockShop(businessId: b.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: b.isBlocked
                          ? TmgColors.statusRed
                          : TmgColors.statusGreen,
                      content: Text(
                        b.isBlocked
                            ? 'SUSPENDED: ${b.bossName} locked from POS sales!'
                            : 'UNLOCKED: ${b.bossName} restored & notified!',
                      ),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.delete_forever,
                  color: TmgColors.statusRed,
                ),
                title: const Text(
                  'Delete Client Workspace',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: TmgColors.statusRed,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      insetPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 18,
                      ),
                      title: Text('Delete Client \u2022 ${b.bossName}?'),
                      content: Text(
                        'This permanently removes ${b.bossName} (${b.branches.length} branches) and all associated workspace records from this device. Continue?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.statusRed,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const Text('Delete Client'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    final err = widget.store.deleteClientBusiness(b.id);
                    if (!context.mounted) return;
                    if (err != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: TmgColors.statusRed,
                          content: Text(err),
                        ),
                      );
                    } else {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: TmgColors.statusGreen,
                          content: Text(
                            'Deleted client workspace: ${b.bossName}',
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
