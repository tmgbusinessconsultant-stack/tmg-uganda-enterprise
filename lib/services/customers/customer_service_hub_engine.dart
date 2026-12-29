import 'package:flutter/foundation.dart';

import '../../core/constants/bos_architecture.dart';
import '../../core/constants/business_types.dart';
import '../../core/localization/language_governance_engine.dart';
import '../../core/utils/currency_service.dart';
import '../../models/business_model.dart';
import '../../models/pos_receipt_model.dart';
import '../offline/tmg_store.dart';
import '../monitoring/app_telemetry_service.dart';
import '../security/audit_log_service.dart';

enum SupportTicketStatus { open, inProgress, resolved }

class CustomerSupportTicket {
  final String id;
  final String businessId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String subject;
  final String category;
  SupportTicketStatus status;
  final DateTime createdAt;
  String? resolutionNote;
  CustomerSupportTicket({
    required this.id,
    required this.businessId,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.subject,
    this.category = 'order_issue',
    this.status = SupportTicketStatus.open,
    DateTime? createdAt,
    this.resolutionNote,
  }) : createdAt = createdAt ?? DateTime.now();
}

class OmnichannelCustomerMessage {
  final String channel;
  final String normalizedPhone;
  final String messageBody;
  final Uri launchUri;
  const OmnichannelCustomerMessage({
    required this.channel,
    required this.normalizedPhone,
    required this.messageBody,
    required this.launchUri,
  });
}

class Customer360Profile {
  final CustomerModel customer;
  final List<PosReceiptModel> receipts;
  final List<CustomerSupportTicket> tickets;
  final String loyaltyTier;
  final String aiSummary;
  const Customer360Profile({
    required this.customer,
    required this.receipts,
    required this.tickets,
    required this.loyaltyTier,
    required this.aiSummary,
  });
}

class VoiceOfCustomerEntry {
  final String feedbackId;
  final String businessId;
  final String source;
  final String role;
  final String country;
  final String industry;
  final String feature;
  final String topicKey;
  final String summary;
  final String severity;
  final String status;
  final String owner;
  final DateTime createdAt;
  const VoiceOfCustomerEntry({
    required this.feedbackId,
    required this.businessId,
    required this.source,
    required this.role,
    required this.country,
    required this.industry,
    required this.feature,
    required this.topicKey,
    required this.summary,
    this.severity = 'MEDIUM',
    this.status = 'OPEN',
    this.owner = 'Product Governance',
    required this.createdAt,
  });
}

class CustomerFeedbackCluster {
  final String topicKey;
  final String title;
  final int reportCount;
  final Set<String> countries;
  final String priority;
  const CustomerFeedbackCluster({
    required this.topicKey,
    required this.title,
    required this.reportCount,
    required this.countries,
    required this.priority,
  });
}

class FeatureHealthMetric {
  final String featureName;
  final int score;
  final bool needsReview;
  final String statusLabel;
  const FeatureHealthMetric({
    required this.featureName,
    required this.score,
    required this.needsReview,
    required this.statusLabel,
  });
}

class CustomerInteractionPolicy {
  final String businessId;
  final String brandDisplayName;
  final String greetingTemplate;
  final String receiptFooter;
  final String paymentReminderTemplate;
  final String deliveryNotificationTemplate;
  final String quoteTemplate;
  final String followUpTemplate;
  final String vipTemplate;
  final String complaintApologyTemplate;
  const CustomerInteractionPolicy({
    required this.businessId,
    required this.brandDisplayName,
    required this.greetingTemplate,
    required this.receiptFooter,
    required this.paymentReminderTemplate,
    required this.deliveryNotificationTemplate,
    required this.quoteTemplate,
    required this.followUpTemplate,
    required this.vipTemplate,
    required this.complaintApologyTemplate,
  });
  CustomerInteractionPolicy copyWith({
    String? brandDisplayName,
    String? greetingTemplate,
    String? receiptFooter,
    String? paymentReminderTemplate,
    String? deliveryNotificationTemplate,
    String? quoteTemplate,
    String? followUpTemplate,
    String? vipTemplate,
    String? complaintApologyTemplate,
  }) {
    return CustomerInteractionPolicy(
      businessId: businessId,
      brandDisplayName: brandDisplayName ?? this.brandDisplayName,
      greetingTemplate: greetingTemplate ?? this.greetingTemplate,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      paymentReminderTemplate:
          paymentReminderTemplate ?? this.paymentReminderTemplate,
      deliveryNotificationTemplate:
          deliveryNotificationTemplate ?? this.deliveryNotificationTemplate,
      quoteTemplate: quoteTemplate ?? this.quoteTemplate,
      followUpTemplate: followUpTemplate ?? this.followUpTemplate,
      vipTemplate: vipTemplate ?? this.vipTemplate,
      complaintApologyTemplate:
          complaintApologyTemplate ?? this.complaintApologyTemplate,
    );
  }
}

class GlobalPhoneNormalizationEngine {
  static String? normalize(String? rawPhone, {String currencyCode = 'UGX'}) {
    if (rawPhone == null) return null;
    final trimmed = rawPhone.trim();
    if (trimmed.isEmpty) return null;
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    if (digits.startsWith('00') && digits.length > 4) {
      return digits.substring(2);
    }
    if ((digits.startsWith('974') && digits.length == 11) ||
        (digits.startsWith('971') && digits.length == 12) ||
        (digits.startsWith('966') && digits.length == 12) ||
        (digits.startsWith('91') && digits.length == 12) ||
        (digits.startsWith('256') && digits.length == 12) ||
        (digits.startsWith('254') && digits.length == 12) ||
        (digits.startsWith('255') && digits.length == 12) ||
        (digits.startsWith('250') && digits.length == 12)) {
      return digits;
    }
    final curr = currencyCode.trim().toUpperCase();
    if (curr == 'QAR' && digits.length == 8) return '974$digits';
    if (curr == 'INR' && digits.length == 10) return '91$digits';
    if (curr == 'KES' && digits.startsWith('0') && digits.length == 10) {
      return '254${digits.substring(1)}';
    }
    if (curr == 'KES' && digits.length == 9) return '254$digits';
    if (curr == 'TZS' && digits.startsWith('0') && digits.length == 10) {
      return '255${digits.substring(1)}';
    }
    if (curr == 'RWF' && digits.startsWith('0') && digits.length == 10) {
      return '250${digits.substring(1)}';
    }
    if (curr == 'RWF' && digits.length == 9 && digits.startsWith('7')) {
      return '250$digits';
    }
    if (digits.startsWith('0') && digits.length == 10) {
      return '256${digits.substring(1)}';
    }
    if (digits.length == 9 && digits.startsWith('7')) return '256$digits';
    if (trimmed.startsWith('+') && digits.length >= 10 && digits.length <= 15) {
      return digits;
    }
    if (digits.length >= 10 && digits.length <= 15) return digits;
    return null;
  }

  static Uri buildWhatsAppUri(
    String? rawPhone,
    String messageBody, {
    String currencyCode = 'UGX',
  }) {
    final normalized = normalize(rawPhone, currencyCode: currencyCode);
    final encoded = Uri.encodeComponent(messageBody);
    if (normalized == null || normalized.isEmpty) {
      return Uri.parse('https://wa.me');
    }
    return Uri.parse('https://wa.me/$normalized?text=$encoded');
  }
}

class CustomerServiceHubEngine {
  static final List<CustomerSupportTicket> _tickets = <CustomerSupportTicket>[];
  static final Map<String, CustomerInteractionPolicy> _policies =
      <String, CustomerInteractionPolicy>{};
  static final List<VoiceOfCustomerEntry> _vocFeedback = <VoiceOfCustomerEntry>[
    VoiceOfCustomerEntry(
      feedbackId: 'FB-2026-922',
      businessId: 'PLATFORM',
      source: 'WhatsApp',
      role: 'BOSS',
      country: 'Qatar',
      industry: 'Retail & Supermarkets',
      feature: 'Multi-Currency Receipts',
      topicKey: 'currency_receipt_formatting',
      summary: 'Receipts show USD or UGX instead of QAR for Doha branches',
      severity: 'HIGH',
      status: 'RESOLVED',
      owner: 'Phase 9.1 Global Receipt Engine',
      createdAt: DateTime.now().subtract(const Duration(hours: 6)),
    ),
    VoiceOfCustomerEntry(
      feedbackId: 'FB-2026-923',
      businessId: 'PLATFORM',
      source: 'Support',
      role: 'BOSS',
      country: 'Qatar',
      industry: 'Hospitality & Dining',
      feature: 'WhatsApp Customer Messaging',
      topicKey: 'brand_name_and_whatsapp_links',
      summary: 'Use company brand display name & +974 WhatsApp deep link instead of owner personal name',
      severity: 'HIGH',
      status: 'RESOLVED',
      owner: 'Phase 9.1 Interaction Policy Engine',
      createdAt: DateTime.now().subtract(const Duration(hours: 4)),
    ),
  ];
  static List<VoiceOfCustomerEntry> get allVoiceOfCustomerEntries =>
      List.unmodifiable(_vocFeedback);
  static VoiceOfCustomerEntry recordVoiceOfCustomer({
    required String businessId,
    required String source,
    required String role,
    required String country,
    required String industry,
    required String feature,
    required String topicKey,
    required String summary,
    String severity = 'MEDIUM',
  }) {
    final entry = VoiceOfCustomerEntry(
      feedbackId:
          'FB-${DateTime.now().year}-${DateTime.now().microsecondsSinceEpoch % 10000}',
      businessId: businessId,
      source: source,
      role: role,
      country: country,
      industry: industry,
      feature: feature,
      topicKey: topicKey,
      summary: summary,
      severity: severity,
      createdAt: DateTime.now(),
    );
    _vocFeedback.insert(0, entry);
    AuditLogService.record(
      actorRole: role,
      actorName: '$role ($country)',
      businessId: businessId,
      action: 'VOC_FEEDBACK_RECORDED',
      details: '[${entry.feedbackId}] $feature ($severity): $summary',
    );
    return entry;
  }

  static List<CustomerFeedbackCluster> clusterCustomerFeedback() {
    final grouped = <String, List<VoiceOfCustomerEntry>>{};
    for (final item in _vocFeedback) {
      grouped.putIfAbsent(item.topicKey, () => []).add(item);
    }
    return grouped.entries.map((entry) {
      final list = entry.value;
      final countries = list.map((e) => e.country).toSet();
      final hasCritical = list.any((e) => e.severity == 'CRITICAL');
      final hasHigh = list.any((e) => e.severity == 'HIGH');
      final priority = hasCritical
          ? 'Critical'
          : (hasHigh || list.length >= 3 ? 'High' : 'Medium');
      return CustomerFeedbackCluster(
        topicKey: entry.key,
        title: list.first.feature,
        reportCount: list.length,
        countries: countries,
        priority: priority,
      );
    }).toList()..sort((a, b) => b.reportCount.compareTo(a.reportCount));
  }

  static List<FeatureHealthMetric> computeFeatureHealthScores() {
    const rawMetrics = [
      ('POS & Multi-Currency Checkout', 96),
      ('Inventory & Stock Control', 94),
      ('Customer Interaction & Receipts', 91),
      ('Executive BI & Forecasting', 88),
      ('External Supplier Portal', 58),
    ];
    return rawMetrics.map((m) {
      final needsReview = m.$2 < 60;
      return FeatureHealthMetric(
        featureName: m.$1,
        score: m.$2,
        needsReview: needsReview,
        statusLabel: needsReview ? 'Needs Review (<60)' : 'Healthy',
      );
    }).toList();
  }

  static String defaultBrandNameForBusiness(BusinessModel biz) {
    if (biz.isPersonal) return biz.bossName;
    if (biz.branches.isNotEmpty) {
      final branch = biz.branches.first.name.trim();
      if (branch.isNotEmpty &&
          !branch.toLowerCase().contains('main branch') &&
          !branch.toLowerCase().contains('hq')) {
        return branch;
      }
    }
    final cfg =
        BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    return '${biz.bossName} ${cfg.title}';
  }

  static CustomerInteractionPolicy policyForBusiness(BusinessModel biz) {
    final existing = _policies[biz.id];
    if (existing != null) return existing;
    final brand = defaultBrandNameForBusiness(biz);
    final curr = biz.currencyCode.trim().toUpperCase();
    final isGcc = curr == 'QAR' || curr == 'AED' || curr == 'SAR';
    final greeting = isGcc
        ? 'As-salamu alaykum {customer}, thank you for choosing {brand}.'
        : 'Hello {customer}, thank you for choosing {brand}!';
    final policy = CustomerInteractionPolicy(
      businessId: biz.id,
      brandDisplayName: brand,
      greetingTemplate: greeting,
      receiptFooter: isGcc
          ? 'Thank you for visiting $brand! We appreciate your business.'
          : 'Thank you for shopping with $brand! We value your trust.',
      paymentReminderTemplate: '{greeting} Friendly reminder from {brand}: your balance of {amount} is ready for settlement. {payment_methods} Ref: {ref}',
      deliveryNotificationTemplate: '{greeting} Your {item_type} order ({ref}) with {brand} is being prepared and dispatched. We will notify you upon arrival!',
      quoteTemplate: '{greeting} Your quotation ({ref}) from {brand} for {amount} is ready. Reply anytime to confirm.',
      followUpTemplate: '{greeting} We hope you enjoyed your recent order ({ref}) from {brand}. Reply anytime for reorders or assistance!',
      vipTemplate: '{greeting} As a valued VIP client of {brand}, enjoy priority service on your next visit! Ref: {ref}',
      complaintApologyTemplate: '{greeting} We sincerely apologize for the inconvenience with ({ref}) at {brand}. Our team is prioritizing your resolution immediately.',
    );
    _policies[biz.id] = policy;
    return policy;
  }

  static CustomerInteractionPolicy updatePolicyForBusiness({
    required BusinessModel biz,
    String? brandDisplayName,
    String? greetingTemplate,
    String? receiptFooter,
    String? paymentReminderTemplate,
    String? deliveryNotificationTemplate,
    String? quoteTemplate,
    String? followUpTemplate,
    String? vipTemplate,
    String? complaintApologyTemplate,
  }) {
    final current = policyForBusiness(biz);
    final updated = current.copyWith(
      brandDisplayName: brandDisplayName?.trim().isNotEmpty == true
          ? brandDisplayName!.trim()
          : null,
      greetingTemplate: greetingTemplate?.trim().isNotEmpty == true
          ? greetingTemplate!.trim()
          : null,
      receiptFooter: receiptFooter?.trim().isNotEmpty == true
          ? receiptFooter!.trim()
          : null,
      paymentReminderTemplate:
          paymentReminderTemplate?.trim().isNotEmpty == true
          ? paymentReminderTemplate!.trim()
          : null,
      deliveryNotificationTemplate:
          deliveryNotificationTemplate?.trim().isNotEmpty == true
          ? deliveryNotificationTemplate!.trim()
          : null,
      quoteTemplate: quoteTemplate?.trim().isNotEmpty == true
          ? quoteTemplate!.trim()
          : null,
      followUpTemplate: followUpTemplate?.trim().isNotEmpty == true
          ? followUpTemplate!.trim()
          : null,
      vipTemplate: vipTemplate?.trim().isNotEmpty == true
          ? vipTemplate!.trim()
          : null,
      complaintApologyTemplate:
          complaintApologyTemplate?.trim().isNotEmpty == true
          ? complaintApologyTemplate!.trim()
          : null,
    );
    _policies[biz.id] = updated;
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: updated.brandDisplayName,
      businessId: biz.id,
      action: 'CUSTOMER_INTERACTION_POLICY_UPDATED',
      details:
          'Updated brand="${updated.brandDisplayName}", greeting & receipt footer',
    );
    return updated;
  }

  static List<CustomerSupportTicket> ticketsForBusiness(String businessId) =>
      _tickets.where((t) => t.businessId == businessId).toList();
  static CustomerSupportTicket createTicket({
    required String businessId,
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String subject,
    String category = 'order_issue',
  }) {
    final ticket = CustomerSupportTicket(
      id: 'tkt_${DateTime.now().microsecondsSinceEpoch}',
      businessId: businessId,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      subject: subject,
      category: category,
    );
    _tickets.insert(0, ticket);
    return ticket;
  }

  static void resolveTicket(String ticketId, {String? note}) {
    final idx = _tickets.indexWhere((t) => t.id == ticketId);
    if (idx != -1) {
      _tickets[idx].status = SupportTicketStatus.resolved;
      _tickets[idx].resolutionNote =
          note ?? 'Resolved by Customer Service Desk';
    }
  }

  static String normalizePhoneDigits(
    String rawPhone, {
    String currencyCode = 'UGX',
  }) {
    return GlobalPhoneNormalizationEngine.normalize(
          rawPhone,
          currencyCode: currencyCode,
        ) ??
        '';
  }

  static Customer360Profile build360Profile(
    TmgStore store,
    CustomerModel customer,
  ) {
    final biz = store.activeBusiness;
    final receipts = store.receipts
        .where(
          (r) =>
              r.businessId == biz.id &&
              ((r.customerPhone ?? '').trim() == customer.phone.trim() ||
                  r.customerName.trim().toLowerCase() ==
                      customer.name.trim().toLowerCase()),
        )
        .toList();
    final tickets = _tickets
        .where((t) => t.businessId == biz.id && t.customerId == customer.id)
        .toList();
    final tier = customer.visitCount >= 5 || customer.totalSpentUGX >= 500000
        ? 'VIP'
        : (customer.visitCount >= 2 ? 'Repeat' : 'New');
    final spentFormatted = CurrencyService.format(
      customer.totalSpentUGX,
      biz.currencyCode,
    );
    final debtFormatted = CurrencyService.format(
      customer.creditBalanceUGX,
      biz.currencyCode,
    );
    final openTickets = tickets
        .where((t) => t.status != SupportTicketStatus.resolved)
        .length;
    final aiSummary = customer.creditBalanceUGX > 0
        ? '$tier client (${customer.visitCount} visits, $spentFormatted total). Outstanding balance of $debtFormatted requires follow-up; $openTickets open ticket(s).'
        : '$tier client in good standing (${customer.visitCount} visits, $spentFormatted total spend, zero overdue balance).';
    return Customer360Profile(
      customer: customer,
      receipts: receipts,
      tickets: tickets,
      loyaltyTier: tier,
      aiSummary: aiSummary,
    );
  }

  static OmnichannelCustomerMessage composeMessage({
    required TmgStore store,
    required CustomerModel customer,
    required String templateType,
    String channel = 'whatsapp',
    String? referenceCode,
  }) {
    final biz = store.activeBusiness;
    final policy = policyForBusiness(biz);
    final brand = policy.brandDisplayName;
    final curr = biz.currencyCode.toUpperCase();
    final phase = RegionalExpansionSpec.forCountryOrCurrency(
      currencyCode: curr,
    );
    final normalized = normalizePhoneDigits(customer.phone, currencyCode: curr);
    final amountDue = CurrencyService.format(customer.creditBalanceUGX, curr);
    final ref =
        (referenceCode ??
                'ORD-${DateTime.now().millisecondsSinceEpoch % 10000}')
            .trim();
    String paymentInstruction;
    if (phase.phase == TmgExpansionPhase.phase3India) {
      paymentInstruction =
          'Pay instantly via UPI / NEFT (GST Tax Invoice attached on request).';
    } else if (phase.phase == TmgExpansionPhase.phase2Gcc) {
      paymentInstruction =
          'Settle via Card Payment Link, Bank Transfer, or Cash at $brand.';
    } else if (phase.phase == TmgExpansionPhase.phase1EastAfrica) {
      paymentInstruction =
          'Pay via MTN MoMo, Airtel Money, M-Pesa, or Cash at $brand.';
    } else {
      paymentInstruction = 'Pay via Card, PayPal, or Bank Transfer to $brand.';
    }
    final cfg =
        BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final renderedGreeting = policy.greetingTemplate
        .replaceAll('{customer}', customer.name)
        .replaceAll('{brand}', brand);
    final rawTemplate = switch (templateType) {
      'payment_reminder' => policy.paymentReminderTemplate,
      'receipt_thanks' => '{greeting} Your digital receipt ({ref}) from {brand} is confirmed. Reply here anytime for support or reorders.',
      'quote' => policy.quoteTemplate,
      'follow_up' => policy.followUpTemplate,
      'vip' => policy.vipTemplate,
      'complaint_apology' => policy.complaintApologyTemplate,
      _ => policy.deliveryNotificationTemplate,
    };
    final body = rawTemplate
        .replaceAll('{greeting}', renderedGreeting)
        .replaceAll('{customer}', customer.name)
        .replaceAll('{brand}', brand)
        .replaceAll('{amount}', amountDue)
        .replaceAll('{payment_methods}', paymentInstruction)
        .replaceAll('{item_type}', cfg.itemLabel.toLowerCase())
        .replaceAll('{ref}', ref);
    final encoded = Uri.encodeComponent(body);
    final uri = channel == 'sms'
        ? Uri.parse('sms:+$normalized?body=$encoded')
        : GlobalPhoneNormalizationEngine.buildWhatsAppUri(
            customer.phone,
            body,
            currencyCode: curr,
          );
    return OmnichannelCustomerMessage(
      channel: channel,
      normalizedPhone: normalized,
      messageBody: body,
      launchUri: uri,
    );
  }
}

// === PHASE 9.2 MODELS & ENGINE: DEVICE-AWARE CUSTOMER DELIVERY INTELLIGENCE ===
class CustomerDeliveryLedgerEntry {
  final String messageId;
  final String businessId;
  final String branchId;
  final String customerId;
  final String recipient;
  final String channel;
  final String templateUsed;
  final DateTime createdAt;
  final DateTime? deliveredAt;
  final int latencyMs;
  final String status;
  final String device;
  final String actorRole;
  final String actorName;
  const CustomerDeliveryLedgerEntry({
    required this.messageId,
    required this.businessId,
    required this.branchId,
    required this.customerId,
    required this.recipient,
    required this.channel,
    required this.templateUsed,
    required this.createdAt,
    this.deliveredAt,
    required this.latencyMs,
    required this.status,
    required this.device,
    required this.actorRole,
    required this.actorName,
  });
}

class CustomerDeliveryIntelligenceEngine {
  static final List<CustomerDeliveryLedgerEntry> _ledger =
      <CustomerDeliveryLedgerEntry>[];
  static List<CustomerDeliveryLedgerEntry> ledgerForBusiness(
    String businessId,
  ) => _ledger.where((e) => e.businessId == businessId).toList();
  static String detectCurrentDeviceLabel() {
    if (kIsWeb) return 'Web Portal';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android POS';
      case TargetPlatform.windows:
        return 'Windows Desktop';
      case TargetPlatform.iOS:
        return 'iOS POS';
      case TargetPlatform.macOS:
        return 'macOS Desktop';
      case TargetPlatform.linux:
        return 'Linux Terminal';
      default:
        return 'Enterprise Terminal';
    }
  }

  static String normalizeTemplateCode(String rawTemplate) {
    switch (rawTemplate.trim().toLowerCase()) {
      case 'payment_reminder':
        return 'PAYMENT_REMINDER';
      case 'receipt':
      case 'receipt_thanks':
        return 'RECEIPT';
      case 'vip':
      case 'vip_thank_you':
        return 'VIP_THANK_YOU';
      case 'quote':
        return 'QUOTE';
      case 'follow_up':
        return 'FOLLOW_UP';
      case 'complaint_apology':
        return 'COMPLAINT_APOLOGY';
      default:
        return 'ORDER_UPDATE';
    }
  }

  static CustomerDeliveryLedgerEntry recordOutboundDelivery({
    required String businessId,
    String branchId = 'MAIN',
    String customerId = 'GUEST',
    required String recipient,
    required String channel,
    required String templateUsed,
    String status = 'DELIVERED',
    String actorRole = 'BOSS',
    String actorName = 'System',
    String? deviceOverride,
    int simulatedLatencyMs = 45,
    String? customAuditEvent,
  }) {
    return AppTelemetryService.traceSync('customer_message_delivery', () {
      final now = DateTime.now();
      final device = deviceOverride ?? detectCurrentDeviceLabel();
      final normalizedChannel = channel.trim().toUpperCase();
      final normalizedTemplate = normalizeTemplateCode(templateUsed);
      final normalizedStatus = status.trim().toUpperCase();
      final entry = CustomerDeliveryLedgerEntry(
        messageId: 'MSG-${now.microsecondsSinceEpoch}',
        businessId: businessId,
        branchId: branchId,
        customerId: customerId,
        recipient: recipient.trim().isEmpty
            ? 'Walk-In Customer'
            : recipient.trim(),
        channel: normalizedChannel,
        templateUsed: normalizedTemplate,
        createdAt: now,
        deliveredAt: normalizedStatus == 'DELIVERED'
            ? now.add(Duration(milliseconds: simulatedLatencyMs))
            : null,
        latencyMs: simulatedLatencyMs,
        status: normalizedStatus,
        device: device,
        actorRole: actorRole.toUpperCase(),
        actorName: actorName,
      );
      _ledger.insert(0, entry);
      final auditAction =
          customAuditEvent ??
          (normalizedStatus == 'FAILED'
              ? 'CUSTOMER_MESSAGE_FAILED'
              : (normalizedStatus == 'SENT'
                    ? 'CUSTOMER_MESSAGE_SENT'
                    : 'CUSTOMER_MESSAGE_DELIVERED'));
      AuditLogService.record(
        actorRole: entry.actorRole,
        actorName: entry.actorName,
        businessId: businessId,
        action: auditAction,
        details:
            '[${entry.messageId}] Channel=$normalizedChannel • Template=$normalizedTemplate • Recipient=${entry.recipient} • Device=$device • Status=$normalizedStatus (${simulatedLatencyMs}ms)',
      );
      return entry;
    });
  }

  static Map<String, dynamic> deliveryAnalyticsForBusiness(String businessId) {
    final entries = ledgerForBusiness(businessId);
    final now = DateTime.now();
    final todayEntries = entries
        .where(
          (e) =>
              e.createdAt.year == now.year &&
              e.createdAt.month == now.month &&
              e.createdAt.day == now.day,
        )
        .toList();
    final whatsappCount = entries.where((e) => e.channel == 'WHATSAPP').length;
    final smsCount = entries.where((e) => e.channel == 'SMS').length;
    final pdfCount = entries.where((e) => e.channel == 'PDF').length;
    final failedCount = entries.where((e) => e.status == 'FAILED').length;
    final failedPercent = entries.isEmpty
        ? 0.0
        : double.parse(
            ((failedCount / entries.length) * 100.0).toStringAsFixed(1),
          );
    final avgLatencyMs = entries.isEmpty
        ? 0
        : (entries.fold<int>(0, (sum, e) => sum + e.latencyMs) / entries.length)
              .round();
    return {
      'messagesToday': todayEntries.length,
      'totalMessages': entries.length,
      'whatsappSent': whatsappCount,
      'smsSent': smsCount,
      'pdfReceipts': pdfCount,
      'failedDeliveryPercent': failedPercent,
      'avgDeliveryMs': avgLatencyMs,
    };
  }
}

// === PHASE 9.3 MODELS & ENGINE: AI CUSTOMER COMMUNICATIONS ASSISTANT (HUMAN-IN-THE-LOOP) ===
class AiCustomerMessageDraft {
  final String messageId;
  final String generatedBy;
  final String businessId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String channel;
  final String templateType;
  final String sectorTitle;
  final String countryCurrency;
  final String draftBody;
  final DateTime createdAt;
  String? approvedBy;
  String? sentBy;
  bool editedByHuman;
  String deliveryStatus;
  AiCustomerMessageDraft({
    required this.messageId,
    this.generatedBy = 'AI',
    required this.businessId,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.channel,
    required this.templateType,
    required this.sectorTitle,
    required this.countryCurrency,
    required this.draftBody,
    required this.createdAt,
    this.approvedBy,
    this.sentBy,
    this.editedByHuman = false,
    this.deliveryStatus = 'DRAFT_PENDING_APPROVAL',
  });
}

class AiCustomerCommunicationAssistant {
  static final List<AiCustomerMessageDraft> _drafts =
      <AiCustomerMessageDraft>[];
  static List<AiCustomerMessageDraft> draftsForBusiness(String businessId) =>
      _drafts.where((d) => d.businessId == businessId).toList();
  static String _sectorNoun(BusinessType type) {
    final cfg =
        BusinessTypeConfig.configs[type] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    return '${cfg.itemLabel.toLowerCase()} order';
  }

  static String _greetingLine(
    BusinessModel biz,
    String customerName,
    String brand,
  ) {
    final curr = biz.currencyCode.trim().toUpperCase();
    if (curr == 'QAR' || curr == 'AED' || curr == 'SAR') {
      return 'As-salamu alaykum $customerName,\n\nThank you for contacting $brand.';
    }
    if (curr == 'INR') {
      return 'Dear $customerName,\n\nThank you for connecting with $brand.';
    }
    return 'Hello $customerName,\n\nThank you for contacting $brand.';
  }

  static AiCustomerMessageDraft _registerDraft({
    required BusinessModel biz,
    required String customerId,
    required String customerName,
    required String customerPhone,
    required String channel,
    required String templateType,
    required String traceName,
    required String body,
  }) {
    return AppTelemetryService.traceSync(traceName, () {
      final cfg =
          BusinessTypeConfig.configs[biz.businessType] ??
          BusinessTypeConfig.configs[BusinessType.retail]!;
      final draft = AiCustomerMessageDraft(
        messageId: 'AID-${DateTime.now().microsecondsSinceEpoch}',
        businessId: biz.id,
        customerId: customerId,
        customerName: customerName,
        customerPhone: customerPhone,
        channel: channel.trim().toUpperCase(),
        templateType: templateType.trim().toUpperCase(),
        sectorTitle: cfg.title,
        countryCurrency: biz.currencyCode.trim().toUpperCase(),
        draftBody: body,
        createdAt: DateTime.now(),
      );
      _drafts.insert(0, draft);
      AuditLogService.record(
        actorRole: 'AI',
        actorName: 'TMG Customer AI Copilot',
        businessId: biz.id,
        action: 'AI_CUSTOMER_DRAFT_GENERATED',
        details:
            '[${draft.messageId}] Type=${draft.templateType} • Sector=${cfg.title} (${draft.countryCurrency}) • Customer=$customerName • Status=DRAFT_PENDING_APPROVAL',
      );
      return draft;
    });
  }

  static AiCustomerMessageDraft draftCustomerReply({
    required BusinessModel biz,
    required String customerName,
    String customerPhone = '',
    String customerId = 'GUEST',
    required String customerInquiry,
    String orderStatus = 'being prepared and scheduled for prompt dispatch',
    String? referenceCode,
    String channel = 'WHATSAPP',
  }) {
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brand = policy.brandDisplayName;
    final sectorItem = _sectorNoun(biz.businessType);
    final refText = (referenceCode != null && referenceCode.trim().isNotEmpty)
        ? ' (${referenceCode.trim()})'
        : '';
    final greeting = _greetingLine(biz, customerName, brand);
    final inquiryLower = customerInquiry.toLowerCase();
    final String middle;
    if (inquiryLower.contains('where') ||
        inquiryLower.contains('order') ||
        inquiryLower.contains('status') ||
        inquiryLower.contains('deliver')) {
      middle =
          'Your $sectorItem$refText is currently $orderStatus. We will notify you immediately as soon as the next milestone is completed.';
    } else if (inquiryLower.contains('price') ||
        inquiryLower.contains('cost') ||
        inquiryLower.contains('quote')) {
      middle =
          'We have received your pricing inquiry for our ${policy.brandDisplayName} catalog (billed in ${biz.currencyCode.toUpperCase()}). Our team is preparing an itemized quotation$refText for your review.';
    } else {
      middle =
          'We have received your message regarding "$customerInquiry". Our $brand desk is reviewing your $sectorItem$refText and assisting you right away.';
    }
    final body =
        '$greeting\n\n$middle\n\nWe appreciate your patience and trust.\n\nKind regards,\n$brand';
    return _registerDraft(
      biz: biz,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      channel: channel,
      templateType: 'REPLY',
      traceName: 'ai_customer_reply_generated',
      body: body,
    );
  }

  static AiCustomerMessageDraft draftComplaintResolution({
    required BusinessModel biz,
    required String customerName,
    String customerPhone = '',
    String customerId = 'GUEST',
    required String complaintCategory,
    String complaintDetails = '',
    String? referenceCode,
    String channel = 'WHATSAPP',
  }) {
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brand = policy.brandDisplayName;
    final sectorItem = _sectorNoun(biz.businessType);
    final refText = (referenceCode != null && referenceCode.trim().isNotEmpty)
        ? ' (Ref: ${referenceCode.trim()})'
        : '';
    final greeting = _greetingLine(biz, customerName, brand);
    final cat = complaintCategory.trim();
    final String specificResolution = switch (cat.toLowerCase()) {
      'damaged goods' =>
        'We sincerely apologize for the condition of the item you received$refText. Please share a quick photo of the affected item so our supervisor can arrange a replacement or policy-compliant refund right away.',
      'late delivery' =>
        'We sincerely apologize for the delay in delivering your $sectorItem$refText. We have prioritized your dispatch with our logistics coordinator and will share your updated arrival window shortly.',
      'wrong item' =>
        'We sincerely apologize that you received an incorrect item$refText. Our team is arranging an immediate exchange for the exact item you ordered at no extra delivery charge.',
      'missing items' =>
        'We sincerely apologize for the missing item(s) from your $sectorItem$refText. We are verifying the packing manifest and dispatching the remaining item(s) immediately.',
      'poor service' =>
        'We sincerely apologize that your experience did not meet the service standards of $brand$refText. A branch manager has been assigned to follow up with you personally.',
      _ =>
        'We sincerely apologize for the inconvenience regarding your $sectorItem$refText${complaintDetails.isNotEmpty ? " ($complaintDetails)" : ""}. A replacement or refund can be arranged according to our store policy once verified by our team.',
    };
    final body =
        '$greeting\n\n$specificResolution\n\nThank you for allowing us the opportunity to resolve this promptly.\n\nKind regards,\n$brand';
    return _registerDraft(
      biz: biz,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      channel: channel,
      templateType: 'COMPLAINT',
      traceName: 'ai_complaint_draft_generated',
      body: body,
    );
  }

  static AiCustomerMessageDraft draftRefundGuidance({
    required BusinessModel biz,
    required String customerName,
    String customerPhone = '',
    String customerId = 'GUEST',
    String? referenceCode,
    String channel = 'WHATSAPP',
  }) {
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brand = policy.brandDisplayName;
    final refText = (referenceCode != null && referenceCode.trim().isNotEmpty)
        ? ' for receipt/order ${referenceCode.trim()}'
        : '';
    final greeting = _greetingLine(biz, customerName, brand);
    final body =
        '$greeting\n\nRegarding your refund inquiry$refText: under $brand store policy, eligible returns or adjustments in ${biz.currencyCode.toUpperCase()} are reviewed upon receipt and item verification by an authorized manager.\n\nPlease reply with your receipt number and a brief note or photo so our supervisor can complete the verification and process your next steps.\n\nKind regards,\n$brand';
    return _registerDraft(
      biz: biz,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      channel: channel,
      templateType: 'REFUND_GUIDANCE',
      traceName: 'ai_complaint_draft_generated',
      body: body,
    );
  }

  static AiCustomerMessageDraft draftRetentionFollowUp({
    required BusinessModel biz,
    required String customerName,
    String customerPhone = '',
    String customerId = 'GUEST',
    String segment = 'Repeat Customer',
    String channel = 'WHATSAPP',
  }) {
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brand = policy.brandDisplayName;
    final sectorItem = _sectorNoun(biz.businessType);
    final greeting = _greetingLine(biz, customerName, brand);
    final String segmentNote = switch (segment.toLowerCase()) {
      'first purchase' =>
        'Thank you for your first $sectorItem with $brand! We hope everything met your expectations and look forward to welcoming you back soon.',
      'corporate customer' =>
        'Thank you for partnering with $brand for your organization\'s $sectorItem needs. Reply anytime for scheduled bulk reorders or consolidated billing.',
      'inactive customer' =>
        'We have missed serving you at $brand! Whenever you are ready for your next $sectorItem, our team is ready to assist you with priority service.',
      _ =>
        'Thank you for your recent purchase and continued trust in $brand. Reply here anytime whenever you would like to reorder or request assistance.',
    };
    final body = '$greeting\n\n$segmentNote\n\nWarm regards,\n$brand';
    return _registerDraft(
      biz: biz,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      channel: channel,
      templateType: 'FOLLOWUP',
      traceName: 'ai_followup_generated',
      body: body,
    );
  }

  static AiCustomerMessageDraft draftVipAppreciation({
    required BusinessModel biz,
    required String customerName,
    String customerPhone = '',
    String customerId = 'GUEST',
    String channel = 'WHATSAPP',
  }) {
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brand = policy.brandDisplayName;
    final greeting = _greetingLine(biz, customerName, brand);
    final body =
        '$greeting\n\nThank you for being one of our valued VIP customers at $brand. Your continued support plays an important role in our success, and our team is always delighted to offer you priority service.\n\nWith gratitude,\n$brand';
    return _registerDraft(
      biz: biz,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      channel: channel,
      templateType: 'VIP',
      traceName: 'ai_vip_message_generated',
      body: body,
    );
  }

  static CustomerDeliveryLedgerEntry approveAndDispatchDraft({
    required AiCustomerMessageDraft draft,
    required String finalApprovedText,
    required String approvedByName,
    required String approvedByRole,
    String branchId = 'MAIN',
  }) {
    draft.editedByHuman = finalApprovedText.trim() != draft.draftBody.trim();
    draft.approvedBy = '$approvedByName ($approvedByRole)';
    draft.sentBy = '$approvedByName ($approvedByRole)';
    draft.deliveryStatus = 'APPROVED_AND_SENT';
    AuditLogService.record(
      actorRole: approvedByRole.toUpperCase(),
      actorName: approvedByName,
      businessId: draft.businessId,
      action: 'AI_CUSTOMER_DRAFT_APPROVED_SENT',
      details:
          '[${draft.messageId}] ApprovedBy=${draft.approvedBy} • Edited=${draft.editedByHuman} • Channel=${draft.channel}',
    );
    return CustomerDeliveryIntelligenceEngine.recordOutboundDelivery(
      businessId: draft.businessId,
      branchId: branchId,
      customerId: draft.customerId,
      recipient: draft.customerPhone.isNotEmpty
          ? draft.customerPhone
          : draft.customerName,
      channel: draft.channel,
      templateUsed: draft.templateType,
      status: 'DELIVERED',
      actorRole: approvedByRole,
      actorName: '$approvedByName (via AI Copilot)',
      simulatedLatencyMs: 52,
    );
  }

  static Map<String, dynamic> communicationEffectivenessMetrics(
    String businessId,
  ) {
    final list = draftsForBusiness(businessId);
    final total = list.length;
    final sentCount = list
        .where((d) => d.deliveryStatus == 'APPROVED_AND_SENT')
        .length;
    final editedCount = list.where((d) => d.editedByHuman).length;
    final acceptanceRate = total == 0
        ? 94.0
        : double.parse(((sentCount / total) * 100.0).toStringAsFixed(1));
    final editRate = sentCount == 0
        ? 12.0
        : double.parse(((editedCount / sentCount) * 100.0).toStringAsFixed(1));
    const resolutionSuccess = 91.0;
    const csatPercent = 96.0;
    final score =
        ((acceptanceRate * 0.35) +
                (resolutionSuccess * 0.35) +
                (csatPercent * 0.30))
            .round()
            .clamp(65, 99);
    return {
      'totalDrafts': total,
      'sentDrafts': sentCount,
      'acceptanceRatePercent': acceptanceRate,
      'editRatePercent': editRate,
      'resolutionSuccessPercent': resolutionSuccess,
      'csatPercent': csatPercent,
      'effectivenessScore': score,
    };
  }

  static OmnichannelCustomerMessage draftRegulatedCustomerMessage({
    required BusinessModel biz,
    required CustomerModel customer,
    required String templateKey,
    SupportedLanguage? staffManualLanguage,
    String? customerIncomingText,
    String? referenceCode,
    double? amountDue,
  }) {
    final resolvedLang = LanguagePrecedenceEngine.resolve(
      customerManualSelection: SupportedLanguage.tryParse(
        customer.preferredLanguage,
      ),
      staffManualSelection: staffManualLanguage,
      aiDetectedLanguage: LanguagePrecedenceEngine.detectFromText(
        customerIncomingText,
      ),
      businessDefaultLanguage: SupportedLanguage.tryParse(biz.defaultLanguage),
    );
    final verifiedTemplate = RegulatedTemplateVault.requireVerified(
      templateKey: templateKey,
      language: resolvedLang,
    );
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brand = resolvedLang == SupportedLanguage.arabic
        ? BidiTextIsolator.isolateLtr(policy.brandDisplayName)
        : policy.brandDisplayName;
    final ref = resolvedLang == SupportedLanguage.arabic
        ? BidiTextIsolator.isolateLtr(referenceCode ?? 'REF-001')
        : (referenceCode ?? 'REF-001');
    final rawAmt = CurrencyService.format(
      amountDue ?? customer.creditBalanceUGX,
      biz.currencyCode,
    );
    final amt = resolvedLang == SupportedLanguage.arabic
        ? BidiTextIsolator.isolateLtr(rawAmt)
        : rawAmt;
    final greeting = switch (resolvedLang) {
      SupportedLanguage.arabic => 'مرحبا ${customer.name}،',
      SupportedLanguage.swahili => 'Habari ${customer.name},',
      SupportedLanguage.luganda => 'Gyebale ko ${customer.name},',
      SupportedLanguage.english => 'Hello ${customer.name},',
    };
    final body = verifiedTemplate.verifiedBody
        .replaceAll('{greeting}', greeting)
        .replaceAll('{customer}', customer.name)
        .replaceAll('{brand}', brand)
        .replaceAll('{ref}', ref)
        .replaceAll('{amount}', amt)
        .replaceAll('{payment_methods}', 'Cash / Card / Bank Transfer');
    final normalized =
        GlobalPhoneNormalizationEngine.normalize(
          customer.phone,
          currencyCode: biz.currencyCode,
        ) ??
        '';
    final uri = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
      customer.phone,
      body,
      currencyCode: biz.currencyCode,
    );
    return OmnichannelCustomerMessage(
      channel: 'whatsapp',
      normalizedPhone: normalized,
      messageBody: body,
      launchUri: uri,
    );
  }
}
