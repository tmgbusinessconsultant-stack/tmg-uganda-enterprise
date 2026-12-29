import '../../core/utils/currency_service.dart';
import '../../core/utils/id_generator.dart';
import '../../models/pos_receipt_model.dart';
import '../offline/tmg_store.dart';
import '../persistence/enterprise_persistence_service.dart';
import 'customer_service_hub_engine.dart';

enum CrmLeadStage {
  lead('Lead'),
  prospect('Prospect'),
  quoteSent('Quote Sent'),
  customer('Customer'),
  repeatCustomer('Repeat Customer'),
  lost('Lost');

  final String label;
  const CrmLeadStage(this.label);
}

class CrmOpportunity {
  final String id;
  final String businessId;
  final String branchId;
  final String contactName;
  final String phone;
  final String companyOrNotes;
  final double estimatedValue;
  CrmLeadStage stage;
  DateTime? nextFollowUpAt;
  String? convertedCustomerId;
  String? lostReason;
  final DateTime createdAt;
  CrmOpportunity({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.contactName,
    required this.phone,
    this.companyOrNotes = '',
    required this.estimatedValue,
    this.stage = CrmLeadStage.lead,
    this.nextFollowUpAt,
    this.convertedCustomerId,
    this.lostReason,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  bool get isWon =>
      stage == CrmLeadStage.customer || stage == CrmLeadStage.repeatCustomer;
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'contactName': contactName,
    'phone': phone,
    'companyOrNotes': companyOrNotes,
    'estimatedValue': estimatedValue,
    'stage': stage.name,
    'nextFollowUpAt': nextFollowUpAt?.toIso8601String(),
    'convertedCustomerId': convertedCustomerId,
    'lostReason': lostReason,
    'createdAt': createdAt.toIso8601String(),
  };
  factory CrmOpportunity.fromMap(Map<String, dynamic> m) => CrmOpportunity(
    id: m['id'] as String,
    businessId: m['businessId'] as String,
    branchId: m['branchId'] as String,
    contactName: (m['contactName'] as String?) ?? 'Lead',
    phone: (m['phone'] as String?) ?? '',
    companyOrNotes: (m['companyOrNotes'] as String?) ?? '',
    estimatedValue: (m['estimatedValue'] as num?)?.toDouble() ?? 0,
    stage: CrmLeadStage.values.firstWhere(
      (e) => e.name == m['stage'],
      orElse: () => CrmLeadStage.lead,
    ),
    nextFollowUpAt: m['nextFollowUpAt'] != null
        ? DateTime.tryParse(m['nextFollowUpAt'] as String)
        : null,
    convertedCustomerId: m['convertedCustomerId'] as String?,
    lostReason: m['lostReason'] as String?,
    createdAt: m['createdAt'] != null
        ? DateTime.tryParse(m['createdAt'] as String)
        : null,
  );
}

class CrmPipelineEngine {
  static final List _opportunities = [];
  static List opportunitiesForBusiness(String businessId) =>
      _opportunities.where((o) => o.businessId == businessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  static void clearForTest() => _opportunities.clear();
  static void hydrateFromDisk(List items) {
    _opportunities
      ..clear()
      ..addAll(items);
  }

  static double conversionRatePercent(String businessId) {
    final all = opportunitiesForBusiness(businessId);
    if (all.isEmpty) return 0;
    final won = all.where((o) => o.isWon).length;
    return (won / all.length) * 100;
  }

  static CrmOpportunity createLead({
    required TmgStore store,
    required String branchId,
    required String contactName,
    required String phone,
    String companyOrNotes = '',
    required double estimatedValue,
    int followUpInDays = 2,
  }) {
    final biz = store.activeBusiness;
    final opp = CrmOpportunity(
      id: IdGenerator.next('CRM'),
      businessId: biz.id,
      branchId: branchId,
      contactName: contactName.trim(),
      phone: phone.trim(),
      companyOrNotes: companyOrNotes.trim(),
      estimatedValue: estimatedValue,
      nextFollowUpAt: DateTime.now().add(Duration(days: followUpInDays)),
    );
    _opportunities.insert(0, opp);
    EnterprisePersistenceService.saveCrmOpportunity(opp);
    return opp;
  }

  static String? advanceStage({
    required TmgStore store,
    required String opportunityId,
    required CrmLeadStage nextStage,
    String? lostReason,
  }) {
    final idx = _opportunities.indexWhere((o) => o.id == opportunityId);
    if (idx == -1) return 'CRM opportunity not found.';
    final opp = _opportunities[idx];
    final biz = store.activeBusiness;
    opp.stage = nextStage;
    if (nextStage == CrmLeadStage.lost) {
      opp.lostReason = (lostReason ?? 'Closed lost').trim();
      EnterprisePersistenceService.saveCrmOpportunity(opp);
      return null;
    }
    if (nextStage == CrmLeadStage.quoteSent) {
      final normalizedPhone = CustomerServiceHubEngine.normalizePhoneDigits(
        opp.phone,
        currencyCode: biz.currencyCode,
      );
      final quoteVal = CurrencyService.format(
        opp.estimatedValue,
        biz.currencyCode,
      );
      store.queueNotificationOutbox(
        channel: 'WHATSAPP',
        recipient: normalizedPhone.isNotEmpty
            ? normalizedPhone
            : opp.contactName,
        title: 'Quotation Sent: ${opp.contactName} ($quoteVal)',
        body:
            'Hello ${opp.contactName}, thank you for your inquiry with ${biz.bossName}. Your quotation for $quoteVal (${opp.id}) is ready.',
      );
    }
    EnterprisePersistenceService.saveCrmOpportunity(opp);
    return null;
  }

  static CustomerModel? convertLeadToCustomer({
    required TmgStore store,
    required String opportunityId,
    bool isRepeat = false,
  }) {
    final idx = _opportunities.indexWhere((o) => o.id == opportunityId);
    if (idx == -1) return null;
    final opp = _opportunities[idx];
    final biz = store.activeBusiness;
    opp.stage = isRepeat ? CrmLeadStage.repeatCustomer : CrmLeadStage.customer;
    final existing = store.allCustomers
        .where(
          (c) =>
              c.businessId == biz.id &&
              c.phone.trim() == opp.phone.trim() &&
              opp.phone.trim().isNotEmpty,
        )
        .firstOrNull;
    if (existing != null) {
      opp.convertedCustomerId = existing.id;
      EnterprisePersistenceService.saveCrmOpportunity(opp);
      return existing;
    }
    final customer = CustomerModel(
      id: IdGenerator.next('cust_crm'),
      businessId: biz.id,
      name: opp.contactName,
      phone: opp.phone,
      visitCount: isRepeat ? 2 : 1,
      lastVisitAt: DateTime.now(),
    );
    store.allCustomers.add(customer);
    opp.convertedCustomerId = customer.id;
    EnterprisePersistenceService.saveCrmOpportunity(opp);
    return customer;
  }
}
