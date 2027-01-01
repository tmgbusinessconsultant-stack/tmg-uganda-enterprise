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
import 'enterprise_blueprint_and_editions.dart';
import 'enterprise_tenant_health_and_routing.dart';

enum ValidationEvidenceBasis {
  estimatedBaseline(
    'ESTIMATED_BASELINE',
    'Estimated (Pre-Production Baseline)',
  ),
  productionProven(
    'PRODUCTION_PROVEN',
    'Production Proven (Live Customer Telemetry)',
  );

  final String code;
  final String label;
  const ValidationEvidenceBasis(this.code, this.label);
}

class ModuleAdoptionMetric {
  final EnterpriseCapability capability;
  final String moduleName;
  final bool isOwnedInEdition;
  final int usagePercent; // 0-100
  final bool needsTraining;

  const ModuleAdoptionMetric({
    required this.capability,
    required this.moduleName,
    required this.isOwnedInEdition,
    required this.usagePercent,
    required this.needsTraining,
  });
}

class TimeToFirstValueRecord {
  final String businessId;
  final DateTime tenantCreatedUtc;
  DateTime? firstEmployeeUtc;
  DateTime? firstDocumentSignedUtc;
  DateTime? firstTransactionUtc;
  DateTime? firstDashboardViewedUtc;

  TimeToFirstValueRecord({
    required this.businessId,
    required this.tenantCreatedUtc,
    this.firstEmployeeUtc,
    this.firstDocumentSignedUtc,
    this.firstTransactionUtc,
    this.firstDashboardViewedUtc,
  });

  int get elapsedMinutesToFirstValue {
    final milestones = <DateTime>[
      ?firstEmployeeUtc,
      ?firstDocumentSignedUtc,
      ?firstTransactionUtc,
      ?firstDashboardViewedUtc,
    ];
    if (milestones.isEmpty) return 0;
    milestones.sort();
    final latest = milestones.last;
    final mins = latest.difference(tenantCreatedUtc).inMinutes;
    return mins < 1 ? 1 : mins;
  }

  int get completedMilestonesCount {
    int c = 0;
    if (firstEmployeeUtc != null) c++;
    if (firstDocumentSignedUtc != null) c++;
    if (firstTransactionUtc != null) c++;
    if (firstDashboardViewedUtc != null) c++;
    return c;
  }
}

class IndustryValidationReport {
  final String businessId;
  final String businessName;
  final String industryCode;
  final String industryDisplayName;
  final int branchCount;
  final int tenantHealthPercent;
  final int overallAdoptionPercent;
  final int industrySuccessScorePercent;
  final int timeToFirstValueMinutes;
  final double customerSatisfactionOutOfTen;
  final ValidationEvidenceBasis validationBasis;
  final List<ModuleAdoptionMetric> moduleHeatmap;
  final List<String> trainingRecommendations;

  const IndustryValidationReport({
    required this.businessId,
    required this.businessName,
    required this.industryCode,
    required this.industryDisplayName,
    required this.branchCount,
    required this.tenantHealthPercent,
    required this.overallAdoptionPercent,
    required this.industrySuccessScorePercent,
    required this.timeToFirstValueMinutes,
    required this.customerSatisfactionOutOfTen,
    this.validationBasis = ValidationEvidenceBasis.estimatedBaseline,
    required this.moduleHeatmap,
    required this.trainingRecommendations,
  });

  String toProofSummaryText() {
    return '''
TMG ENTERPRISE — INDUSTRY VALIDATION PROOF REPORT
Organization: $businessName ($industryDisplayName)
Branches: $branchCount | Tenant Health: $tenantHealthPercent% | User Adoption: $overallAdoptionPercent%
Industry Success Score: $industrySuccessScorePercent% | Time-To-First-Value: ${timeToFirstValueMinutes}m | CSAT: $customerSatisfactionOutOfTen/10 | Basis: ${validationBasis.code}
'''
        .trim();
  }
}

/// v4.6.0: Customer Success, Feature Adoption Heatmap, Time-to-First-Value & Industry Validation Engine
class CustomerSuccessAdoptionEngine {
  static final Map<String, TimeToFirstValueRecord> _ttfv =
      <String, TimeToFirstValueRecord>{};
  static final Map<String, double> _csatScores = <String, double>{};

  static TimeToFirstValueRecord recordTenantCreated(
    String businessId, {
    DateTime? createdAtUtc,
  }) {
    final clean = businessId.trim();
    return _ttfv.putIfAbsent(
      clean,
      () => TimeToFirstValueRecord(
        businessId: clean,
        tenantCreatedUtc: (createdAtUtc ?? DateTime.now()).toUtc(),
      ),
    );
  }

  static void recordMilestone(
    String businessId, {
    DateTime? employeeAtUtc,
    DateTime? documentSignedAtUtc,
    DateTime? transactionAtUtc,
    DateTime? dashboardViewedAtUtc,
  }) {
    final rec = recordTenantCreated(businessId);
    if (employeeAtUtc != null) rec.firstEmployeeUtc ??= employeeAtUtc.toUtc();
    if (documentSignedAtUtc != null) {
      rec.firstDocumentSignedUtc ??= documentSignedAtUtc.toUtc();
    }
    if (transactionAtUtc != null) {
      rec.firstTransactionUtc ??= transactionAtUtc.toUtc();
    }
    if (dashboardViewedAtUtc != null) {
      rec.firstDashboardViewedUtc ??= dashboardViewedAtUtc.toUtc();
    }
  }

  static void recordCsatScore(String businessId, double scoreOutOfTen) {
    _csatScores[businessId.trim()] = double.parse(
      scoreOutOfTen.clamp(1.0, 10.0).toStringAsFixed(1),
    );
  }

  static List<ModuleAdoptionMetric> evaluateModuleHeatmap(String businessId) {
    final clean = businessId.trim();

    int scoreFromCount(int count, int fullTarget) {
      if (count <= 0) return 0;
      return ((count / fullTarget) * 100).round().clamp(15, 100);
    }

    final glCount = EnterpriseAccountingEngine.entriesForBusiness(clean).length;
    final hrCount =
        EnterpriseHrWorkforceEngine.attendanceFor(clean).length +
        EnterpriseHrWorkforceEngine.recordsFor(clean).length;
    final docs = EnterpriseDocumentCenterService.documentsForBusiness(clean);
    final signedDocs = EnterpriseDocumentCenterService.summarizeBusiness(clean)
        .signedCount;
    final docScore = signedDocs > 0 ? 100 : (docs.isNotEmpty ? 45 : 0);
    final grnCount = EnterpriseProcurementIntelligenceService.grnsForBusiness(
      clean,
    ).length;
    final crmCount = EnterpriseCrmPipelineEngine.dealsForBusiness(clean).length;
    final assetCount = EnterpriseAssetLifecycleEngine.assetsForBusiness(clean)
        .length;
    final wfCount =
        EnterpriseTaskApprovalEngine.tasksForBusiness(clean).length +
        EnterpriseWorkflowAutomationEngine.executionsFor(clean).length;
    final drCount = EnterpriseDisasterRecoveryEngine.drillsFor(clean).length;

    final rawSpecs = <(EnterpriseCapability, String, int)>[
      (
        EnterpriseCapability.accounting,
        'Accounting & Statements',
        scoreFromCount(glCount, 2),
      ),
      (
        EnterpriseCapability.hr,
        'HR & Field Workforce',
        scoreFromCount(hrCount, 2),
      ),
      (EnterpriseCapability.documents, 'Document Center & E-Sign', docScore),
      (
        EnterpriseCapability.procurement,
        'Procurement & GRN',
        scoreFromCount(grnCount, 2),
      ),
      (
        EnterpriseCapability.crm,
        'CRM & Sales Pipeline',
        scoreFromCount(crmCount, 2),
      ),
      (
        EnterpriseCapability.assets,
        'Fixed Asset Register',
        scoreFromCount(assetCount, 2),
      ),
      (
        EnterpriseCapability.notifications,
        'Workflows & SLA Tasks',
        scoreFromCount(wfCount, 2),
      ),
      (
        EnterpriseCapability.disasterRecovery,
        'Disaster Recovery Drills',
        scoreFromCount(drCount, 1),
      ),
    ];

    return rawSpecs.map((spec) {
      final owned = EnterpriseEditionCatalog.isCapabilityEnabled(
        clean,
        spec.$1,
      );
      final usage = spec.$3;
      return ModuleAdoptionMetric(
        capability: spec.$1,
        moduleName: spec.$2,
        isOwnedInEdition: owned,
        usagePercent: usage,
        needsTraining: owned && usage < 40,
      );
    }).toList();
  }

  static IndustryValidationReport generateValidationReport({
    required String businessId,
    required String businessName,
    required String industryCode,
    int branchCount = 1,
  }) {
    final clean = businessId.trim();
    final bp =
        IndustryBlueprintRegistry.byCode(industryCode) ??
        IndustryBlueprintRegistry.blueprints.first;
    final health = EnterpriseTenantHealthEngine.evaluate(clean);
    final readiness = IndustryReadinessScoreEngine.evaluateSector(
      businessId: clean,
      industryCode: bp.industryCode,
    );
    final heatmap = evaluateModuleHeatmap(clean);

    final ownedModules = heatmap.where((m) => m.isOwnedInEdition).toList();
    final avgAdoption = ownedModules.isEmpty
        ? 0
        : (ownedModules.fold<int>(0, (s, m) => s + m.usagePercent) /
                  ownedModules.length)
              .round();

    final industrySuccess =
        ((health.overallHealthPercent * 0.45) +
                (avgAdoption * 0.35) +
                (readiness.overallScorePercent * 0.20))
            .round()
            .clamp(0, 100);

    final training = ownedModules
        .where((m) => m.needsTraining)
        .map(
          (m) =>
              'Training Required: ${m.moduleName} (${m.usagePercent}% usage)',
        )
        .toList();

    final ttfv = recordTenantCreated(clean);
    final csat = _csatScores[clean] ?? (industrySuccess >= 85 ? 9.4 : 7.5);
    final glTxCount = EnterpriseAccountingEngine.entriesForBusiness(clean)
        .length;
    final attCount = EnterpriseHrWorkforceEngine.attendanceFor(clean).length;
    final signedCount = EnterpriseDocumentCenterService.summarizeBusiness(clean)
        .signedCount;
    final basis = (glTxCount >= 10 && attCount >= 5 && signedCount >= 1)
        ? ValidationEvidenceBasis.productionProven
        : ValidationEvidenceBasis.estimatedBaseline;

    return IndustryValidationReport(
      businessId: clean,
      businessName: businessName,
      industryCode: bp.industryCode,
      industryDisplayName: bp.displayName,
      branchCount: branchCount <= 0 ? 1 : branchCount,
      tenantHealthPercent: health.overallHealthPercent,
      overallAdoptionPercent: avgAdoption,
      industrySuccessScorePercent: industrySuccess,
      timeToFirstValueMinutes: ttfv.elapsedMinutesToFirstValue,
      customerSatisfactionOutOfTen: csat,
      validationBasis: basis,
      moduleHeatmap: heatmap,
      trainingRecommendations: training,
    );
  }

  /// Automatically creates Customer Success intervention tasks when adoption or health drops below threshold.
  static Future<int> triggerCustomerSuccessInterventions({
    required String businessId,
    required String businessName,
    required String industryCode,
  }) async {
    final report = generateValidationReport(
      businessId: businessId,
      businessName: businessName,
      industryCode: industryCode,
    );
    int created = 0;
    if (report.tenantHealthPercent < 60) {
      await EnterpriseTaskApprovalEngine.assignTask(
        businessId: businessId,
        title:
            'CS Intervention: Low Tenant Health (${report.tenantHealthPercent}%) on $businessName',
        assigneeName: 'Customer Success Lead',
        assigneeRole: 'SUPERVISOR',
        priority: 'HIGH',
        dueAtUtc: DateTime.now().toUtc().add(const Duration(days: 1)),
        assignedBy: 'CustomerSuccessEngine',
        actor: EnterpriseGovernanceActor.systemAutomation(
          businessId: businessId,
          workflowId: 'customer_success_interventions',
          initiatingActorName: 'CustomerSuccessEngine',
        ),
      );
      created++;
    }
    for (final rec in report.trainingRecommendations.take(2)) {
      await EnterpriseTaskApprovalEngine.assignTask(
        businessId: businessId,
        title: 'CS Onboarding Workshop: $rec',
        assigneeName: 'Customer Success Specialist',
        assigneeRole: 'SUPERVISOR',
        priority: 'MEDIUM',
        dueAtUtc: DateTime.now().toUtc().add(const Duration(days: 2)),
        assignedBy: 'CustomerSuccessEngine',
        actor: EnterpriseGovernanceActor.systemAutomation(
          businessId: businessId,
          workflowId: 'customer_success_interventions',
          initiatingActorName: 'CustomerSuccessEngine',
        ),
      );
      created++;
    }
    if (created > 0) {
      await AuditLogService.record(
        businessId: businessId,
        actorName: 'CustomerSuccessEngine',
        actorRole: 'SYSTEM',
        action: 'CS_INTERVENTION_TASKS_CREATED',
        details:
            'Generated $created Customer Success task(s) for $businessName',
      );
    }
    return created;
  }

  static void resetForTesting() {
    _ttfv.clear();
    _csatScores.clear();
  }
}
