import '../../core/constants/bos_architecture.dart';
import '../../core/constants/business_types.dart';
import '../../core/utils/currency_service.dart';
import '../../models/pos_receipt_model.dart';
import '../offline/tmg_store.dart';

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

class CustomerServiceHubEngine {
  static final List<CustomerSupportTicket> _tickets = <CustomerSupportTicket>[];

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
      _tickets[idx].resolutionNote = note ?? 'Resolved by Customer Service Desk';
    }
  }

  static String normalizePhoneDigits(String rawPhone, {String currencyCode = 'UGX'}) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('00')) return digits.substring(2);
    if (digits.startsWith('974') ||
        digits.startsWith('91') && digits.length == 12 ||
        digits.startsWith('256') ||
        digits.startsWith('254') ||
        digits.startsWith('255') ||
        digits.startsWith('250')) {
      return digits;
    }
    final curr = currencyCode.trim().toUpperCase();
    if (curr == 'QAR' && digits.length == 8) return '974$digits';
    if (curr == 'INR' && digits.length == 10) return '91$digits';
    if (curr == 'KES' && digits.startsWith('0') && digits.length == 10) return '254${digits.substring(1)}';
    if (digits.startsWith('0') && digits.length == 10) return '256${digits.substring(1)}';
    if (digits.length == 9 && digits.startsWith('7')) return '256$digits';
    return digits;
  }

  static Customer360Profile build360Profile(TmgStore store, CustomerModel customer) {
    final biz = store.activeBusiness;
    final receipts = store.receipts
        .where((r) =>
            r.businessId == biz.id &&
            ((r.customerPhone ?? '').trim() == customer.phone.trim() ||
                r.customerName.trim().toLowerCase() == customer.name.trim().toLowerCase()))
        .toList();
    final tickets = _tickets
        .where((t) => t.businessId == biz.id && t.customerId == customer.id)
        .toList();

    final tier = customer.visitCount >= 5 || customer.totalSpentUGX >= 500000
        ? 'VIP'
        : (customer.visitCount >= 2 ? 'Repeat' : 'New');

    final spentFormatted = CurrencyService.format(customer.totalSpentUGX, biz.currencyCode);
    final debtFormatted = CurrencyService.format(customer.creditBalanceUGX, biz.currencyCode);
    final openTickets = tickets.where((t) => t.status != SupportTicketStatus.resolved).length;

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
    final curr = biz.currencyCode.toUpperCase();
    final phase = RegionalExpansionSpec.forCountryOrCurrency(currencyCode: curr);
    final normalized = normalizePhoneDigits(customer.phone, currencyCode: curr);
    final amountDue = CurrencyService.format(customer.creditBalanceUGX, curr);
    final ref = (referenceCode ?? 'ORD-${DateTime.now().millisecondsSinceEpoch % 10000}').trim();

    String paymentInstruction;
    if (phase.phase == TmgExpansionPhase.phase3India) {
      paymentInstruction = 'Pay instantly via UPI / NEFT (GST Tax Invoice attached on request).';
    } else if (phase.phase == TmgExpansionPhase.phase2Gcc) {
      paymentInstruction = 'Settle via Card Payment Link, Bank Transfer, or Cash at ${biz.bossName}.';
    } else if (phase.phase == TmgExpansionPhase.phase1EastAfrica) {
      paymentInstruction = 'Pay via MTN MoMo, Airtel Money, M-Pesa, or Cash at ${biz.bossName}.';
    } else {
      paymentInstruction = 'Pay via Card, PayPal, or Bank Transfer to ${biz.bossName}.';
    }

    final cfg = BusinessTypeConfig.configs[biz.businessType] ?? BusinessTypeConfig.configs[BusinessType.retail]!;
    final String body = switch (templateType) {
      'payment_reminder' =>
        'Hello ${customer.name}, friendly reminder from ${biz.bossName} (${cfg.title}): your balance of $amountDue is ready for settlement. $paymentInstruction Ref: $ref',
      'receipt_thanks' =>
        'Thank you ${customer.name} for choosing ${biz.bossName}! Your digital receipt ($ref) is confirmed. Reply here anytime for support or reorders.',
      _ =>
        'Hello ${customer.name}, your ${cfg.itemLabel.toLowerCase()} order ($ref) with ${biz.bossName} is being processed and dispatched. We will update you upon delivery!',
    };

    final encoded = Uri.encodeComponent(body);
    final uri = channel == 'sms'
        ? Uri.parse('sms:+$normalized?body=$encoded')
        : Uri.parse('https://wa.me');

    return OmnichannelCustomerMessage(
      channel: channel,
      normalizedPhone: normalized,
      messageBody: body,
      launchUri: uri,
    );
  }
}

