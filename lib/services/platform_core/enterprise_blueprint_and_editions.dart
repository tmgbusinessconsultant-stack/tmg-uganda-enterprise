import '../../features/ai_center/domain/document_permissions.dart';
import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../accounting/enterprise_accounting_engine.dart';
import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../backup/enterprise_disaster_recovery_engine.dart';
import '../crm/enterprise_crm_pipeline_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../governance/enterprise_workflow_automation_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../procurement/enterprise_procurement_intelligence_service.dart';
import '../security/audit_log_service.dart';
import '../security/enterprise_rbac_engine.dart';
import '../security/enterprise_security_mfa_engine.dart';
import 'enterprise_architecture_core.dart';

/// Compile-time SaaS Platform Capabilities (Zero String Typos)
enum EnterpriseCapability {
  securityUsers('SECURITY_USERS', 'Zero-Trust Security & MFA'),
  rbacRoles('RBAC_ROLES', '12-Role Permission Matrix'),
  notifications('NOTIFICATIONS', 'Cross-Module Notification Center'),
  accounting('ACCOUNTING_GL', 'Double-Entry Accounting & Statements'),
  procurement('PROCUREMENT_GRN', 'Procurement GRN & Supplier Scorecards'),
  crm('CRM_PIPELINE', 'CRM & Sales Funnel Pipeline'),
  hr('HR_WORKFORCE', 'HR Attendance, Overtime & Field Ops'),
  documents('DOCUMENTS_ESIGN', 'Document Center & SHA-256 E-Signatures'),
  assets('FIXED_ASSETS', 'Fixed Asset Register & Depreciation'),
  apiHub('INTEGRATIONS_API', 'REST API Gateway & HMAC Webhooks'),
  retentionLegalHold('LEGAL_HOLD_RETENTION', 'Data Retention & Legal Hold'),
  disasterRecovery('DISASTER_RECOVERY', 'Disaster Recovery & PIT Drills');

  final String domainCode;
  final String label;
  const EnterpriseCapability(this.domainCode, this.label);

  static EnterpriseCapability? fromDomainCode(String raw) {
    final norm = raw.trim().toUpperCase();
    for (final c in EnterpriseCapability.values) {
      if (c.domainCode == norm || c.name.toUpperCase() == norm) return c;
    }
    return null;
  }
}

/// The 10 Permanent Architectural Governance Rules (v4.3.0 Constitution)
class EnterpriseArchitectureConstitution {
  static const List<String> tenPermanentRules = [
    '1. One Domain = One Owner',
    '2. One Business Model = One Source Of Truth',
    '3. No Industry-Specific Engines (12 Canonical Blueprints Frozen)',
    '4. Industry Blueprint Registry (Configuration Over Code)',
    '5. Role-Based Home Dashboards',
    '6. Compile-Time EnterpriseCapability Activation Matrix',
    '7. Metadata Before Code',
    '8. Workflow Before Custom Feature',
    '9. Global Search Before Duplicate Screens',
    '10. Event Bus Before Direct Module Coupling',
  ];
}

class IndustryBlueprint {
  final String industryCode;
  final String displayName;
  final List<String> requiredDocuments;
  final List<String> requiredAssetCategories;
  final List<WorkflowTriggerType> requiredWorkflowTriggers;
  final double defaultPoApprovalThreshold;
  final List<String> requiredComplianceChecks;
  final List<String> requiredReports;

  const IndustryBlueprint({
    required this.industryCode,
    required this.displayName,
    required this.requiredDocuments,
    required this.requiredAssetCategories,
    required this.requiredWorkflowTriggers,
    required this.defaultPoApprovalThreshold,
    required this.requiredComplianceChecks,
    required this.requiredReports,
  });
}

class IndustryBlueprintRegistry {
  static const List<IndustryBlueprint> blueprints = [
    IndustryBlueprint(
      industryCode: 'PHARMACY_HEALTHCARE',
      displayName: 'Pharmacy & Healthcare',
      requiredDocuments: [
        'Ministry of Health Pharmacy License',
        'Controlled Drug Dispensing & Cold-Chain SOP',
      ],
      requiredAssetCategories: [
        'Vaccine Chillers',
        'Cold-Chain Sensors',
        'Medical Diagnostic Units',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.lowStockAlert,
        WorkflowTriggerType.poAboveThreshold,
        WorkflowTriggerType.documentRevised,
      ],
      defaultPoApprovalThreshold: 5000,
      requiredComplianceChecks: [
        'Daily Fridge Temp Log',
        'Batch Expiry Audit',
        'Pharmacist License Check',
      ],
      requiredReports: [
        'Drug Expiry & Batch Report',
        'Controlled Substance Audit Trail',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'CONSTRUCTION_ENGINEERING',
      displayName: 'Construction & Engineering',
      requiredDocuments: [
        'Permit To Work (PTW) Safety Protocol',
        'Site HSE & Crane Inspection Plan',
      ],
      requiredAssetCategories: [
        'Heavy Machinery',
        'Tower Cranes',
        'Site Power Generators',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.poAboveThreshold,
        WorkflowTriggerType.documentRevised,
        WorkflowTriggerType.branchCreated,
      ],
      defaultPoApprovalThreshold: 15000,
      requiredComplianceChecks: [
        'PPE Site Briefing',
        'Scaffold Load Inspection',
        'Subcontractor Insurance',
      ],
      requiredReports: [
        'Project Cost & Variance Report',
        'Equipment Utilization & Depreciation',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'RESTAURANT_HOSPITALITY',
      displayName: 'Restaurant & Hospitality',
      requiredDocuments: [
        'HACCP Food Hygiene & Kitchen Safety SOP',
        'Municipality Health & Civil Defense Certificate',
      ],
      requiredAssetCategories: [
        'Commercial Walk-In Freezers',
        'Espresso & Kitchen Line',
        'POS Terminals',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.lowStockAlert,
        WorkflowTriggerType.leaveSubmitted,
      ],
      defaultPoApprovalThreshold: 3000,
      requiredComplianceChecks: [
        'Opening Kitchen Hygiene Check',
        'Chiller Temp Verification',
      ],
      requiredReports: [
        'Food Cost & Margin P&L',
        'Shift Overtime & Tip Reconciliation',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'MANUFACTURING_INDUSTRIAL',
      displayName: 'Manufacturing & Industrial',
      requiredDocuments: [
        'ISO-9001 Batch Quality Assurance SOP',
        'Lockout/Tagout (LOTO) Machine Safety Policy',
      ],
      requiredAssetCategories: [
        'CNC Production Lines',
        'Industrial Compressors',
        'Quality Lab Instruments',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.lowStockAlert,
        WorkflowTriggerType.poAboveThreshold,
        WorkflowTriggerType.documentRevised,
      ],
      defaultPoApprovalThreshold: 20000,
      requiredComplianceChecks: [
        'Raw Material GRN 3-Way Match',
        'Preventive Maintenance Calibration',
      ],
      requiredReports: [
        'COGS & Gross Margin Analysis',
        'Supplier On-Time & Quality Scorecard',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'LOGISTICS_FLEET',
      displayName: 'Logistics & Fleet Operations',
      requiredDocuments: [
        'Driver Safety & Cold-Chain Transit SOP',
        'Cross-Border Customs & Fleet Insurance Pack',
      ],
      requiredAssetCategories: [
        'Refrigerated Delivery Vans',
        'Heavy Freight Trucks',
        'GPS Telematics Units',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.poAboveThreshold,
        WorkflowTriggerType.leaveSubmitted,
      ],
      defaultPoApprovalThreshold: 10000,
      requiredComplianceChecks: [
        'Pre-Trip Vehicle QR Inspection',
        'Driver License & Rest Hours',
      ],
      requiredReports: [
        'Fleet Depreciation & Maintenance Cost',
        'On-Time Delivery SLA Report',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'RETAIL_HYPERMARKET',
      displayName: 'Retail & Hypermarket',
      requiredDocuments: [
        'Cashier POS PIN & Refund Control Policy',
        'Warehouse Cycle Count & Shrinkage SOP',
      ],
      requiredAssetCategories: [
        'Barcode Scanners & POS Lanes',
        'Cold Display Counters',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.lowStockAlert,
        WorkflowTriggerType.branchCreated,
      ],
      defaultPoApprovalThreshold: 8000,
      requiredComplianceChecks: [
        'End-of-Shift Cash Drawer Reconciliation',
        'Weekly Stock Audit',
      ],
      requiredReports: [
        'Branch Profitability & Margin Ranking',
        'Inventory Turnover & Cash Flow',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'EDUCATION_TRAINING',
      displayName: 'Education & Training Institutes',
      requiredDocuments: [
        'Student Safeguarding & Campus Safety Policy',
        'Faculty Accreditation & Curriculum SOP',
      ],
      requiredAssetCategories: [
        'Smart Classrooms',
        'Lab Equipment',
        'Campus Transport Buses',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.leaveSubmitted,
        WorkflowTriggerType.documentRevised,
      ],
      defaultPoApprovalThreshold: 7500,
      requiredComplianceChecks: [
        'Fire Drill & First Aid Readiness',
        'Staff Training Certification',
      ],
      requiredReports: [
        'Tuition Fee Receivables & Cash Flow',
        'Faculty Attendance & Appraisal',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'GOVERNMENT_PUBLIC',
      displayName: 'Government & Public Sector',
      requiredDocuments: [
        'Public Tender & Dual-Signoff Procurement Charter',
        '10-Year Statutory Archival & Legal Hold Directive',
      ],
      requiredAssetCategories: [
        'Public Infrastructure Assets',
        'Official Fleet',
        'Secure Data Terminals',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.poAboveThreshold,
        WorkflowTriggerType.documentRevised,
        WorkflowTriggerType.branchCreated,
      ],
      defaultPoApprovalThreshold: 5000,
      requiredComplianceChecks: [
        'Dual Executive Approval Audit',
        'Legal Hold & Retention Verification',
      ],
      requiredReports: [
        'Statutory Audit Evidence Package',
        'Balance Sheet & Budget Variance',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'PROFESSIONAL_SERVICES',
      displayName: 'Professional Services & Consulting',
      requiredDocuments: [
        'Master Service Agreement (MSA)',
        'Client Engagement & Change Control SOP',
      ],
      requiredAssetCategories: [
        'Consulting Workstations',
        'Project Collaboration Systems',
        'Conference Equipment',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.documentRevised,
        WorkflowTriggerType.leaveSubmitted,
      ],
      defaultPoApprovalThreshold: 5000,
      requiredComplianceChecks: [
        'Client Contract Review',
        'Project Margin Approval',
        'Resource Allocation Verification',
      ],
      requiredReports: [
        'Project Profitability Report',
        'Consultant Utilization Report',
        'Accounts Receivable Aging',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'DISTRIBUTION_WHOLESALE',
      displayName: 'Distribution & Wholesale',
      requiredDocuments: [
        'Warehouse Operations SOP',
        'Product Distribution & Recall Procedure',
      ],
      requiredAssetCategories: [
        'Warehouse Racking',
        'Forklifts',
        'Delivery Vehicles',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.lowStockAlert,
        WorkflowTriggerType.poAboveThreshold,
      ],
      defaultPoApprovalThreshold: 12000,
      requiredComplianceChecks: [
        'Inventory Accuracy Audit',
        'Supplier Delivery Verification',
        'Stock Rotation Inspection',
      ],
      requiredReports: [
        'Inventory Turnover Report',
        'Warehouse Performance Dashboard',
        'Supplier Fulfillment Scorecard',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'NGO_NONPROFIT',
      displayName: 'NGO & Non-Profit',
      requiredDocuments: [
        'Grant Management Policy',
        'Donor Accountability Framework',
      ],
      requiredAssetCategories: [
        'Field Vehicles',
        'Program Equipment',
        'Community Assets',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.documentRevised,
        WorkflowTriggerType.branchCreated,
      ],
      defaultPoApprovalThreshold: 4000,
      requiredComplianceChecks: [
        'Donor Fund Traceability',
        'Program Expense Verification',
        'Beneficiary Audit Review',
      ],
      requiredReports: [
        'Grant Utilization Report',
        'Donor Compliance Report',
        'Program Impact Dashboard',
      ],
    ),
    IndustryBlueprint(
      industryCode: 'CHEMICAL_PROCESS_ENERGY',
      displayName: 'Chemical, Energy & Process Industries',
      requiredDocuments: [
        'Permit To Work (PTW) Procedure',
        'Management of Change (MOC) Procedure',
        'Lockout Tagout (LOTO) Procedure',
        'Emergency Response Plan',
      ],
      requiredAssetCategories: [
        'Process Equipment',
        'Pressure Vessels',
        'Storage Tanks',
        'Safety Critical Systems',
      ],
      requiredWorkflowTriggers: [
        WorkflowTriggerType.documentRevised,
        WorkflowTriggerType.poAboveThreshold,
        WorkflowTriggerType.branchCreated,
      ],
      defaultPoApprovalThreshold: 25000,
      requiredComplianceChecks: [
        'Permit To Work Verification',
        'LOTO Compliance Audit',
        'Contractor Competency Validation',
        'Safety Critical Equipment Inspection',
      ],
      requiredReports: [
        'Process Safety KPI Dashboard',
        'Maintenance Backlog Report',
        'Asset Integrity Report',
        'Contractor Safety Performance Report',
      ],
    ),
  ];

  static IndustryBlueprint? byCode(String code) {
    final norm = code.trim().toUpperCase();
    for (final b in blueprints) {
      if (b.industryCode == norm) return b;
    }
    return null;
  }

  /// Provisions an Industry Blueprint purely via configuration (Metadata + Workflows + Compliance Docs).
  static Future<int> applyBlueprintToBusiness({
    required String businessId,
    required String industryCode,
    required String bossName,
  }) async {
    final bp = byCode(industryCode);
    if (bp == null) return 0;
    final cleanBiz = businessId.trim();
    for (final cat in bp.requiredAssetCategories) {
      EnterpriseMetadataRegistry.registerCustomValue(
        businessId: cleanBiz,
        taxonomyKey: 'ASSET_TYPES',
        value: cat,
      );
    }
    for (final trig in bp.requiredWorkflowTriggers) {
      EnterpriseWorkflowAutomationEngine.setRuleEnabled(trig, true);
    }
    final existingTitles = EnterpriseDocumentCenterService.documentsForBusiness(
      cleanBiz,
    ).map((d) => d.title).toSet();
    final user = TmgUserContext(
      userId: '${cleanBiz}_BOSS',
      userName: bossName,
      roleCode: 'BOSS',
      businessId: cleanBiz,
      branchId: 'MAIN',
      permissions: Set<DocumentPermission>.from(DocumentPermission.values),
    );
    int createdDocs = 0;
    for (final docTitle in bp.requiredDocuments) {
      final fullTitle = '${bp.displayName}: $docTitle';
      if (!existingTitles.contains(fullTitle)) {
        await EnterpriseDocumentCenterService.createFromTemplate(
          user: user,
          template: EnterpriseDocumentCenterService.complianceTemplates.first,
          customTitle: fullTitle,
        );
        createdDocs++;
      }
    }
    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: bossName,
      actorRole: 'BOSS',
      action: 'INDUSTRY_BLUEPRINT_APPLIED',
      details:
          'Applied ${bp.displayName} blueprint ($createdDocs docs, ${bp.requiredAssetCategories.length} asset types)',
    );
    return createdDocs;
  }
}

/// 2. 4-Layer Industry Readiness 2.0 Report (Blueprint != Operational != Compliance != Adoption)
class IndustryReadinessScoreReport {
  final String businessId;
  final String industryCode;
  final String industryDisplayName;
  final int blueprintReadinessPercent; // Layer 1 (25%)
  final int operationalReadinessPercent; // Layer 2 (25%)
  final int complianceReadinessPercent; // Layer 3 (25%)
  final int adoptionReadinessPercent; // Layer 4 (25%)
  final int overallScorePercent;
  final List<String> missingItems;

  const IndustryReadinessScoreReport({
    required this.businessId,
    required this.industryCode,
    required this.industryDisplayName,
    required this.blueprintReadinessPercent,
    required this.operationalReadinessPercent,
    required this.complianceReadinessPercent,
    required this.adoptionReadinessPercent,
    required this.overallScorePercent,
    required this.missingItems,
  });

  bool get isLaunchReady => overallScorePercent >= 90 && missingItems.isEmpty;
}

class IndustryReadinessScoreEngine {
  static IndustryReadinessScoreReport evaluateSector({
    required String businessId,
    required String industryCode,
  }) {
    final cleanBiz = businessId.trim();
    final bp =
        IndustryBlueprintRegistry.byCode(industryCode) ??
        IndustryBlueprintRegistry.blueprints.first;
    final missing = <String>[];

    // LAYER 1: Blueprint Readiness (25%) — Templates, Asset Categories & Workflow Rules
    final allDocs = EnterpriseDocumentCenterService.documentsForBusiness(
      cleanBiz,
    );
    final docTitles = allDocs.map((d) => d.title).toSet();
    int matchedDocs = 0;
    for (final reqDoc in bp.requiredDocuments) {
      final expected = '${bp.displayName}: $reqDoc';
      if (docTitles.contains(expected)) {
        matchedDocs++;
      } else {
        missing.add('Blueprint Gap: Provision "$reqDoc"');
      }
    }
    final assetCats = EnterpriseMetadataRegistry.valuesFor(
      cleanBiz,
      'ASSET_TYPES',
    ).toSet();
    int matchedAssets = 0;
    for (final cat in bp.requiredAssetCategories) {
      if (assetCats.contains(cat)) {
        matchedAssets++;
      } else {
        missing.add('Blueprint Gap: Add asset category "$cat"');
      }
    }
    int enabledTriggers = 0;
    for (final trig in bp.requiredWorkflowTriggers) {
      if (EnterpriseWorkflowAutomationEngine.isRuleEnabled(trig)) {
        enabledTriggers++;
      } else {
        missing.add('Blueprint Gap: Enable workflow "${trig.label}"');
      }
    }
    final bpTotal =
        bp.requiredDocuments.length +
        bp.requiredAssetCategories.length +
        bp.requiredWorkflowTriggers.length;
    final bpMatched = matchedDocs + matchedAssets + enabledTriggers;
    final blueprintPct = bpTotal == 0
        ? 100
        : ((bpMatched / bpTotal) * 100).round();

    // LAYER 2: Operational Readiness (25%) — Real Assets Registered, Active Workforce, Active Tasks & Workflow Executions
    int opsPoints = 0;
    if (EnterpriseAssetLifecycleEngine.assetsForBusiness(cleanBiz).isNotEmpty) {
      opsPoints += 35;
    } else {
      missing.add(
        'Operational Gap: Register at least 1 physical asset in Asset Register',
      );
    }
    if (EnterpriseHrWorkforceEngine.attendanceFor(cleanBiz).isNotEmpty ||
        EnterpriseHrWorkforceEngine.recordsFor(cleanBiz).isNotEmpty) {
      opsPoints += 35;
    } else {
      missing.add(
        'Operational Gap: Record staff attendance or training certification',
      );
    }
    if (EnterpriseTaskApprovalEngine.tasksForBusiness(cleanBiz).isNotEmpty ||
        EnterpriseWorkflowAutomationEngine.executionsFor(cleanBiz).isNotEmpty) {
      opsPoints += 30;
    } else {
      missing.add('Operational Gap: Execute operational task or workflow rule');
    }

    // LAYER 3: Compliance Readiness (25%) — Executive MFA, E-Signed Documents & DR Verification
    int compPoints = 0;
    if (EnterpriseSecurityMfaEngine.policyFor(cleanBiz).enforceExecutiveMfa) {
      compPoints += 40;
    } else {
      missing.add('Compliance Gap: Enforce Executive MFA policy');
    }
    final hasSignedDoc =
        EnterpriseDocumentCenterService.summarizeBusiness(cleanBiz)
            .signedCount >
        0;
    if (hasSignedDoc) {
      compPoints += 35;
    } else {
      missing.add(
        'Compliance Gap: Complete SHA-256 E-Signature on at least 1 controlled SOP/Contract',
      );
    }
    if (EnterpriseDisasterRecoveryEngine.drillsFor(cleanBiz).isNotEmpty) {
      compPoints += 25;
    } else {
      missing.add('Compliance Gap: Run Point-in-Time Disaster Recovery Drill');
    }

    // LAYER 4: Adoption Readiness (25%) — Double-Entry GL Postings, Procurement GRNs & CRM Pipeline Activity
    int adoptPoints = 0;
    if (EnterpriseAccountingEngine.entriesForBusiness(cleanBiz).isNotEmpty) {
      adoptPoints += 40;
    } else {
      missing.add(
        'Adoption Gap: Post initial Double-Entry General Ledger journal',
      );
    }
    if (EnterpriseProcurementIntelligenceService.grnsForBusiness(cleanBiz)
        .isNotEmpty) {
      adoptPoints += 30;
    } else {
      missing.add(
        'Adoption Gap: Record 3-Way Matched Goods Received Note (GRN)',
      );
    }
    if (EnterpriseCrmPipelineEngine.dealsForBusiness(cleanBiz).isNotEmpty) {
      adoptPoints += 30;
    } else {
      missing.add('Adoption Gap: Log active CRM sales opportunity');
    }

    final overall =
        ((blueprintPct * 0.25) +
                (opsPoints * 0.25) +
                (compPoints * 0.25) +
                (adoptPoints * 0.25))
            .round()
            .clamp(0, 100);
    return IndustryReadinessScoreReport(
      businessId: cleanBiz,
      industryCode: bp.industryCode,
      industryDisplayName: bp.displayName,
      blueprintReadinessPercent: blueprintPct,
      operationalReadinessPercent: opsPoints,
      complianceReadinessPercent: compPoints,
      adoptionReadinessPercent: adoptPoints,
      overallScorePercent: overall,
      missingItems: missing,
    );
  }

  static List<IndustryReadinessScoreReport> evaluateAll12Sectors(
    String businessId,
  ) {
    return IndustryBlueprintRegistry.blueprints
        .map(
          (bp) => evaluateSector(
            businessId: businessId,
            industryCode: bp.industryCode,
          ),
        )
        .toList();
  }
}

/// 3. Role-Based Home Workspaces ("Every Role Feels Built For Me")
class RoleHomeWorkspaceConfig {
  final EnterpriseRole role;
  final String workspaceTitle;
  final List<String> primaryKpis;
  final List<String> pinnedModules;

  const RoleHomeWorkspaceConfig({
    required this.role,
    required this.workspaceTitle,
    required this.primaryKpis,
    required this.pinnedModules,
  });
}

class RoleHomeWorkspaceRegistry {
  static RoleHomeWorkspaceConfig homeForRole(EnterpriseRole role) {
    switch (role) {
      case EnterpriseRole.bossOwner:
      case EnterpriseRole.systemAdmin:
        return RoleHomeWorkspaceConfig(
          role: role,
          workspaceTitle: 'CEO & Executive 360° Command Home',
          primaryKpis: [
            'GL Revenue',
            'Net Margin %',
            'Net Cash',
            'Compliance Score',
          ],
          pinnedModules: [
            'Executive 360°',
            'Financial Statements',
            'Approvals Queue',
            'Observability',
          ],
        );
      case EnterpriseRole.accountingManager:
        return const RoleHomeWorkspaceConfig(
          role: EnterpriseRole.accountingManager,
          workspaceTitle: 'Controller & Financial Statements Workspace',
          primaryKpis: [
            'Trial Balance',
            'Gross & Net Margin',
            'Current Ratio',
            'Cash Flow',
          ],
          pinnedModules: [
            'General Ledger',
            'Trial Balance',
            'Income Statement',
            'Balance Sheet',
          ],
        );
      case EnterpriseRole.procurementManager:
        return const RoleHomeWorkspaceConfig(
          role: EnterpriseRole.procurementManager,
          workspaceTitle: 'Procurement, GRN & Supplier Scorecard Hub',
          primaryKpis: [
            'Open Requisitions',
            '3-Way GRN Match %',
            'Supplier Avg Score',
          ],
          pinnedModules: [
            'Purchase Orders',
            'Goods Received Notes',
            'Supplier Scorecards',
          ],
        );
      case EnterpriseRole.hrManager:
        return const RoleHomeWorkspaceConfig(
          role: EnterpriseRole.hrManager,
          workspaceTitle: 'People, Attendance & Workforce Compliance Home',
          primaryKpis: [
            'Active Shifts',
            'Overtime Hours',
            'Pending Leaves',
            'Avg Rating',
          ],
          pinnedModules: [
            'Attendance & Overtime',
            'Leave Approvals',
            'Staff Training',
          ],
        );
      case EnterpriseRole.complianceOfficer:
      case EnterpriseRole.documentController:
        return RoleHomeWorkspaceConfig(
          role: role,
          workspaceTitle: 'Governance, Legal Hold & Document Control Center',
          primaryKpis: [
            'Compliance Score',
            'Active Legal Holds',
            'E-Signed Docs',
          ],
          pinnedModules: [
            'Document Center',
            'Retention & Legal Hold',
            'Audit Trail',
          ],
        );
      case EnterpriseRole.auditorReadOnly:
        return const RoleHomeWorkspaceConfig(
          role: EnterpriseRole.auditorReadOnly,
          workspaceTitle: 'Statutory Auditor Read-Only Evidence Room',
          primaryKpis: [
            'Verified Audit Logs',
            'Balanced GL Proof',
            'Destruction Certificates',
          ],
          pinnedModules: [
            'Immutable Audit Trail',
            'Financial Statements Export',
            'DR Verification',
          ],
        );
      case EnterpriseRole.branchManager:
      case EnterpriseRole.supervisor:
      case EnterpriseRole.workerCashier:
      case EnterpriseRole.externalPartner:
        return RoleHomeWorkspaceConfig(
          role: role,
          workspaceTitle: 'Frontline POS, Field Inspections & Tasks Workspace',
          primaryKpis: [
            'Assigned Tasks',
            'Shift Status',
            'QR Field Inspections',
          ],
          pinnedModules: ['POS Terminal', 'My Tasks', 'QR Asset Scanner'],
        );
    }
  }
}

/// 4. Enterprise SaaS Edition / Package Activation Matrix (Compile-Time EnterpriseCapability)
enum EnterpriseEditionTier {
  starter('STARTER', 'Starter Edition'),
  professional('PROFESSIONAL', 'Professional Edition'),
  enterprise('ENTERPRISE', 'Enterprise Edition'),
  government('GOVERNMENT', 'Government & Regulated Edition');

  final String code;
  final String label;
  const EnterpriseEditionTier(this.code, this.label);
}

class EnterpriseEditionCatalog {
  static const Map<EnterpriseEditionTier, Set<EnterpriseCapability>>
  _activeCapabilitiesByTier = {
    EnterpriseEditionTier.starter: {
      EnterpriseCapability.securityUsers,
      EnterpriseCapability.rbacRoles,
      EnterpriseCapability.notifications,
    },
    EnterpriseEditionTier.professional: {
      EnterpriseCapability.securityUsers,
      EnterpriseCapability.rbacRoles,
      EnterpriseCapability.notifications,
      EnterpriseCapability.accounting,
      EnterpriseCapability.procurement,
      EnterpriseCapability.hr,
      EnterpriseCapability.crm,
    },
    EnterpriseEditionTier.enterprise: {
      EnterpriseCapability.securityUsers,
      EnterpriseCapability.rbacRoles,
      EnterpriseCapability.notifications,
      EnterpriseCapability.accounting,
      EnterpriseCapability.procurement,
      EnterpriseCapability.hr,
      EnterpriseCapability.crm,
      EnterpriseCapability.documents,
      EnterpriseCapability.assets,
      EnterpriseCapability.apiHub,
    },
    EnterpriseEditionTier.government: {
      EnterpriseCapability.securityUsers,
      EnterpriseCapability.rbacRoles,
      EnterpriseCapability.notifications,
      EnterpriseCapability.accounting,
      EnterpriseCapability.procurement,
      EnterpriseCapability.hr,
      EnterpriseCapability.crm,
      EnterpriseCapability.documents,
      EnterpriseCapability.assets,
      EnterpriseCapability.apiHub,
      EnterpriseCapability.retentionLegalHold,
      EnterpriseCapability.disasterRecovery,
    },
  };

  static final Map<String, EnterpriseEditionTier> _tenantEditions =
      <String, EnterpriseEditionTier>{};

  static EnterpriseEditionTier editionForBusiness(String businessId) =>
      _tenantEditions[businessId.trim()] ?? EnterpriseEditionTier.enterprise;

  static void setEditionForBusiness(
    String businessId,
    EnterpriseEditionTier tier,
  ) {
    _tenantEditions[businessId.trim()] = tier;
  }

  static bool isCapabilityEnabled(
    String businessId,
    EnterpriseCapability capability,
  ) {
    final tier = editionForBusiness(businessId);
    final allowed =
        _activeCapabilitiesByTier[tier] ?? const <EnterpriseCapability>{};
    return allowed.contains(capability);
  }

  static bool isDomainCodeEnabled(String businessId, String domainCode) {
    final cap = EnterpriseCapability.fromDomainCode(domainCode);
    if (cap == null) return false;
    return isCapabilityEnabled(businessId, cap);
  }

  static int enabledCapabilityCount(String businessId) {
    final tier = editionForBusiness(businessId);
    return (_activeCapabilitiesByTier[tier] ?? const <EnterpriseCapability>{})
        .length;
  }

  static void resetForTesting() => _tenantEditions.clear();
}
