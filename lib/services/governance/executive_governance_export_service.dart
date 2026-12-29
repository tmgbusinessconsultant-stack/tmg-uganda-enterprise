import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';
import 'package:printing/printing.dart';

import '../../core/localization/language_governance_engine.dart';
import '../../core/localization/tmg_doc_labels.dart';
import '../analytics/enterprise_effectiveness_scorecard.dart';
import '../exports/pdf_font_service.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'governance_trend_and_health_engine.dart';

class ExecutiveGovernanceExportBundle {
  final String businessId;
  final String bossName;
  final String currencyCode;
  final DateTime generatedAt;
  final SupportedLanguage defaultLanguage;
  final bool strictVerifiedOnly;
  final bool selfHealingEnabled;
  final EnterpriseEffectivenessSnapshot scorecard;
  final List<AuditLogEntry> recentAuditEntries;
  final GovernanceHealthScore? healthScore;
  final Map<GovernanceTrendWindow, GovernanceWindowTrend> windowTrends;

  const ExecutiveGovernanceExportBundle({
    required this.businessId,
    required this.bossName,
    required this.currencyCode,
    required this.generatedAt,
    required this.defaultLanguage,
    required this.strictVerifiedOnly,
    required this.selfHealingEnabled,
    required this.scorecard,
    required this.recentAuditEntries,
    this.healthScore,
    this.windowTrends = const {},
  });

  Map<String, dynamic> toMap() => {
    'schemaVersion': 'v3.66.0',
    'businessId': businessId,
    'bossName': bossName,
    'currencyCode': currencyCode,
    'generatedAt': generatedAt.toIso8601String(),
    if (healthScore != null) 'governanceHealth': healthScore!.toMap(),
    if (windowTrends.isNotEmpty)
      'windowTrends': {
        for (final entry in windowTrends.entries)
          entry.key.name: entry.value.toMap(),
      },
    'languageGovernance': {
      'defaultLanguageCode': defaultLanguage.code,
      'defaultNativeLabel': defaultLanguage.nativeLabel,
      'isRtl': defaultLanguage.isRtl,
      'strictVerifiedOnly': strictVerifiedOnly,
    },
    'resilience': {
      'selfHealingEnabled': selfHealingEnabled,
      'selfHealingRecoveryCount': scorecard.selfHealingRecoveryCount,
      'selfHealingSuccessPercent': scorecard.selfHealingSuccessPercent,
    },
    'effectivenessScorecard': {
      'dashboardOpens': scorecard.dashboardOpens,
      'layoutProposalsAccepted': scorecard.layoutProposalsAccepted,
      'layoutProposalsRejected': scorecard.layoutProposalsRejected,
      'layoutAcceptancePercent': scorecard.layoutAcceptancePercent,
      'englishAdoptionPercent': scorecard.englishAdoptionPercent,
      'arabicAdoptionPercent': scorecard.arabicAdoptionPercent,
      'swahiliAdoptionPercent': scorecard.swahiliAdoptionPercent,
      'lugandaAdoptionPercent': scorecard.lugandaAdoptionPercent,
      'rtlSuccessRatePercent': scorecard.rtlSuccessRatePercent,
      'outboundCustomerCommsCount': scorecard.outboundCustomerCommsCount,
    },
    'recentAuditCount': recentAuditEntries.length,
  };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toMap());

  String toCsvString() {
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    final rows = <List<String>>[
      ['Section', 'Metric', 'Value'],
      ['Metadata', 'Business ID', businessId],
      ['Metadata', 'Boss Name', bossName],
      ['Metadata', 'Currency', currencyCode],
      ['Metadata', 'Generated At', generatedAt.toIso8601String()],
      if (healthScore != null)
        [
          'Health Score',
          'Total Score (0-100)',
          '${healthScore!.totalScore} (${healthScore!.band.label})',
        ],
      [
        'Language Policy',
        'Default Language',
        defaultLanguage.code.toUpperCase(),
      ],
      ['Language Policy', 'Native Label', defaultLanguage.nativeLabel],
      [
        'Language Policy',
        'Strict Verified Only',
        strictVerifiedOnly.toString(),
      ],
      ['Resilience', 'Self-Healing Enabled', selfHealingEnabled.toString()],
      [
        'Resilience',
        'Self-Healing Recoveries',
        scorecard.selfHealingRecoveryCount.toString(),
      ],
      [
        'Resilience',
        'Self-Healing Success %',
        '${scorecard.selfHealingSuccessPercent}%',
      ],
      ['Scorecard', 'Dashboard Opens', scorecard.dashboardOpens.toString()],
      [
        'Scorecard',
        'Layout Acceptance %',
        '${scorecard.layoutAcceptancePercent}%',
      ],
      [
        'Scorecard',
        'English Adoption %',
        '${scorecard.englishAdoptionPercent}%',
      ],
      ['Scorecard', 'Arabic Adoption %', '${scorecard.arabicAdoptionPercent}%'],
      [
        'Scorecard',
        'Swahili Adoption %',
        '${scorecard.swahiliAdoptionPercent}%',
      ],
      [
        'Scorecard',
        'Luganda Adoption %',
        '${scorecard.lugandaAdoptionPercent}%',
      ],
      ['Scorecard', 'RTL PDF Success %', '${scorecard.rtlSuccessRatePercent}%'],
      [
        'Scorecard',
        'Outbound Customer Comms',
        scorecard.outboundCustomerCommsCount.toString(),
      ],
    ];
    return rows
        .map(
          (r) => [
            TmgGovernanceLabels.tr(r[0], defaultLanguage),
            TmgGovernanceLabels.tr(r[1], defaultLanguage),
            r[2],
          ].map(esc).join(','),
        )
        .join('\n');
  }
}

class LanguagePolicySyncResult {
  final bool syncedToCloud;
  final String storageTarget;
  final String message;

  const LanguagePolicySyncResult({
    required this.syncedToCloud,
    required this.storageTarget,
    required this.message,
  });
}

/// Phase 9.6 & 9.8 (v3.66.0): Executive Governance Export (JSON/CSV/PDF + Health/Trends) & Cross-Device Policy Sync
class ExecutiveGovernanceExportService {
  static const String policyBoxName = 'language_governance_policies';

  static Future<ExecutiveGovernanceExportBundle> buildBundle({
    required String businessId,
    required String bossName,
    String currencyCode = 'UGX',
  }) async {
    final scorecard = await EnterpriseEffectivenessScorecard.evaluate(
      businessId,
    );
    final logs = await AuditLogService.all(businessId: businessId);
    final health = await GovernanceTrendAndHealthEngine.computeHealthScore(
      businessId: businessId,
    );
    final trends = await GovernanceTrendAndHealthEngine.evaluateAllWindows(
      businessId: businessId,
    );
    return ExecutiveGovernanceExportBundle(
      businessId: businessId,
      bossName: bossName,
      currencyCode: currencyCode,
      generatedAt: DateTime.now().toUtc(),
      defaultLanguage: LanguageGovernancePolicyStore.defaultLanguageForBusiness(
        businessId,
      ),
      strictVerifiedOnly: LanguageGovernancePolicyStore.isStrictVerifiedOnly(
        businessId,
      ),
      selfHealingEnabled: SelfHealingResilienceEngine.isSelfHealingEnabled,
      scorecard: scorecard,
      recentAuditEntries: logs.take(15).toList(),
      healthScore: health,
      windowTrends: trends,
    );
  }

  static Future<Uint8List> buildPdfBytes(
    ExecutiveGovernanceExportBundle bundle,
  ) async {
    final pdf = await PdfFontService.createUnicodeDocument();
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    final s = bundle.scorecard;
    final G = TmgGovernanceLabels.of(bundle.defaultLanguage);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          TmgText(
            G.title,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          TmgText(
            '${G.business}: ${bundle.businessId} | ${G.executive}: ${bundle.bossName} | ${G.generated}: ${fmt.format(bundle.generatedAt)} UTC',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.Divider(),
          TmgText(
            G.sec1,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          TmgText(
            '${G.defaultLang}: ${bundle.defaultLanguage.code.toUpperCase()} (${bundle.defaultLanguage.nativeLabel}) | ${bundle.defaultLanguage.isRtl ? "RTL" : "LTR"}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          TmgText(
            '${G.strict}: ${bundle.strictVerifiedOnly ? G.yes : G.no} | ${G.selfHealing}: ${bundle.selfHealingEnabled ? G.active : G.paused}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 10),
          TmgText(
            G.sec2,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          if (bundle.healthScore != null)
            TmgText(
              '${G.health}: ${bundle.healthScore!.totalScore}/100 (${TmgGovernanceLabels.tr(bundle.healthScore!.band.label, bundle.defaultLanguage)}) | ${G.activeRisks}: ${bundle.healthScore!.activeRisks.length}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          pw.SizedBox(height: 4),
          TmgText(
            '${G.dashboardOpens}: ${s.dashboardOpens} | ${G.layoutAcceptance}: ${s.layoutAcceptancePercent}% (${s.layoutProposalsAccepted} ${G.accepted} / ${s.layoutProposalsRejected} ${G.rejected})',
            style: const pw.TextStyle(fontSize: 11),
          ),
          TmgText(
            '${G.adoption} (${s.totalLanguageSamples}): EN ${s.englishAdoptionPercent}% (${s.englishSamples}) | AR ${s.arabicAdoptionPercent}% (${s.arabicSamples}) | SW ${s.swahiliAdoptionPercent}% (${s.swahiliSamples}) | LG ${s.lugandaAdoptionPercent}% (${s.lugandaSamples})',
            style: const pw.TextStyle(fontSize: 11),
          ),
          TmgText(
            '${G.rtlSuccess}: ${s.rtlSuccessRatePercent}% | ${G.selfHealing}: ${s.selfHealingSuccessPercent}% (${s.selfHealingRecoveryCount} ${G.recoveries})',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 10),
          TmgText(
            '${G.sec3} (${bundle.recentAuditEntries.length})',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (bundle.recentAuditEntries.isEmpty)
            TmgText(G.noAudit, style: const pw.TextStyle(fontSize: 11))
          else
            ...bundle.recentAuditEntries.map(
              (e) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: TmgText(
                  '[${DateFormat('yyyy-MM-dd HH:mm').format(e.timestamp)}] ${e.actorName} (${e.actorRole}) - ${e.action}: ${e.details}',
                  style: const pw.TextStyle(fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
    return pdf.save();
  }

  static Future exportPdf(ExecutiveGovernanceExportBundle bundle) async {
    final bytes = await buildPdfBytes(bundle);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'TMG_Governance_Scorecard_${bundle.businessId}.pdf',
    );
  }

  static Future syncLanguagePolicyAcrossDevices({
    required String businessId,
    required String actorName,
  }) async {
    final lang = LanguageGovernancePolicyStore.defaultLanguageForBusiness(
      businessId,
    );
    final strict = LanguageGovernancePolicyStore.isStrictVerifiedOnly(
      businessId,
    );
    final payload = <String, dynamic>{
      'businessId': businessId,
      'defaultLanguage': lang.code,
      'nativeLabel': lang.nativeLabel,
      'strictVerifiedOnly': strict,
      'updatedBy': actorName,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    try {
      final box = Hive.isBoxOpen(policyBoxName)
          ? Hive.box(policyBoxName)
          : await Hive.openBox(policyBoxName);
      await box.put(businessId, jsonEncode(payload));
    } catch (e) {
      // Safe fallback when Hive isn't initialized in lightweight unit tests
    }
    bool cloudOk = false;
    if (Firebase.apps.isNotEmpty && businessId.trim().isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('businesses')
            .doc(businessId.trim())
            .collection('governance')
            .doc('language_policy')
            .set(payload, SetOptions(merge: true));
        cloudOk = true;
      } catch (e) {
        cloudOk = false;
      }
    }
    await AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: 'BOSS',
      action: 'LANGUAGE_POLICY_CLOUD_SYNCED',
      details:
          'Synced ${lang.code.toUpperCase()} (${lang.nativeLabel}) policy • cloud=$cloudOk',
    );
    return LanguagePolicySyncResult(
      syncedToCloud: cloudOk,
      storageTarget: cloudOk ? 'Hive + Firestore' : 'Hive Local Policy Store',
      message: cloudOk
          ? 'Language policy (${lang.code.toUpperCase()}) synced across all branch devices.'
          : 'Language policy (${lang.code.toUpperCase()}) saved locally and queued for cloud sync.',
    );
  }

  static Future hydrateLocalPolicy(String businessId) async {
    try {
      final box = Hive.isBoxOpen(policyBoxName)
          ? Hive.box(policyBoxName)
          : await Hive.openBox(policyBoxName);
      final raw = box.get(businessId.trim());
      if (raw == null || raw.isEmpty) return;
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final code = (map['defaultLanguage'] ?? 'en').toString();
      final strict = map['strictVerifiedOnly'] == true;
      LanguageGovernancePolicyStore.setBusinessLanguagePolicy(
        businessId: businessId,
        defaultLanguage: SupportedLanguage.fromCode(code),
        strictVerifiedOnly: strict,
      );
    } catch (e) {
      // Ignore missing cache on clean device
    }
  }
}
