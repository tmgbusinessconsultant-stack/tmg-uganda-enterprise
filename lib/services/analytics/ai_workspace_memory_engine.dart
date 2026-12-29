import 'dart:convert';

import 'package:hive/hive.dart';

import '../../core/constants/business_types.dart';
import '../offline/tmg_store.dart';

class AiWorkspaceMemoryEngine {
  static const String _boxName = 'tmg_ai_workspace_memory_v2';
  static final Map<String, Map<String, dynamic>> _ramStore =
      <String, Map<String, dynamic>>{};

  static String _scopeKey(String businessId, String role, {String? userId}) {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) {
      throw ArgumentError(
        'Valid businessId is required for AI workspace memory',
      );
    }
    final cleanUser = (userId ?? '').trim();
    return cleanUser.isEmpty
        ? '$cleanBiz::${role.trim().toUpperCase()}'
        : '$cleanBiz::${role.trim().toUpperCase()}::$cleanUser';
  }

  static Future<Map<String, dynamic>> loadProfile(
    String businessId,
    String role, {
    String? userId,
  }) async {
    final key = _scopeKey(businessId, role, userId: userId);
    if (_ramStore.containsKey(key)) {
      return Map<String, dynamic>.from(_ramStore[key]!);
    }
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final raw = box.get(key);
      if (raw is String && raw.isNotEmpty) {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _ramStore[key] = decoded;
        return decoded;
      }
    } catch (_) {}
    return <String, dynamic>{
      'interactionCount': 0,
      'helpfulCount': 0,
      'topicCounts': <String, int>{},
      'learnedNotes': <String>[],
      'recentQuestions': <String>[],
      'clientBoundaries': <String>[],
      'businessGoals': <String>[],
      'goalProgress': <Map<String, dynamic>>[],
      'decisionOutcomes': <Map<String, dynamic>>[],
      'happiness': <String, String>{
        'preferredTone': 'executive_consultant',
        'preferredReportLength': 'concise_structured',
        'preferredAdviceStyle': 'data_backed_actionable',
      },
    };
  }

  static Future<void> _saveProfile(
    String key,
    Map<String, dynamic> profile,
  ) async {
    _ramStore[key] = profile;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put(key, jsonEncode(profile));
    } catch (_) {}
  }

  /// P1.1 & P2.5: Explicit or conversational Business Goal & Progress registration
  static Future<void> upsertBusinessGoal({
    required String businessId,
    required String role,
    required String goalTitle,
    double? startValue,
    double? currentValue,
    double? targetValue,
  }) async {
    final key = _scopeKey(businessId, role);
    final profile = await loadProfile(businessId, role);
    final cleanGoal = goalTitle.trim();
    if (cleanGoal.isEmpty) return;

    final goals = List<String>.from(
      (profile['businessGoals'] as List?) ?? <String>[],
    );
    goals.removeWhere((g) => g.toLowerCase() == cleanGoal.toLowerCase());
    goals.insert(0, cleanGoal);
    if (goals.length > 6) goals.removeRange(6, goals.length);
    profile['businessGoals'] = goals;

    if (startValue != null &&
        currentValue != null &&
        targetValue != null &&
        (targetValue - startValue).abs() > 0.0001) {
      final pct =
          (((currentValue - startValue) / (targetValue - startValue)) * 100)
              .clamp(0.0, 100.0);
      final progressList = List<Map<String, dynamic>>.from(
        ((profile['goalProgress'] as List?) ?? <dynamic>[]).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      progressList.removeWhere(
        (p) =>
            (p['goal'] ?? '').toString().toLowerCase() ==
            cleanGoal.toLowerCase(),
      );
      progressList.insert(0, {
        'goal': cleanGoal,
        'startValue': startValue,
        'currentValue': currentValue,
        'targetValue': targetValue,
        'progressPercent': double.parse(pct.toStringAsFixed(1)),
      });
      profile['goalProgress'] = progressList;
    }
    await _saveProfile(key, profile);
  }

  /// P2.6: Decision Outcome Learning Engine
  static Future<void> recordDecisionOutcome({
    required String businessId,
    required String role,
    required String recommendation,
    required String outcomeSummary,
    required bool successful,
  }) async {
    final key = _scopeKey(businessId, role);
    final profile = await loadProfile(businessId, role);
    final outcomes = List<Map<String, dynamic>>.from(
      ((profile['decisionOutcomes'] as List?) ?? <dynamic>[]).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    outcomes.insert(0, {
      'recommendation': recommendation.trim(),
      'outcomeSummary': outcomeSummary.trim(),
      'successful': successful,
      'recordedAtUtc': DateTime.now().toUtc().toIso8601String(),
    });
    if (outcomes.length > 8) outcomes.removeRange(8, outcomes.length);
    profile['decisionOutcomes'] = outcomes;
    await _saveProfile(key, profile);
  }

  /// P1.2: Client Happiness Preferences
  static Future<void> updateClientHappinessPreferences({
    required String businessId,
    required String role,
    String? preferredTone,
    String? preferredReportLength,
    String? preferredAdviceStyle,
  }) async {
    final key = _scopeKey(businessId, role);
    final profile = await loadProfile(businessId, role);
    final happiness = Map<String, String>.from(
      (profile['happiness'] as Map?) ?? <String, String>{},
    );
    if (preferredTone != null && preferredTone.trim().isNotEmpty) {
      happiness['preferredTone'] = preferredTone.trim();
    }
    if (preferredReportLength != null &&
        preferredReportLength.trim().isNotEmpty) {
      happiness['preferredReportLength'] = preferredReportLength.trim();
    }
    if (preferredAdviceStyle != null &&
        preferredAdviceStyle.trim().isNotEmpty) {
      happiness['preferredAdviceStyle'] = preferredAdviceStyle.trim();
    }
    profile['happiness'] = happiness;
    await _saveProfile(key, profile);
  }

  static Future<void> recordClientInteraction({
    required TmgStore store,
    required String role,
    required String question,
  }) async {
    final bizId = store.activeBusinessId;
    final key = _scopeKey(bizId, role);
    final profile = await loadProfile(bizId, role);

    profile['interactionCount'] =
        ((profile['interactionCount'] as num?)?.toInt() ?? 0) + 1;
    profile['lastActiveUtc'] = DateTime.now().toUtc().toIso8601String();
    profile['sector'] = store.activeBusiness.businessType.name;
    profile['currency'] = store.currencyCode;

    final topics = Map<String, int>.from(
      (profile['topicCounts'] as Map?) ?? <String, int>{},
    );
    final qLower = question.toLowerCase();
    for (final tag in [
      'inventory',
      'profit',
      'tax',
      'staff',
      'supplier',
      'credit',
      'receipt',
      'pos',
      'expiry',
      'loan',
      'branch',
      'cash',
    ]) {
      if (qLower.contains(tag)) {
        topics[tag] = (topics[tag] ?? 0) + 1;
      }
    }
    profile['topicCounts'] = topics;

    final recent = List<String>.from(
      (profile['recentQuestions'] as List?) ?? <String>[],
    );
    final trimmed = question.trim();
    if (trimmed.isNotEmpty) {
      recent.remove(trimmed);
      recent.insert(
        0,
        trimmed.length > 90 ? '${trimmed.substring(0, 90)}...' : trimmed,
      );
      if (recent.length > 6) recent.removeRange(6, recent.length);
    }
    profile['recentQuestions'] = recent;

    // Auto-extract Business Goals from natural language ("my goal is...", "we want to...", "target is...")
    final goalTriggers = [
      'my goal is ',
      'our goal is ',
      'goal:',
      'we want to ',
      'i want to open ',
      'reduce expiry',
      'second branch',
    ];
    if (trimmed.isNotEmpty && goalTriggers.any((t) => qLower.contains(t))) {
      final goals = List<String>.from(
        (profile['businessGoals'] as List?) ?? <String>[],
      );
      final goalText = trimmed.length > 100
          ? '${trimmed.substring(0, 100)}...'
          : trimmed;
      goals.remove(goalText);
      goals.insert(0, goalText);
      if (goals.length > 6) goals.removeRange(6, goals.length);
      profile['businessGoals'] = goals;
    }

    // Auto-extract Client Preferences & Opt-Outs ("I don't want...", "don't...", "avoid...", "prefer...")
    final boundaries = List<String>.from(
      (profile['clientBoundaries'] as List?) ?? <String>[],
    );
    final triggers = [
      "don't ",
      'do not ',
      "i don't want",
      'i do not want',
      'stop ',
      'avoid ',
      'prefer ',
      'only show ',
    ];
    if (trimmed.isNotEmpty && triggers.any((t) => qLower.contains(t))) {
      final ruleText = trimmed.length > 110
          ? '${trimmed.substring(0, 110)}...'
          : trimmed;
      boundaries.remove(ruleText);
      boundaries.insert(0, ruleText);
      if (boundaries.length > 5) boundaries.removeRange(5, boundaries.length);
    }
    profile['clientBoundaries'] = boundaries;

    // Auto-adapt Client Happiness tone/length from user phrasing
    final happiness = Map<String, String>.from(
      (profile['happiness'] as Map?) ?? <String, String>{},
    );
    if (qLower.contains('short') ||
        qLower.contains('brief') ||
        qLower.contains('summary')) {
      happiness['preferredReportLength'] = 'short_executive_summary';
    } else if (qLower.contains('detail') ||
        qLower.contains('step by step') ||
        qLower.contains('explain')) {
      happiness['preferredReportLength'] = 'detailed_operational';
    }
    if (qLower.contains('kpi') || qLower.contains('numbers only')) {
      happiness['preferredAdviceStyle'] = 'kpis_and_metrics_first';
    }
    profile['happiness'] = happiness;

    final notes = List<String>.from(
      (profile['explicitFeedbackNotes'] as List?) ?? <String>[],
    );
    final scopedBranch = store.loggedInBranchId;
    final items =
        (role == 'WORKER' && scopedBranch != null && scopedBranch.isNotEmpty)
        ? store.itemsForBranch(scopedBranch)
        : store.catalogItems;
    final lowCount = items.where((i) => i.trackStock && i.isLowStock).length;
    if (lowCount > 0) {
      notes.add(
        'Client currently has $lowCount low-stock SKU(s) needing reorder attention.',
      );
    }
    if (store.receipts.isNotEmpty) {
      notes.add(
        'Active POS history: ${store.receipts.length} recorded receipt(s) in ${store.currencyCode}.',
      );
    }
    if (topics.isNotEmpty) {
      final sortedTopics = topics.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      notes.add(
        'Primary client focus areas: ${sortedTopics.take(3).map((e) => '${e.key} (${e.value}x)').join(', ')}.',
      );
    }
    profile['learnedNotes'] = notes;

    await _saveProfile(key, profile);
  }

  static Future<void> recordFeedback({
    required String businessId,
    required String role,
    required bool helpful,
    String? customPreferenceNote,
  }) async {
    final key = _scopeKey(businessId, role);
    final profile = await loadProfile(businessId, role);
    if (helpful) {
      profile['helpfulCount'] =
          ((profile['helpfulCount'] as num?)?.toInt() ?? 0) + 1;
    } else {
      profile['needsDetailCount'] =
          ((profile['needsDetailCount'] as num?)?.toInt() ?? 0) + 1;
    }
    if (customPreferenceNote != null &&
        customPreferenceNote.trim().isNotEmpty) {
      final explicit = List<String>.from(
        (profile['explicitFeedbackNotes'] as List?) ?? <String>[],
      );
      explicit.insert(0, 'Client preference: ${customPreferenceNote.trim()}');
      if (explicit.length > 6) explicit.removeRange(6, explicit.length);
      profile['explicitFeedbackNotes'] = explicit;
    }
    await _saveProfile(key, profile);
  }

  /// P3.9 & P3.10: Industry Benchmark Engine + Predictive Business Health Score
  static Map<String, dynamic> evaluateBenchmarksAndPrediction({
    required TmgStore store,
    required dynamic report,
  }) {
    final sector = store.activeBusiness.businessType;
    final benchmarkMargin = switch (sector) {
      BusinessType.pharmacy => 34.0,
      BusinessType.restaurant => 32.0,
      BusinessType.school => 35.0,
      BusinessType.sacco => 30.0,
      BusinessType.water => 29.0,
      BusinessType.hardware => 28.0,
      _ => 26.0,
    };
    final actualMargin = (report.netMarginPercent as num).toDouble();
    final gap = double.parse(
      (actualMargin - benchmarkMargin).toStringAsFixed(1),
    );
    final lowStockCount = store.catalogItems
        .where((i) => i.trackStock && i.isLowStock)
        .length;
    final predictedDelta = (gap >= 0 ? 4 : -3) - (lowStockCount > 3 ? 4 : 0);
    final healthScore = (report.healthScore as num).toInt();
    final predictedHealth30d = (healthScore + predictedDelta).clamp(10, 100);
    return {
      'industryMedianMarginPercent': benchmarkMargin,
      'clientNetMarginPercent': double.parse(actualMargin.toStringAsFixed(1)),
      'marginGapPercent': gap,
      'predictedHealthScore30d': predictedHealth30d,
      'benchmarkVerdict': gap >= 0
          ? 'Outperforming sector median net margin ($benchmarkMargin%) by +$gap%.'
          : 'Trailing sector median net margin ($benchmarkMargin%) by ${gap.abs()}% \u2014 review supplier COGS & shrinkage.',
    };
  }

  /// P2.7: Customer Success Intelligence & Proactive Churn Prevention
  static Map<String, dynamic> evaluateCustomerSuccess({
    required TmgStore store,
    required dynamic report,
  }) {
    final role = store.currentUserRole ?? 'BOSS';
    final profile = _ramStore[_scopeKey(store.activeBusinessId, role)];
    final interactions = (profile?['interactionCount'] as num?)?.toInt() ?? 0;
    final lowStockCount = store.catalogItems
        .where((i) => i.trackStock && i.isLowStock)
        .length;
    final alerts = <String>[];
    if ((report.healthScore as num).toInt() < 55) {
      alerts.add(
        'Proactive Alert: Business Health Score (${report.healthScore}/100) needs margin & cashflow stabilization.',
      );
    }
    if (lowStockCount >= 2) {
      alerts.add(
        'Proactive Alert: $lowStockCount low-stock items risk lost daily revenue.',
      );
    }
    return {
      'aiAdoptionInteractions': interactions,
      'customerSuccessStatus': alerts.isEmpty
          ? 'THRIVING'
          : 'COACHING_RECOMMENDED',
      'proactiveTriggers': alerts,
    };
  }

  /// P11: Global 14-Industry Playbook Lookup (extend to 28 by adding entries below)
  static Map<String, dynamic> globalIndustryPlaybookByKeyword(
    BusinessType sector, {
    String? businessNameOrHint,
  }) {
    final hint = (businessNameOrHint ?? '').toLowerCase();
    for (final entry in _globalVerticalPlaybooks.entries) {
      if (hint.contains(entry.key)) return entry.value;
    }
    return deepIndustryLibrary(sector);
  }

  static const Map<String, Map<String, dynamic>> _globalVerticalPlaybooks = {
    'manufacturing': {
      'title': 'Manufacturing & Production Playbook',
      'kpis': [
        'Overall Equipment Effectiveness (OEE %)',
        'Raw Material Yield Variance',
        'Unit Production Cost',
      ],
      'risks': [
        'Unplanned machine downtime',
        'Raw material scrap/wastage',
        'WIP inventory bottlenecks',
      ],
      'bestPractices': [
        'Track Bill-of-Materials (BOM) cost per batch',
        'Schedule preventive maintenance before peak runs',
      ],
    },
    'hospital': {
      'title': 'Hospital & Clinical Operations Playbook',
      'kpis': [
        'Pharmacy FEFO Compliance %',
        'Outpatient Turnaround Time',
        'Departmental Net Margin',
      ],
      'risks': [
        'Controlled drug stock discrepancies',
        'Expired surgical/pharmacy consumables',
        'Insurance claim delays',
      ],
      'bestPractices': [
        'Enforce dual-signoff on controlled drugs',
        'Reconcile daily pharmacy & lab billing',
      ],
    },
    'hotel': {
      'title': 'Hotel & Hospitality Playbook',
      'kpis': [
        'RevPAR (Revenue Per Available Room)',
        'Occupancy Rate %',
        'F&B Prime Cost %',
      ],
      'risks': [
        'Unbilled minibar/room service charges',
        'High seasonal housekeeping overtime',
        'OTA commission leakage',
      ],
      'bestPractices': [
        'Sync front-desk occupancy with kitchen prep forecasts',
        'Audit daily night-audit cash & card drops',
      ],
    },
    'construction': {
      'title': 'Construction & Engineering Playbook',
      'kpis': [
        'Project Gross Margin vs. BOQ Budget',
        'Material Shrinkage Rate %',
        'Subcontractor Milestone SLA',
      ],
      'risks': [
        'Cement/steel site pilferage',
        'Unapproved scope creep',
        'Delayed progress certificate billing',
      ],
      'bestPractices': [
        'Issue site materials strictly against approved job requisitions',
        'Track cost-to-complete weekly',
      ],
    },
    'insurance': {
      'title': 'Insurance & Underwriting Brokerage Playbook',
      'kpis': [
        'Policy Renewal Retention %',
        'Claims Turnaround SLA',
        'Commission Yield per Agent',
      ],
      'risks': [
        'Lapsed policy renewals',
        'Unreconciled premium remittances',
        'Compliance documentation gaps',
      ],
      'bestPractices': [
        'Trigger automated 30-day renewal reminders',
        'Segregate client premium trust accounts',
      ],
    },
    'banking': {
      'title': 'Banking & Financial Services Playbook',
      'kpis': [
        'Net Interest Margin (NIM)',
        'Non-Performing Loan (NPL) Ratio',
        'Cost-to-Income Ratio',
      ],
      'risks': [
        'KYC/AML documentation exceptions',
        'Teller cash variance',
        'Liquidity concentration',
      ],
      'bestPractices': [
        'Enforce maker-checker approval on disbursements',
        'Run daily vault & teller reconciliation',
      ],
    },
    'ngo': {
      'title': 'NGO & Donor-Funded Program Playbook',
      'kpis': [
        'Program Burn Rate vs. Grant Budget',
        'Beneficiary Reach per Dollar',
        'Donor Audit Readiness %',
      ],
      'risks': [
        'Restricted fund commingling',
        'Missing field distribution receipts',
        'Grant expiry under-utilization',
      ],
      'bestPractices': [
        'Tag every expense to a specific donor grant code',
        'Archive signed beneficiary handover sheets',
      ],
    },
    'government': {
      'title': 'Public Sector & Municipal Agency Playbook',
      'kpis': [
        'Budget Execution & Vote Compliance %',
        'Procurement Tender SLA',
        'Citizen Service Turnaround',
      ],
      'risks': [
        'Unauthorized vote overruns',
        'Incomplete vendor tax clearance',
        'Asset register drift',
      ],
      'bestPractices': [
        'Enforce three-quote procurement controls',
        'Maintain immutable audit logs for every approval',
      ],
    },
    'legal': {
      'title': 'Legal Practice & Law Firm Playbook',
      'kpis': [
        'Billable Utilization Rate %',
        'Realization & Fee Collection %',
        'Matter Turnaround Cycle',
      ],
      'risks': [
        'Unbilled paralegal/counsel hours',
        'Client retainer trust commingling',
        'Missed court filing deadlines',
      ],
      'bestPractices': [
        'Log billable time daily per client matter',
        'Separate client escrow retainers from operating revenue',
      ],
    },
    'accounting': {
      'title': 'Accounting, Audit & Tax Advisory Playbook',
      'kpis': [
        'Revenue per Consultant',
        'Tax Filing On-Time Rate %',
        'Recurring Retainer Margin',
      ],
      'risks': [
        'Statutory tax deadline penalties',
        'Scope creep on fixed-fee audits',
        'Working-paper version drift',
      ],
      'bestPractices': [
        'Track client statutory calendars 30 days ahead',
        'Standardize engagement letters and deliverables',
      ],
    },
    'telecom': {
      'title': 'Telecommunications & Mobile Money Dealer Playbook',
      'kpis': [
        'Float Turnover Velocity',
        'Commission Yield per Agent/SIM',
        'Voucher Vault Reconciliation %',
      ],
      'risks': [
        'E-float liquidity stockouts at peak hours',
        'Unrecorded agent PIN redemptions',
        'SIM registration compliance',
      ],
      'bestPractices': [
        'Rebalance MoMo/airtime float before evening rush',
        'Audit voucher PIN redemptions every shift',
      ],
    },
    'energy': {
      'title': 'Energy, Solar & Utilities Playbook',
      'kpis': [
        'System Uptime / Delivery Yield %',
        'PAYG / Credit Collection Rate',
        'Installation Margin %',
      ],
      'risks': [
        'Battery/inverter warranty claims',
        'Field technician inventory shrinkage',
        'Overdue PAYG installments',
      ],
      'bestPractices': [
        'Record serial numbers on every solar/meter asset',
        'Automate payment reminders before due dates',
      ],
    },
    'warehouse': {
      'title': 'Warehousing & Cold Storage Playbook',
      'kpis': [
        'Inventory Accuracy % (Cycle Count)',
        'Order Picking Turnaround',
        'Pallet Space Utilization %',
      ],
      'risks': [
        'Receiving vs. PO quantity variance',
        'Cold-chain temperature excursions',
        'Dead-stock occupancy',
      ],
      'bestPractices': [
        'Perform weekly ABC cycle counts',
        'Enforce GRN verification before stock put-away',
      ],
    },
    'distribution': {
      'title': 'FMCG Distribution & Route-to-Market Playbook',
      'kpis': [
        'Van Sales Drop Size',
        'Route Coverage & Strike Rate %',
        'Trade Credit DSO (Days Sales Outstanding)',
      ],
      'risks': [
        'Van stock reconciliation shortages',
        'Overdue distributor credit',
        'Expired stock returns',
      ],
      'bestPractices': [
        'Reconcile van opening vs. closing stock daily',
        'Enforce strict credit limits per retail outlet',
      ],
    },
  };

  /// P2.8: Deep Industry Playbook Library (KPIs, Risks, Compliance, Best Practices)
  static Map<String, dynamic> deepIndustryLibrary(BusinessType sector) {
    switch (sector) {
      case BusinessType.pharmacy:
        return {
          'title': 'Pharmacy & Healthcare Playbook',
          'kpis': [
            'Gross Margin % (Target 34%)',
            'Expiry Loss % (<2%)',
            'FEFO Stock Turnover',
            'Prescription Repeat Rate',
          ],
          'risks': [
            'Expired Medicine Write-offs',
            'FEFO Violations',
            'Unverified Supplier Batches',
          ],
          'compliance': [
            'National Drug Authority Batch Traceability',
            'Controlled Substance Audit Log',
          ],
          'bestPractices': [
            'FEFO First-Expire-First-Out Dispensing',
            'Automated 30-Day Expiry Clearance',
            'Supplier Lead-Time Ranking',
          ],
        };
      case BusinessType.restaurant:
        return {
          'title': 'Hospitality & Restaurant Playbook',
          'kpis': [
            'Prime Food & Beverage Cost % (<32%)',
            'Peak Meal-Hour Table Velocity',
            'Daily Kitchen Wastage %',
          ],
          'risks': [
            'Ingredient Pilferage',
            'Unrecorded Comps/Discounts',
            'Perishable Spoilage',
          ],
          'compliance': [
            'Food Hygiene & Daily Shift Cash Z-Report',
            'VAT/Service Charge Accuracy',
          ],
          'bestPractices': [
            'Recipe Portion Costing',
            'Peak-Hour Prep Forecasting',
            'End-of-Shift Cash Reconciliation',
          ],
        };
      case BusinessType.school:
        return {
          'title': 'Education & School Playbook',
          'kpis': [
            'Term Fee Collection % (>92%)',
            'Fee Arrears Aging',
            'Operating Cost per Student',
          ],
          'risks': [
            'Uncollected Term Balances',
            'Unbudgeted Departmental Spend',
          ],
          'compliance': [
            'Receipted Tuition & Bursary Audit Trail',
            'Statutory Staff Payroll Deductions',
          ],
          'bestPractices': [
            'Automated Parent Fee Reminders',
            'Term-Start Cash Reserve Budgeting',
          ],
        };
      case BusinessType.sacco:
        return {
          'title': 'SACCO & Microfinance Playbook',
          'kpis': [
            'Portfolio-at-Risk PAR30 (<5%)',
            'Member Share Liquidity Ratio',
            'Loan Recovery Velocity',
          ],
          'risks': ['Overdue Loan Concentration', 'Liquidity Mismatch'],
          'compliance': [
            'Member Ledger Transparency',
            'Tiered Credit Approval Controls',
          ],
          'bestPractices': [
            'Automated Repayment Reminders',
            'Risk-Tiered Loan Sizing',
          ],
        };
      case BusinessType.water:
        return {
          'title': 'Water Utility & Billing Playbook',
          'kpis': [
            'Non-Revenue Water NRW % (<18%)',
            'Meter Reading Coverage %',
            'Collection Efficiency %',
          ],
          'risks': ['Unrepaired Leak Tickets', 'Unbilled Meter Connections'],
          'compliance': ['Tariff Block Accuracy', 'Field Ticket SLA Audit'],
          'bestPractices': [
            'Route-Based Meter Billing',
            'Rapid Leak Dispatch & Escalation',
          ],
        };
      case BusinessType.hardware:
        return {
          'title': 'Hardware & Construction Playbook',
          'kpis': [
            'Gross Margin % (Target 28%)',
            'Contractor Credit Aging',
            'Dead Stock Ratio (<8%)',
          ],
          'risks': ['Over-Extended Contractor Credit', 'High-Value Shrinkage'],
          'compliance': [
            'Tax Invoice & Delivery Note Matching',
            '24h Shift Closure Audit',
          ],
          'bestPractices': [
            'Tiered Bulk Pricing',
            'Credit Limit Enforcement',
            'Slow-SKU Clearance Bundles',
          ],
        };
      default:
        return {
          'title': 'Retail & Enterprise Playbook',
          'kpis': [
            'Gross Margin % (Target 26%+)',
            'Fast-SKU Stock Availability',
            'Daily Cash/MoMo Reconciliation',
          ],
          'risks': ['Stockouts on Top Sellers', 'Unexplained Shift Variances'],
          'compliance': [
            'Tax-Compliant Digital Receipts',
            'Immutable Audit Logs',
          ],
          'bestPractices': [
            'Automated Reorder Alerts',
            'Top-Seller Margin Protection',
            'Customer Loyalty Follow-up',
          ],
        };
    }
  }

  static String sectorPlaybook(BusinessType sector) {
    final lib = deepIndustryLibrary(sector);
    final kpis = (lib['kpis'] as List).take(3).join(', ');
    final best = (lib['bestPractices'] as List).take(2).join('; ');
    return '${lib['title']}: Key KPIs [$kpis]. Best Practices: $best.';
  }

  static String buildAdaptiveContextSummary(String businessId, String role) {
    final normalizedRole = role.trim().toUpperCase();
    final key = _scopeKey(businessId, normalizedRole);
    final profile = _ramStore[key];
    if (profile == null) return '';
    final count = (profile['interactionCount'] as num?)?.toInt() ?? 0;
    final notes = List<String>.from(
      (profile['learnedNotes'] as List?) ?? <String>[],
    );
    final goals = List<String>.from(
      (profile['businessGoals'] as List?) ?? <String>[],
    );
    final progress = List<Map<String, dynamic>>.from(
      ((profile['goalProgress'] as List?) ?? <dynamic>[]).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    final outcomes = List<Map<String, dynamic>>.from(
      ((profile['decisionOutcomes'] as List?) ?? <dynamic>[]).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    final boundaries = List<String>.from(
      (profile['clientBoundaries'] as List?) ?? <String>[],
    );

    // Strict RBAC filter: Cashiers & Suppliers never receive executive owner goals or internal prompt metadata
    if (normalizedRole == 'WORKER' || normalizedRole == 'SUPPLIER') {
      final safeNotes = notes
          .where(
            (n) =>
                !n.toLowerCase().contains('margin') &&
                !n.toLowerCase().contains('profit'),
          )
          .toList();
      final parts = <String>[
        if (safeNotes.isNotEmpty) 'Branch Context: ${safeNotes.join(' ')}',
        if (boundaries.isNotEmpty)
          'Staff Preferences: ${boundaries.join(' | ')}.',
      ];
      return parts.join(' ');
    }

    final parts = <String>[
      if (count > 0 || notes.isNotEmpty)
        'Learned Client Profile ($count prior interactions): ${notes.join(' ')}',
      if (goals.isNotEmpty)
        'Active Business Goals (prioritize strategically): ${goals.join(' | ')}.',
      if (progress.isNotEmpty)
        'Goal Progress Tracker: ${progress.map((p) => '${p['goal']}: ${p['startValue']} -> ${p['currentValue']} (Target ${p['targetValue']}, ${p['progressPercent']}% achieved)').join(' ; ')}.',
      if (outcomes.isNotEmpty)
        'Past Decision Outcomes: ${outcomes.take(2).map((o) => '${o['recommendation']} => ${o['outcomeSummary']} (${o['successful'] == true ? 'SUCCESSFUL' : 'ADJUST'})').join(' ; ')}.',
      if (boundaries.isNotEmpty)
        'Client Stated Preferences/Boundaries (honor strictly unless conflicting with RBAC/compliance): ${boundaries.join(' | ')}.',
    ];
    return parts.join(' ');
  }

  static Future<void> clearScopedMemory(
    String businessId,
    String role, {
    String? userId,
  }) async {
    final key = _scopeKey(businessId, role, userId: userId);
    _ramStore.remove(key);
    try {
      if (Hive.isBoxOpen(_boxName)) {
        await Hive.box(_boxName).delete(key);
      }
    } catch (_) {}
  }
}
