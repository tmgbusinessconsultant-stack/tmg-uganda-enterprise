import 'dart:math' as math;

import '../customers/customer_service_hub_engine.dart';
import '../security/audit_log_service.dart';

enum DashboardEventType {
  dashboardOpen('dashboard_open'),
  cardClick('card_click'),
  searchUsage('search_usage'),
  navigationUsage('navigation_usage'),
  widgetExpand('widget_expand'),
  widgetCollapse('widget_collapse'),
  featureLaunch('feature_launch'),
  featureExit('feature_exit'),
  sessionDuration('session_duration'),
  abandonment('abandonment');

  final String code;
  const DashboardEventType(this.code);
}

enum ProtectionLevel { critical, high, normal, optional }

enum LayoutRecommendationAction {
  promotePin('PROMOTE_PIN'),
  moveUp('MOVE_UP'),
  collapsePanel('COLLAPSE_PANEL'),
  addShortcut('ADD_SHORTCUT'),
  demoteBelowFold('DEMOTE_BELOW_FOLD');

  final String code;
  const LayoutRecommendationAction(this.code);
}

class DashboardTelemetryEvent {
  final String eventId;
  final String businessId;
  final String branchId;
  final String actorRole;
  final DashboardEventType type;
  final String targetId;
  final Map<String, dynamic> metadata;
  final DateTime occurredAt;
  const DashboardTelemetryEvent({
    required this.eventId,
    required this.businessId,
    required this.branchId,
    required this.actorRole,
    required this.type,
    required this.targetId,
    this.metadata = const {},
    required this.occurredAt,
  });
}

class DashboardWidgetDescriptor {
  final String widgetId;
  final String title;
  final String domainCategory;
  final ProtectionLevel protectionLevel;
  final bool revenueLinked;
  final int defaultRank;
  final double bossRoleWeight;
  final double workerRoleWeight;
  final String linkedFeatureName;
  const DashboardWidgetDescriptor({
    required this.widgetId,
    required this.title,
    required this.domainCategory,
    required this.protectionLevel,
    this.revenueLinked = false,
    required this.defaultRank,
    this.bossRoleWeight = 1.0,
    this.workerRoleWeight = 1.0,
    this.linkedFeatureName = '',
  });
  double roleWeightFor(String role) {
    final normalized = role.trim().toUpperCase();
    if (normalized == 'WORKER' ||
        normalized == 'STAFF' ||
        normalized == 'CASHIER') {
      return workerRoleWeight;
    }
    return bossRoleWeight;
  }
}

class LayoutRecommendationRationale {
  final String reasonSummary;
  final String revenueImpactLabel;
  final String searchDemandLabel;
  final String roleAlignmentLabel;
  final String currentPositionLabel;
  final String expectedBenefit;
  const LayoutRecommendationRationale({
    required this.reasonSummary,
    required this.revenueImpactLabel,
    required this.searchDemandLabel,
    required this.roleAlignmentLabel,
    required this.currentPositionLabel,
    required this.expectedBenefit,
  });
}

class LayoutRecommendationProposal {
  final String proposalId;
  final String businessId;
  final String targetRole;
  final String widgetId;
  final String widgetTitle;
  final ProtectionLevel protectionLevel;
  final LayoutRecommendationAction action;
  final int currentRank;
  final int proposedRank;
  final double priorityScore;
  final LayoutRecommendationRationale rationale;
  final DateTime createdAt;
  const LayoutRecommendationProposal({
    required this.proposalId,
    required this.businessId,
    required this.targetRole,
    required this.widgetId,
    required this.widgetTitle,
    required this.protectionLevel,
    required this.action,
    required this.currentRank,
    required this.proposedRank,
    required this.priorityScore,
    required this.rationale,
    required this.createdAt,
  });
}

class WorkspaceLayoutState {
  final String businessId;
  final String role;
  final List<String> orderedWidgetIds;
  final Set<String> pinnedWidgetIds;
  final Set<String> collapsedWidgetIds;
  final bool isLayoutLocked;
  final DateTime updatedAt;
  const WorkspaceLayoutState({
    required this.businessId,
    required this.role,
    required this.orderedWidgetIds,
    this.pinnedWidgetIds = const {},
    this.collapsedWidgetIds = const {},
    this.isLayoutLocked = false,
    required this.updatedAt,
  });
  WorkspaceLayoutState copyWith({
    List<String>? orderedWidgetIds,
    Set<String>? pinnedWidgetIds,
    Set<String>? collapsedWidgetIds,
    bool? isLayoutLocked,
    DateTime? updatedAt,
  }) {
    return WorkspaceLayoutState(
      businessId: businessId,
      role: role,
      orderedWidgetIds: orderedWidgetIds ?? this.orderedWidgetIds,
      pinnedWidgetIds: pinnedWidgetIds ?? this.pinnedWidgetIds,
      collapsedWidgetIds: collapsedWidgetIds ?? this.collapsedWidgetIds,
      isLayoutLocked: isLayoutLocked ?? this.isLayoutLocked,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class DashboardWidgetRegistry {
  static const List<DashboardWidgetDescriptor> allWidgets = [
    DashboardWidgetDescriptor(
      widgetId: 'tax_compliance_alerts',
      title: 'Tax, VAT & Statutory Compliance',
      domainCategory: 'COMPLIANCE',
      protectionLevel: ProtectionLevel.critical,
      revenueLinked: false,
      defaultRank: 1,
      bossRoleWeight: 1.50,
      workerRoleWeight: 0.80,
      linkedFeatureName: 'Tax & Compliance',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'overdue_approvals_center',
      title: 'Universal Approval & Audit Center',
      domainCategory: 'GOVERNANCE',
      protectionLevel: ProtectionLevel.critical,
      revenueLinked: false,
      defaultRank: 2,
      bossRoleWeight: 1.45,
      workerRoleWeight: 0.70,
      linkedFeatureName: 'Audit & Approvals',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'revenue_cashflow_kpi',
      title: 'Revenue, Profit & Cash Flow KPI',
      domainCategory: 'FINANCE',
      protectionLevel: ProtectionLevel.high,
      revenueLinked: true,
      defaultRank: 3,
      bossRoleWeight: 1.45,
      workerRoleWeight: 0.65,
      linkedFeatureName: 'Financial Ledger',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'pos_new_sale_terminal',
      title: 'POS New Sale & Quick Checkout',
      domainCategory: 'OPERATIONS',
      protectionLevel: ProtectionLevel.high,
      revenueLinked: true,
      defaultRank: 4,
      bossRoleWeight: 1.10,
      workerRoleWeight: 1.60,
      linkedFeatureName: 'POS Terminal',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'inventory_stock_lookup',
      title: 'Inventory & Low-Stock Lookup',
      domainCategory: 'INVENTORY',
      protectionLevel: ProtectionLevel.normal,
      revenueLinked: true,
      defaultRank: 5,
      bossRoleWeight: 1.15,
      workerRoleWeight: 1.50,
      linkedFeatureName: 'Inventory Control',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'customer_comms_hub',
      title: 'Customer Communications & Delivery Hub',
      domainCategory: 'CRM',
      protectionLevel: ProtectionLevel.normal,
      revenueLinked: true,
      defaultRank: 6,
      bossRoleWeight: 1.20,
      workerRoleWeight: 1.25,
      linkedFeatureName: 'WhatsApp Customer Messaging',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'executive_bi_exports',
      title: 'Executive BI & PDF/Excel Reports',
      domainCategory: 'ANALYTICS',
      protectionLevel: ProtectionLevel.normal,
      revenueLinked: false,
      defaultRank: 7,
      bossRoleWeight: 1.30,
      workerRoleWeight: 0.60,
      linkedFeatureName: 'Multi-Currency Receipts',
    ),
    DashboardWidgetDescriptor(
      widgetId: 'workspace_tips_shortcuts',
      title: 'Growth Tips & Secondary Shortcuts',
      domainCategory: 'ASSISTANCE',
      protectionLevel: ProtectionLevel.optional,
      revenueLinked: false,
      defaultRank: 8,
      bossRoleWeight: 0.75,
      workerRoleWeight: 0.85,
      linkedFeatureName: 'Workspace Coach',
    ),
  ];
  static DashboardWidgetDescriptor? byId(String widgetId) {
    for (final w in allWidgets) {
      if (w.widgetId == widgetId) return w;
    }
    return null;
  }

  static List<String> defaultOrder() =>
      allWidgets.map((w) => w.widgetId).toList(growable: false);
}

class DashboardTelemetryEngine {
  static final List<DashboardTelemetryEvent> _events =
      <DashboardTelemetryEvent>[];
  static final Map<String, DateTime> _activeFeatureLaunches =
      <String, DateTime>{};
  static int _seq = 0;
  static List<DashboardTelemetryEvent> get events => List.unmodifiable(_events);
  static void resetForTesting() {
    _events.clear();
    _activeFeatureLaunches.clear();
    _seq = 0;
  }

  static DashboardTelemetryEvent recordEvent({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required DashboardEventType type,
    required String targetId,
    Map<String, dynamic> metadata = const {},
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now();
    _seq++;
    final ev = DashboardTelemetryEvent(
      eventId: 'DTE-${now.millisecondsSinceEpoch}-$_seq',
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole.trim().toUpperCase(),
      type: type,
      targetId: targetId,
      metadata: metadata,
      occurredAt: now,
    );
    _events.add(ev);
    if (_events.length > 2000) _events.removeAt(0);
    return ev;
  }

  static void recordDashboardOpen({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    String sector = 'RETAIL',
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.dashboardOpen,
      targetId: 'dashboard_root',
      metadata: {'sector': sector},
    );
  }

  static void recordCardClick({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String widgetId,
    int currentRank = 0,
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.cardClick,
      targetId: widgetId,
      metadata: {'currentRank': currentRank},
    );
  }

  static void recordSearchUsage({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String query,
    required int resultCount,
    String? matchedWidgetId,
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.searchUsage,
      targetId: matchedWidgetId ?? 'global_search',
      metadata: {
        'queryLength': query.trim().length,
        'resultCount': resultCount,
        'zeroResults': resultCount == 0,
      },
    );
  }

  static void recordNavigationUsage({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String fromRoute,
    required String toRoute,
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.navigationUsage,
      targetId: toRoute,
      metadata: {'fromRoute': fromRoute, 'toRoute': toRoute},
    );
  }

  static void recordWidgetExpand({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String widgetId,
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.widgetExpand,
      targetId: widgetId,
    );
  }

  static void recordWidgetCollapse({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String widgetId,
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.widgetCollapse,
      targetId: widgetId,
    );
  }

  static void recordFeatureLaunch({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String featureId,
  }) {
    final key = '$businessId|${actorRole.toUpperCase()}|$featureId';
    _activeFeatureLaunches[key] = DateTime.now();
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.featureLaunch,
      targetId: featureId,
    );
  }

  static void recordFeatureExit({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String featureId,
    required bool completedPrimaryAction,
  }) {
    final normalizedRole = actorRole.trim().toUpperCase();
    final key = '$businessId|$normalizedRole|$featureId';
    final startedAt = _activeFeatureLaunches.remove(key);
    final dwellMs = startedAt == null
        ? 0
        : DateTime.now().difference(startedAt).inMilliseconds;
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: normalizedRole,
      type: DashboardEventType.featureExit,
      targetId: featureId,
      metadata: {'completed': completedPrimaryAction, 'dwellMs': dwellMs},
    );
    if (!completedPrimaryAction) {
      recordAbandonment(
        businessId: businessId,
        branchId: branchId,
        actorRole: normalizedRole,
        targetId: featureId,
        reason: 'feature_exit_incomplete',
        dwellMs: dwellMs,
      );
    }
  }

  static void recordSessionDuration({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required int durationMs,
    int interactionsCount = 0,
  }) {
    final normalizedRole = actorRole.trim().toUpperCase();
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: normalizedRole,
      type: DashboardEventType.sessionDuration,
      targetId: 'dashboard_session',
      metadata: {
        'durationMs': durationMs,
        'interactionsCount': interactionsCount,
      },
    );
    if (durationMs < 3000 && interactionsCount == 0) {
      recordAbandonment(
        businessId: businessId,
        branchId: branchId,
        actorRole: normalizedRole,
        targetId: 'dashboard_session',
        reason: 'bounce_under_3s',
        dwellMs: durationMs,
      );
    }
  }

  static void recordAbandonment({
    required String businessId,
    String branchId = 'MAIN',
    required String actorRole,
    required String targetId,
    required String reason,
    int dwellMs = 0,
  }) {
    recordEvent(
      businessId: businessId,
      branchId: branchId,
      actorRole: actorRole,
      type: DashboardEventType.abandonment,
      targetId: targetId,
      metadata: {'reason': reason, 'dwellMs': dwellMs},
    );
  }

  static List<DashboardTelemetryEvent> eventsFor({
    required String businessId,
    required String actorRole,
  }) {
    final role = actorRole.trim().toUpperCase();
    return _events
        .where((e) => e.businessId == businessId && e.actorRole == role)
        .toList(growable: false);
  }
}

class LayoutSafetyPolicyGate {
  static bool isActionAllowed({
    required DashboardWidgetDescriptor widget,
    required LayoutRecommendationAction action,
  }) {
    switch (widget.protectionLevel) {
      case ProtectionLevel.critical:
        return false;
      case ProtectionLevel.high:
        return action == LayoutRecommendationAction.promotePin ||
            action == LayoutRecommendationAction.moveUp ||
            action == LayoutRecommendationAction.addShortcut;
      case ProtectionLevel.normal:
        return true;
      case ProtectionLevel.optional:
        return true;
    }
  }
}

class LayoutRecommendationEngine {
  static double computeWidgetPriorityScore({
    required DashboardWidgetDescriptor widget,
    required String businessId,
    required String actorRole,
  }) {
    final roleEvents = DashboardTelemetryEngine.eventsFor(
      businessId: businessId,
      actorRole: actorRole,
    );
    final clicks = roleEvents
        .where(
          (e) =>
              (e.type == DashboardEventType.cardClick ||
                  e.type == DashboardEventType.featureLaunch ||
                  e.type == DashboardEventType.widgetExpand) &&
              e.targetId == widget.widgetId,
        )
        .length;
    final collapses = roleEvents
        .where(
          (e) =>
              e.type == DashboardEventType.widgetCollapse &&
              e.targetId == widget.widgetId,
        )
        .length;
    final searches = roleEvents
        .where(
          (e) =>
              e.type == DashboardEventType.searchUsage &&
              e.targetId == widget.widgetId,
        )
        .length;
    final abandonments = roleEvents
        .where(
          (e) =>
              e.type == DashboardEventType.abandonment &&
              e.targetId == widget.widgetId,
        )
        .length;
    int totalDwellMs = 0;
    for (final e in roleEvents) {
      if (e.targetId == widget.widgetId &&
          e.type == DashboardEventType.featureExit) {
        totalDwellMs += (e.metadata['dwellMs'] as num?)?.toInt() ?? 0;
      }
    }
    final tickets = CustomerServiceHubEngine.ticketsForBusiness(businessId)
        .where(
          (t) =>
              t.subject.toLowerCase().contains(
                widget.domainCategory.toLowerCase(),
              ) ||
              (widget.linkedFeatureName.isNotEmpty &&
                  t.subject.toLowerCase().contains(
                    widget.linkedFeatureName.toLowerCase(),
                  )),
        )
        .length;
    final vocCount = CustomerServiceHubEngine.allVoiceOfCustomerEntries
        .where((v) => v.businessId == businessId || v.businessId == 'PLATFORM')
        .where(
          (v) =>
              widget.linkedFeatureName.isNotEmpty &&
              v.feature.toLowerCase() == widget.linkedFeatureName.toLowerCase(),
        )
        .length;
    final healthScore = widget.linkedFeatureName.isEmpty
        ? 95
        : (CustomerServiceHubEngine.computeFeatureHealthScores()
                  .where(
                    (m) =>
                        m.featureName.toLowerCase() ==
                        widget.linkedFeatureName.toLowerCase(),
                  )
                  .map((m) => m.score)
                  .firstOrNull ??
              95);
    final usageScore = math.min(40.0, clicks * 4.0);
    final revenueScore = widget.revenueLinked ? 18.0 : 4.0;
    final sessionTimeScore = math.min(12.0, (totalDwellMs / 10000.0) * 3.0);
    final searchDemandScore = math.min(18.0, searches * 6.0);
    final supportFrictionScore = math.min(10.0, (tickets + vocCount) * 3.0);
    final healthBonus = (healthScore / 100.0) * 8.0;
    final abandonmentPenalty = (abandonments * 4.0) + (collapses * 3.0);
    final rawScore =
        usageScore +
        revenueScore +
        sessionTimeScore +
        searchDemandScore +
        supportFrictionScore +
        healthBonus -
        abandonmentPenalty;
    final roleWeight = widget.roleWeightFor(actorRole);
    return double.parse((rawScore * roleWeight).toStringAsFixed(2));
  }

  static List<LayoutRecommendationProposal> generateProposals({
    required WorkspaceLayoutState currentLayout,
  }) {
    if (currentLayout.isLayoutLocked) return const [];
    final businessId = currentLayout.businessId;
    final role = currentLayout.role.trim().toUpperCase();
    final proposals = <LayoutRecommendationProposal>[];
    final scored = <MapEntry<DashboardWidgetDescriptor, double>>[];
    for (final widgetId in currentLayout.orderedWidgetIds) {
      final desc = DashboardWidgetRegistry.byId(widgetId);
      if (desc == null) continue;
      final score = computeWidgetPriorityScore(
        widget: desc,
        businessId: businessId,
        actorRole: role,
      );
      scored.add(MapEntry(desc, score));
    }
    final roleEvents = DashboardTelemetryEngine.eventsFor(
      businessId: businessId,
      actorRole: role,
    );
    for (int idx = 0; idx < scored.length; idx++) {
      final desc = scored[idx].key;
      final score = scored[idx].value;
      final currentRank = idx + 1;
      if (desc.protectionLevel == ProtectionLevel.critical) continue;
      final clicks = roleEvents
          .where(
            (e) =>
                (e.type == DashboardEventType.cardClick ||
                    e.type == DashboardEventType.featureLaunch) &&
                e.targetId == desc.widgetId,
          )
          .length;
      final searches = roleEvents
          .where(
            (e) =>
                e.type == DashboardEventType.searchUsage &&
                e.targetId == desc.widgetId,
          )
          .length;
      final collapses = roleEvents
          .where(
            (e) =>
                e.type == DashboardEventType.widgetCollapse &&
                e.targetId == desc.widgetId,
          )
          .length;
      if (currentRank >= 5 && (score >= 45.0 || clicks >= 3 || searches >= 2)) {
        const action = LayoutRecommendationAction.promotePin;
        if (LayoutSafetyPolicyGate.isActionAllowed(
          widget: desc,
          action: action,
        )) {
          const proposedRank = 3;
          proposals.add(
            LayoutRecommendationProposal(
              proposalId: 'PROP-${desc.widgetId}-$role-$currentRank',
              businessId: businessId,
              targetRole: role,
              widgetId: desc.widgetId,
              widgetTitle: desc.title,
              protectionLevel: desc.protectionLevel,
              action: action,
              currentRank: currentRank,
              proposedRank: proposedRank,
              priorityScore: score,
              rationale: LayoutRecommendationRationale(
                reasonSummary:
                    'Used $clicks times and searched $searches times in $role workspace',
                revenueImpactLabel: desc.revenueLinked ? 'High' : 'Standard',
                searchDemandLabel: searches >= 2
                    ? 'High'
                    : (searches == 1 ? 'Medium' : 'Low'),
                roleAlignmentLabel:
                    '$role Priority (${desc.roleWeightFor(role).toStringAsFixed(2)}x weight)',
                currentPositionLabel: 'Below fold (Rank #$currentRank)',
                expectedBenefit:
                    'Faster one-tap access to ${desc.title} without scrolling',
              ),
              createdAt: DateTime.now(),
            ),
          );
        }
      }
      if ((desc.protectionLevel == ProtectionLevel.normal ||
              desc.protectionLevel == ProtectionLevel.optional) &&
          collapses >= 2 &&
          !currentLayout.collapsedWidgetIds.contains(desc.widgetId)) {
        const action = LayoutRecommendationAction.collapsePanel;
        if (LayoutSafetyPolicyGate.isActionAllowed(
          widget: desc,
          action: action,
        )) {
          proposals.add(
            LayoutRecommendationProposal(
              proposalId: 'PROP-COLLAPSE-${desc.widgetId}-$role',
              businessId: businessId,
              targetRole: role,
              widgetId: desc.widgetId,
              widgetTitle: desc.title,
              protectionLevel: desc.protectionLevel,
              action: action,
              currentRank: currentRank,
              proposedRank: currentRank,
              priorityScore: score,
              rationale: LayoutRecommendationRationale(
                reasonSummary:
                    'Collapsed $collapses times with low active engagement',
                revenueImpactLabel: desc.revenueLinked ? 'Medium' : 'Low',
                searchDemandLabel: searches > 0 ? 'Medium' : 'Low',
                roleAlignmentLabel:
                    '$role Weight (${desc.roleWeightFor(role).toStringAsFixed(2)}x)',
                currentPositionLabel: 'Expanded at Rank #$currentRank',
                expectedBenefit: 'Reduces visual clutter while keeping card accessible in one tap',
              ),
              createdAt: DateTime.now(),
            ),
          );
        }
      }
    }
    proposals.sort((a, b) => b.priorityScore.compareTo(a.priorityScore));
    return proposals;
  }
}

class BossLayoutGovernanceStore {
  static final Map<String, WorkspaceLayoutState> _layouts =
      <String, WorkspaceLayoutState>{};
  static final Set<String> _rejectedProposalIds = <String>{};
  static String _key(String businessId, String role) =>
      '${businessId.trim()}|${role.trim().toUpperCase()}';
  static void resetForTesting() {
    _layouts.clear();
    _rejectedProposalIds.clear();
  }

  static WorkspaceLayoutState getLayout({
    required String businessId,
    required String role,
  }) {
    final normalizedRole = role.trim().toUpperCase();
    final key = _key(businessId, normalizedRole);
    return _layouts.putIfAbsent(
      key,
      () => WorkspaceLayoutState(
        businessId: businessId,
        role: normalizedRole,
        orderedWidgetIds: DashboardWidgetRegistry.defaultOrder(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  static Set<String> get rejectedProposalIds =>
      Set.unmodifiable(_rejectedProposalIds);
  static WorkspaceLayoutState acceptProposal({
    required LayoutRecommendationProposal proposal,
    required String actorName,
    String actorRole = 'BOSS',
  }) {
    final current = getLayout(
      businessId: proposal.businessId,
      role: proposal.targetRole,
    );
    if (current.isLayoutLocked) return current;
    final desc = DashboardWidgetRegistry.byId(proposal.widgetId);
    if (desc == null ||
        !LayoutSafetyPolicyGate.isActionAllowed(
          widget: desc,
          action: proposal.action,
        )) {
      return current;
    }
    final nextOrder = List<String>.from(current.orderedWidgetIds);
    final nextPinned = Set<String>.from(current.pinnedWidgetIds);
    final nextCollapsed = Set<String>.from(current.collapsedWidgetIds);
    if (proposal.action == LayoutRecommendationAction.promotePin ||
        proposal.action == LayoutRecommendationAction.moveUp) {
      nextOrder.remove(proposal.widgetId);
      final insertIdx = (proposal.proposedRank - 1).clamp(2, nextOrder.length);
      nextOrder.insert(insertIdx, proposal.widgetId);
      if (proposal.action == LayoutRecommendationAction.promotePin) {
        nextPinned.add(proposal.widgetId);
      }
      nextCollapsed.remove(proposal.widgetId);
    } else if (proposal.action == LayoutRecommendationAction.collapsePanel) {
      nextCollapsed.add(proposal.widgetId);
    }
    final updated = current.copyWith(
      orderedWidgetIds: nextOrder,
      pinnedWidgetIds: nextPinned,
      collapsedWidgetIds: nextCollapsed,
      updatedAt: DateTime.now(),
    );
    _layouts[_key(proposal.businessId, proposal.targetRole)] = updated;
    AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: proposal.businessId,
      action: 'LAYOUT_PROPOSAL_ACCEPTED',
      details:
          'Accepted ${proposal.action.code} for ${proposal.widgetId} (${proposal.targetRole}) — ${proposal.rationale.reasonSummary}',
    );
    return updated;
  }

  static void rejectProposal({
    required LayoutRecommendationProposal proposal,
    required String actorName,
    String actorRole = 'BOSS',
  }) {
    _rejectedProposalIds.add(proposal.proposalId);
    AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: proposal.businessId,
      action: 'LAYOUT_PROPOSAL_REJECTED',
      details:
          'Rejected ${proposal.action.code} for ${proposal.widgetId} (${proposal.targetRole})',
    );
  }

  static WorkspaceLayoutState restoreDefault({
    required String businessId,
    required String targetRole,
    required String actorName,
    String actorRole = 'BOSS',
  }) {
    final normalizedRole = targetRole.trim().toUpperCase();
    final existing = getLayout(businessId: businessId, role: normalizedRole);
    final restored = WorkspaceLayoutState(
      businessId: businessId,
      role: normalizedRole,
      orderedWidgetIds: DashboardWidgetRegistry.defaultOrder(),
      pinnedWidgetIds: const {},
      collapsedWidgetIds: const {},
      isLayoutLocked: existing.isLayoutLocked,
      updatedAt: DateTime.now(),
    );
    _layouts[_key(businessId, normalizedRole)] = restored;
    AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: businessId,
      action: 'LAYOUT_RESTORED_DEFAULT',
      details:
          'Restored canonical BOS default layout for $normalizedRole workspace',
    );
    return restored;
  }

  static WorkspaceLayoutState setLayoutLocked({
    required String businessId,
    required String targetRole,
    required bool locked,
    required String actorName,
    String actorRole = 'BOSS',
  }) {
    final normalizedRole = targetRole.trim().toUpperCase();
    final current = getLayout(businessId: businessId, role: normalizedRole);
    final updated = current.copyWith(
      isLayoutLocked: locked,
      updatedAt: DateTime.now(),
    );
    _layouts[_key(businessId, normalizedRole)] = updated;
    AuditLogService.record(
      actorRole: actorRole,
      actorName: actorName,
      businessId: businessId,
      action: locked ? 'LAYOUT_LOCKED' : 'LAYOUT_UNLOCKED',
      details:
          '${locked ? "Locked" : "Unlocked"} dashboard layout for $normalizedRole workspace',
    );
    return updated;
  }
}
