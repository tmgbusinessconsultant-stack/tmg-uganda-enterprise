import '../../core/localization/language_governance_engine.dart';
import '../customers/customer_service_hub_engine.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'dashboard_intelligence_engine.dart';
class AdoptionTelemetryStore {
  static int _aiDraftsGenerated = 0; static int _aiDraftsEdited = 0; static int _aiDraftsSent = 0; static int _englishUses = 0; static int _arabicUses = 0; static int _languageOverrides = 0; static int _rtlPdfAttempted = 0; static int _rtlPdfSucceeded = 0;
  static void resetForTesting() { _aiDraftsGenerated = 0; _aiDraftsEdited = 0; _aiDraftsSent = 0; _englishUses = 0; _arabicUses = 0; _languageOverrides = 0; _rtlPdfAttempted = 0; _rtlPdfSucceeded = 0; }
  static void recordAiDraftGenerated() => _aiDraftsGenerated++; static void recordAiDraftEdited() => _aiDraftsEdited++; static void recordAiDraftSent() => _aiDraftsSent++;
  static void recordLanguageUsage({required SupportedLanguage language, bool wasManualOverride = false}) { if (language == SupportedLanguage.arabic) { _arabicUses++; } else { _englishUses++; } if (wasManualOverride) { _languageOverrides++; } }
  static void recordRtlPdfRender({required bool succeeded}) { _rtlPdfAttempted++; if (succeeded) { _rtlPdfSucceeded++; } }
  static int get aiDraftsGenerated => _aiDraftsGenerated; static int get aiDraftsEdited => _aiDraftsEdited; static int get aiDraftsSent => _aiDraftsSent; static int get englishUses => _englishUses; static int get arabicUses => _arabicUses; static int get languageOverrides => _languageOverrides; static int get rtlPdfAttempted => _rtlPdfAttempted; static int get rtlPdfSucceeded => _rtlPdfSucceeded;
}
class EnterpriseEffectivenessSnapshot {
  final String businessId; final int layoutProposalsAccepted; final int layoutProposalsRejected; final double layoutAcceptancePercent; final double layoutRejectionPercent; final double aiDraftAcceptancePercent; final double aiDraftEditPercent; final double englishAdoptionPercent; final double arabicAdoptionPercent; final double rtlSuccessRatePercent; final int outboundCustomerCommsCount; final int selfHealingRecoveryCount; final double selfHealingSuccessPercent; final int dashboardOpens;
  const EnterpriseEffectivenessSnapshot({required this.businessId, required this.layoutProposalsAccepted, required this.layoutProposalsRejected, required this.layoutAcceptancePercent, required this.layoutRejectionPercent, required this.aiDraftAcceptancePercent, required this.aiDraftEditPercent, required this.englishAdoptionPercent, required this.arabicAdoptionPercent, required this.rtlSuccessRatePercent, required this.outboundCustomerCommsCount, required this.selfHealingRecoveryCount, required this.selfHealingSuccessPercent, this.dashboardOpens = 0});
}
class EnterpriseEffectivenessScorecard {
  static Future<EnterpriseEffectivenessSnapshot> evaluate(String businessId) async {
    final logs = await AuditLogService.all(businessId: businessId);
    final accepted = logs.where((e) => e.action == 'LAYOUT_PROPOSAL_ACCEPTED').length;
    final rejected = logs.where((e) => e.action == 'LAYOUT_PROPOSAL_REJECTED').length;
    final totalLayoutDecisions = accepted + rejected;
    final layoutAccPct = totalLayoutDecisions == 0 ? 0.0 : double.parse(((accepted / totalLayoutDecisions) * 100.0).toStringAsFixed(1));
    final layoutRejPct = totalLayoutDecisions == 0 ? 0.0 : double.parse(((rejected / totalLayoutDecisions) * 100.0).toStringAsFixed(1));
    final draftsGen = AdoptionTelemetryStore.aiDraftsGenerated; final draftsSent = AdoptionTelemetryStore.aiDraftsSent; final draftsEdited = AdoptionTelemetryStore.aiDraftsEdited;
    final aiAccPct = draftsGen == 0 ? 0.0 : double.parse(((draftsSent / draftsGen) * 100.0).toStringAsFixed(1));
    final aiEditPct = draftsGen == 0 ? 0.0 : double.parse(((draftsEdited / draftsGen) * 100.0).toStringAsFixed(1));
    final totalLang = AdoptionTelemetryStore.englishUses + AdoptionTelemetryStore.arabicUses;
    final enPct = totalLang == 0 ? 100.0 : double.parse(((AdoptionTelemetryStore.englishUses / totalLang) * 100.0).toStringAsFixed(1));
    final arPct = totalLang == 0 ? 0.0 : double.parse(((AdoptionTelemetryStore.arabicUses / totalLang) * 100.0).toStringAsFixed(1));
    final rtlPct = AdoptionTelemetryStore.rtlPdfAttempted == 0 ? 100.0 : double.parse(((AdoptionTelemetryStore.rtlPdfSucceeded / AdoptionTelemetryStore.rtlPdfAttempted) * 100.0).toStringAsFixed(1));
    final commsCount = CustomerDeliveryIntelligenceEngine.ledgerForBusiness(businessId).length;
    final healCount = SelfHealingResilienceEngine.history.where((r) => r.businessId == businessId && r.succeeded && r.attemptNumber > 0).length;
    final healPct = SelfHealingResilienceEngine.overallSuccessPercent(businessId);
    final bossEvents = DashboardTelemetryEngine.eventsFor(businessId: businessId, actorRole: 'BOSS');
    final dashboardOpens = bossEvents.where((e) => e.type == DashboardEventType.dashboardOpen).length;
    final cardClicks = bossEvents.where((e) => e.type == DashboardEventType.cardClick).length;
    final effectiveComms = commsCount + cardClicks;
    return EnterpriseEffectivenessSnapshot(businessId: businessId, layoutProposalsAccepted: accepted, layoutProposalsRejected: rejected, layoutAcceptancePercent: layoutAccPct, layoutRejectionPercent: layoutRejPct, aiDraftAcceptancePercent: aiAccPct, aiDraftEditPercent: aiEditPct, englishAdoptionPercent: enPct, arabicAdoptionPercent: arPct, rtlSuccessRatePercent: rtlPct, outboundCustomerCommsCount: effectiveComms, selfHealingRecoveryCount: healCount, selfHealingSuccessPercent: healPct, dashboardOpens: dashboardOpens);
  }
}

