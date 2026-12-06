import '../../core/localization/language_governance_engine.dart';
import '../customers/customer_service_hub_engine.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'dashboard_intelligence_engine.dart';

/// Live Adoption & Effectiveness Telemetry Store (Tracks EN, AR, SW, LG individually + AI Drafts + RTL PDF)
class AdoptionTelemetryStore {
  static int _aiDraftsGenerated = 0;
  static int _aiDraftsEdited = 0;
  static int _aiDraftsSent = 0;
  static int _englishUses = 0;
  static int _arabicUses = 0;
  static int _swahiliUses = 0;
  static int _lugandaUses = 0;
  static int _languageOverrides = 0;
  static int _rtlPdfAttempted = 0;
  static int _rtlPdfSucceeded = 0;
  static void resetForTesting() {
    _aiDraftsGenerated = 0;
    _aiDraftsEdited = 0;
    _aiDraftsSent = 0;
    _englishUses = 0;
    _arabicUses = 0;
    _swahiliUses = 0;
    _lugandaUses = 0;
    _languageOverrides = 0;
    _rtlPdfAttempted = 0;
    _rtlPdfSucceeded = 0;
  }

  static void recordAiDraftGenerated() => _aiDraftsGenerated++;
  static void recordAiDraftEdited() => _aiDraftsEdited++;
  static void recordAiDraftSent() => _aiDraftsSent++;
  static void recordLanguageUsage({
    required SupportedLanguage language,
    bool wasManualOverride = false,
  }) {
    switch (language) {
      case SupportedLanguage.arabic:
        _arabicUses++;
      case SupportedLanguage.swahili:
        _swahiliUses++;
      case SupportedLanguage.luganda:
        _lugandaUses++;
      case SupportedLanguage.english:
        _englishUses++;
    }
    if (wasManualOverride) {
      _languageOverrides++;
    }
  }

  static void recordRtlPdfRender({required bool succeeded}) {
    _rtlPdfAttempted++;
    if (succeeded) {
      _rtlPdfSucceeded++;
    }
  }

  static int get aiDraftsGenerated => _aiDraftsGenerated;
  static int get aiDraftsEdited => _aiDraftsEdited;
  static int get aiDraftsSent => _aiDraftsSent;
  static int get englishUses => _englishUses;
  static int get arabicUses => _arabicUses;
  static int get swahiliUses => _swahiliUses;
  static int get lugandaUses => _lugandaUses;
  static int get languageOverrides => _languageOverrides;
  static int get rtlPdfAttempted => _rtlPdfAttempted;
  static int get rtlPdfSucceeded => _rtlPdfSucceeded;
}

class EnterpriseEffectivenessSnapshot {
  final String businessId;
  final int layoutProposalsAccepted;
  final int layoutProposalsRejected;
  final double layoutAcceptancePercent;
  final double layoutRejectionPercent;
  final double aiDraftAcceptancePercent;
  final double aiDraftEditPercent;
  final double englishAdoptionPercent;
  final double arabicAdoptionPercent;
  final double swahiliAdoptionPercent;
  final double lugandaAdoptionPercent;
  final double rtlSuccessRatePercent;
  final int outboundCustomerCommsCount;
  final int selfHealingRecoveryCount;
  final double selfHealingSuccessPercent;
  final int dashboardOpens;
  final int englishSamples;
  final int arabicSamples;
  final int swahiliSamples;
  final int lugandaSamples;
  final int totalLanguageSamples;
  final int rtlPdfSamples;
  const EnterpriseEffectivenessSnapshot({
    required this.businessId,
    required this.layoutProposalsAccepted,
    required this.layoutProposalsRejected,
    required this.layoutAcceptancePercent,
    required this.layoutRejectionPercent,
    required this.aiDraftAcceptancePercent,
    required this.aiDraftEditPercent,
    required this.englishAdoptionPercent,
    required this.arabicAdoptionPercent,
    required this.swahiliAdoptionPercent,
    required this.lugandaAdoptionPercent,
    required this.rtlSuccessRatePercent,
    required this.outboundCustomerCommsCount,
    required this.selfHealingRecoveryCount,
    required this.selfHealingSuccessPercent,
    this.dashboardOpens = 0,
    this.englishSamples = 0,
    this.arabicSamples = 0,
    this.swahiliSamples = 0,
    this.lugandaSamples = 0,
    this.totalLanguageSamples = 0,
    this.rtlPdfSamples = 0,
  });
}

/// Track B: Single Source of Truth for Enterprise Governance, 4-Language Adoption & Self-Healing Effectiveness
class EnterpriseEffectivenessScorecard {
  static Future evaluate(String businessId) async {
    final logs = await AuditLogService.all(businessId: businessId);
    final accepted = logs
        .where((e) => e.action == 'LAYOUT_PROPOSAL_ACCEPTED')
        .length;
    final rejected = logs
        .where((e) => e.action == 'LAYOUT_PROPOSAL_REJECTED')
        .length;
    final totalLayoutDecisions = accepted + rejected;
    final layoutAccPct = totalLayoutDecisions == 0
        ? 0.0
        : double.parse(
            ((accepted / totalLayoutDecisions) * 100.0).toStringAsFixed(1),
          );
    final layoutRejPct = totalLayoutDecisions == 0
        ? 0.0
        : double.parse(
            ((rejected / totalLayoutDecisions) * 100.0).toStringAsFixed(1),
          );
    final draftsGen = AdoptionTelemetryStore.aiDraftsGenerated;
    final draftsSent = AdoptionTelemetryStore.aiDraftsSent;
    final draftsEdited = AdoptionTelemetryStore.aiDraftsEdited;
    final aiAccPct = draftsGen == 0
        ? 0.0
        : double.parse(((draftsSent / draftsGen) * 100.0).toStringAsFixed(1));
    final aiEditPct = draftsGen == 0
        ? 0.0
        : double.parse(((draftsEdited / draftsGen) * 100.0).toStringAsFixed(1));
    final totalLang =
        AdoptionTelemetryStore.englishUses +
        AdoptionTelemetryStore.arabicUses +
        AdoptionTelemetryStore.swahiliUses +
        AdoptionTelemetryStore.lugandaUses;
    final enPct = totalLang == 0
        ? 100.0
        : double.parse(
            ((AdoptionTelemetryStore.englishUses / totalLang) * 100.0)
                .toStringAsFixed(1),
          );
    final arPct = totalLang == 0
        ? 0.0
        : double.parse(
            ((AdoptionTelemetryStore.arabicUses / totalLang) * 100.0)
                .toStringAsFixed(1),
          );
    final swPct = totalLang == 0
        ? 0.0
        : double.parse(
            ((AdoptionTelemetryStore.swahiliUses / totalLang) * 100.0)
                .toStringAsFixed(1),
          );
    final lgPct = totalLang == 0
        ? 0.0
        : double.parse(
            ((AdoptionTelemetryStore.lugandaUses / totalLang) * 100.0)
                .toStringAsFixed(1),
          );
    final rtlPct = AdoptionTelemetryStore.rtlPdfAttempted == 0
        ? 100.0
        : double.parse(
            ((AdoptionTelemetryStore.rtlPdfSucceeded /
                        AdoptionTelemetryStore.rtlPdfAttempted) *
                    100.0)
                .toStringAsFixed(1),
          );
    final commsCount = CustomerDeliveryIntelligenceEngine.ledgerForBusiness(
      businessId,
    ).length;
    final healCount = SelfHealingResilienceEngine.history
        .where(
          (r) =>
              r.businessId == businessId && r.succeeded && r.attemptNumber > 0,
        )
        .length;
    final healPct = SelfHealingResilienceEngine.overallSuccessPercent(
      businessId,
    );
    final openCount = DashboardTelemetryEngine.eventsFor(
      businessId: businessId,
      actorRole: 'BOSS',
    ).where((e) => e.type == DashboardEventType.dashboardOpen).length;
    return EnterpriseEffectivenessSnapshot(
      businessId: businessId,
      layoutProposalsAccepted: accepted,
      layoutProposalsRejected: rejected,
      layoutAcceptancePercent: layoutAccPct,
      layoutRejectionPercent: layoutRejPct,
      aiDraftAcceptancePercent: aiAccPct,
      aiDraftEditPercent: aiEditPct,
      englishAdoptionPercent: enPct,
      arabicAdoptionPercent: arPct,
      swahiliAdoptionPercent: swPct,
      lugandaAdoptionPercent: lgPct,
      rtlSuccessRatePercent: rtlPct,
      outboundCustomerCommsCount: commsCount,
      selfHealingRecoveryCount: healCount,
      selfHealingSuccessPercent: healPct,
      dashboardOpens: openCount,
      englishSamples: AdoptionTelemetryStore.englishUses,
      arabicSamples: AdoptionTelemetryStore.arabicUses,
      swahiliSamples: AdoptionTelemetryStore.swahiliUses,
      lugandaSamples: AdoptionTelemetryStore.lugandaUses,
      totalLanguageSamples: totalLang,
      rtlPdfSamples: AdoptionTelemetryStore.rtlPdfAttempted,
    );
  }
}
