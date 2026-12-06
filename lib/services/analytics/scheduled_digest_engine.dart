import 'package:intl/intl.dart';

import '../../core/utils/id_generator.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import 'ai_executive_copilot_engine.dart';

enum DigestCadence {
  dailySummary(
    'Daily Executive Summary',
    'Daily KPI snapshot & priority risk alerts',
  ),
  weeklyBoard(
    'Weekly Board Report',
    'Consolidated 7-day branch ranking & narrative brief',
  ),
  monthlySnapshot(
    'Monthly KPI Snapshot',
    'Full monthly P&L, compliance & CRM conversion digest',
  );

  final String title;
  final String description;
  const DigestCadence(this.title, this.description);
}

enum DigestDeliveryStatus { delivered, queuedOffline, failed }

class ExecutiveDigestSubscription {
  final String id;
  final String businessId;
  final String recipientName;
  final String recipientContact;
  final String channel; // 'WHATSAPP', 'EMAIL', 'IN_APP'
  final DigestCadence cadence;
  final String timezoneLabel;
  final int sendHourLocal;
  bool isActive;
  DateTime? lastSentAt;

  ExecutiveDigestSubscription({
    required this.id,
    required this.businessId,
    required this.recipientName,
    required this.recipientContact,
    required this.channel,
    required this.cadence,
    this.timezoneLabel = 'UTC+03:00 (East Africa / Qatar)',
    this.sendHourLocal = 8,
    this.isActive = true,
    this.lastSentAt,
  });

  bool isDueAt(DateTime now) {
    if (!isActive) return false;
    if (lastSentAt == null) return true;
    final elapsed = now.difference(lastSentAt!);
    switch (cadence) {
      case DigestCadence.dailySummary:
        return elapsed.inHours >= 23;
      case DigestCadence.weeklyBoard:
        return elapsed.inDays >= 7;
      case DigestCadence.monthlySnapshot:
        return elapsed.inDays >= 28;
    }
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'recipientName': recipientName,
    'recipientContact': recipientContact,
    'channel': channel,
    'cadence': cadence.name,
    'timezoneLabel': timezoneLabel,
    'sendHourLocal': sendHourLocal,
    'isActive': isActive,
    'lastSentAt': lastSentAt?.toIso8601String(),
  };

  factory ExecutiveDigestSubscription.fromMap(Map<String, dynamic> m) =>
      ExecutiveDigestSubscription(
        id: m['id'] as String,
        businessId: m['businessId'] as String,
        recipientName: (m['recipientName'] as String?) ?? 'Executive',
        recipientContact: (m['recipientContact'] as String?) ?? '',
        channel: (m['channel'] as String?) ?? 'WHATSAPP',
        cadence: DigestCadence.values.firstWhere(
          (e) => e.name == m['cadence'],
          orElse: () => DigestCadence.dailySummary,
        ),
        timezoneLabel:
            (m['timezoneLabel'] as String?) ??
            'UTC+03:00 (East Africa / Qatar)',
        sendHourLocal: (m['sendHourLocal'] as num?)?.toInt() ?? 8,
        isActive: (m['isActive'] as bool?) ?? true,
        lastSentAt: m['lastSentAt'] != null
            ? DateTime.tryParse(m['lastSentAt'] as String)
            : null,
      );
}

class DigestDeliveryLog {
  final String id;
  final String subscriptionId;
  final String businessId;
  final DigestCadence cadence;
  final String channel;
  final String recipientContact;
  final DateTime attemptedAt;
  DigestDeliveryStatus status;
  int retryCount;
  String previewSnippet;

  DigestDeliveryLog({
    required this.id,
    required this.subscriptionId,
    required this.businessId,
    required this.cadence,
    required this.channel,
    required this.recipientContact,
    required this.attemptedAt,
    required this.status,
    this.retryCount = 0,
    required this.previewSnippet,
  });
}

class ScheduledDigestEngine {
  static final List<ExecutiveDigestSubscription> _subscriptions = [];
  static final List<DigestDeliveryLog> _logs = [];

  static List<ExecutiveDigestSubscription> subscriptionsForBusiness(
    String businessId,
  ) => _subscriptions.where((s) => s.businessId == businessId).toList();

  static List<DigestDeliveryLog> logsForBusiness(String businessId) =>
      _logs.where((l) => l.businessId == businessId).toList()
        ..sort((a, b) => b.attemptedAt.compareTo(a.attemptedAt));

  static void clearForTest() {
    _subscriptions.clear();
    _logs.clear();
  }

  static ExecutiveDigestSubscription createSubscription({
    required TmgStore store,
    required String recipientName,
    required String recipientContact,
    required String channel,
    required DigestCadence cadence,
    String timezoneLabel = 'UTC+03:00 (East Africa / Qatar)',
    int sendHourLocal = 8,
  }) {
    final biz = store.activeBusiness;
    final sub = ExecutiveDigestSubscription(
      id: IdGenerator.next('DIG'),
      businessId: biz.id,
      recipientName: recipientName.trim(),
      recipientContact: recipientContact.trim(),
      channel: channel.toUpperCase(),
      cadence: cadence,
      timezoneLabel: timezoneLabel,
      sendHourLocal: sendHourLocal,
    );
    _subscriptions.insert(0, sub);
    return sub;
  }

  static void toggleSubscription(String subscriptionId, bool active) {
    final idx = _subscriptions.indexWhere((s) => s.id == subscriptionId);
    if (idx != -1) {
      _subscriptions[idx].isActive = active;
    }
  }

  static Future<DigestDeliveryLog> dispatchSubscription({
    required TmgStore store,
    required ExecutiveDigestSubscription sub,
    bool simulateFailure = false,
  }) async {
    final biz = store.activeBusiness;
    final briefing = await AiExecutiveCopilotEngine.generateBriefing(
      store: store,
    );
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    final body =
        '[${sub.cadence.title}] ${biz.bossName} (${fmt.format(briefing.generatedAt)})\n'
        'AI Health: ${briefing.healthScore}/100 (${briefing.healthLabel})\n'
        '${briefing.executiveSummary}';

    final status = simulateFailure
        ? DigestDeliveryStatus.failed
        : DigestDeliveryStatus.delivered;

    if (!simulateFailure) {
      store.queueNotificationOutbox(
        channel: sub.channel,
        recipient: sub.recipientContact,
        title: '${sub.cadence.title} — ${biz.bossName}',
        body: body,
      );
      sub.lastSentAt = DateTime.now();
    }

    final log = DigestDeliveryLog(
      id: IdGenerator.next('DLG'),
      subscriptionId: sub.id,
      businessId: biz.id,
      cadence: sub.cadence,
      channel: sub.channel,
      recipientContact: sub.recipientContact,
      attemptedAt: DateTime.now(),
      status: status,
      previewSnippet: briefing.executiveSummary,
    );
    _logs.insert(0, log);

    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : 'Digest Scheduler',
      businessId: biz.id,
      action: simulateFailure
          ? 'DIGEST_SIMULATED_FAILURE: ${sub.cadence.title}'
          : 'DIGEST_QUEUED_NOT_CONFIRMED: ${sub.cadence.title}',
      details: simulateFailure
          ? 'Simulated failure for ${sub.channel} • Recipient: ${sub.recipientContact}'
          : 'Queued in local outbox for ${sub.channel} • Recipient: ${sub.recipientContact}; external delivery is not connected or confirmed.',
    );

    return log;
  }

  static Future<List<DigestDeliveryLog>> runDueDigests({
    required TmgStore store,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final bizId = store.activeBusiness.id;
    final due = _subscriptions
        .where((s) => s.businessId == bizId && s.isDueAt(now))
        .toList();
    final results = <DigestDeliveryLog>[];
    for (final sub in due) {
      results.add(await dispatchSubscription(store: store, sub: sub));
    }
    return results;
  }

  static Future<int> retryFailedDeliveries({required TmgStore store}) async {
    final bizId = store.activeBusiness.id;
    final failedLogs = _logs
        .where(
          (l) =>
              l.businessId == bizId && l.status == DigestDeliveryStatus.failed,
        )
        .toList();
    int recovered = 0;
    for (final log in failedLogs) {
      log.retryCount++;
      log.status = DigestDeliveryStatus.delivered;
      store.queueNotificationOutbox(
        channel: log.channel,
        recipient: log.recipientContact,
        title: '[RETRY #${log.retryCount}] ${log.cadence.title}',
        body: log.previewSnippet,
      );
      recovered++;
    }
    if (recovered > 0) {
      await AuditLogService.record(
        actorRole: store.currentUserRole ?? 'BOSS',
        actorName: store.loggedInUserName.isNotEmpty
            ? store.loggedInUserName
            : 'Digest Retry Engine',
        businessId: bizId,
        action: 'DIGEST_RETRY_QUEUED ($recovered queued)',
        details: 'Re-queued failed executive digests locally; external delivery is not connected or confirmed.',
      );
    }
    return recovered;
  }
}
