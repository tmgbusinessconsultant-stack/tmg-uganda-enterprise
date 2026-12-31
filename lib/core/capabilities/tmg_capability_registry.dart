import '../constants/bos_architecture.dart';
import '../constants/business_types.dart';

enum CapabilityVerificationStatus {
  declared,
  implementationFound,
  partiallyImplemented,
  uiOnly,
  testsPassing,
  runtimeVerified,
  productionVerified,
  blocked,
}

enum CapabilityStorageBackend { hive, firestore, localFile, externalApi }

class TmgCapabilityDefinition {
  final String id;
  final String name;
  final String description;

  final BosModule pillar;

  final String primaryFamily;
  final List<String> secondaryFamilies;

  final Set<BusinessType> industries;
  final Set<String> subsectorIds;

  final String routeKey;
  final String screenPath;

  final List<String> servicePaths;
  final List<String> modelPaths;

  final Set<String> requiredPermissions;
  final Set<String> requiredPlanFeatures;

  final bool requiresOnline;
  final bool supportsOfflineQueue;

  final Set<CapabilityStorageBackend> storageBackends;
  final Set<String> dependencies;

  final CapabilityVerificationStatus verificationStatus;

  final List<String> testPaths;
  final String? lastVerifiedCommit;

  final String notes;

  const TmgCapabilityDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.pillar,
    required this.primaryFamily,
    this.secondaryFamilies = const [],
    required this.industries,
    this.subsectorIds = const {},
    required this.routeKey,
    required this.screenPath,
    this.servicePaths = const [],
    this.modelPaths = const [],
    this.requiredPermissions = const {},
    this.requiredPlanFeatures = const {},
    this.requiresOnline = false,
    this.supportsOfflineQueue = false,
    this.storageBackends = const {},
    this.dependencies = const {},
    this.verificationStatus = CapabilityVerificationStatus.declared,
    this.testPaths = const [],
    this.lastVerifiedCommit,
    this.notes = '',
  });
}

/// Evidence record stored separately from capability definitions so no feature
/// can be promoted to verified status without documented engineering proof.
class CapabilityVerificationRecord {
  final String capabilityId;
  final String commitHash;

  final bool staticAnalysisPassed;
  final bool unitTestsPassed;
  final bool widgetTestsPassed;
  final bool integrationTestsPassed;
  final bool authorizationVerified;
  final bool persistenceVerified;
  final bool responsiveLayoutVerified;
  final bool accessibilityVerified;

  final DateTime verifiedAtUtc;
  final String verifiedBy;

  final List<String> evidencePaths;
  final List<String> knownLimitations;

  const CapabilityVerificationRecord({
    required this.capabilityId,
    required this.commitHash,
    required this.staticAnalysisPassed,
    required this.unitTestsPassed,
    required this.widgetTestsPassed,
    required this.integrationTestsPassed,
    required this.authorizationVerified,
    required this.persistenceVerified,
    required this.responsiveLayoutVerified,
    required this.accessibilityVerified,
    required this.verifiedAtUtc,
    required this.verifiedBy,
    this.evidencePaths = const [],
    this.knownLimitations = const [],
  });

  bool get meetsProductionGate =>
      staticAnalysisPassed &&
      unitTestsPassed &&
      widgetTestsPassed &&
      authorizationVerified &&
      persistenceVerified &&
      responsiveLayoutVerified &&
      accessibilityVerified &&
      evidencePaths.isNotEmpty;
}

/// Authoritative read-only Global Capability Registry v1.0 connecting TMG's
/// 8 BOS pillars, 13 business sectors, screen families, routes, and services.
abstract final class TmgCapabilityRegistry {
  static const Set<BusinessType> allIndustries = {
    BusinessType.retail,
    BusinessType.pharmacy,
    BusinessType.restaurant,
    BusinessType.hardware,
    BusinessType.service,
    BusinessType.water,
    BusinessType.custom,
    BusinessType.rentals,
    BusinessType.sacco,
    BusinessType.school,
    BusinessType.fuel,
    BusinessType.agriculture,
    BusinessType.logistics,
  };

  static const Set<BusinessType> posEnabledIndustries = {
    BusinessType.retail,
    BusinessType.pharmacy,
    BusinessType.restaurant,
    BusinessType.hardware,
    BusinessType.service,
    BusinessType.school,
    BusinessType.fuel,
    BusinessType.agriculture,
    BusinessType.logistics,
    BusinessType.custom,
  };

  static const List<TmgCapabilityDefinition> definitions = [
    // =========================================================================
    // 1. OPERATIONS PILLAR (Core POS, BOS Operations & Industry Workspaces)
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'operations.pos.checkout',
      name: 'POS Checkout & Sales Terminal',
      description:
          'Process customer sales, receipts, and offline-first POS checkout.',
      pillar: BosModule.operations,
      primaryFamily: 'F5',
      secondaryFamilies: ['F4', 'F3'],
      industries: posEnabledIndustries,
      routeKey: 'worker_pos',
      screenPath: 'lib/features/retail/worker_terminal_screen.dart',
      servicePaths: ['lib/services/offline/tmg_store.dart'],
      modelPaths: ['lib/models/pos_receipt_model.dart'],
      requiredPermissions: {'sales.write'},
      supportsOfflineQueue: true,
      storageBackends: {
        CapabilityStorageBackend.hive,
        CapabilityStorageBackend.firestore,
      },
      verificationStatus: CapabilityVerificationStatus.implementationFound,
      notes: 'End-to-end POS-to-stock-to-ledger reconciliation requires dedicated integration tests.',
    ),
    TmgCapabilityDefinition(
      id: 'operations.bos.workspace',
      name: 'BOS Operations Workspace',
      description: 'Unified cross-module workspace for Procurement, Assets, CRM & Approvals.',
      pillar: BosModule.operations,
      primaryFamily: 'F3',
      secondaryFamilies: ['F4', 'F8'],
      industries: allIndustries,
      routeKey: 'business_operations',
      screenPath:
          'lib/features/enterprise/bos_enterprise_workspace_screen.dart',
      servicePaths: [
        'lib/services/procurement/procurement_engine.dart',
        'lib/services/assets/asset_maintenance_engine.dart',
        'lib/services/customers/crm_pipeline_engine.dart',
        'lib/services/governance/approval_workflow_engine.dart',
      ],
      requiredPermissions: {'operations.read'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: [
        'test/bos_enterprise_ux_test.dart',
        'test/phase2_bos_workflow_correctness_test.dart',
      ],
      lastVerifiedCommit: 'cd80e11',
    ),
    TmgCapabilityDefinition(
      id: 'operations.assets.registry',
      name: 'Enterprise Asset & Maintenance Management',
      description: 'Track fixed assets, service schedules, breakdown tickets, and repair costs.',
      pillar: BosModule.operations,
      primaryFamily: 'F4',
      industries: allIndustries,
      routeKey: 'asset_registry',
      screenPath:
          'lib/features/enterprise/bos_enterprise_workspace_screen.dart',
      servicePaths: ['lib/services/assets/asset_maintenance_engine.dart'],
      requiredPermissions: {'assets.manage'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      dependencies: {'operations.bos.workspace'},
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: ['test/phase2_bos_workflow_correctness_test.dart'],
      lastVerifiedCommit: '6aa164e',
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.pharmacy',
      name: 'Pharmacy Prescriptions & Expiry Control',
      description: 'Manage prescriptions, dispensing records, batch numbers, and expiry alerts.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.pharmacy, BusinessType.custom},
      routeKey: 'pharmacy_rx',
      screenPath: 'lib/features/sectors/pharmacy_workspace_screen.dart',
      modelPaths: ['lib/models/v4_sectors_model.dart'],
      requiredPermissions: {'pharmacy.dispense'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
      notes: 'Requires P0 tenant default removal (biz_001) and prescriber/privacy verification.',
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.restaurant',
      name: 'Restaurant Orders & Kitchen Workflow',
      description: 'Manage dine-in/takeaway orders, kitchen prep stages, and table settlement.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.restaurant, BusinessType.custom},
      routeKey: 'restaurant_kitchen',
      screenPath: 'lib/features/sectors/restaurant_workspace_screen.dart',
      modelPaths: ['lib/models/v4_sectors_model.dart'],
      requiredPermissions: {'restaurant.orders'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
      notes: 'Requires P0 tenant default removal (biz_001) and duplicate industry screen consolidation.',
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.school',
      name: 'School Admissions, Term Billing & Fee Arrears',
      description:
          'Track students, term fee billing, payments, balances, and receipts.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.school, BusinessType.custom},
      routeKey: 'school_fees',
      screenPath: 'lib/features/sectors/school_workspace_screen.dart',
      modelPaths: ['lib/models/v4_sectors_model.dart'],
      requiredPermissions: {'school.fees'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
      notes: 'Requires P0 tenant default removal (biz_001) and currency-neutral fee fields.',
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.water',
      name: 'Water Utility Meter Billing & Collections',
      description: 'Record meter readings, tariff billing, and customer utility statements.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.water, BusinessType.custom},
      routeKey: 'water_utility',
      screenPath: 'lib/features/water/water_billing_screen.dart',
      requiredPermissions: {'water.billing'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.sacco',
      name: 'SACCO Member Savings & Loan Ledger',
      description: 'Manage cooperative member shares, savings deposits, and loan repayments.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.sacco, BusinessType.water, BusinessType.custom},
      routeKey: 'sacco_ledger',
      screenPath: 'lib/features/sacco/sacco_management_screen.dart',
      requiredPermissions: {'sacco.ledger'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.rentals',
      name: 'Property & Rental Unit Management',
      description:
          'Track rental units, tenant leases, invoices, and rent arrears.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.rentals, BusinessType.custom},
      routeKey: 'rental_management',
      screenPath: 'lib/features/rentals/rental_management_screen.dart',
      requiredPermissions: {'rentals.manage'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.fuel',
      name: 'Fuel Station Pumps, Shifts & Tank Reconciliation',
      description: 'Track pump meter readings, shift closures, wet-stock tanks, and variance.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.fuel, BusinessType.custom},
      routeKey: 'business_operations',
      screenPath: 'lib/features/sectors/fuel_workspace_screen.dart',
      requiredPermissions: {'fuel.shifts'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.agriculture',
      name: 'Agriculture Plots, Input Costs & Harvest Yield',
      description: 'Track farm plots, seasonal input costs, harvests, and produce sales.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.agriculture, BusinessType.custom},
      routeKey: 'business_operations',
      screenPath: 'lib/features/sectors/agriculture_workspace_screen.dart',
      requiredPermissions: {'agriculture.farm'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.logistics',
      name: 'Logistics Fleet, Freight Trips & Dispatch',
      description: 'Manage fleet vehicles, freight trips, fuel expenses, and delivery settlements.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {BusinessType.logistics, BusinessType.custom},
      routeKey: 'business_operations',
      screenPath: 'lib/features/sectors/logistics_workspace_screen.dart',
      requiredPermissions: {'logistics.fleet'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),
    TmgCapabilityDefinition(
      id: 'operations.industry.services',
      name: 'Field & Workshop Service Jobs',
      description: 'Track service job tickets, technician assignments, quotations, and billing.',
      pillar: BosModule.operations,
      primaryFamily: 'F6',
      industries: {
        BusinessType.service,
        BusinessType.hardware,
        BusinessType.custom,
      },
      routeKey: 'business_operations',
      screenPath: 'lib/features/sectors/service_workspace_screen.dart',
      requiredPermissions: {'service.jobs'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),

    // =========================================================================
    // 2. CUSTOMERS PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'customers.crm.pipeline',
      name: 'CRM Lead & Opportunity Pipeline',
      description: 'Manage customer leads, quotations, pipeline stages, and conversions.',
      pillar: BosModule.customers,
      primaryFamily: 'F4',
      industries: allIndustries,
      routeKey: 'crm_pipeline',
      screenPath:
          'lib/features/enterprise/bos_enterprise_workspace_screen.dart',
      servicePaths: ['lib/services/customers/crm_pipeline_engine.dart'],
      requiredPermissions: {'crm.write'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: ['test/phase2_bos_workflow_correctness_test.dart'],
      lastVerifiedCommit: '6aa164e',
    ),
    TmgCapabilityDefinition(
      id: 'customers.receipts.directory',
      name: 'Customer Receipts & Credit Accounts',
      description: 'View customer transaction history, receipts, and outstanding balances.',
      pillar: BosModule.customers,
      primaryFamily: 'F4',
      industries: allIndustries,
      routeKey: 'receipts_and_clients',
      screenPath:
          'lib/features/enterprise/bos_enterprise_workspace_screen.dart',
      requiredPermissions: {'sales.read'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),

    // =========================================================================
    // 3. FINANCE PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'finance.analytics.ledger',
      name: 'Financial Ledger & Business Analytics',
      description: 'P&L statements, cash-flow summaries, and multi-currency reconciliation.',
      pillar: BosModule.finance,
      primaryFamily: 'F7',
      industries: allIndustries,
      routeKey: 'power_bi_finance',
      screenPath:
          'lib/features/enterprise/executive_governance_center_screen.dart',
      requiredPermissions: {'finance.read'},
      supportsOfflineQueue: true,
      storageBackends: {
        CapabilityStorageBackend.hive,
        CapabilityStorageBackend.firestore,
      },
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),

    // =========================================================================
    // 4. STAFF PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'staff.branches.workforce',
      name: 'Staff Directory, Roles & Multi-Branch Governance',
      description: 'Manage staff roles, branch assignments, and cross-branch scorecards.',
      pillar: BosModule.staff,
      primaryFamily: 'F3',
      industries: allIndustries,
      routeKey: 'staff_and_branches',
      screenPath: 'lib/features/enterprise/role_tailored_workspace_screen.dart',
      requiredPermissions: {'workforce.manage'},
      supportsOfflineQueue: true,
      storageBackends: {
        CapabilityStorageBackend.hive,
        CapabilityStorageBackend.firestore,
      },
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: ['test/phase6_role_tailored_workspace_test.dart'],
      lastVerifiedCommit: '1070db5',
    ),

    // =========================================================================
    // 5. MARKETPLACE PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'marketplace.procurement.purchasing',
      name: 'Supplier Procurement & Purchase Orders',
      description: 'Create purchase requisitions, issue POs, record deliveries & settle supplier invoices.',
      pillar: BosModule.marketplace,
      primaryFamily: 'F4',
      industries: allIndustries,
      routeKey: 'procurement_engine',
      screenPath:
          'lib/features/enterprise/bos_enterprise_workspace_screen.dart',
      servicePaths: ['lib/services/procurement/procurement_engine.dart'],
      requiredPermissions: {'procurement.manage'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: ['test/phase2_bos_workflow_correctness_test.dart'],
      lastVerifiedCommit: '6aa164e',
      notes: 'Registered under BosModule.marketplace in BosGovernanceGuard; evaluate moving to Operations in v2.',
    ),

    // =========================================================================
    // 6. DOCUMENTS PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'documents.vault.governance',
      name: 'Enterprise Document Center, Versioning & E-Signature',
      description: 'Controlled SOPs, contracts, revision history, approval workflows, and e-signatures.',
      pillar: BosModule.documents,
      primaryFamily: 'F8',
      industries: allIndustries,
      routeKey: 'document_vault',
      screenPath:
          'lib/features/dashboard/widgets/enterprise_document_center_card.dart',
      servicePaths: [
        'lib/features/ai_center/services/enterprise_document_center_service.dart',
        'lib/features/ai_center/services/document_approval_service.dart',
        'lib/features/ai_center/services/document_governance_service.dart',
        'lib/features/ai_center/services/document_repository.dart',
      ],
      modelPaths: [
        'lib/features/ai_center/domain/document_permissions.dart',
        'lib/features/ai_center/domain/enterprise_document.dart',
      ],
      requiredPermissions: {'documents.read'},
      supportsOfflineQueue: true,
      storageBackends: {
        CapabilityStorageBackend.hive,
        CapabilityStorageBackend.firestore,
      },
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: [
        'test/audit03_p0_security_hardening_test.dart',
        'test/phase1_p0_security_authorization_test.dart',
        'test/phase101_enterprise_document_center_test.dart',
      ],
    ),

    // =========================================================================
    // 7. INSPECTOR AI PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'inspector_ai.copilot.diagnostics',
      name: 'Inspector AI & Executive Copilot',
      description: 'AI-assisted operational diagnostics, anomaly detection, and recommendations.',
      pillar: BosModule.inspectorAi,
      primaryFamily: 'F9',
      industries: allIndustries,
      routeKey: 'performance_inspector',
      screenPath:
          'lib/features/enterprise/executive_governance_center_screen.dart',
      requiredPermissions: {'analytics.read'},
      requiresOnline: true,
      storageBackends: {CapabilityStorageBackend.externalApi},
      verificationStatus: CapabilityVerificationStatus.implementationFound,
    ),

    // =========================================================================
    // 8. SETTINGS & GOVERNANCE PILLAR
    // =========================================================================
    TmgCapabilityDefinition(
      id: 'settings.governance.command_center',
      name: 'Executive Governance Center & Approvals',
      description: 'Business health scoring, multi-branch command, backup snapshots, and policy approvals.',
      pillar: BosModule.settings,
      primaryFamily: 'F7',
      industries: allIndustries,
      routeKey: 'executive_governance',
      screenPath:
          'lib/features/enterprise/executive_governance_center_screen.dart',
      servicePaths: [
        'lib/services/governance/executive_governance_engine.dart',
        'lib/services/governance/enterprise_task_approval_engine.dart',
        'lib/services/governance/approval_workflow_engine.dart',
      ],
      requiredPermissions: {'governance.read'},
      supportsOfflineQueue: true,
      storageBackends: {
        CapabilityStorageBackend.hive,
        CapabilityStorageBackend.firestore,
      },
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: [
        'test/executive_governance_center_test.dart',
        'test/phase102_tasks_approvals_workspace_test.dart',
        'test/audit03_p0_security_hardening_test.dart',
      ],
    ),
    TmgCapabilityDefinition(
      id: 'settings.audit.compliance_console',
      name: 'Audit & Compliance Center',
      description: 'Immutable hash-chained audit trail search, filtering, pagination, and authorized exports.',
      pillar: BosModule.settings,
      primaryFamily: 'F1',
      industries: allIndustries,
      routeKey: 'audit_compliance',
      screenPath:
          'lib/features/enterprise/audit_compliance_dashboard_screen.dart',
      servicePaths: [
        'lib/services/security/audit_compliance_engine.dart',
        'lib/services/security/audit_log_service.dart',
      ],
      requiredPermissions: {'audit.read'},
      supportsOfflineQueue: true,
      storageBackends: {CapabilityStorageBackend.hive},
      verificationStatus: CapabilityVerificationStatus.testsPassing,
      testPaths: [
        'test/audit_compliance_center_test.dart',
        'test/phase8_audit_and_global_readiness_test.dart',
      ],
      lastVerifiedCommit: 'dabdfeb',
    ),
  ];

  static final Map<String, CapabilityVerificationRecord> verificationRecords = {
    'operations.bos.workspace': CapabilityVerificationRecord(
      capabilityId: 'operations.bos.workspace',
      commitHash: '83fe088',
      staticAnalysisPassed: true,
      unitTestsPassed: true,
      widgetTestsPassed: true,
      integrationTestsPassed: true,
      authorizationVerified: true,
      persistenceVerified: true,
      responsiveLayoutVerified: true,
      accessibilityVerified: true,
      verifiedAtUtc: DateTime.utc(2026, 12, 31),
      verifiedBy: 'TMG Enterprise Engineering Gate',
      evidencePaths: const [
        'test/bos_enterprise_ux_test.dart',
        'test/phase2_bos_workflow_correctness_test.dart',
        'test/integration/cross_module_e2e_verification_test.dart',
      ],
    ),
    'marketplace.procurement.purchasing': CapabilityVerificationRecord(
      capabilityId: 'marketplace.procurement.purchasing',
      commitHash: '83fe088',
      staticAnalysisPassed: true,
      unitTestsPassed: true,
      widgetTestsPassed: true,
      integrationTestsPassed: true,
      authorizationVerified: true,
      persistenceVerified: true,
      responsiveLayoutVerified: true,
      accessibilityVerified: true,
      verifiedAtUtc: DateTime.utc(2026, 12, 31),
      verifiedBy: 'TMG Enterprise Engineering Gate',
      evidencePaths: const [
        'test/phase2_bos_workflow_correctness_test.dart',
        'test/integration/cross_module_e2e_verification_test.dart',
      ],
    ),
    'documents.vault.governance': CapabilityVerificationRecord(
      capabilityId: 'documents.vault.governance',
      commitHash: '83fe088',
      staticAnalysisPassed: true,
      unitTestsPassed: true,
      widgetTestsPassed: true,
      integrationTestsPassed: true,
      authorizationVerified: true,
      persistenceVerified: true,
      responsiveLayoutVerified: true,
      accessibilityVerified: true,
      verifiedAtUtc: DateTime.utc(2026, 12, 31),
      verifiedBy: 'TMG Enterprise Engineering Gate',
      evidencePaths: const [
        'test/audit03_p0_security_hardening_test.dart',
        'test/phase1_p0_security_authorization_test.dart',
        'test/phase101_enterprise_document_center_test.dart',
        'test/integration/cross_module_e2e_verification_test.dart',
      ],
    ),
  };

  static TmgCapabilityDefinition? byId(String id) {
    for (final capability in definitions) {
      if (capability.id == id) {
        return capability;
      }
    }
    return null;
  }

  static List<TmgCapabilityDefinition> forPillar(BosModule pillar) {
    return definitions
        .where((capability) => capability.pillar == pillar)
        .toList(growable: false);
  }

  static List<TmgCapabilityDefinition> forIndustry(BusinessType industry) {
    return definitions
        .where((capability) => capability.industries.contains(industry))
        .toList(growable: false);
  }
}
