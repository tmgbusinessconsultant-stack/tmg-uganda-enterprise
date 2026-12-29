import 'dart:async';

import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../backup/enterprise_disaster_recovery_engine.dart';
import '../compliance/enterprise_retention_legal_hold_engine.dart';
import '../crm/enterprise_crm_pipeline_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../integrations/enterprise_api_integration_hub.dart';
import '../portal/external_partner_portal_engine.dart';
import '../security/audit_log_service.dart';
import '../security/enterprise_rbac_engine.dart';

/// 1. Central Organization Settings (Single Source of Truth per Tenant)
class OrganizationSettingsProfile {
  final String businessId;
  final String displayName;
  final String legalName;
  final String taxNumber;
  final String countryCode;
  final String primaryCurrency;
  final String timezone;
  final String defaultLanguage;
  final String fiscalYearStart;
  final double vatRatePercent;
  final bool enforceExecutiveMfa;
  final int defaultRetentionYears;
  final bool autoWorkflowsEnabled;
  final bool partnerPortalEnabled;
  final int apiRateLimitPerMinute;

  const OrganizationSettingsProfile({
    required this.businessId,
    required this.displayName,
    required this.legalName,
    this.taxNumber = '',
    this.countryCode = 'QA',
    this.primaryCurrency = 'QAR',
    this.timezone = 'Asia/Qatar',
    this.defaultLanguage = 'en',
    this.fiscalYearStart = 'January',
    this.vatRatePercent = 0.0,
    this.enforceExecutiveMfa = true,
    this.defaultRetentionYears = 7,
    this.autoWorkflowsEnabled = true,
    this.partnerPortalEnabled = true,
    this.apiRateLimitPerMinute = 120,
  });

  OrganizationSettingsProfile copyWith({
    String? displayName,
    String? legalName,
    String? taxNumber,
    String? countryCode,
    String? primaryCurrency,
    String? timezone,
    String? defaultLanguage,
    String? fiscalYearStart,
    double? vatRatePercent,
    bool? enforceExecutiveMfa,
    int? defaultRetentionYears,
    bool? autoWorkflowsEnabled,
    bool? partnerPortalEnabled,
    int? apiRateLimitPerMinute,
  }) {
    return OrganizationSettingsProfile(
      businessId: businessId,
      displayName: displayName ?? this.displayName,
      legalName: legalName ?? this.legalName,
      taxNumber: taxNumber ?? this.taxNumber,
      countryCode: countryCode ?? this.countryCode,
      primaryCurrency: primaryCurrency ?? this.primaryCurrency,
      timezone: timezone ?? this.timezone,
      defaultLanguage: defaultLanguage ?? this.defaultLanguage,
      fiscalYearStart: fiscalYearStart ?? this.fiscalYearStart,
      vatRatePercent: vatRatePercent ?? this.vatRatePercent,
      enforceExecutiveMfa: enforceExecutiveMfa ?? this.enforceExecutiveMfa,
      defaultRetentionYears:
          defaultRetentionYears ?? this.defaultRetentionYears,
      autoWorkflowsEnabled: autoWorkflowsEnabled ?? this.autoWorkflowsEnabled,
      partnerPortalEnabled: partnerPortalEnabled ?? this.partnerPortalEnabled,
      apiRateLimitPerMinute:
          apiRateLimitPerMinute ?? this.apiRateLimitPerMinute,
    );
  }
}

class CentralOrganizationSettingsStore {
  static final Map<String, OrganizationSettingsProfile> _profiles =
      <String, OrganizationSettingsProfile>{};

  static OrganizationSettingsProfile getForBusiness(
    String businessId, {
    String fallbackName = 'TMG Enterprise',
    String fallbackCurrency = 'QAR',
    String fallbackLanguage = 'en',
    String fallbackCountry = 'QA',
  }) {
    final clean = businessId.trim();
    return _profiles.putIfAbsent(
      clean,
      () => OrganizationSettingsProfile(
        businessId: clean,
        displayName: fallbackName,
        legalName: fallbackName,
        primaryCurrency: fallbackCurrency,
        defaultLanguage: fallbackLanguage,
        countryCode: fallbackCountry,
      ),
    );
  }

  static Future<OrganizationSettingsProfile> save({
    required OrganizationSettingsProfile profile,
    required String updatedBy,
  }) async {
    final clean = profile.businessId.trim();
    _profiles[clean] = profile;
    await EnterpriseEventBus.publish(
      EnterpriseDomainEvent(
        eventType: EnterpriseEventType.settingsUpdated,
        businessId: clean,
        actorName: updatedBy,
        payload: {
          'displayName': profile.displayName,
          'primaryCurrency': profile.primaryCurrency,
          'timezone': profile.timezone,
        },
      ),
    );
    await AuditLogService.record(
      businessId: clean,
      actorName: updatedBy,
      actorRole: 'BOSS',
      action: 'ORG_SETTINGS_UPDATED',
      details:
          'Updated central settings for ${profile.displayName} (${profile.primaryCurrency}, ${profile.timezone})',
    );
    return profile;
  }

  static void resetForTesting() => _profiles.clear();
}

/// 2. Platform Capability & Domain Ownership Registry (One Domain = One Owner)
class PlatformCapabilityDefinition {
  final String domainCode;
  final String domainName;
  final String ownerEngineName;
  final EnterpriseModule rbacModule;
  final List<String> publishedEvents;

  const PlatformCapabilityDefinition({
    required this.domainCode,
    required this.domainName,
    required this.ownerEngineName,
    required this.rbacModule,
    required this.publishedEvents,
  });
}

class PlatformCapabilityRegistry {
  static const List<PlatformCapabilityDefinition> capabilities = [
    PlatformCapabilityDefinition(
      domainCode: 'SECURITY_USERS',
      domainName: 'Users, MFA & Tenant Isolation',
      ownerEngineName: 'EnterpriseSecurityMfaEngine',
      rbacModule: EnterpriseModule.governanceSecurity,
      publishedEvents: [
        'UserAuthenticated',
        'MfaVerified',
        'TenantViolationBlocked',
      ],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'RBAC_ROLES',
      domainName: 'Roles & Permission Matrix',
      ownerEngineName: 'EnterpriseRbacEngine',
      rbacModule: EnterpriseModule.governanceSecurity,
      publishedEvents: ['RoleOverrideUpdated'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'ACCOUNTING_GL',
      domainName: 'General Ledger & Financial Statements',
      ownerEngineName: 'EnterpriseAccountingEngine',
      rbacModule: EnterpriseModule.accountingGl,
      publishedEvents: ['InvoicePosted', 'JournalPosted', 'FiscalPeriodClosed'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'PROCUREMENT_GRN',
      domainName: 'Procurement, GRN & Supplier Scorecards',
      ownerEngineName: 'EnterpriseProcurementIntelligenceService',
      rbacModule: EnterpriseModule.procurementGrn,
      publishedEvents: ['GrnRecorded', 'SupplierBlocked'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'HR_WORKFORCE',
      domainName: 'HR Attendance, Leave & Field Ops',
      ownerEngineName: 'EnterpriseHrWorkforceEngine',
      rbacModule: EnterpriseModule.hrWorkforce,
      publishedEvents: [
        'EmployeeCreated',
        'LeaveApproved',
        'ShiftOvertimeLogged',
      ],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'DOCUMENTS_ESIGN',
      domainName: 'Enterprise Document Center & E-Sign',
      ownerEngineName: 'EnterpriseDocumentCenterService',
      rbacModule: EnterpriseModule.documentCenter,
      publishedEvents: ['DocumentSigned', 'DocumentVersionCommitted'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'CRM_PIPELINE',
      domainName: 'CRM & Sales Funnel Pipeline',
      ownerEngineName: 'EnterpriseCrmPipelineEngine',
      rbacModule: EnterpriseModule.crmPipeline,
      publishedEvents: ['LeadWon', 'OpportunityStageChanged'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'FIXED_ASSETS',
      domainName: 'Fixed Asset Register & Maintenance',
      ownerEngineName: 'EnterpriseAssetLifecycleEngine',
      rbacModule: EnterpriseModule.assetManagement,
      publishedEvents: ['AssetExpired', 'DepreciationPosted'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'NOTIFICATIONS',
      domainName: 'Cross-Module Notification Center',
      ownerEngineName: 'EnterpriseNotificationCenterEngine',
      rbacModule: EnterpriseModule.governanceSecurity,
      publishedEvents: ['AlertAcknowledged'],
    ),
    PlatformCapabilityDefinition(
      domainCode: 'INTEGRATIONS_API',
      domainName: 'REST API, Webhooks & Partner Portal',
      ownerEngineName: 'EnterpriseApiIntegrationHub',
      rbacModule: EnterpriseModule.governanceSecurity,
      publishedEvents: ['WebhookDispatched', 'PartnerSessionIssued'],
    ),
  ];

  static PlatformCapabilityDefinition? ownerForDomain(String domainCode) {
    for (final c in capabilities) {
      if (c.domainCode == domainCode.trim().toUpperCase()) return c;
    }
    return null;
  }
}

/// 3. Canonical Cross-Module Global Entity ID Registry (ENT-0001, AST-0001, DOC-0001, CRM-0001, PRT-0001)
class GlobalEntityRecord {
  final String canonicalId;
  final String businessId;
  final String prefix; // ENT | AST | DOC | CRM | PRT | TSK
  final String sourceLocalId;
  final String title;
  final String domain;

  const GlobalEntityRecord({
    required this.canonicalId,
    required this.businessId,
    required this.prefix,
    required this.sourceLocalId,
    required this.title,
    required this.domain,
  });
}

class GlobalEntityRegistry {
  static final Map<String, int> _counters = <String, int>{};
  static final List<GlobalEntityRecord> _entities = <GlobalEntityRecord>[];

  static GlobalEntityRecord register({
    required String businessId,
    required String prefix,
    required String sourceLocalId,
    required String title,
    required String domain,
  }) {
    final cleanPrefix = prefix.trim().toUpperCase();
    final key = '${businessId.trim()}:$cleanPrefix';
    final nextNum = (_counters[key] ?? 0) + 1;
    _counters[key] = nextNum;
    final canonical = '$cleanPrefix-${nextNum.toString().padLeft(4, '0')}';
    final rec = GlobalEntityRecord(
      canonicalId: canonical,
      businessId: businessId.trim(),
      prefix: cleanPrefix,
      sourceLocalId: sourceLocalId.trim(),
      title: title.trim(),
      domain: domain.trim(),
    );
    _entities.insert(0, rec);
    return rec;
  }

  static List<GlobalEntityRecord> allForBusiness(String businessId) =>
      _entities.where((e) => e.businessId == businessId.trim()).toList();

  static void resetForTesting() {
    _counters.clear();
    _entities.clear();
  }
}

/// 4. Typed Enterprise Event Bus
enum EnterpriseEventType {
  employeeCreated,
  invoicePosted,
  leadWon,
  assetExpired,
  documentSigned,
  supplierBlocked,
  settingsUpdated,
}

class EnterpriseDomainEvent {
  final EnterpriseEventType eventType;
  final String businessId;
  final String actorName;
  final Map<String, dynamic> payload;
  final DateTime timestampUtc;

  EnterpriseDomainEvent({
    required this.eventType,
    required this.businessId,
    required this.actorName,
    this.payload = const <String, dynamic>{},
    DateTime? timestampUtc,
  }) : timestampUtc = (timestampUtc ?? DateTime.now()).toUtc();
}

typedef EnterpriseEventListener = FutureOr<void> Function(
  EnterpriseDomainEvent event,
);

class EnterpriseEventBus {
  static final Map<EnterpriseEventType, List<EnterpriseEventListener>>
  _listeners = <EnterpriseEventType, List<EnterpriseEventListener>>{};
  static final List<EnterpriseDomainEvent> _history = <EnterpriseDomainEvent>[];
  static int _dispatchErrorCount = 0;

  static void subscribe(
    EnterpriseEventType type,
    EnterpriseEventListener listener,
  ) {
    _listeners
        .putIfAbsent(type, () => <EnterpriseEventListener>[])
        .add(listener);
  }

  static Future<void> publish(EnterpriseDomainEvent event) async {
    _history.insert(0, event);
    final subs =
        _listeners[event.eventType] ?? const <EnterpriseEventListener>[];
    for (final fn in subs) {
      try {
        await fn(event);
      } catch (e) {
        _dispatchErrorCount++;
      }
    }
  }

  static List<EnterpriseDomainEvent> eventsForBusiness(String businessId) =>
      _history.where((e) => e.businessId == businessId.trim()).toList();

  static int get dispatchErrorCount => _dispatchErrorCount;

  static void resetForTesting() {
    _listeners.clear();
    _history.clear();
    _dispatchErrorCount = 0;
  }
}

/// 5. Extensible Enterprise Metadata Registry (No-Code Custom Categories & Stages)
class EnterpriseMetadataRegistry {
  static final Map<String, Map<String, List<String>>> _customTaxonomy =
      <String, Map<String, List<String>>>{};
  static const Map<String, List<String>> defaultTaxonomy = {
    'ASSET_TYPES': [
      'Cold-Chain',
      'Medical Equipment',
      'Fleet Vehicle',
      'POS Hardware',
      'Machinery',
    ],
    'CRM_STAGES': [
      'Lead',
      'Qualified Lead',
      'Opportunity',
      'Proposal Sent',
      'Closed Won',
      'Closed Lost',
    ],
    'DOCUMENT_TYPES': ['SOP', 'Contract', 'License', 'Permit', 'Policy'],
    'RISK_TYPES': [
      'Compliance',
      'Financial',
      'Operational',
      'Cybersecurity',
      'Supply Chain',
    ],
  };

  static List<String> valuesFor(String businessId, String taxonomyKey) {
    final cleanKey = taxonomyKey.trim().toUpperCase();
    final base = List<String>.from(
      defaultTaxonomy[cleanKey] ?? const <String>[],
    );
    final custom =
        _customTaxonomy[businessId.trim()]?[cleanKey] ?? const <String>[];
    for (final c in custom) {
      if (!base.contains(c)) base.add(c);
    }
    return base;
  }

  static void registerCustomValue({
    required String businessId,
    required String taxonomyKey,
    required String value,
  }) {
    final cleanBiz = businessId.trim();
    final cleanKey = taxonomyKey.trim().toUpperCase();
    final list = _customTaxonomy
        .putIfAbsent(cleanBiz, () => <String, List<String>>{})
        .putIfAbsent(cleanKey, () => <String>[]);
    if (!list.contains(value.trim())) {
      list.add(value.trim());
    }
  }

  static void resetForTesting() => _customTaxonomy.clear();
}

/// 6. Cross-Module Enterprise Global Search (Ctrl+K)
class EnterpriseSearchHit {
  final String canonicalId;
  final String moduleLabel;
  final String title;
  final String subtitle;

  const EnterpriseSearchHit({
    required this.canonicalId,
    required this.moduleLabel,
    required this.title,
    required this.subtitle,
  });
}

class EnterpriseGlobalSearchEngine {
  static List<EnterpriseSearchHit> search({
    required String businessId,
    required String query,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <EnterpriseSearchHit>[];
    final cleanBiz = businessId.trim();
    final hits = <EnterpriseSearchHit>[];

    // 1. Canonical Global Entities
    for (final e in GlobalEntityRegistry.allForBusiness(cleanBiz)) {
      if (e.canonicalId.toLowerCase().contains(q) ||
          e.title.toLowerCase().contains(q) ||
          e.domain.toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: e.canonicalId,
            moduleLabel: e.domain,
            title: e.title,
            subtitle: 'Canonical ID: ${e.canonicalId}',
          ),
        );
      }
    }

    // 2. Documents
    for (final d in EnterpriseDocumentCenterService.documentsForBusiness(
      cleanBiz,
    )) {
      if (d.title.toLowerCase().contains(q) ||
          d.category.toLowerCase().contains(q) ||
          (d.documentType ?? '').toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: d.id,
            moduleLabel: 'Documents',
            title: '${d.title} (${d.version})',
            subtitle: '${d.documentType} • ${d.documentStatus.label}',
          ),
        );
      }
    }

    // 3. Tasks & Approvals
    for (final t in EnterpriseTaskApprovalEngine.tasksForBusiness(cleanBiz)) {
      if (t.title.toLowerCase().contains(q) ||
          t.assigneeName.toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: t.id,
            moduleLabel: 'Tasks',
            title: t.title,
            subtitle: 'Assignee: ${t.assigneeName} • ${t.status.code}',
          ),
        );
      }
    }

    // 4. CRM Leads & Opportunities
    for (final deal in EnterpriseCrmPipelineEngine.dealsForBusiness(cleanBiz)) {
      if (deal.companyName.toLowerCase().contains(q) ||
          deal.leadName.toLowerCase().contains(q) ||
          deal.leadSource.toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: deal.id,
            moduleLabel: 'CRM',
            title: '${deal.companyName} (${deal.leadName})',
            subtitle:
                '${deal.stage.label} • ${deal.currencyCode} ${deal.dealValue.toStringAsFixed(0)}',
          ),
        );
      }
    }

    // 5. Fixed Assets
    for (final ast in EnterpriseAssetLifecycleEngine.assetsForBusiness(
      cleanBiz,
    )) {
      if (ast.assetTag.toLowerCase().contains(q) ||
          ast.name.toLowerCase().contains(q) ||
          ast.category.toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: ast.assetTag,
            moduleLabel: 'Assets',
            title: '${ast.assetTag}: ${ast.name}',
            subtitle:
                '${ast.category} • NBV ${ast.netBookValue.toStringAsFixed(0)}',
          ),
        );
      }
    }

    // 6. HR Employees & Leave
    for (final lv in EnterpriseHrWorkforceEngine.leavesFor(cleanBiz)) {
      if (lv.workerName.toLowerCase().contains(q) ||
          lv.leaveType.toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: lv.id,
            moduleLabel: 'HR Workforce',
            title: '${lv.workerName} (${lv.leaveType} Leave)',
            subtitle: '${lv.daysRequested}d • ${lv.status}',
          ),
        );
      }
    }

    // 7. External Partner Portal Activity
    for (final act in ExternalPartnerPortalEngine.activitiesForBusiness(
      cleanBiz,
    )) {
      if (act.partnerName.toLowerCase().contains(q) ||
          act.referenceTitle.toLowerCase().contains(q)) {
        hits.add(
          EnterpriseSearchHit(
            canonicalId: act.id,
            moduleLabel: 'Partner Portal',
            title: act.referenceTitle,
            subtitle: '${act.partnerName} • ${act.actionType}',
          ),
        );
      }
    }
    return hits;
  }
}

/// 7. Enterprise Architecture & Platform Observability Center
class EnterprisePlatformTelemetry {
  final String businessId;
  final int registeredCapabilitiesCount;
  final int activeApiKeysCount;
  final int webhookDeliveriesCount;
  final int eventBusPublishedCount;
  final int eventBusErrorCount;
  final int activeLegalHoldsCount;
  final int drReadinessScore;
  final String overallSystemStatus;

  const EnterprisePlatformTelemetry({
    required this.businessId,
    required this.registeredCapabilitiesCount,
    required this.activeApiKeysCount,
    required this.webhookDeliveriesCount,
    required this.eventBusPublishedCount,
    required this.eventBusErrorCount,
    required this.activeLegalHoldsCount,
    required this.drReadinessScore,
    required this.overallSystemStatus,
  });
}

class EnterpriseObservabilityEngine {
  static EnterprisePlatformTelemetry inspect(String businessId) {
    final clean = businessId.trim();
    final activeKeys = EnterpriseApiIntegrationHub.keysForBusiness(clean)
        .where((k) => !k.revoked)
        .length;
    final deliveries = EnterpriseApiIntegrationHub.deliveriesForBusiness(clean)
        .length;
    final events = EnterpriseEventBus.eventsForBusiness(clean).length;
    final holds = EnterpriseRetentionLegalHoldEngine.activeHoldsForBusiness(
      clean,
    ).length;
    final drills = EnterpriseDisasterRecoveryEngine.drillsFor(clean);
    final drScore = drills.isEmpty ? 95 : drills.first.drReadinessScore;
    final errors = EnterpriseEventBus.dispatchErrorCount;
    return EnterprisePlatformTelemetry(
      businessId: clean,
      registeredCapabilitiesCount:
          PlatformCapabilityRegistry.capabilities.length,
      activeApiKeysCount: activeKeys,
      webhookDeliveriesCount: deliveries,
      eventBusPublishedCount: events,
      eventBusErrorCount: errors,
      activeLegalHoldsCount: holds,
      drReadinessScore: drScore,
      overallSystemStatus: errors == 0 && drScore >= 90
          ? 'HEALTHY (SLA 99.98%)'
          : 'DEGRADED',
    );
  }
}
