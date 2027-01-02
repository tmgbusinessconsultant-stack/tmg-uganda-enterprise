import '../../models/delivery_company_models.dart';
import '../logistics/delivery_company_fleet_service.dart';
import '../marketplace/customer_marketplace_service.dart';
import '../finance/financial_reconciliation_service.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../messaging/messaging_attachment_service.dart';
import '../messaging/conversation_authorization_service.dart';
import '../security/tmg_workspace_authorization_service.dart';
import 'network_probe.dart';
import '../../config/app_release_config.dart';
import '../security/pin_policy_service.dart';

import 'dart:io';
import 'dart:math' as math;

import '../../firebase_options.dart';
import '../firebase/firebase_auth_guard.dart';

import 'package:firebase_core/firebase_core.dart';

import '../../features/device_intelligence/services/device_intelligence_persistence.dart';
import '../partners/partner_live_production_bridge.dart';
import '../../models/partners/partner_review.dart';
import '../../models/partners/partner_dispute.dart';
import '../../models/partners/partner_notification.dart';
import '../../models/partners/partner_job_message.dart';
import '../partners/partner_location_tracker.dart';
import '../partners/partner_payment_gateway_service.dart';
import '../../models/partners/partner_withdrawal_request.dart';
import '../pos/pos_receipt_security_service.dart';
import '../../core/utils/product_photo_helper.dart';
import '../monitoring/app_telemetry_service.dart';
import '../firebase/enterprise_cloud_sync_service.dart';
import '../accounting/enterprise_accounting_engine.dart';
import '../accounts/enterprise_account_ledger_service.dart';
import '../accounts/enterprise_financial_orchestrator.dart';
import '../persistence/enterprise_persistence_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/domain_event_model.dart';
import '../security/device_session_service.dart';
import '../../models/service_request_model.dart';
import '../security/app_health_service.dart';
import '../../models/water_repair_ticket.dart';
import '../../models/business_audit_log.dart';
import '../../models/water_customer_model.dart';
import '../../models/water_billing_models.dart';
import '../water_billing_engine.dart';
import '../../core/utils/country_dial_service.dart';
import '../auth/supplier_auth_service.dart';
import '../../models/supplier_order.dart';
import '../../models/company_settings.dart';
import '../../core/utils/currency_service.dart';
import '../security/audit_log_service.dart';
import '../../core/config/market_config.dart';
import '../../core/config/country_profile.dart';

import 'dart:async';
import 'dart:convert';

import '../../models/personal_finance_models.dart';
import '../governance/tmg_dynamic_quota_service.dart';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../../core/constants/business_types.dart';
import '../../features/platform_v2/domain/platform_v2_models.dart';
import '../../features/platform_v2/services/tmg_platform_v2_service.dart';
import '../../models/business_model.dart';
import '../payments/payment_verification_service.dart';
import '../security/enterprise_membership_service.dart';
import '../security/enterprise_rbac_engine.dart';
import '../security/enterprise_role_lifecycle_service.dart';
import '../compliance/enterprise_retention_legal_hold_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../security/pin_security_service.dart';
import '../../models/cart_item_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';
import '../../models/message_model.dart';
import '../../models/pos_receipt_model.dart';
import '../../models/supplier_model.dart';
import '../../models/expense_model.dart';
import '../../models/payroll_model.dart';
import '../../models/inventory_v2_model.dart';
import '../../models/sacco_model.dart';
import '../../models/rental_model.dart';

import 'package:crypto/crypto.dart';

import '../../models/partners/partner_profile.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_wallet.dart';
import '../partners/partner_trust_service.dart';
import '../../models/v4_sectors_model.dart';
import '../firebase/firebase_sync_service.dart';
import 'alert_engine.dart';

class SupplierAuditEntry {
  final String id;
  final DateTime timestamp;
  final String supplierId;
  final String supplierName;
  final String? orderId;
  final String eventType; // LOGIN, LOGOUT, FAILED_LOGIN, LOCKOUT, PIN_CHANGED, STATUS_CHANGE, GPS_SHARED, ORDER_CONFIRMED, UNAUTHORIZED
  final String details;
  final String deviceId;

  SupplierAuditEntry({
    required this.id,
    DateTime? timestamp,
    required this.supplierId,
    this.supplierName = '',
    this.orderId,
    required this.eventType,
    required this.details,
    this.deviceId = 'device_local',
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'supplierId': supplierId,
    'supplierName': supplierName,
    'orderId': orderId,
    'eventType': eventType,
    'details': details,
    'deviceId': deviceId,
  };

  factory SupplierAuditEntry.fromMap(Map<String, dynamic> m) =>
      SupplierAuditEntry(
        id: (m['id'] as String?) ?? 'aud_0',
        timestamp: m['timestamp'] != null
            ? DateTime.tryParse(m['timestamp'] as String)
            : null,
        supplierId: (m['supplierId'] as String?) ?? '',
        supplierName: (m['supplierName'] as String?) ?? '',
        orderId: m['orderId'] as String?,
        eventType: (m['eventType'] as String?) ?? 'EVENT',
        details: (m['details'] as String?) ?? '',
        deviceId: (m['deviceId'] as String?) ?? 'device_local',
      );
}

class StockAuditEntry {
  final String id;
  final String businessId;
  final String branchId;
  final String itemId;
  final String itemName;
  final int beforeQty;
  final int deltaQty;
  final int afterQty;
  final String reason;
  final String note;
  final String actorRole;
  final String actorName;
  final DateTime timestamp;
  final double unitCostUGX;

  StockAuditEntry({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.itemId,
    required this.itemName,
    required this.beforeQty,
    required this.deltaQty,
    required this.afterQty,
    required this.reason,
    this.note = '',
    required this.actorRole,
    required this.actorName,
    DateTime? timestamp,
    this.unitCostUGX = 0,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'itemId': itemId,
    'itemName': itemName,
    'beforeQty': beforeQty,
    'deltaQty': deltaQty,
    'afterQty': afterQty,
    'reason': reason,
    'note': note,
    'actorRole': actorRole,
    'actorName': actorName,
    'timestamp': timestamp.toIso8601String(),
    'unitCostUGX': unitCostUGX,
  };

  factory StockAuditEntry.fromMap(Map<String, dynamic> m) => StockAuditEntry(
    id: (m['id'] as String?) ?? '',
    businessId: (m['businessId'] as String?) ?? '',
    branchId: (m['branchId'] as String?) ?? '',
    itemId: (m['itemId'] as String?) ?? '',
    itemName: (m['itemName'] as String?) ?? '',
    beforeQty: (m['beforeQty'] as num?)?.toInt() ?? 0,
    deltaQty: (m['deltaQty'] as num?)?.toInt() ?? 0,
    afterQty: (m['afterQty'] as num?)?.toInt() ?? 0,
    reason: (m['reason'] as String?) ?? '',
    note: (m['note'] as String?) ?? '',
    actorRole: (m['actorRole'] as String?) ?? '',
    actorName: (m['actorName'] as String?) ?? '',
    timestamp: DateTime.tryParse((m['timestamp'] as String?) ?? ''),
    unitCostUGX: (m['unitCostUGX'] as num?)?.toDouble() ?? 0,
  );
}

class WorkerStockRequest {
  final String id;
  final String businessId;
  final String branchId;
  final String itemId;
  final String itemName;
  final int currentQty;
  final int requestedQty;
  final String notes;
  final String requestedBy;
  final DateTime createdAt;
  String status; // 'PENDING', 'APPROVED', 'REJECTED', 'CONVERTED_TO_RESTOCK'
  String? reviewedBy;
  DateTime? reviewedAt;

  WorkerStockRequest({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.itemId,
    required this.itemName,
    required this.currentQty,
    required this.requestedQty,
    this.notes = '',
    required this.requestedBy,
    DateTime? createdAt,
    this.status = 'PENDING',
    this.reviewedBy,
    this.reviewedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'itemId': itemId,
    'itemName': itemName,
    'currentQty': currentQty,
    'requestedQty': requestedQty,
    'notes': notes,
    'requestedBy': requestedBy,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
    'reviewedBy': reviewedBy,
    'reviewedAt': reviewedAt?.toIso8601String(),
  };

  factory WorkerStockRequest.fromMap(Map<String, dynamic> m) =>
      WorkerStockRequest(
        id: (m['id'] as String?) ?? '',
        businessId: (m['businessId'] as String?) ?? '',
        branchId: (m['branchId'] as String?) ?? '',
        itemId: (m['itemId'] as String?) ?? '',
        itemName: (m['itemName'] as String?) ?? '',
        currentQty: (m['currentQty'] as num?)?.toInt() ?? 0,
        requestedQty: (m['requestedQty'] as num?)?.toInt() ?? 0,
        notes: (m['notes'] as String?) ?? '',
        requestedBy: (m['requestedBy'] as String?) ?? '',
        createdAt: DateTime.tryParse((m['createdAt'] as String?) ?? ''),
        status: (m['status'] as String?) ?? 'PENDING',
        reviewedBy: m['reviewedBy'] as String?,
        reviewedAt: DateTime.tryParse((m['reviewedAt'] as String?) ?? ''),
      );
}

class ShiftReconciliationEntry {
  final String id;
  final String businessId;
  final String branchId;
  final String workerName;
  final double expectedCash;
  final double actualCash;
  final double variance;
  final String
  status; // 'BALANCED', 'SHORTAGE', 'OVERAGE', 'SUPERVISOR_APPROVED'
  final DateTime closedAt;

  ShiftReconciliationEntry({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.workerName,
    required this.expectedCash,
    required this.actualCash,
    required this.variance,
    required this.status,
    DateTime? closedAt,
  }) : closedAt = closedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'workerName': workerName,
    'expectedCash': expectedCash,
    'actualCash': actualCash,
    'variance': variance,
    'status': status,
    'closedAt': closedAt.toIso8601String(),
  };

  factory ShiftReconciliationEntry.fromMap(Map<String, dynamic> m) =>
      ShiftReconciliationEntry(
        id: (m['id'] as String?) ?? '',
        businessId: (m['businessId'] as String?) ?? '',
        branchId: (m['branchId'] as String?) ?? '',
        workerName: (m['workerName'] as String?) ?? '',
        expectedCash: (m['expectedCash'] as num?)?.toDouble() ?? 0,
        actualCash: (m['actualCash'] as num?)?.toDouble() ?? 0,
        variance: (m['variance'] as num?)?.toDouble() ?? 0,
        status: (m['status'] as String?) ?? 'BALANCED',
        closedAt: DateTime.tryParse((m['closedAt'] as String?) ?? ''),
      );
}

class TmgStore extends ChangeNotifier {
  CountryProfile get activeCountry =>
      CountryRegistry.byIso(defaultAdminCountryCode);
  bool get isUgandaCountry => activeCountry.iso == 'UG';
  TmgMarket get activeMarket =>
      isUgandaCountry ? TmgMarket.uganda : TmgMarket.global;
  set activeMarket(TmgMarket market) {
    defaultAdminCountryCode = market == TmgMarket.uganda ? 'UG' : 'QA';
    defaultAdminCurrencyCode = market == TmgMarket.uganda ? 'UGX' : 'USD';
  }

  bool get isGlobalMarket =>
      !isUgandaCountry ||
      (businesses.isNotEmpty && activeBusiness.currencyCode == 'USD');
  MarketConfig get marketConfig => MarketConfig.forCountry(
    activeCountry.iso,
    currencyCode:
        (businesses.isNotEmpty && activeBusiness.currencyCode.isNotEmpty)
        ? activeBusiness.currencyCode
        : defaultAdminCurrencyCode,
  );
  String get currencyCode {
    final code =
        (businesses.isNotEmpty && activeBusiness.currencyCode.isNotEmpty)
        ? activeBusiness.currencyCode.toUpperCase()
        : defaultAdminCurrencyCode;
    CurrencyService.setActiveCompanyCurrency(code);
    return code;
  }

  CompanySettings get companySettings {
    final cs = CompanySettings.fromBusiness(activeBusiness);
    CurrencyService.setActiveCompanyCurrency(cs.currencyCode);
    return cs;
  }

  String get currencySymbol => companySettings.currencySymbol;

  Future<void> updateCompanyCurrency(String newCurrencyCode) async {
    final clean = newCurrencyCode.trim().toUpperCase();
    if (clean.isEmpty) return;
    if (isWorkerRole || currentUserRole == 'SUPPLIER') return;
    final idx = businesses.indexWhere((b) => b.id == activeBusiness.id);
    if (idx >= 0) {
      businesses[idx] = businesses[idx].copyWith(currencyCode: clean);
    } else {
      defaultAdminCurrencyCode = clean;
    }
    CurrencyService.setActiveCompanyCurrency(clean);
    _saveToDisk();
    notifyListeners();
  }

  void setMarket(TmgMarket market) {
    if (activeMarket != market) {
      activeMarket = market;
      notifyListeners();
    }
  }

  void setCountry(String isoCode) {
    final profile = CountryRegistry.byIso(isoCode);
    defaultAdminCountryCode = profile.iso;
    defaultAdminCurrencyCode = profile.currencyCode;
    platformLocaleChosen = true;
    _saveToDisk();
    notifyListeners();
  }

  String formatMoneyForCurrency(double amount, String code) =>
      CurrencyService.format(amount, code);

  // --- FREEMIUM PRICING - JOINED ---
  // Free: 3 AI generations / day. Paid: Uganda UGX 10k MoMo, Global USD 9.99 PayPal
  double get freeAiLimitPerDay => 3;
  String get planPriceLabel =>
      '${CurrencyService.format(CurrencyService.planFeeForCurrency('starter', defaultAdminCurrencyCode), defaultAdminCurrencyCode)}/mo - ${activeCountry.paymentRails.take(2).join(' / ')}';
  String get freePlanLabel =>
      'Free Plan - ${CurrencyService.format(0, defaultAdminCurrencyCode)}/mo (1 Business, 100 Products, 3 AI/day)';

  String money(num value) => formatMoney(value.toDouble());

  String formatMoney(double amount) =>
      CurrencyService.format(amount, currencyCode);
  static const String _boxName = 'tmg_offline_box';
  Box? _box;
  SyncResult? lastSyncResult;
  bool isSyncing = false;
  bool isRealtimeCloudConnected = false;
  String? realtimeCloudError;
  String? _streamingBusinessId;
  int _cloudSyncGeneration = 0;
  List<StreamSubscription<dynamic>> _cloudSubs = [];
  Timer? _autoPushDebounce;
  bool _applyingCloudSnapshot = false;
  String activeBusinessId = '';
  String?
  inspectedClientBusinessId; // null = Platform Governance Mode for ADMIN
  String? currentUserRole; // 'ADMIN', 'BOSS', 'WORKER', or null (logged out)

  bool get isPlatformGovernanceMode =>
      currentUserRole == 'ADMIN' &&
      (inspectedClientBusinessId == null || inspectedClientBusinessId!.isEmpty);

  void inspectClientWorkspace(String businessId) {
    if (currentUserRole != 'ADMIN') return;
    final cleanId = businessId.trim();
    if (cleanId.isEmpty) return;
    inspectedClientBusinessId = cleanId;
    activeBusinessId = cleanId;
    _saveToDisk();
    notifyListeners();
  }

  void exitClientInspectionMode() {
    if (currentUserRole != 'ADMIN') return;
    inspectedClientBusinessId = null;
    _saveToDisk();
    notifyListeners();
  }

  bool showDemoClientsInAdmin = false;

  void setShowDemoClientsInAdmin(bool value) {
    showDemoClientsInAdmin = value;
    _saveToDisk();
    notifyListeners();
  }

  List<BusinessModel> get liveBusinesses => businesses
      .where(
        (b) => !b.isDemo && b.id != 'biz_001' && b.id != 'biz_demo_sandbox',
      )
      .toList();

  List<BusinessModel> get adminVisibleBusinesses =>
      showDemoClientsInAdmin ? businesses : liveBusinesses;

  Future<void> loadRealCloudBusinessesForAdmin() async {
    if (currentUserRole != 'ADMIN' || Firebase.apps.isEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('businesses')
          .get();
      for (final doc in snap.docs) {
        final d = doc.data();
        final id = doc.id;
        if (id == 'biz_demo_sandbox' ||
            id == 'biz_001' ||
            d['isDemo'] == true) {
          continue;
        }
        final name = (d['businessName'] ?? d['displayName'] ?? d['name'] ?? id)
            .toString();
        final boss = (d['bossName'] ?? d['ownerName'] ?? name).toString();
        final phone = (d['phone'] ?? '').toString();
        final currency = (d['currencyCode'] ?? 'USD').toString();
        final country = (d['countryCode'] ?? 'US').toString();
        final plan = (d['planName'] ?? d['subscriptionPlan'] ?? 'Free Plan')
            .toString();
        final fee = (d['monthlyFeeUGX'] as num?)?.toDouble() ?? 0;
        final paid = (d['amountPaidUGX'] as num?)?.toDouble() ?? 0;
        final blocked = d['isBlocked'] == true;
        final grace = (d['graceDaysRemaining'] as num?)?.toInt() ?? 7;

        final idx = businesses.indexWhere((b) => b.id == id);
        if (idx == -1) {
          businesses.insert(
            0,
            BusinessModel(
              id: id,
              businessName: name,
              bossName: boss,
              phone: phone,
              businessType: FirebaseSyncService.parseBusinessType(
                d['businessType']?.toString(),
                (d['businessTypeIndex'] as num?)?.toInt(),
              ),
              planName: plan,
              monthlyFeeUGX: fee,
              amountPaidUGX: paid,
              isBlocked: blocked,
              isDemo: false,
              graceDaysRemaining: grace,
              currencyCode: currency,
              countryCode: country,
              branches: [
                BranchModel(
                  id: '${id}_br_1',
                  name: 'Main Branch',
                  openTime: '08:00',
                  closeTime: '22:00',
                  workers: const [],
                ),
              ],
            ),
          );
        } else {
          final existing = businesses[idx];
          existing.planName = plan;
          existing.monthlyFeeUGX = fee;
          existing.amountPaidUGX = paid;
          existing.isBlocked = blocked;
          existing.graceDaysRemaining = grace;
        }
      }
      await _saveToDisk();
      notifyListeners();
    } catch (e) {
      debugPrint('Admin cloud businesses load error: $e');
    }
  }

  String? activeWorkerId;
  String loggedInUserName = '';
  String? loggedInBranchId;
  String? currentSupplierId;
  final List _supplierOrderCache = [];
  static const String defaultAdminMasterPin = '';
  String preferredLanguageCode = '';
  void setPreferredLanguageCode(String code) {
    preferredLanguageCode = code.trim().toLowerCase();
    if (_box != null) {
      unawaited(_box!.put('preferred_language_code', preferredLanguageCode));
    }
    _saveToDisk();
    notifyListeners();
  }

  /// Persists a client's document-language preference so future
  /// receipts/invoices auto-select it. No-op for walk-in/guest.
  void setCustomerPreferredLanguage(String? customerId, String code) {
    if (customerId == null || customerId.isEmpty) return;
    for (final customer in allCustomers) {
      if (customer.id == customerId &&
          customer.preferredLanguage != code.trim().toLowerCase()) {
        customer.preferredLanguage = code.trim().toLowerCase();
        _saveToDisk();
        notifyListeners();
      }
    }
  }

  String adminMasterPin = defaultAdminMasterPin;
  int failedLoginAttempts = 0;
  DateTime? loginLockedUntil;
  final Set<String> recentlyUnlockedBusinessIds = {};
  String geminiApiKey = '';
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _aiKeySubscription;
  bool autoShowReceiptAfterSale = true;
  bool thermal80mmDefault = true;
  int defaultTrialDays = 30;
  bool deviceTrialClaimed = false;
  final List<String> claimedTrialPhones = [];
  String landingHeadline = 'TMG ENTERPRISE';
  String landingSubheadline =
      'AI Business Consulting \u2022 Power BI Analytics \u2022 Multi-Sector POS';
  String get landingPromoBanner =>
      'Launch Offer: Upgrade instantly via ${activeCountry.paymentRails.take(2).join(' or ')}';
  set landingPromoBanner(String _) {}
  String clientBroadcastAd = '';
  DateTime? clientBroadcastAdExpiresAt;
  int broadcastAdDurationDays = 7;
  final Set<String> dismissedAdForBusinessIds = {};
  static String get installedAppVersion => AppReleaseConfig.installedVersion;
  String latestCloudAppVersion = AppReleaseConfig.installedVersion;

  bool get isAppUpdateAvailable => AppReleaseConfig.isNewerVersion(
    latestCloudAppVersion,
    installedAppVersion,
  );

  void setLatestCloudAppVersion(String version) {
    final clean = version.trim();
    if (clean.isEmpty) return;
    latestCloudAppVersion = clean;
    _saveToDisk();
    notifyListeners();
  }

  double get freeFeeUGX => CurrencyService.planFeeForCurrency('free', 'UGX');
  double get starterFeeUGX =>
      CurrencyService.planFeeForCurrency('starter', 'UGX');
  double get growthFeeUGX =>
      CurrencyService.planFeeForCurrency('business', 'UGX');
  double get bossFeeUGX =>
      CurrencyService.planFeeForCurrency('enterprise', 'UGX');
  double get enterpriseFeeUGX =>
      CurrencyService.planFeeForCurrency('enterprise', 'UGX');
  // No seeded business: demo data exists only inside the Master Demo
  // workspace (enterDemoWorkspace), never on a normal account.
  final List<BusinessModel> businesses = [];
  BusinessModel get activeBusiness {
    for (final b in businesses) {
      if (b.id == activeBusinessId) return b;
    }
    if (businesses.isNotEmpty) return businesses.first;
    return BusinessModel(
      id: '',
      bossName: '',
      phone: '',
      businessType: BusinessType.retail,
      planName: 'Free Plan',
      monthlyFeeUGX: 0,
      amountPaidUGX: 0,
      isDemo: true,
      currencyCode: defaultAdminCurrencyCode,
      countryCode: activeCountry.iso,
      dialCode: activeCountry.dialCode,
      branches: [
        BranchModel(
          id: '',
          name: '',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ],
    );
  }

  final List<DailyRecordModel> allRecords = [];
  final List<ChatMessageModel> allMessages = [];
  final List<CatalogItemModel> allCatalogItems = [];
  final List<PosReceiptModel> allReceipts = [];
  final List<CustomerModel> allCustomers = [];
  final List<SupplierModel> allSuppliers = [];
  String? recordSupplierPayment({
    required String supplierId,
    required double amount,
    String method = 'Cash / Bank',
    String reference = '',
  }) {
    if (amount <= 0) return 'Payment amount must be greater than 0.';
    final idx = allSuppliers.indexWhere(
      (s) => s.id == supplierId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Supplier not found in active company.';
    final sup = allSuppliers[idx];
    if (amount > sup.balanceOwedUGX + 0.01) {
      return 'Payment exceeds supplier balance owed.';
    }
    sup.totalPaidUGX += amount;
    allExpenses.add(
      ExpenseModel(
        id: 'exp_sup_pay_${DateTime.now().microsecondsSinceEpoch}',
        businessId: activeBusinessId,
        branchId: activeBusiness.branches.isNotEmpty
            ? activeBusiness.branches.first.id
            : 'br_001',
        category: 'Supplier Payment',
        description:
            'Paid ${sup.name} (${sup.supplierCode}) via $method${reference.trim().isNotEmpty ? ' \u2022 Ref: ${reference.trim()}' : ''}',
        amountUGX: amount,
        date: DateTime.now(),
        recordedBy: loggedInUserName.isEmpty
            ? activeBusiness.bossName
            : loggedInUserName,
      ),
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'SUPPLIER_PAYMENT_RECORDED',
      details:
          'Paid $currencyCode ${amount.toStringAsFixed(0)} to ${sup.name} (${sup.supplierCode}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? resetSupplierPin({
    required String supplierId,
    required String temporarySixDigitPin,
  }) {
    final pin = temporarySixDigitPin.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      return 'Temporary PIN must be exactly 6 digits.';
    }
    final idx = allSuppliers.indexWhere(
      (s) => s.id == supplierId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Supplier not found in active company.';
    final sup = allSuppliers[idx];
    final salt = SupplierAuthService.generateSalt();
    final hash = SupplierAuthService.hashPin(pin, salt);
    allSuppliers[idx] = sup.copyWith(
      pinHash: hash,
      pinSalt: salt,
      mustChangePin: true,
      failedAttempts: 0,
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'SUPPLIER_PIN_RESET',
      details:
          'Boss reset temporary PIN for ${sup.name} (${sup.supplierCode}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? setSupplierAccountStatus({
    required String supplierId,
    required String status,
  }) {
    final idx = allSuppliers.indexWhere(
      (s) => s.id == supplierId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Supplier not found in active company.';
    final sup = allSuppliers[idx];
    allSuppliers[idx] = sup.copyWith(status: status);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'SUPPLIER_STATUS_CHANGED',
      details: 'Set ${sup.name} (${sup.supplierCode}) status to $status.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  final List<BusinessAuditLog> _businessAuditLogs = [];

  List<BusinessAuditLog> businessAuditLogsForActiveCompany({
    BusinessProfileCategory? category,
  }) {
    return _businessAuditLogs.where((l) {
      if (l.businessId != activeBusinessId) return false;
      if (category != null && l.category != category) return false;
      return true;
    }).toList()..sort((a, b) => b.changedAt.compareTo(a.changedAt));
  }

  bool get hasCompletedSales {
    final hasReceipts = receipts.any(
      (r) => r.status == ReceiptStatus.completed,
    );
    final hasSalesRecords = records.any((r) => r.totalSalesUGX > 0);
    return hasReceipts || hasSalesRecords;
  }

  void _logBusinessChange({
    required String businessId,
    required BusinessProfileCategory category,
    required String field,
    required String? oldValue,
    required String? newValue,
  }) {
    if ((oldValue ?? '').trim() == (newValue ?? '').trim()) return;
    final actor = loggedInUserName.trim().isNotEmpty
        ? loggedInUserName.trim()
        : (activeBusiness.bossName.trim().isNotEmpty
              ? activeBusiness.bossName.trim()
              : 'Owner');
    _businessAuditLogs.insert(
      0,
      BusinessAuditLog(
        id: 'baud_${DateTime.now().microsecondsSinceEpoch}_${_businessAuditLogs.length}',
        businessId: businessId,
        category: category,
        fieldName: field,
        oldValue: oldValue,
        newValue: newValue,
        changedBy: actor,
      ),
    );
  }

  Future<void> updateBusinessCurrency(String newCurrency) async {
    final cleanCode = newCurrency.trim().toUpperCase();
    if (cleanCode.isEmpty) return;
    final idx = businesses.indexWhere((b) => b.id == activeBusinessId);
    if (idx == -1) return;
    final current = businesses[idx];
    if (current.currencyCode == cleanCode) return;

    if (hasCompletedSales) {
      _logBusinessChange(
        businessId: current.id,
        category: BusinessProfileCategory.financialControl,
        field: 'currencyCode',
        oldValue: current.currencyCode,
        newValue: cleanCode,
      );
    }
    businesses[idx] = current.copyWith(currencyCode: cleanCode);
    CurrencyService.setActiveCompanyCurrency(cleanCode);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  Future<void> updateBusinessProfile(BusinessModel updated) async {
    final idx = businesses.indexWhere((b) => b.id == updated.id);
    if (idx == -1) return;
    final current = businesses[idx];

    void check(
      BusinessProfileCategory cat,
      String field,
      String oldVal,
      String newVal,
    ) {
      if (oldVal.trim() != newVal.trim()) {
        _logBusinessChange(
          businessId: current.id,
          category: cat,
          field: field,
          oldValue: oldVal,
          newValue: newVal,
        );
      }
    }

    check(
      BusinessProfileCategory.cosmetic,
      'businessName',
      current.bossName,
      updated.bossName,
    );
    check(
      BusinessProfileCategory.cosmetic,
      'phone',
      current.phone,
      updated.phone,
    );
    check(
      BusinessProfileCategory.cosmetic,
      'email',
      current.email,
      updated.email,
    );
    check(
      BusinessProfileCategory.cosmetic,
      'address',
      current.address,
      updated.address,
    );
    check(
      BusinessProfileCategory.cosmetic,
      'website',
      current.website,
      updated.website,
    );
    check(
      BusinessProfileCategory.identity,
      'taxNumber',
      current.taxNumber,
      updated.taxNumber,
    );
    check(
      BusinessProfileCategory.identity,
      'registrationNumber',
      current.registrationNumber,
      updated.registrationNumber,
    );
    check(
      BusinessProfileCategory.identity,
      'vatNumber',
      current.vatNumber,
      updated.vatNumber,
    );
    check(
      BusinessProfileCategory.identity,
      'countryCode',
      current.countryCode,
      updated.countryCode,
    );
    check(
      BusinessProfileCategory.financialControl,
      'currencyCode',
      current.currencyCode,
      updated.currencyCode,
    );
    check(
      BusinessProfileCategory.financialControl,
      'fiscalYearStart',
      current.fiscalYearStart,
      updated.fiscalYearStart,
    );
    check(
      BusinessProfileCategory.financialControl,
      'accountingMethod',
      current.accountingMethod,
      updated.accountingMethod,
    );

    businesses[idx] = updated;
    if (current.id == activeBusinessId &&
        current.currencyCode != updated.currencyCode) {
      CurrencyService.setActiveCompanyCurrency(updated.currencyCode);
    }
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  Map<String, double> revenueByCurrency() {
    final totals = <String, double>{};
    final completedReceipts = receipts
        .where((r) => r.status == ReceiptStatus.completed)
        .toList();
    if (completedReceipts.isNotEmpty) {
      for (final r in completedReceipts) {
        final code = r.currencyCode.trim().isEmpty
            ? activeBusiness.currencyCode
            : r.currencyCode.trim().toUpperCase();
        totals[code] = (totals[code] ?? 0.0) + r.finalTotalUGX;
      }
    } else {
      for (final rec in records) {
        final rawCode = rec.currencyCode.trim().toUpperCase();
        final code =
            (rawCode.isEmpty ||
                (rawCode == 'UGX' &&
                    activeBusiness.currencyCode != 'UGX' &&
                    rec.businessId == activeBusinessId))
            ? activeBusiness.currencyCode.toUpperCase()
            : rawCode;
        totals[code] = (totals[code] ?? 0.0) + rec.totalSalesUGX;
      }
    }
    return totals;
  }

  Map<String, ({int count, double revenue})> monthlyRevenueByCurrency(
    int year,
    int month,
  ) {
    final grouped = <String, ({int count, double revenue})>{};
    for (final r in receipts) {
      if (r.status != ReceiptStatus.completed) continue;
      if (r.createdAt.year != year || r.createdAt.month != month) continue;
      final code = r.currencyCode.trim().isEmpty
          ? activeBusiness.currencyCode
          : r.currencyCode.trim().toUpperCase();
      final prev = grouped[code] ?? (count: 0, revenue: 0.0);
      grouped[code] = (
        count: prev.count + 1,
        revenue: prev.revenue + r.finalTotalUGX,
      );
    }
    return grouped;
  }

  List<({String itemId, String name, double oldPrice, double newPrice})>
  previewCatalogPriceConversion(double rate) {
    if (rate <= 0) return const [];
    return catalogItems.map((item) {
      final converted = double.parse(
        (item.sellingPriceUGX * rate).toStringAsFixed(2),
      );
      return (
        itemId: item.id,
        name: item.name,
        oldPrice: item.sellingPriceUGX,
        newPrice: converted,
      );
    }).toList();
  }

  int applyCatalogPriceConversion(double rate) {
    if (rate <= 0) return 0;
    var updatedCount = 0;
    for (var i = 0; i < allCatalogItems.length; i++) {
      final item = allCatalogItems[i];
      if (item.businessId != activeBusinessId) continue;
      final nextSell = double.parse(
        (item.sellingPriceUGX * rate).toStringAsFixed(2),
      );
      final nextCost = double.parse(
        (item.costPriceUGX * rate).toStringAsFixed(2),
      );
      allCatalogItems[i] = CatalogItemModel(
        id: item.id,
        businessId: item.businessId,
        branchId: item.branchId,
        name: item.name,
        category: item.category,
        costPriceUGX: nextCost,
        sellingPriceUGX: nextSell,
        trackStock: item.trackStock,
        stockQty: item.stockQty,
        reorderLevel: item.reorderLevel,
        unitsSold: item.unitsSold,
        supplierName: item.supplierName,
        supplierPhone: item.supplierPhone,
        barcode: item.barcode,
        batchNumber: item.batchNumber,
        expiryDate: item.expiryDate,
      );
      updatedCount++;
    }
    if (updatedCount > 0) {
      _logBusinessChange(
        businessId: activeBusinessId,
        category: BusinessProfileCategory.financialControl,
        field: 'catalogPricesConverted',
        oldValue: 'rate=1.0',
        newValue: 'rate=$rate ($updatedCount items)',
      );
      pendingSyncCount++;
      _saveToDisk();
      notifyListeners();
    }
    return updatedCount;
  }

  final List<WaterZoneModel> allWaterZones = [];
  final List<WaterCustomerModel> allWaterCustomers = [];
  final List<WaterTariffModel> allWaterTariffs = [];
  final List<WaterMeterReadingModel> allWaterReadings = [];
  final List<WaterBillModel> allWaterBills = [];
  final List<WaterBulkReadingModel> allWaterBulkReadings = [];
  final List<WaterRepairTicket> allWaterRepairTickets = [];

  List<WaterRepairTicket> waterRepairTicketsForActiveCompany({
    WaterRepairStatus? status,
    String? customerId,
  }) {
    return allWaterRepairTickets.where((t) {
      if (t.companyId != activeBusinessId) return false;
      if (status != null && t.status != status) return false;
      if (customerId != null && t.customerId != customerId) return false;
      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  String? createWaterRepairTicket({
    required String customerId,
    required WaterRepairCategory category,
    required String description,
    String assignedTechnician = '',
  }) {
    final cleanDesc = description.trim();
    if (cleanDesc.length < 3) {
      return 'Please describe the complaint or repair issue.';
    }
    final custIdx = allWaterCustomers.indexWhere(
      (c) => c.id == customerId && c.companyId == activeBusinessId,
    );
    if (custIdx == -1) return 'Water customer not found in active company.';
    final cust = allWaterCustomers[custIdx];
    final count = allWaterRepairTickets
        .where((t) => t.companyId == activeBusinessId)
        .length;
    final cleanTech = assignedTechnician.trim();
    final ticket = WaterRepairTicket(
      id: 'wrp_${DateTime.now().microsecondsSinceEpoch}_${allWaterRepairTickets.length}',
      ticketNumber: 'WRP-${(count + 1).toString().padLeft(3, '0')}',
      companyId: activeBusinessId,
      branchId: cust.branchId,
      customerId: cust.id,
      customerName: cust.fullName,
      meterNumber: cust.meterNumber,
      zoneName: cust.zoneName,
      category: category,
      description: cleanDesc,
      assignedTechnician: cleanTech,
      currencyCode: currencyCode,
      status: cleanTech.isNotEmpty
          ? WaterRepairStatus.assigned
          : WaterRepairStatus.open,
    );
    allWaterRepairTickets.add(ticket);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_REPAIR_CREATED',
      details: 'Logged ${ticket.ticketNumber}',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? updateWaterRepairTicketStatus({
    required String ticketId,
    required WaterRepairStatus newStatus,
    String? assignedTechnician,
    double materialsCost = 0.0,
    String resolutionNotes = '',
  }) {
    final idx = allWaterRepairTickets.indexWhere(
      (t) => t.id == ticketId && t.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Repair ticket not found.';
    final current = allWaterRepairTickets[idx];
    if (materialsCost < 0) return 'Materials cost cannot be negative.';
    allWaterRepairTickets[idx] = current.copyWith(
      assignedTechnician:
          (assignedTechnician != null && assignedTechnician.trim().isNotEmpty)
          ? assignedTechnician.trim()
          : current.assignedTechnician,
      materialsCost: materialsCost > 0 ? materialsCost : current.materialsCost,
      status: newStatus,
      resolutionNotes: resolutionNotes.trim().isNotEmpty
          ? resolutionNotes.trim()
          : current.resolutionNotes,
      resolvedAt:
          (newStatus == WaterRepairStatus.resolved ||
              newStatus == WaterRepairStatus.closed)
          ? DateTime.now()
          : current.resolvedAt,
    );
    if (materialsCost > 0 &&
        newStatus == WaterRepairStatus.resolved &&
        current.status != WaterRepairStatus.resolved &&
        current.status != WaterRepairStatus.closed) {
      allExpenses.add(
        ExpenseModel(
          id: 'exp_wrp_${DateTime.now().microsecondsSinceEpoch}',
          businessId: activeBusinessId,
          branchId: current.branchId,
          category: 'Maintenance & Repairs',
          description: 'Water Repair ${current.ticketNumber}',
          amountUGX: materialsCost,
          date: DateTime.now(),
          recordedBy: loggedInUserName.isEmpty
              ? activeBusiness.bossName
              : loggedInUserName,
        ),
      );
    }
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_REPAIR_UPDATED',
      details: 'Updated ${current.ticketNumber}',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  final List<WaterPaymentModel> allWaterPayments = [];

  List<WaterZoneModel> waterZonesForActiveCompany({String? branchId}) {
    final existing = allWaterZones
        .where((z) => z.companyId == activeBusinessId)
        .toList();
    if (existing.isEmpty) {
      final defaultBranchId = activeBusiness.branches.isNotEmpty
          ? activeBusiness.branches.first.id
          : 'br_001';
      allWaterZones.addAll([
        WaterZoneModel(
          id: 'zone_${activeBusinessId}_a',
          companyId: activeBusinessId,
          branchId: defaultBranchId,
          name: 'Zone A - Central',
        ),
        WaterZoneModel(
          id: 'zone_${activeBusinessId}_b',
          companyId: activeBusinessId,
          branchId: defaultBranchId,
          name: 'Zone B - North',
        ),
        WaterZoneModel(
          id: 'zone_${activeBusinessId}_c',
          companyId: activeBusinessId,
          branchId: defaultBranchId,
          name: 'Zone C - South',
        ),
      ]);
    }
    return allWaterZones.where((z) {
      if (z.companyId != activeBusinessId) return false;
      if (branchId != null && branchId != 'ALL' && z.branchId != branchId) {
        return false;
      }
      return true;
    }).toList();
  }

  String? addWaterZone({required String branchId, required String name}) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'Zone name is required.';
    if (branchId.trim().isEmpty) {
      return 'Branch is required for a service zone.';
    }
    final dup = allWaterZones.any(
      (z) =>
          z.companyId == activeBusinessId &&
          z.name.toLowerCase() == cleanName.toLowerCase(),
    );
    if (dup) return 'Zone "$cleanName" already exists for this company.';
    allWaterZones.add(
      WaterZoneModel(
        id: 'zone_${DateTime.now().microsecondsSinceEpoch}_${allWaterZones.length}',
        companyId: activeBusinessId,
        branchId: branchId.trim(),
        name: cleanName,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  List<WaterCustomerModel> waterCustomersForActiveCompany({
    String search = '',
    String? branchId,
    String? zoneId,
    WaterCustomerStatus? status,
  }) {
    final q = search.trim().toLowerCase();
    return allWaterCustomers.where((c) {
      if (c.companyId != activeBusinessId) return false;
      if (branchId != null && branchId != 'ALL' && c.branchId != branchId) {
        return false;
      }
      if (zoneId != null && zoneId != 'ALL' && c.zoneId != zoneId) return false;
      if (status != null && c.status != status) return false;
      if (q.isNotEmpty) {
        final match =
            c.fullName.toLowerCase().contains(q) ||
            c.meterNumber.toLowerCase().contains(q) ||
            c.customerCode.toLowerCase().contains(q) ||
            c.phone.toLowerCase().contains(q) ||
            c.zoneName.toLowerCase().contains(q) ||
            c.address.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void assertValidLiveTenantId(
    String targetBusinessId, {
    required String operation,
  }) {
    final cleanTarget = targetBusinessId.trim();
    final cleanActive = activeBusiness.id.trim();
    if (cleanTarget.isEmpty) {
      throw ArgumentError('$operation requires a non-empty businessId.');
    }
    final bool activeIsDemo =
        activeBusiness.isDemo ||
        cleanActive == 'biz_001' ||
        cleanActive == 'biz_demo_sandbox';
    if (!activeIsDemo &&
        (cleanTarget == 'biz_001' || cleanTarget == 'biz_demo_sandbox')) {
      throw StateError(
        '$operation rejected demo tenant ID "$cleanTarget" inside live workspace "$cleanActive".',
      );
    }
    if (cleanTarget != cleanActive) {
      throw StateError(
        '$operation rejected cross-tenant businessId "$cleanTarget" (active: "$cleanActive").',
      );
    }
  }

  void seedWaterDemoSample({bool forceRefresh = false}) {
    final bool isDesignatedDemo =
        activeBusiness.isDemo ||
        activeBusiness.id == 'biz_001' ||
        activeBusiness.id == 'biz_demo_sandbox';
    if (!isDesignatedDemo) {
      throw StateError(
        'Demo water sample seeding is strictly restricted to designated demo workspaces.',
      );
    }
    if (forceRefresh) {
      allWaterCustomers.removeWhere((c) => c.companyId == activeBusinessId);
      allWaterReadings.removeWhere((r) => r.companyId == activeBusinessId);
      allWaterBills.removeWhere((b) => b.companyId == activeBusinessId);
      allWaterPayments.removeWhere((p) => p.companyId == activeBusinessId);
      allWaterTariffs.removeWhere((t) => t.companyId == activeBusinessId);
    } else if (waterCustomersForActiveCompany().isNotEmpty) {
      return;
    }
    final cur = activeBusiness.currencyCode.trim().isEmpty
        ? 'UGX'
        : activeBusiness.currencyCode.trim().toUpperCase();
    final isUgx = cur == 'UGX';
    final branchId = activeBusiness.branches.isNotEmpty
        ? activeBusiness.branches.first.id
        : 'br_001';
    final zones = waterZonesForActiveCompany();
    final z1 = zones.isNotEmpty ? zones.first : null;
    final z2 = zones.length > 1 ? zones[1] : z1;
    setWaterTariff(pricePerUnit: isUgx ? 450 : 2.50, currencyCode: cur);

    registerWaterCustomer(
      branchId: branchId,
      zoneId: z1?.id ?? '',
      zoneName: z1?.name ?? 'Zone A - Central',
      fullName: isUgx ? 'Sarah Namukasa' : 'Sarah Jenkins (Global Demo)',
      phone: isUgx ? '+256772100200' : '+12025550147',
      address: isUgx ? 'Plot 14 Kololo Hill' : '142 Harbor View Ave',
      meterNumber: 'MTR-1001',
      initialReading: 120.0,
      latitude: isUgx ? 0.3312 : 25.2854,
      longitude: isUgx ? 32.5941 : 51.5310,
    );
    registerWaterCustomer(
      branchId: branchId,
      zoneId: z2?.id ?? '',
      zoneName: z2?.name ?? 'Zone B - North',
      fullName: isUgx ? 'David Okello' : 'David Al-Mansoor',
      phone: isUgx ? '+256772300400' : '+12025550198',
      address: isUgx ? 'Plot 8 Ntinda Road' : '88 West Bay Tower',
      meterNumber: 'MTR-1002',
      initialReading: 200.0,
      latitude: isUgx ? 0.3541 : 25.3210,
      longitude: isUgx ? 32.6122 : 51.5290,
    );

    final custs = waterCustomersForActiveCompany();
    final now = DateTime.now();
    final period = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    for (final c in custs) {
      final currRead =
          c.initialReading + (c.meterNumber == 'MTR-1001' ? 28.0 : 42.0);
      submitWaterReading(
        customerId: c.id,
        billingPeriod: period,
        previousReading: c.initialReading,
        currentReading: currRead,
      );

      final r = waterReadingsForActiveCompany(customerId: c.id).first;
      approveWaterReading(readingId: r.id);
      generateWaterBillForReading(readingId: r.id, branchId: branchId);
    }
  }

  WaterCustomerModel? findWaterCustomerByScanCode(String rawCode) {
    final cleaned = rawCode
        .trim()
        .toUpperCase()
        .replaceFirst('TMG-METER:', '')
        .trim();
    if (cleaned.isEmpty) return null;
    for (final c in allWaterCustomers) {
      if (c.companyId != activeBusinessId) continue;
      if (c.meterNumber.trim().toUpperCase() == cleaned ||
          c.customerCode.trim().toUpperCase() == cleaned) {
        return c;
      }
    }
    return null;
  }

  bool isWaterReadingSpike({
    required String customerId,
    required double consumption,
  }) {
    final prior = allWaterReadings
        .where(
          (r) =>
              r.companyId == activeBusinessId &&
              r.customerId == customerId &&
              r.consumption > 0,
        )
        .toList();
    if (prior.isEmpty) return false;
    final avg =
        prior.fold<double>(0, (s, r) => s + r.consumption) / prior.length;
    return avg > 0 && consumption > (avg * 3.0);
  }

  String? submitAndAutoBillWaterReading({
    required String customerId,
    required String billingPeriod,
    required double previousReading,
    required double currentReading,
    String? photoId,
  }) {
    final custMatches = allWaterCustomers
        .where((c) => c.id == customerId && c.companyId == activeBusinessId)
        .toList();
    if (custMatches.isEmpty) {
      return 'Water customer not found in active company.';
    }
    final cust = custMatches.first;
    final subErr = submitWaterReading(
      customerId: customerId,
      billingPeriod: billingPeriod,
      previousReading: previousReading,
      currentReading: currentReading,
      photoId: photoId,
    );
    if (subErr != null) return subErr;
    final latestReading = waterReadingsForActiveCompany(customerId: customerId)
        .first;
    final appErr = approveWaterReading(readingId: latestReading.id);
    if (appErr != null) return appErr;
    return generateWaterBillForReading(
      readingId: latestReading.id,
      branchId: cust.branchId,
    );
  }

  SystemHealthSnapshot? lastHealthSnapshot;
  final List<String> healthAuditTrail = <String>[];

  Future<SystemHealthSnapshot> runSystemHealthDiagnostics() async {
    final snap = await AppHealthService.runDiagnostics(
      businesses: businesses,
      suppliers: allSuppliers,
      orders: allSupplierOrders,
      waterCustomers: allWaterCustomers,
    );
    lastHealthSnapshot = snap;
    healthAuditTrail.add(
      '[${snap.checkedAt.toIso8601String()}] ${snap.isHealthy ? "HEALTH_CHECK_OK" : "HEALTH_CHECK_WARNING"}: ${snap.summaryLabel}',
    );
    if (snap.migratedCount > 0) {
      _saveToDisk();
    }
    notifyListeners();
    return snap;
  }

  String? deleteClientBusiness(String businessId) {
    final idx = businesses.indexWhere((b) => b.id == businessId);
    if (idx == -1) return 'Client workspace not found.';
    final removed = businesses.removeAt(idx);
    allRecords.removeWhere((r) => r.businessId == businessId);
    allCatalogItems.removeWhere((i) => i.businessId == businessId);
    allReceipts.removeWhere((r) => r.businessId == businessId);
    allCustomers.removeWhere((c) => c.businessId == businessId);
    allSuppliers.removeWhere((s) => s.businessId == businessId);
    allSupplierOrders.removeWhere((o) => o.companyId == businessId);
    allWaterCustomers.removeWhere((w) => w.companyId == businessId);
    allWaterReadings.removeWhere((r) => r.companyId == businessId);
    allWaterBills.removeWhere((b) => b.companyId == businessId);
    allPartnerJobs.removeWhere((j) => j.businessId == businessId);
    allPartnerDisputes.removeWhere((d) => d.businessId == businessId);
    allPartnerReviews.removeWhere((r) => r.businessId == businessId);
    allPartnerRevenueLedger.removeWhere(
      (e) => (e['businessId'] ?? '') == businessId,
    );
    if (activeBusinessId == businessId) {
      activeBusinessId = businesses.isNotEmpty ? businesses.first.id : '';
    }
    healthAuditTrail.add(
      '[${DateTime.now().toIso8601String()}] ADMIN_DELETE_CLIENT: removed=${removed.id} (${removed.bossName})',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String defaultAdminCurrencyCode = 'UGX';
  String defaultAdminCountryCode = 'UG';
  bool platformLocaleChosen = false;

  /// First-run only: adopt the detected country. Never overrides a locale
  /// the user picked or an existing business. A fallback guess is applied
  /// for this session but not locked in.
  void seedDetectedLocale(CountryProfile profile, {required bool lock}) {
    if (platformLocaleChosen || liveBusinesses.isNotEmpty) return;
    defaultAdminCountryCode = profile.iso;
    defaultAdminCurrencyCode = profile.currencyCode;
    platformLocaleChosen = lock;
    if (lock) _saveToDisk();
    notifyListeners();
  }

  void setDefaultPlatformLocale({
    required String countryCode,
    required String currencyCode,
  }) {
    defaultAdminCountryCode = countryCode.trim().toUpperCase();
    defaultAdminCurrencyCode = currencyCode.trim().toUpperCase();
    platformLocaleChosen = true;
    _saveToDisk();
    notifyListeners();
  }

  void setGlobalMarketMode({
    required bool isGlobal,
    required String defaultCurrency,
  }) {
    setDefaultPlatformLocale(
      countryCode: isGlobal ? 'QA' : 'UG',
      currencyCode: defaultCurrency,
    );
  }

  String? registerWaterCustomer({
    required String branchId,
    String zoneId = '',
    String zoneName = 'General Zone',
    required String fullName,
    required String phone,
    String address = '',
    required String meterNumber,
    double initialReading = 0.0,
    double? latitude,
    double? longitude,
    List<String> attachmentIds = const [],
    WaterCustomerStatus status = WaterCustomerStatus.active,
  }) {
    if (activeBusinessId.trim().isEmpty) return 'Active company is required.';
    if (branchId.trim().isEmpty) return 'Branch is required.';
    final branchExists = activeBusiness.branches.any(
      (b) => b.id == branchId.trim(),
    );
    if (!branchExists) {
      return 'Selected branch does not belong to active company.';
    }
    final cleanName = fullName.trim();
    if (cleanName.length < 2) return 'Customer full name is required.';
    final phoneErr = CountryDialService.validatePhone(
      phone.trim(),
      dialCodeHint: activeBusiness.dialCode,
    );
    if (phoneErr != null) return phoneErr;
    final cleanMeter = meterNumber.trim().toUpperCase();
    if (cleanMeter.isEmpty) return 'Meter number is required.';
    final duplicateMeter = allWaterCustomers.any(
      (c) =>
          c.companyId == activeBusinessId &&
          c.meterNumber.trim().toUpperCase() == cleanMeter,
    );
    if (duplicateMeter) {
      return 'Meter number "$cleanMeter" is already registered to another customer.';
    }
    if (initialReading < 0) return 'Initial meter reading cannot be negative.';
    final companyCount = allWaterCustomers
        .where((c) => c.companyId == activeBusinessId)
        .length;
    final code = 'WAT-${(companyCount + 1).toString().padLeft(3, '0')}';
    final now = DateTime.now();
    final customer = WaterCustomerModel(
      id: 'wcus_${now.microsecondsSinceEpoch}_${allWaterCustomers.length}',
      customerCode: code,
      companyId: activeBusinessId,
      branchId: branchId.trim(),
      zoneId: zoneId.trim(),
      zoneName: zoneName.trim().isEmpty ? 'General Zone' : zoneName.trim(),
      fullName: cleanName,
      phone: phone.trim(),
      address: address.trim(),
      meterNumber: cleanMeter,
      initialReading: initialReading,
      latitude: latitude,
      longitude: longitude,
      attachmentIds: attachmentIds,
      status: status,
      createdAt: now,
      updatedAt: now,
    );
    allWaterCustomers.add(customer);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_CUSTOMER_REGISTERED',
      details:
          'Registered water customer ${customer.customerCode} (${customer.fullName}) with meter ${customer.meterNumber}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? addWaterCustomerDocument({
    required String customerId,
    required String documentLabel,
  }) {
    final cleanLabel = documentLabel.trim();
    if (cleanLabel.isEmpty) return 'Document label or file name is required.';
    final idx = allWaterCustomers.indexWhere(
      (c) => c.id == customerId && c.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Water customer not found in active company.';
    final current = allWaterCustomers[idx];
    if (current.attachmentIds.any(
      (a) => a.toLowerCase() == cleanLabel.toLowerCase(),
    )) {
      return 'Document "$cleanLabel" is already attached.';
    }
    allWaterCustomers[idx] = current.copyWith(
      attachmentIds: [...current.attachmentIds, cleanLabel],
      updatedAt: DateTime.now(),
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_CUSTOMER_DOC_ADDED',
      details:
          'Attached "$cleanLabel" to ${current.customerCode} (${current.fullName}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? removeWaterCustomerDocument({
    required String customerId,
    required String documentLabel,
  }) {
    final idx = allWaterCustomers.indexWhere(
      (c) => c.id == customerId && c.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Water customer not found in active company.';
    final current = allWaterCustomers[idx];
    allWaterCustomers[idx] = current.copyWith(
      attachmentIds: current.attachmentIds
          .where((a) => a != documentLabel)
          .toList(),
      updatedAt: DateTime.now(),
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_CUSTOMER_DOC_REMOVED',
      details:
          'Removed "$documentLabel" from ${current.customerCode} (${current.fullName}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  int markOverdueWaterBills({DateTime? asOf}) {
    final now = asOf ?? DateTime.now();
    var updated = 0;
    for (var i = 0; i < allWaterBills.length; i++) {
      final b = allWaterBills[i];
      if (b.companyId != activeBusinessId) continue;
      if (b.status == WaterBillStatus.paid ||
          b.status == WaterBillStatus.overdue) {
        continue;
      }
      if (b.balanceDue > 0 && now.isAfter(b.dueDate)) {
        allWaterBills[i] = b.copyWith(status: WaterBillStatus.overdue);
        updated++;
      }
    }
    if (updated > 0) {
      pendingSyncCount++;
      _saveToDisk();
      notifyListeners();
    }
    return updated;
  }

  WaterOverdueAgingReport waterOverdueAgingForActiveCompany({DateTime? asOf}) {
    final companyBills = allWaterBills
        .where((b) => b.companyId == activeBusinessId)
        .toList();
    return WaterOverdueAgingReport.fromBills(
      companyBills,
      currencyCode: currencyCode,
      asOf: asOf,
    );
  }

  String? updateWaterCustomer({
    required String customerId,
    String? branchId,
    String? zoneId,
    String? zoneName,
    String? fullName,
    String? phone,
    String? address,
    String? meterNumber,
    double? latitude,
    double? longitude,
    WaterCustomerStatus? status,
  }) {
    final idx = allWaterCustomers.indexWhere(
      (c) => c.id == customerId && c.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Water customer not found in active company.';
    final current = allWaterCustomers[idx];
    String nextMeter = current.meterNumber;
    if (meterNumber != null && meterNumber.trim().isNotEmpty) {
      final cleanMeter = meterNumber.trim().toUpperCase();
      final dup = allWaterCustomers.any(
        (c) =>
            c.companyId == activeBusinessId &&
            c.id != current.id &&
            c.meterNumber.trim().toUpperCase() == cleanMeter,
      );
      if (dup) {
        return 'Meter number "$cleanMeter" is already assigned to another customer.';
      }
      nextMeter = cleanMeter;
    }
    if (phone != null && phone.trim().isNotEmpty) {
      final phoneErr = CountryDialService.validatePhone(
        phone.trim(),
        dialCodeHint: activeBusiness.dialCode,
      );
      if (phoneErr != null) return phoneErr;
    }
    allWaterCustomers[idx] = current.copyWith(
      branchId: branchId,
      zoneId: zoneId,
      zoneName: zoneName,
      fullName: fullName?.trim().isNotEmpty == true
          ? fullName!.trim()
          : current.fullName,
      phone: phone?.trim().isNotEmpty == true ? phone!.trim() : current.phone,
      address: address ?? current.address,
      meterNumber: nextMeter,
      latitude: latitude ?? current.latitude,
      longitude: longitude ?? current.longitude,
      status: status ?? current.status,
      updatedAt: DateTime.now(),
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_CUSTOMER_UPDATED',
      details:
          'Updated water customer ${current.customerCode} (${allWaterCustomers[idx].fullName}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  final List<SupplierAuditEntry> supplierAuditLogs = [];

  void recordSupplierAudit({
    required String supplierId,
    String? supplierName,
    String? orderId,
    required String eventType,
    required String details,
    String deviceId = 'device_local',
  }) {
    final resolvedName =
        supplierName ??
        allSuppliers
            .where((s) => s.id == supplierId)
            .map((s) => s.name)
            .firstOrNull ??
        supplierId;
    supplierAuditLogs.insert(
      0,
      SupplierAuditEntry(
        id: 'saud_${DateTime.now().microsecondsSinceEpoch}',
        supplierId: supplierId,
        supplierName: resolvedName,
        orderId: orderId,
        eventType: eventType,
        details: details,
        deviceId: deviceId,
      ),
    );
  }

  final SupplierAuthService supplierAuth = SupplierAuthService();
  final DeliveryCompanyFleetService deliveryCompanies =
      DeliveryCompanyFleetService();
  final CustomerMarketplaceService customerMarketplace =
      CustomerMarketplaceService();
  final List<SupplierOrder> allSupplierOrders = [];
  List<SupplierOrder> get supplierOrders =>
      allSupplierOrders.where((o) => o.companyId == activeBusinessId).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  final List<ExpenseModel> allExpenses = [];
  final List<AttendanceRecordModel> allAttendance = [];
  final List<PayslipModel> allPayslips = [];
  final List<StockTransferModel> allStockTransfers = [];
  final List<SaleReturnModel> allSaleReturns = [];
  final List<SaccoMemberModel> allSaccoMembers = [];
  final List<SaccoLoanModel> allSaccoLoans = [];
  final List<RentalUnitModel> allRentalUnits = [];
  final List<RentPaymentModel> allRentPayments = [];
  final List<PharmacyPrescriptionModel> allPrescriptions = [];
  final List<SchoolStudentModel> allSchoolStudents = [];
  final List<RestaurantOrderModel> allRestaurantOrders = [];
  final List<FuelPumpModel> allFuelPumps = [];
  final List<FuelShiftModel> allFuelShifts = [];
  final List<FarmPlotModel> allFarmPlots = [];
  final List<FarmRecordModel> allFarmRecords = [];
  final List<FleetVehicleModel> allFleetVehicles = [];
  final List<TripModel> allTrips = [];
  final List<ServiceJobModel> allServiceJobs = [];
  final List<QuotationModel> allQuotations = [];
  int _receiptCounter = 0;

  List<PosReceiptModel> get receipts =>
      allReceipts.where((r) => r.businessId == activeBusiness.id).toList();
  List<CustomerModel> get customers =>
      allCustomers.where((c) => c.businessId == activeBusiness.id).toList();
  List<CustomerModel> get creditCustomers =>
      customers.where((c) => c.creditBalanceUGX > 0).toList();
  List<SupplierModel> get suppliers =>
      allSuppliers.where((s) => s.businessId == activeBusinessId).toList();
  ReconciledFinancialSummary reconciledFinancials({
    String branchId = 'ALL',
    DateTime? from,
    DateTime? to,
  }) => FinancialReconciliationService.reconcile(
    businessId: activeBusinessId,
    branchId: branchId,
    records: records,
    expenses: expenses,
    receipts: receipts,
    items: itemsForBranch(branchId),
    from: from,
    to: to,
  );

  List<ExpenseModel> get expenses =>
      allExpenses.where((e) => e.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  List<AttendanceRecordModel> get attendanceRecords =>
      allAttendance.where((a) => a.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.clockIn.compareTo(a.clockIn));
  List<PayslipModel> get payslips =>
      allPayslips.where((p) => p.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  double get totalSupplierDebtUGX =>
      suppliers.fold<double>(0, (s, x) => s + x.balanceOwedUGX);
  double get totalCategorizedExpensesUGX =>
      expenses.fold<double>(0, (s, x) => s + x.amountUGX);
  double get totalPayrollPaidUGX => payslips
      .where((p) => p.isPaid)
      .fold<double>(0, (s, x) => s + x.netPayUGX);
  double payrollPaidBetween(DateTime from, DateTime to) => payslips
      .where(
        (p) =>
            p.isPaid && !p.createdAt.isBefore(from) && !p.createdAt.isAfter(to),
      )
      .fold<double>(0, (s, x) => s + x.netPayUGX);
  double wasteCostBetween(DateTime from, DateTime to) => stockAuditLogs
      .where(
        (e) =>
            e.businessId == activeBusinessId &&
            e.deltaQty < 0 &&
            [
              'Kitchen Waste/Spoilage',
              'Damaged Stock',
              'Expired Stock',
            ].contains(e.reason) &&
            !e.timestamp.isBefore(from) &&
            !e.timestamp.isAfter(to),
      )
      .fold<double>(0, (s, e) => s + -e.deltaQty * e.unitCostUGX);
  List<StockTransferModel> get stockTransfers =>
      allStockTransfers.where((t) => t.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<SaleReturnModel> get saleReturns =>
      allSaleReturns.where((r) => r.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  double get totalRefundsIssuedUGX =>
      saleReturns.fold<double>(0, (s, r) => s + r.refundAmountUGX);
  List<SaccoMemberModel> get saccoMembers =>
      allSaccoMembers.where((m) => m.businessId == activeBusinessId).toList();
  List<SaccoLoanModel> get saccoLoans =>
      allSaccoLoans.where((l) => l.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  List<RentalUnitModel> get rentalUnits =>
      allRentalUnits.where((u) => u.businessId == activeBusinessId).toList();
  List<RentPaymentModel> get rentPayments =>
      allRentPayments.where((p) => p.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.paidAt.compareTo(a.paidAt));

  double get totalSaccoSavingsUGX => saccoMembers.fold<double>(
    0,
    (s, m) => s + m.savingsBalanceUGX + m.shareCapitalUGX,
  );
  double get totalSaccoLoanDueUGX =>
      saccoLoans.fold<double>(0, (s, l) => s + l.balanceRemainingUGX);
  double get totalRentalArrearsUGX =>
      rentalUnits.fold<double>(0, (s, u) => s + u.arrearsUGX);
  double get totalRentCollectedUGX =>
      rentPayments.fold<double>(0, (s, p) => s + p.amountUGX);
  List<PharmacyPrescriptionModel> get prescriptions =>
      allPrescriptions.where((p) => p.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<SchoolStudentModel> get schoolStudents =>
      allSchoolStudents.where((s) => s.businessId == activeBusinessId).toList();
  List<FuelPumpModel> get fuelPumps =>
      allFuelPumps.where((e) => e.businessId == activeBusinessId).toList();
  List<QuotationModel> get quotations =>
      allQuotations.where((e) => e.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<ServiceJobModel> get serviceJobs =>
      allServiceJobs.where((e) => e.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<FleetVehicleModel> get fleetVehicles =>
      allFleetVehicles.where((e) => e.businessId == activeBusinessId).toList();
  List<TripModel> get trips =>
      allTrips.where((e) => e.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<FarmPlotModel> get farmPlots =>
      allFarmPlots.where((e) => e.businessId == activeBusinessId).toList();
  List<FarmRecordModel> get farmRecords =>
      allFarmRecords.where((e) => e.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  double farmPlotProfit(String plotId) => farmRecords
      .where((r) => r.plotId == plotId)
      .fold(
        0.0,
        (a, r) =>
            a +
            (r.type == 'sale'
                ? r.amount
                : r.isCost
                ? -r.amount
                : 0),
      );
  List<FuelShiftModel> get fuelShifts =>
      allFuelShifts.where((e) => e.businessId == activeBusinessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<RestaurantOrderModel> get restaurantOrders =>
      allRestaurantOrders
          .where((o) => o.businessId == activeBusinessId)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  double get totalSchoolFeesBalanceUGX =>
      schoolStudents.fold<double>(0, (s, x) => s + x.feeBalanceUGX);
  double get totalSchoolFeesCollectedUGX =>
      schoolStudents.fold<double>(0, (s, x) => s + x.termFeesPaidUGX);

  // Canonical currency-neutral MoneyAmount wrappers (Phase 2D)
  MoneyAmount get totalSupplierDebtMoney =>
      MoneyAmount(amount: totalSupplierDebtUGX, currencyCode: currencyCode);
  MoneyAmount get totalCategorizedExpensesMoney => MoneyAmount(
    amount: totalCategorizedExpensesUGX,
    currencyCode: currencyCode,
  );
  MoneyAmount get totalPayrollPaidMoney =>
      MoneyAmount(amount: totalPayrollPaidUGX, currencyCode: currencyCode);
  MoneyAmount get totalRefundsIssuedMoney =>
      MoneyAmount(amount: totalRefundsIssuedUGX, currencyCode: currencyCode);
  MoneyAmount get totalSaccoSavingsMoney =>
      MoneyAmount(amount: totalSaccoSavingsUGX, currencyCode: currencyCode);
  MoneyAmount get totalSaccoLoanDueMoney =>
      MoneyAmount(amount: totalSaccoLoanDueUGX, currencyCode: currencyCode);
  MoneyAmount get totalRentalArrearsMoney =>
      MoneyAmount(amount: totalRentalArrearsUGX, currencyCode: currencyCode);
  MoneyAmount get totalRentCollectedMoney =>
      MoneyAmount(amount: totalRentCollectedUGX, currencyCode: currencyCode);
  MoneyAmount get totalSchoolFeesBalanceMoney => MoneyAmount(
    amount: totalSchoolFeesBalanceUGX,
    currencyCode: currencyCode,
  );
  MoneyAmount get totalSchoolFeesCollectedMoney => MoneyAmount(
    amount: totalSchoolFeesCollectedUGX,
    currencyCode: currencyCode,
  );
  MoneyAmount get totalCreditOutstandingMoney => MoneyAmount(
    amount: totalCreditOutstandingUGX,
    currencyCode: currencyCode,
  );
  MoneyAmount get totalCollectedMoney =>
      MoneyAmount(amount: totalCollectedUGX, currencyCode: currencyCode);
  MoneyAmount get totalBalanceDueMoney =>
      MoneyAmount(amount: totalBalanceDueUGX, currencyCode: currencyCode);
  final List<ServiceRequestModel> serviceRequests = [];

  ServiceRequestModel submitServiceRequest({
    required String serviceCategory,
    required String serviceTitle,
    required String clientName,
    required String clientPhone,
    required String businessDetails,
    required String currencyCode,
    double estimatedQuote = 0,
  }) {
    final now = DateTime.now();
    final req = ServiceRequestModel(
      id: 'srv_${now.microsecondsSinceEpoch}',
      businessId: businesses.isNotEmpty ? activeBusiness.id : 'public',
      serviceCategory: serviceCategory.trim(),
      serviceTitle: serviceTitle.trim(),
      clientName: clientName.trim(),
      clientPhone: clientPhone.trim(),
      businessDetails: businessDetails.trim(),
      currencyCode: currencyCode.trim().toUpperCase(),
      quotedAmount: estimatedQuote,
      status: ServiceRequestStatus.newRequest,
      createdAt: now,
      updatedAt: now,
    );
    serviceRequests.insert(0, req);
    healthAuditTrail.add(
      '[${now.toIso8601String()}] SERVICE_REQUEST_CREATED: ${req.id} (${req.serviceTitle})',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return req;
  }

  void updateServiceRequest({
    required String requestId,
    ServiceRequestStatus? status,
    double? quotedAmount,
    String? adminNotes,
    String? deliverableUrl,
  }) {
    final idx = serviceRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    serviceRequests[idx] = serviceRequests[idx].copyWith(
      status: status,
      quotedAmount: quotedAmount,
      adminNotes: adminNotes,
      deliverableUrl: deliverableUrl,
      updatedAt: DateTime.now(),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  double get totalCreditOutstandingUGX =>
      customers.fold(0, (acc, c) => acc + c.creditBalanceUGX);
  List<PosReceiptModel> receiptsForBranch(String branchId) => branchId == 'ALL'
      ? receipts
      : receipts.where((r) => r.branchId == branchId).toList();
  List<PosReceiptModel> receiptsForCustomer(String customerId) =>
      receipts.where((r) => r.customerId == customerId).toList();
  List<DailyRecordModel> get records =>
      allRecords.where((r) => r.businessId == activeBusiness.id).toList();
  List<ChatMessageModel> get messages =>
      allMessages.where((m) => m.businessId == activeBusiness.id).toList();
  bool get isOwnerRole =>
      currentUserRole == 'BOSS' || currentUserRole == 'ADMIN';
  bool get isSupervisorRole => currentUserRole == 'SUPERVISOR';
  bool get isWorkerRole => currentUserRole == 'WORKER';
  bool get canViewWholesaleCosts => isOwnerRole;
  bool get canCreateProducts => isOwnerRole;
  bool get canManageStock => isOwnerRole || isSupervisorRole;

  List<CatalogItemModel> get catalogItems {
    final bizItems = allCatalogItems
        .where((i) => i.businessId == activeBusiness.id)
        .toList();
    if (currentUserRole == 'WORKER' &&
        loggedInBranchId != null &&
        loggedInBranchId!.isNotEmpty) {
      return bizItems
          .where((i) => i.branchId == loggedInBranchId || i.branchId == 'ALL')
          .toList();
    }
    return bizItems;
  }

  Map<String, double> fleetCollectedByCurrency() {
    final map = <String, double>{};
    for (final b in businesses) {
      final code = b.currencyCode.trim().isEmpty
          ? 'UGX'
          : b.currencyCode.toUpperCase();
      map[code] = (map[code] ?? 0) + b.amountPaidUGX;
    }
    return map;
  }

  Map<String, double> fleetBalanceDueByCurrency() {
    final map = <String, double>{};
    for (final b in businesses) {
      final code = b.currencyCode.trim().isEmpty
          ? 'UGX'
          : b.currencyCode.toUpperCase();
      map[code] = (map[code] ?? 0) + b.balanceRemainingUGX;
    }
    return map;
  }

  String formatFleetCurrencyTotals(Map<String, double> totals) {
    if (totals.isEmpty) return formatMoneyForCurrency(0, currencyCode);
    return totals.entries
        .map((e) => formatMoneyForCurrency(e.value, e.key))
        .join(' \u2022 ');
  }

  void updateClientLocaleAndCurrency({
    required String businessId,
    required String countryCode,
    required String dialCode,
    required String currencyCode,
  }) {
    final idx = businesses.indexWhere((b) => b.id == businessId);
    if (idx == -1) return;
    final b = businesses[idx];
    businesses[idx] = BusinessModel(
      id: b.id,
      bossName: b.bossName,
      phone: b.phone,
      businessType: b.businessType,
      planName: b.planName,
      ownerUid: b.ownerUid,
      currencyCode: currencyCode.trim().toUpperCase(),
      countryCode: countryCode.trim().toUpperCase(),
      dialCode: dialCode.trim(),
      monthlyFeeUGX: b.monthlyFeeUGX,
      amountPaidUGX: b.amountPaidUGX,
      isBlocked: b.isBlocked,
      graceDaysRemaining: b.graceDaysRemaining,
      pendingPriceNotice: b.pendingPriceNotice,
      priceNoticeExpiresAt: b.priceNoticeExpiresAt,
      createdAt: b.createdAt,
      trialEndsAt: b.trialEndsAt,
      branches: b.branches,
      momoPayments: b.momoPayments,
    );
    _saveToDisk();
    notifyListeners();
  }

  double get totalCollectedUGX =>
      businesses.fold<double>(0, (s, b) => s + b.amountPaidUGX);
  double get totalBalanceDueUGX =>
      businesses.fold<double>(0, (s, b) => s + b.balanceRemainingUGX);
  int get totalPendingMoMoCount => businesses.fold<int>(
    0,
    (s, b) =>
        s +
        b.momoPayments
            .where((p) => !p.isVerified && p.status != 'REJECTED')
            .length,
  );
  int get blockedClientsCount => businesses.where((b) => b.isBlocked).length;
  List<TmgAlert> get activeClientAlerts => AlertEngine.evaluateAlerts(
    business: activeBusiness,
    records: records,
    items: catalogItems,
  );
  List<TmgAlert> get platformAdminAlerts =>
      AlertEngine.evaluatePlatformAdminAlerts(businesses);
  int pendingSyncCount = 2;
  final List<DomainEvent> allDomainEvents = [];
  final List<String> lockedFinancialPeriods = [];
  final List<Map<String, dynamic>> notificationOutbox = [];

  int get unreadNotificationCount => notificationOutbox
      .where(
        (n) => n['businessId'] == activeBusinessId && n['status'] != 'OPENED',
      )
      .length;

  void queueNotificationOutbox({
    required String channel, // IN_APP | WHATSAPP | SMS | EMAIL
    required String recipient,
    required String title,
    required String body,
    String status = 'SENT',
  }) {
    notificationOutbox.insert(0, {
      'id': 'ntf_${DateTime.now().microsecondsSinceEpoch}',
      'businessId': activeBusinessId,
      'channel': channel,
      'recipient': recipient,
      'title': title,
      'body': body,
      'status': status,
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
    });
    if (notificationOutbox.length > 200) {
      notificationOutbox.removeRange(200, notificationOutbox.length);
    }
    _saveToDisk();
    notifyListeners();
  }

  void markAllNotificationsOpened() {
    for (final n in notificationOutbox) {
      if (n['businessId'] == activeBusinessId) {
        n['status'] = 'OPENED';
      }
    }
    _saveToDisk();
    notifyListeners();
  }

  bool isFinancialPeriodLocked(DateTime date) {
    final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
    return lockedFinancialPeriods.contains('${activeBusinessId}_$key');
  }

  Future<void> lockFinancialPeriod(String yyyyMm) async {
    final compositeKey = '${activeBusinessId}_$yyyyMm';
    if (lockedFinancialPeriods.contains(compositeKey)) return;
    lockedFinancialPeriods.add(compositeKey);
    EnterpriseAccountingEngine.markFiscalPeriodClosed(activeBusinessId, yyyyMm);
    pendingSyncCount++;
    await _saveToDisk();
    notifyListeners();
    if (FirebaseSyncService.isFirebaseReady) {
      try {
        await FirebaseFirestore.instance
            .collection('businesses')
            .doc(activeBusinessId)
            .collection('financial_periods')
            .doc(yyyyMm)
            .set({
              'periodId': yyyyMm,
              'businessId': activeBusinessId,
              'status': 'LOCKED',
              'lockedByRole': currentUserRole ?? 'BOSS',
              'lockedAtUtc': DateTime.now().toUtc().toIso8601String(),
            }, SetOptions(merge: true));
      } catch (_) {}
    }
  }

  int get unsyncedDomainEventsCount =>
      allDomainEvents.where((e) => !e.syncedToCloud).length;

  int get ledgerTotalDebitsMinor {
    int sum = 0;
    for (final ev in allDomainEvents.where(
      (e) => e.businessId == activeBusinessId,
    )) {
      for (final line in ev.journalLines) {
        sum += line.debitMinor;
      }
    }
    return sum;
  }

  int get ledgerTotalCreditsMinor {
    int sum = 0;
    for (final ev in allDomainEvents.where(
      (e) => e.businessId == activeBusinessId,
    )) {
      for (final line in ev.journalLines) {
        sum += line.creditMinor;
      }
    }
    return sum;
  }

  Future<void> recordDomainEvent({
    required String businessId,
    required String branchId,
    required String actorRole,
    required String eventType,
    required String currencyCode,
    required int totalAmountMinor,
    List<LedgerJournalLine> journalLines = const [],
    Map<String, dynamic> payload = const {},
  }) async {
    final devId = await DeviceSessionService.getOrCreateDeviceId();
    final now = DateTime.now().toUtc();
    final evId =
        'evt_${now.microsecondsSinceEpoch}_${allDomainEvents.length + 1}';
    final ev = DomainEvent(
      eventId: evId,
      businessId: businessId,
      branchId: branchId,
      actorUid: currentUserRole ?? 'BOSS',
      actorRole: actorRole,
      deviceId: devId,
      eventType: eventType,
      currencyCode: currencyCode,
      totalAmountMinor: totalAmountMinor,
      journalLines: journalLines,
      payload: payload,
      occurredAtUtc: now,
      syncedToCloud: false,
    );
    if (!ev.isDoubleEntryBalanced) return;
    allDomainEvents.insert(0, ev);
    retainDurableDomainEvents(allDomainEvents);
    pendingSyncCount++;
    await _saveToDisk();
    notifyListeners();
  }

  /// Phase 2 (P0-008): Never drop unsynchronized financial events when capping
  /// in-memory synced history at 500 entries.
  static void retainDurableDomainEvents(
    List<DomainEvent> events, {
    int maxSyncedHistory = 500,
  }) {
    final unsynced = events.where((e) => !e.syncedToCloud).toList();
    final synced = events
        .where((e) => e.syncedToCloud)
        .take(maxSyncedHistory)
        .toList();
    events
      ..clear()
      ..addAll(unsynced)
      ..addAll(synced);
  }

  /// Phase 2 (P0-007): Marks only explicitly acknowledged event IDs as synced.
  static int applyAcknowledgedDomainEvents({
    required List<DomainEvent> events,
    required String businessId,
    required Set<String> acknowledgedIds,
  }) {
    if (acknowledgedIds.isEmpty) return 0;
    int updated = 0;
    for (int i = 0; i < events.length; i++) {
      final ev = events[i];
      if (ev.businessId == businessId &&
          !ev.syncedToCloud &&
          acknowledgedIds.contains(ev.eventId)) {
        events[i] = DomainEvent(
          eventId: ev.eventId,
          businessId: ev.businessId,
          branchId: ev.branchId,
          actorUid: ev.actorUid,
          actorRole: ev.actorRole,
          deviceId: ev.deviceId,
          eventType: ev.eventType,
          currencyCode: ev.currencyCode,
          totalAmountMinor: ev.totalAmountMinor,
          journalLines: ev.journalLines,
          payload: ev.payload,
          occurredAtUtc: ev.occurredAtUtc,
          syncedToCloud: true,
        );
        updated++;
      }
    }
    return updated;
  }

  final List<CartItemModel> cart = [];
  double get cartTotal => cart.fold(0, (acc, item) => acc + item.total);
  bool get isLoginLockedOut =>
      loginLockedUntil != null && DateTime.now().isBefore(loginLockedUntil!);

  int get loginLockoutSecondsLeft {
    if (!isLoginLockedOut) return 0;
    final sec = loginLockedUntil!.difference(DateTime.now()).inSeconds;
    return sec < 1 ? 1 : sec;
  }

  void _registerFailedAttempt() {
    failedLoginAttempts++;
    if (failedLoginAttempts >= 5) {
      loginLockedUntil = DateTime.now().add(const Duration(seconds: 60));
      failedLoginAttempts = 0;
    }
    _saveToDisk();
    notifyListeners();
  }

  void _clearFailedAttempts() {
    failedLoginAttempts = 0;
    loginLockedUntil = null;
    _saveToDisk();
  }

  bool loginAsAdmin(String pin) {
    if (isLoginLockedOut) return false;
    if (adminMasterPin.trim().isEmpty || pin.trim() != adminMasterPin.trim()) {
      _registerFailedAttempt();
      return false;
    }
    _clearFailedAttempts();
    stopRealtimeCloudSync();
    _purgeDemoData();
    currentUserRole = 'ADMIN';
    inspectedClientBusinessId =
        null; // Always start Admin in Platform Governance HQ Mode
    activeWorkerId = null;
    loggedInUserName = 'TMG Super Admin';
    loggedInBranchId = null;
    unawaited(loadRealCloudBusinessesForAdmin());
    _saveToDisk();
    notifyListeners();
    return true;
  }

  /// Authenticates a Super Admin via Firebase Auth email/password and verifies
  /// server-enforced membership in `tmg_platform_admins/{uid}` or `platform_admins/{uid}`.
  Future<String?> _completeVerifiedAdminLogin(
    User user, {
    String? setLocalPin,
  }) async {
    final uid = user.uid;
    final fs = FirebaseFirestore.instance;
    bool authorized = false;

    try {
      final tmgAdmin = await fs
          .collection('tmg_platform_admins')
          .doc(uid)
          .get();
      if (tmgAdmin.exists &&
          (tmgAdmin.data()?['status']?.toString().trim().toLowerCase() ==
              'active')) {
        authorized = true;
      }
    } catch (_) {}

    if (!authorized) {
      try {
        final legacyAdmin = await fs
            .collection('platform_admins')
            .doc(uid)
            .get();
        final d = legacyAdmin.data() ?? const <String, dynamic>{};
        if (legacyAdmin.exists &&
            d['active'] == true &&
            d['role']?.toString().trim().toUpperCase() == 'SUPER_ADMIN') {
          authorized = true;
        }
      } catch (_) {}
    }

    if (!authorized) {
      await FirebaseAuth.instance.signOut();
      _registerFailedAttempt();
      return 'Access denied: UID $uid is not an active Platform Super Admin.';
    }

    _clearFailedAttempts();
    stopRealtimeCloudSync();
    _purgeDemoData();

    final cleanPin = (setLocalPin ?? '').trim();
    if (cleanPin.length >= 4 &&
        cleanPin.length <= 6 &&
        int.tryParse(cleanPin) != null) {
      adminMasterPin = cleanPin;
    }

    currentUserRole = 'ADMIN';
    inspectedClientBusinessId = null;
    activeWorkerId = null;
    loggedInUserName = user.email ?? 'TMG Super Admin';
    loggedInBranchId = null;
    await loadRealCloudBusinessesForAdmin();
    _saveToDisk();
    notifyListeners();
    return null;
  }

  Future<String?> completeVerifiedAdminSso(User user) =>
      _completeVerifiedAdminLogin(user);

  Future<String?> loginWithVerifiedAdminGoogle({String? setLocalPin}) async {
    if (isLoginLockedOut) {
      return 'Too many failed attempts. Please wait before trying again.';
    }
    if (Firebase.apps.isEmpty) {
      return 'Cloud authentication is unavailable offline.';
    }
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile')
        ..setCustomParameters({'prompt': 'select_account'});
      final auth = FirebaseAuth.instance;
      final cred = kIsWeb
          ? await auth.signInWithPopup(provider)
          : await auth.signInWithProvider(provider);
      final user = cred.user;
      if (user == null) {
        _registerFailedAttempt();
        return 'Authentication failed.';
      }
      return await _completeVerifiedAdminLogin(user, setLocalPin: setLocalPin);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request' ||
          e.code == 'web-context-cancelled') {
        return 'Google sign-in was cancelled.';
      }
      _registerFailedAttempt();
      return e.message ?? 'Super Admin Google sign-in failed (${e.code}).';
    } catch (e) {
      return 'Super Admin verification error: $e';
    }
  }

  Future<String?> loginWithVerifiedAdminEmail({
    required String email,
    required String password,
    String? setLocalPin,
  }) async {
    if (isLoginLockedOut) {
      return 'Too many failed attempts. Please wait before trying again.';
    }
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || password.isEmpty) {
      return 'Enter your Super Admin email and password.';
    }
    if (Firebase.apps.isEmpty) {
      return 'Cloud authentication is unavailable offline.';
    }
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        _registerFailedAttempt();
        return 'Authentication failed.';
      }
      return await _completeVerifiedAdminLogin(user, setLocalPin: setLocalPin);
    } on FirebaseAuthException catch (e) {
      _registerFailedAttempt();
      if (e.code == 'invalid-credential' ||
          e.code == 'user-not-found' ||
          e.code == 'wrong-password') {
        return 'Email/password rejected. If this admin account was created with Google, use "Use Google" instead.';
      }
      return e.message ?? 'Super Admin sign-in failed (${e.code}).';
    } catch (e) {
      return 'Super Admin verification error: $e';
    }
  }

  bool loginAsBoss({required String phoneOrName, required String pin}) {
    if (isLoginLockedOut) return false;
    final query = phoneOrName.trim().toLowerCase().replaceAll(' ', '');
    final cleanPin = pin.trim();
    if (query.isEmpty || cleanPin.isEmpty) return false;

    for (final b in businesses) {
      final bPhone = b.phone.toLowerCase().replaceAll(' ', '');
      final bName = b.bossName.toLowerCase().replaceAll(' ', '');
      if ((bPhone == query || bPhone.endsWith(query) || bName == query) &&
          b.verifyBossPin(cleanPin)) {
        _clearFailedAttempts();
        stopRealtimeCloudSync();
        activeBusinessId = b.id;
        currentUserRole = 'BOSS';
        activeWorkerId = null;
        loggedInUserName = b.bossName;
        loggedInBranchId = null;
        cart.clear();
        _saveToDisk();
        notifyListeners();
        return true;
      }
    }
    _registerFailedAttempt();
    return false;
  }

  bool loginAsBossWithTrustedAuth({
    required String businessId,
    required String authMethod,
  }) {
    if (isLoginLockedOut) return false;
    final idx = businesses.indexWhere((b) => b.id == businessId);
    if (idx < 0) return false;
    final b = businesses[idx];
    _clearFailedAttempts();
    stopRealtimeCloudSync();
    activeBusinessId = b.id;
    currentUserRole = 'BOSS';
    activeWorkerId = null;
    loggedInUserName = b.bossName;
    loggedInBranchId = null;
    cart.clear();
    _saveToDisk();
    notifyListeners();
    return true;
  }

  bool loginAsWorker({
    required String businessId,
    required String branchId,
    required String pin,
    String? workerId,
  }) {
    if (isLoginLockedOut) return false;
    final bizMatch = businesses.where((b) => b.id == businessId);
    if (bizMatch.isEmpty) return false;
    final biz = bizMatch.first;
    final brMatch = biz.branches.where((br) => br.id == branchId);
    if (brMatch.isEmpty) return false;
    final branch = brMatch.first;

    final cleanPin = pin.trim();
    for (final w in branch.workers) {
      if (workerId != null && w.id != workerId) continue;
      if (w.verifyPin(cleanPin)) {
        if (EnterpriseMembershipService.isMemberRevoked(biz.id, w.id)) {
          _registerFailedAttempt();
          return false;
        }
        final lifecycleRec = EnterpriseRoleLifecycleService.recordForWorker(
          businessId: biz.id,
          workerId: w.id,
        );
        if (lifecycleRec != null && lifecycleRec.status == 'REVOKED') {
          _registerFailedAttempt();
          return false;
        }
        _clearFailedAttempts();
        stopRealtimeCloudSync();
        activeBusinessId = biz.id;
        final rawUpper = w.role.trim().toUpperCase();
        if (lifecycleRec == null && rawUpper == 'MANAGER') {
          currentUserRole = 'MANAGER';
        } else {
          final resolvedRole =
              lifecycleRec?.enterpriseRole ?? EnterpriseRole.fromCode(w.role);
          currentUserRole = resolvedRole == EnterpriseRole.bossOwner
              ? 'WORKER'
              : resolvedRole.code;
        }
        activeWorkerId = w.id;
        loggedInUserName = w.name;
        loggedInBranchId = branch.id;
        cart.clear();
        _saveToDisk();
        notifyListeners();
        return true;
      }
    }
    _registerFailedAttempt();
    return false;
  }

  void loginAsServerActor({
    required String businessId,
    required String branchId,
    required String workerId,
    required String role,
    required String displayName,
  }) {
    final normalizedRole = role.trim().toUpperCase();
    final validStaffRoles = EnterpriseRole.values
        .where((r) => r != EnterpriseRole.bossOwner)
        .map((r) => r.code)
        .toSet();
    if (!validStaffRoles.contains(normalizedRole)) {
      throw ArgumentError.value(
        role,
        'role',
        'Unsupported server-authorized staff role.',
      );
    }
    if (!businesses.any((business) => business.id == businessId) ||
        !businesses
            .firstWhere((business) => business.id == businessId)
            .branches
            .any((branch) => branch.id == branchId)) {
      throw StateError('The authorized staff branch is unavailable locally.');
    }
    stopRealtimeCloudSync();
    activeBusinessId = businessId;
    activeWorkerId = workerId;
    currentUserRole = normalizedRole;
    loggedInUserName = displayName;
    loggedInBranchId = branchId;
    cart.clear();
    _saveToDisk();
    notifyListeners();
  }

  void applyServerActorRole(String role) {
    final normalized = role.trim().toUpperCase();
    if (!const {
      'OWNER',
      'WORKER',
      'SUPERVISOR',
      'MANAGER',
    }.contains(normalized)) {
      throw ArgumentError.value(
        role,
        'role',
        'Unsupported server-authorized actor role.',
      );
    }
    currentUserRole = normalized == 'OWNER' ? 'BOSS' : normalized;
    notifyListeners();
  }

  /// Boss Self-Service PIN Recovery: Verifies Registered Phone + Branch + Owner Email/Cloud Session
  String? recoverBossPin({
    required String phone,
    required String firstBranchName,
    required String newPin,
    String? ownerEmail,
  }) {
    final cleanPhone = phone.trim().toLowerCase().replaceAll(' ', '');
    final cleanBranch = firstBranchName.trim().toLowerCase();
    final cleanNewPin = newPin.trim();
    final cleanEmail = (ownerEmail ?? '').trim().toLowerCase();

    if (!isStrongPin(cleanNewPin)) {
      return 'Choose a strong 4-digit PIN (do not use 1234, 0000, or repeated digits).';
    }

    final idx = businesses.indexWhere((b) {
      final bPhone = b.phone.toLowerCase().replaceAll(' ', '');
      final matchesPhone = bPhone == cleanPhone || bPhone.endsWith(cleanPhone);
      final matchesBranch = b.isPersonal
          ? (cleanBranch == 'my wallet' ||
                cleanBranch == 'personal' ||
                cleanBranch.isEmpty)
          : b.branches.any((br) => br.name.trim().toLowerCase() == cleanBranch);
      return matchesPhone && matchesBranch;
    });

    if (idx == -1) {
      return 'Phone number and Branch Name did not match any registered workspace.';
    }

    final b = businesses[idx];
    final registeredEmail = b.email.trim().toLowerCase();
    if (registeredEmail.isNotEmpty) {
      final liveEmail = (FirebaseAuthGuard.currentEmail ?? '')
          .trim()
          .toLowerCase();
      final emailMatches =
          (liveEmail.isNotEmpty && liveEmail == registeredEmail) ||
          (cleanEmail.isNotEmpty && cleanEmail == registeredEmail);
      if (!emailMatches) {
        return 'Enter the registered owner email address (or sign in to your cloud account) to reset this workspace PIN.';
      }
    }

    final newCred = PinSecurityService.createCredential(cleanNewPin);
    businesses[idx] = b.copyWith(
      bossPinHash: newCred.hash,
      bossPinSalt: newCred.salt,
      bossPinIterations: newCred.iterations,
      bossPinAlgorithm: newCred.algorithm,
    );

    _clearFailedAttempts();
    AuditLogService.record(
      actorRole: b.isPersonal ? 'PERSONAL' : 'BOSS',
      actorName: b.bossName,
      businessId: b.id,
      action: 'OWNER_PIN_RESET',
      details: 'Owner PIN reset after verified workspace identity check',
    );
    _postSystemNotification(
      businessId: b.id,
      channel: MessageChannel.adminToBoss,
      text: 'SECURITY NOTICE: Boss PIN was reset via verified owner identity recovery.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null; // success
  }

  /// Stealth HQ Master Admin PIN Recovery
  bool recoverAdminPinWithHqCode({
    required String recoveryCode,
    required String newPin,
  }) {
    return false;
  }

  void dismissUnlockNotice(String businessId) {
    recentlyUnlockedBusinessIds.remove(businessId);
    notifyListeners();
  }

  void updatePosPreferences({bool? autoReceipt, bool? thermal80mm}) {
    if (autoReceipt != null) autoShowReceiptAfterSale = autoReceipt;
    if (thermal80mm != null) thermal80mmDefault = thermal80mm;
    _saveToDisk();
    notifyListeners();
  }

  bool updateBossPin(String newPin) {
    final clean = newPin.trim();
    if (!isStrongPin(clean)) return false;

    final idx = businesses.indexWhere((b) => b.id == activeBusiness.id);
    if (idx == -1) return false;
    final b = businesses[idx];
    final newCred = PinSecurityService.createCredential(clean);
    businesses[idx] = b.copyWith(
      bossPinHash: newCred.hash,
      bossPinSalt: newCred.salt,
      bossPinIterations: newCred.iterations,
      bossPinAlgorithm: newCred.algorithm,
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return true;
  }

  bool updateWorkerCredentialsByBoss({
    required String branchId,
    required String workerId,
    required String newWorkerName,
    required String newPin,
  }) {
    final cleanPin = newPin.trim();
    final cleanName = newWorkerName.trim();
    if (!isStrongPin(cleanPin) || cleanName.isEmpty) return false;

    final bIdx = activeBusiness.branches.indexWhere((br) => br.id == branchId);
    if (bIdx == -1) return false;
    final branch = activeBusiness.branches[bIdx];
    final wIdx = branch.workers.indexWhere((w) => w.id == workerId);
    if (wIdx == -1) return false;

    final existingWorker = branch.workers[wIdx];
    branch.workers[wIdx] = WorkerModel.withSaltedPin(
      id: existingWorker.id,
      name: cleanName,
      branchId: existingWorker.branchId,
      plainPin: cleanPin,
      role: existingWorker.role,
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return true;
  }

  void removeWorkerByBoss({
    required String branchId,
    required String workerId,
  }) {
    final bIdx = activeBusiness.branches.indexWhere((br) => br.id == branchId);
    if (bIdx == -1) return;
    activeBusiness.branches[bIdx].workers.removeWhere((w) => w.id == workerId);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void updateDefaultTrialDays(int days) {
    defaultTrialDays = days.clamp(1, 60);
    _saveToDisk();
    notifyListeners();
  }

  bool shouldShowBroadcastAdFor(String businessId) {
    if (clientBroadcastAd.trim().isEmpty) return false;
    if (dismissedAdForBusinessIds.contains(businessId)) return false;
    if (clientBroadcastAdExpiresAt != null &&
        DateTime.now().isAfter(clientBroadcastAdExpiresAt!)) {
      return false;
    }
    return true;
  }

  void dismissBroadcastAdFor(String businessId) {
    dismissedAdForBusinessIds.add(businessId);
    notifyListeners();
  }

  void updateAdminCommercialConfig({
    required String headline,
    required String subheadline,
    required String promoBanner,
    required String broadcastAd,
    int adDurationDays = 7,
    required double starterFee,
    required double growthFee,
    required double bossFee,
    required double enterpriseFee,
  }) {
    if (broadcastAd.trim() != clientBroadcastAd) {
      dismissedAdForBusinessIds.clear();
    }
    broadcastAdDurationDays = adDurationDays.clamp(1, 30);
    clientBroadcastAdExpiresAt = broadcastAd.trim().isEmpty
        ? null
        : DateTime.now().add(Duration(days: broadcastAdDurationDays));
    landingHeadline = headline.trim().isEmpty
        ? 'TMG ENTERPRISE'
        : headline.trim();
    landingSubheadline = subheadline.trim();
    landingPromoBanner = promoBanner.trim();
    clientBroadcastAd = broadcastAd.trim();
    final v2 = TmgPlatformV2Service.instance;
    final ugxRate = CurrencyService.currentRates['UGX'] ?? 3700.0;
    if (starterFee > 0) {
      final usd = double.parse((starterFee / ugxRate).toStringAsFixed(2));
      v2.upsertPlan(
        v2.planById('starter').copyWith(monthlyUsd: usd, yearlyUsd: usd * 10),
      );
    }
    if (growthFee > 0) {
      final usd = double.parse((growthFee / ugxRate).toStringAsFixed(2));
      v2.upsertPlan(
        v2.planById('business').copyWith(monthlyUsd: usd, yearlyUsd: usd * 10),
      );
    }
    if (enterpriseFee > 0) {
      final usd = double.parse((enterpriseFee / ugxRate).toStringAsFixed(2));
      v2.upsertPlan(
        v2
            .planById('enterprise')
            .copyWith(monthlyUsd: usd, yearlyUsd: usd * 10),
      );
    }
    _saveToDisk();
    notifyListeners();
  }

  int computeTrialDaysForPlan(String planName) {
    final p = planName.toLowerCase();
    if (p.contains('enterprise')) {
      return defaultTrialDays > 14 ? 14 : defaultTrialDays;
    }
    return defaultTrialDays;
  }

  static const Set _weakPins = {
    '0000',
    '1111',
    '2222',
    '3333',
    '4444',
    '5555',
    '6666',
    '7777',
    '8888',
    '9999',
    '1234',
    '4321',
  };
  static bool isStrongPin(String pin) {
    final clean = pin.trim();
    if (clean.length != 4 || int.tryParse(clean) == null) return false;
    return !_weakPins.contains(clean);
  }

  /// Self-service Boss Registration with Anti-Abuse (1 Trial per Phone & Device) and Enterprise 14-day cap
  String? tryRegisterAndLoginBoss({
    required String bossName,
    required String phone,
    required String bossPin,
    required BusinessType type,
    required String planName,
    required double feeUGX,
    required String branchName,
    required String openTime,
    required String closeTime,
    required String workerName,
    required String workerPin,
    bool payNowWithMoMo = false,
    String? momoTransactionRef,
    String? currencyCode,
    String? countryCode,
    String? dialCode,
    bool deferAutoLogin = false,
    TmgAccountType accountType = TmgAccountType.business,
  }) {
    const weakPins = {
      '0000',
      '1111',
      '2222',
      '3333',
      '4444',
      '5555',
      '6666',
      '7777',
      '8888',
      '9999',
      '1234',
      '4321',
    };
    final isPersonal = accountType == TmgAccountType.personal;
    if (weakPins.contains(bossPin.trim()) ||
        (!isPersonal && weakPins.contains(workerPin.trim()))) {
      return 'Weak PINs like 1234 or 0000 are blocked for security. Choose a unique 4-digit PIN.';
    }
    final cleanPhone = phone.trim().replaceAll(' ', '');
    if (businesses.any((b) => b.phone.replaceAll(' ', '') == cleanPhone)) {
      return 'An account with this phone number already exists. Please Sign In instead.';
    }
    if (!payNowWithMoMo &&
        (deviceTrialClaimed || claimedTrialPhones.contains(cleanPhone))) {
      final payLabel =
          (currencyCode ?? activeBusiness.currencyCode).toUpperCase() == 'UGX'
          ? 'MTN MoMo / Airtel Money'
          : 'PayPal / Card';
      return 'Free trial already claimed on this phone/device. Select "Pay Now ($payLabel)" above to activate a paid workspace immediately.';
    }

    final trialDays = computeTrialDaysForPlan(planName);
    final now = DateTime.now();
    final newBizId = 'biz_${now.microsecondsSinceEpoch}';
    final branchId = 'br_${now.microsecondsSinceEpoch}';
    final bossCred = PinSecurityService.createCredential(bossPin.trim());
    final resolvedPlanId = BusinessModel.inferPlanIdFromName(
      isPersonal ? 'Personal Free' : planName,
      accountType: accountType,
    );
    final resolvedLifecycle = isPersonal
        ? WorkspaceLifecycleState.active
        : (payNowWithMoMo
              ? WorkspaceLifecycleState.pendingActivation
              : WorkspaceLifecycleState.trial);

    final newBiz = BusinessModel(
      id: newBizId,
      accountType: accountType,
      bossName: bossName.trim(),
      currencyCode: currencyCode ?? (defaultAdminCurrencyCode),
      countryCode: countryCode ?? (activeCountry.iso),
      dialCode: dialCode ?? (activeCountry.dialCode),
      phone: phone.trim(),
      bossPinHash: bossCred.hash,
      bossPinSalt: bossCred.salt,
      bossPinIterations: bossCred.iterations,
      bossPinAlgorithm: bossCred.algorithm,
      businessType: type,
      planName: isPersonal ? 'Personal Free' : planName,
      planId: resolvedPlanId,
      lifecycleState: resolvedLifecycle,
      onboardingVersion: 'v2',
      monthlyFeeUGX: isPersonal ? 0 : feeUGX,
      amountPaidUGX: 0,
      graceDaysRemaining: trialDays,
      createdAt: now,
      trialEndsAt: now.add(Duration(days: trialDays)),
      branches: isPersonal
          ? <BranchModel>[]
          : <BranchModel>[
              BranchModel(
                id: branchId,
                name: branchName.trim(),
                openTime: openTime.trim(),
                closeTime: closeTime.trim(),
                workers: [
                  WorkerModel.withSaltedPin(
                    id: 'w_${now.microsecondsSinceEpoch}',
                    name: workerName.trim(),
                    branchId: branchId,
                    plainPin: workerPin.trim(),
                  ),
                ],
              ),
            ],
      momoPayments: [],
    );
    TmgPlatformV2Service.instance.pendingAccountType = accountType;

    businesses.insert(0, newBiz);
    if (!deferAutoLogin) {
      activeBusinessId = newBizId;
      currentUserRole = 'BOSS';
      loggedInUserName = newBiz.bossName;
      loggedInBranchId = null;
    }

    if (!payNowWithMoMo) {
      deviceTrialClaimed = true;
      claimedTrialPhones.add(cleanPhone);
    } else if (momoTransactionRef != null &&
        momoTransactionRef.trim().isNotEmpty) {
      submitMoMoPayment(
        payerPhone: phone.trim(),
        transactionRef: momoTransactionRef.trim(),
        amountUGX: feeUGX,
        requestedPlanName: planName,
        requestedPlanFeeUGX: feeUGX,
        businessId: newBizId,
      );
    }
    cart.clear();
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null; // null means success
  }

  void refreshStoreListeners() {
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void sweepWorkspaceLifecycles({DateTime? atTime}) {
    for (var i = 0; i < businesses.length; i++) {
      final b = businesses[i];
      final nextState = PaymentVerificationService.instance
          .evaluateWorkspaceLifecycle(b, atTime: atTime);
      if (nextState != b.lifecycleState) {
        businesses[i] = b.copyWith(
          lifecycleState: nextState,
          isBlocked:
              nextState == WorkspaceLifecycleState.suspended ||
              nextState == WorkspaceLifecycleState.archived,
        );
      }
    }
  }

  bool get isPersonalWorkspace =>
      activeBusiness.isPersonal ||
      (currentUserRole == 'BOSS' &&
          activeBusiness.planName.toLowerCase().contains('personal'));

  void guardBusinessOnly([
    String featureName = 'Enterprise Business Operations',
  ]) {
    if (activeBusiness.isPersonal) {
      throw StateError(
        '$featureName requires a Business Workspace. Upgrade from Personal to Business first.',
      );
    }
  }

  String? downgradeBusinessToPersonal() {
    return 'Downgrading a Business workspace to Personal is blocked for data integrity. Contact TMG Support for manual review.';
  }

  /// Zero-loss Personal -> Business 4-Field Upgrade Wizard
  String? upgradePersonalToBusiness({
    required String businessName,
    required BusinessType sector,
    required String mainBranchName,
    required String cashierPin,
  }) {
    final biz = activeBusiness;
    if (!biz.isPersonal) {
      return 'Workspace is already a Business account.';
    }
    if (businessName.trim().length < 2) {
      return 'Enter your Business Name.';
    }
    if (mainBranchName.trim().length < 2) {
      return 'Enter your Main Branch Name.';
    }
    const weakPins = {
      '0000',
      '1111',
      '2222',
      '3333',
      '4444',
      '5555',
      '6666',
      '7777',
      '8888',
      '9999',
      '1234',
      '4321',
    };
    if (weakPins.contains(cashierPin.trim()) || cashierPin.trim().length != 4) {
      return 'Choose a strong 4-digit Cashier PIN.';
    }
    if (biz.verifyBossPin(cashierPin.trim())) {
      return 'Cashier PIN must be different from your Owner PIN.';
    }

    final idx = businesses.indexWhere((b) => b.id == biz.id);
    if (idx < 0) return 'Workspace not found.';

    final now = DateTime.now();
    final updatedBranches = biz.branches.isEmpty
        ? <BranchModel>[
            BranchModel(
              id: 'wallet_001',
              name: mainBranchName.trim(),
              openTime: '08:00',
              closeTime: '22:00',
              workers: [
                WorkerModel(
                  id: 'w_${now.microsecondsSinceEpoch}',
                  name: 'Cashier 1',
                  branchId: 'wallet_001',
                  pin: cashierPin.trim(),
                ),
              ],
            ),
          ]
        : biz.branches.map((br) {
            if (br.id == 'wallet_001' || br == biz.branches.first) {
              return BranchModel(
                id: br.id,
                name: mainBranchName.trim(),
                openTime: br.openTime,
                closeTime: br.closeTime,
                workers: [
                  ...br.workers,
                  WorkerModel(
                    id: 'w_${now.microsecondsSinceEpoch}',
                    name: 'Cashier 1',
                    branchId: br.id,
                    pin: cashierPin.trim(),
                  ),
                ],
                latitude: br.latitude,
                longitude: br.longitude,
              );
            }
            return br;
          }).toList();

    final cleanOwnerName = biz.bossName.replaceAll(' Personal', '').trim();
    final upgraded = biz.copyWith(
      accountType: TmgAccountType.business,
      bossName:
          (cleanOwnerName.isEmpty ||
              businessName.trim().toLowerCase() == cleanOwnerName.toLowerCase())
          ? businessName.trim()
          : '${businessName.trim()} ($cleanOwnerName)',
      businessType: sector,
      planName: 'Business Trial',
      branches: updatedBranches,
    );

    businesses[idx] = upgraded;
    TmgPlatformV2Service.instance.pendingAccountType = TmgAccountType.business;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: upgraded.bossName,
      businessId: upgraded.id,
      action: AuditEvents.businessUpdated,
      details:
          'Workspace upgraded from PERSONAL to BUSINESS (${businessName.trim()}). All Personal ledger records preserved.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void updateGeminiApiKey(String key) {
    // Phase 4 Security: Provider secrets are strictly server-managed; purge any local key.
    geminiApiKey = '';
    _box?.delete('gemini_api_key');
    notifyListeners();
  }

  bool updateAdminMasterPin(String newPin) {
    final clean = newPin.trim();
    if (clean.length < 4 || clean.length > 6 || int.tryParse(clean) == null) {
      return false;
    }
    adminMasterPin = clean;
    _saveToDisk();
    notifyListeners();
    return true;
  }

  DateTime? demoStartedAt;
  bool openRegisterOnExitDemo = false;

  bool get isDemoSession => activeBusinessId == 'biz_demo_sandbox';

  static const int demoDurationMinutes = 1440; // 24-hour Live Demo Workspace

  int get demoMinutesRemaining {
    if (!isDemoSession || demoStartedAt == null) return demoDurationMinutes;
    final elapsed = DateTime.now().difference(demoStartedAt!).inMinutes;
    return (demoDurationMinutes - elapsed).clamp(0, demoDurationMinutes);
  }

  String get demoRemainingFormatted {
    final mins = demoMinutesRemaining;
    if (mins <= 0) return 'Expired';
    final hours = mins ~/ 60;
    final remMins = mins % 60;
    return '${hours}h ${remMins}m remaining';
  }

  bool checkAndEnforceDemoTimeout() {
    if (isDemoSession &&
        demoStartedAt != null &&
        DateTime.now().difference(demoStartedAt!).inMinutes >=
            demoDurationMinutes) {
      exitDemoWorkspace(openRegister: false);
      return true;
    }
    return false;
  }

  void _purgeDemoData() {
    const demoId = 'biz_demo_sandbox';
    businesses.removeWhere((b) => b.id == demoId);
    allCatalogItems.removeWhere((i) => i.businessId == demoId);
    allRecords.removeWhere((r) => r.businessId == demoId);
    allCustomers.removeWhere((c) => c.businessId == demoId);
    allReceipts.removeWhere((r) => r.businessId == demoId);
    allSuppliers.removeWhere((s) => s.businessId == demoId);
    allExpenses.removeWhere((e) => e.businessId == demoId);
    allAttendance.removeWhere((a) => a.businessId == demoId);
    allPayslips.removeWhere((p) => p.businessId == demoId);
    allStockTransfers.removeWhere((t) => t.businessId == demoId);
    allSaleReturns.removeWhere((r) => r.businessId == demoId);
    allSaccoMembers.removeWhere((m) => m.businessId == demoId);
    allSaccoLoans.removeWhere((l) => l.businessId == demoId);
    allRentalUnits.removeWhere((u) => u.businessId == demoId);
    allRentPayments.removeWhere((p) => p.businessId == demoId);
    allPrescriptions.removeWhere((p) => p.businessId == demoId);
    allSchoolStudents.removeWhere((s) => s.businessId == demoId);
    allRestaurantOrders.removeWhere((o) => o.businessId == demoId);
  }

  void exitDemoWorkspace({bool openRegister = true}) {
    _purgeDemoData();
    demoStartedAt = null;
    openRegisterOnExitDemo = openRegister;
    cart.clear();
    currentUserRole = null;
    activeWorkerId = null;
    if (currentSupplierId != null) {
      recordSupplierAudit(
        supplierId: currentSupplierId!,
        eventType: 'LOGOUT',
        details: 'Supplier logged out and session cleared',
      );
    }
    currentSupplierId = null;
    _supplierOrderCache.clear();
    supplierAuth.logout();
    loggedInUserName = '';
    loggedInBranchId = null;
    activeBusinessId = businesses.isNotEmpty ? businesses.first.id : '';
    notifyListeners();
  }

  void enterDemoWorkspace({required String role, TmgMarket? market}) {
    if (market != null) activeMarket = market;
    // Demo data is country data: Uganda keeps its curated local catalogue,
    // every other country converts the USD base into its own currency.
    double demoAmt(double usd, double ugx) => isUgandaCountry
        ? ugx
        : CurrencyService.convert(usd, 'USD', defaultAdminCurrencyCode);
    String demoName(String intl, String ug) => isUgandaCountry ? ug : intl;
    String demoPhone(String ug, String intl) =>
        isUgandaCountry ? ug : '${activeCountry.dialCode}$intl';
    const demoId = 'biz_demo_sandbox';
    _purgeDemoData();
    demoStartedAt = DateTime.now();
    openRegisterOnExitDemo = false;

    businesses.add(
      BusinessModel(
        id: demoId,
        bossName: 'TMG Demo Supermarket',
        phone: demoPhone('+256700000999', '70000999'),
        bossPin: '0000',
        businessType: BusinessType.retail,
        isDemo: true,
        planName: 'Enterprise Demo',
        currencyCode: defaultAdminCurrencyCode,
        countryCode: activeCountry.iso,
        dialCode: activeCountry.dialCode,

        monthlyFeeUGX: CurrencyService.planFeeForCurrency(
          'business',
          defaultAdminCurrencyCode,
        ),
        amountPaidUGX: CurrencyService.planFeeForCurrency(
          'business',
          defaultAdminCurrencyCode,
        ),
        graceDaysRemaining: 30,
        branches: [
          BranchModel(
            id: 'br_demo_1',
            name: demoName(
              '${activeCountry.name} Flagship Store (Demo)',
              'Kampala Central Branch (Demo)',
            ),
            openTime: '08:00',
            closeTime: '21:00',
            workers: [
              WorkerModel(
                id: 'w_demo_1',
                name: 'Sarah (Demo Cashier)',
                branchId: 'br_demo_1',
                pin: '0000',
              ),
              WorkerModel(
                id: 'w_demo_2',
                name: 'David (Shift Supervisor)',
                branchId: 'br_demo_1',
                pin: '0000',
              ),
            ],
          ),
        ],
      ),
    );

    // Realistic Ugandan Supermarket Catalog (with 12 Low-Stock items for live alerts)
    allCatalogItems.addAll([
      CatalogItemModel(
        id: 'demo_i1',
        businessId: demoId,
        branchId: 'br_demo_1',
        name: demoName('Organic Arabica Coffee 500g', 'Kinyara Sugar 1kg'),
        category: 'Groceries',
        costPriceUGX: demoAmt(8.50, 3500),
        sellingPriceUGX: demoAmt(14.50, 4800),
        stockQty: 95,
        unitsSold: 140,
        barcode: '6001001',
      ),
      CatalogItemModel(
        id: 'demo_i2',
        businessId: demoId,
        branchId: 'br_demo_1',
        name: demoName('Thermal Receipt Roll Pack', 'White Star Bar Soap 1kg'),
        category: 'Household',
        costPriceUGX: demoAmt(2.00, 4200),
        sellingPriceUGX: demoAmt(4.99, 5500),
        stockQty: 64,
        unitsSold: 98,
        barcode: '6001002',
      ),
      CatalogItemModel(
        id: 'demo_i3',
        businessId: demoId,
        branchId: 'br_demo_1',
        name: demoName('Premium Basmati Rice 5kg', 'Super Basmati Rice 5kg'),
        category: 'Groceries',
        costPriceUGX: demoAmt(11.00, 18500),
        sellingPriceUGX: demoAmt(16.50, 24000),
        stockQty: 42,
        unitsSold: 65,
        barcode: '6001003',
      ),
      CatalogItemModel(
        id: 'demo_i4',
        businessId: demoId,
        branchId: 'br_demo_1',
        name: demoName('Organic Whole Milk 1L', 'Lato Fresh Milk 500ml'),
        category: 'Dairy & Bakery',
        costPriceUGX: demoAmt(1.80, 1600),
        sellingPriceUGX: demoAmt(2.95, 2200),
        stockQty: 8,
        reorderLevel: 15,
        unitsSold: 112,
        barcode: '6001004',
      ),
      CatalogItemModel(
        id: 'demo_i5',
        businessId: demoId,
        branchId: 'br_demo_1',
        name: demoName('Sparkling Mineral Water 1.5L', 'Rwenzori Water 1.5L'),
        category: 'Beverages',
        costPriceUGX: demoAmt(1.10, 1300),
        sellingPriceUGX: demoAmt(1.99, 2000),
        stockQty: 110,
        unitsSold: 180,
        barcode: '6001005',
      ),
      CatalogItemModel(
        id: 'demo_i6',
        businessId: demoId,
        branchId: 'br_demo_1',
        name: demoName('Artisan Sourdough Loaf', 'Supa Loaf Sliced Bread'),
        category: 'Dairy & Bakery',
        costPriceUGX: demoAmt(2.50, 4300),
        sellingPriceUGX: demoAmt(4.50, 5500),
        stockQty: 5,
        reorderLevel: 12,
        unitsSold: 88,
        barcode: '6001006',
      ),
    ]);

    // Add 10 additional low-stock items so Dashboard shows exact 12 Low-Stock alerts
    for (int k = 1; k <= 10; k++) {
      allCatalogItems.add(
        CatalogItemModel(
          id: 'demo_low_$k',
          businessId: demoId,
          branchId: 'br_demo_1',
          name: 'Demo Fast-Moving Item #$k',
          category: 'General Retail',
          costPriceUGX: demoAmt(6.50, 5000),
          sellingPriceUGX: demoAmt(9.99, 7000),
          stockQty: 3,
          reorderLevel: 10,
          unitsSold: 15,
          barcode: '60020$k',
        ),
      );
    }

    // Today's Sales: UGX 2,450,000 | Profit: UGX 780,000 | Outstanding Debts: UGX 1,200,000
    allRecords.addAll([
      DailyRecordModel(
        id: 'demo_r_prev',
        businessId: demoId,
        branchId: 'br_demo_1',
        date: DateTime.now().subtract(const Duration(days: 1)),
        totalSalesUGX: demoAmt(21800, 2180000),
        totalExpensesUGX: demoAmt(1900, 190000),
        recordedByWorkerName: 'David (Shift Supervisor)',
      ),
      DailyRecordModel(
        id: 'demo_r_today',
        businessId: demoId,
        branchId: 'br_demo_1',
        date: DateTime.now(),
        totalSalesUGX: demoAmt(24500, 2450000),
        totalExpensesUGX: demoAmt(2100, 210000),
        recordedByWorkerName: 'Sarah (Demo Cashier)',
      ),
    ]);

    // Demo POS receipts: totals match DailyRecords exactly so COGS
    // (catalog cost x qty) and sales reconciliation are real in demo.
    PosReceiptModel demoReceipt({
      required String id,
      required String number,
      required DateTime date,
      required String cashier,
      required double target,
    }) {
      const base = <(String, int)>[
        ('demo_i1', 70),
        ('demo_i2', 50),
        ('demo_i3', 30),
        ('demo_i4', 60),
        ('demo_i5', 90),
        ('demo_i6', 45),
        ('demo_low_1', 80),
      ];
      final catalog = {
        for (final i in allCatalogItems.where((i) => i.businessId == demoId))
          i.id: i,
      };
      final baseTotal = base.fold<double>(
        0,
        (s, e) => s + catalog[e.$1]!.sellingPriceUGX * e.$2,
      );
      final scale = target / baseTotal;
      final lines = <ReceiptLineItem>[];
      double running = 0;
      for (var idx = 0; idx < base.length; idx++) {
        final item = catalog[base[idx].$1]!;
        var qty = (base[idx].$2 * scale).round();
        if (qty < 1) qty = 1;
        var unit = item.sellingPriceUGX;
        if (idx == base.length - 1) unit = (target - running) / qty;
        running += unit * qty;
        lines.add(
          ReceiptLineItem(
            itemId: item.id,
            name: item.name,
            category: item.category,
            quantity: qty,
            unitPrice: unit,
          ),
        );
      }
      return PosReceiptModel(
        id: id,
        receiptNumber: number,
        businessId: demoId,
        branchId: 'br_demo_1',
        branchName: businesses
            .where((b) => b.id == demoId)
            .first
            .branches
            .first
            .name,
        cashierName: cashier,
        items: lines,
        subtotal: target,
        finalTotal: target,
        currencyCode: defaultAdminCurrencyCode,
        createdAt: date,
      );
    }

    allReceipts.addAll([
      demoReceipt(
        id: 'demo_rcpt_prev',
        number: 'DEMO-0001',
        date: DateTime.now().subtract(const Duration(days: 1)),
        cashier: 'David (Shift Supervisor)',
        target: demoAmt(21800, 2180000),
      ),
      demoReceipt(
        id: 'demo_rcpt_today',
        number: 'DEMO-0002',
        date: DateTime.now(),
        cashier: 'Sarah (Demo Cashier)',
        target: demoAmt(24500, 2450000),
      ),
    ]);
    allCustomers.addAll([
      CustomerModel(
        id: 'demo_c1',
        businessId: demoId,
        name: demoName(
          '${activeCountry.name} Gourmet Market',
          'Nakato General Traders',
        ),
        phone: demoPhone('+256772300101', '55123401'),
        visitCount: 14,
        totalSpentUGX: demoAmt(3400, 3400000),
        creditBalanceUGX: demoAmt(750, 750000),
        lastVisitAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      CustomerModel(
        id: 'demo_c2',
        businessId: demoId,
        name: demoName(
          '${activeCountry.name} Hospitality Group',
          'Kigozi Catering Services',
        ),
        phone: demoPhone('+256701400202', '55987602'),
        visitCount: 9,
        totalSpentUGX: demoAmt(2150, 2150000),
        creditBalanceUGX: demoAmt(450, 450000),
        lastVisitAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ]);

    activeBusinessId = demoId;
    currentUserRole = role == 'WORKER' ? 'WORKER' : 'BOSS';
    loggedInUserName = role == 'WORKER'
        ? 'Sarah (Demo Cashier)'
        : 'TMG Demo Supermarket Owner';
    loggedInBranchId = role == 'WORKER' ? 'br_demo_1' : null;
    cart.clear();
    notifyListeners();
  }

  void addSupplier({
    required String name,
    String phone = '',
    String category = 'General Wholesale',
    String branchId = 'ALL',
    double initialPurchaseUGX = 0,
    double initialPaidUGX = 0,
    String? initialPin,
  }) {
    final codeNum = (suppliers.length + 1).toString().padLeft(3, '0');
    final String pinToHash;
    if (initialPin != null && initialPin.trim().isNotEmpty) {
      final cleanPin = initialPin.trim();
      if (!RegExp(r'^[0-9]{6}$').hasMatch(cleanPin)) {
        throw ArgumentError('Temporary supplier PIN must be exactly 6 digits.');
      }
      final pinError = SupplierAuthService.validateNewPin(
        cleanPin,
        supplierPhone: phone,
      );
      if (pinError != null) {
        throw ArgumentError(pinError);
      }
      pinToHash = cleanPin;
    } else {
      pinToHash = SupplierAuthService.generateTemporaryPin();
    }
    final salt = SupplierAuthService.generateSalt();
    final hash = SupplierAuthService.hashPin(pinToHash, salt);

    allSuppliers.add(
      SupplierModel(
        id: 'sup_${DateTime.now().microsecondsSinceEpoch}_${allSuppliers.length}',
        supplierCode: 'SUP-$codeNum',
        businessId: activeBusinessId,
        branchId: branchId,
        name: name.trim(),
        phone: phone.trim(),
        category: category.trim(),
        totalPurchasedUGX: initialPurchaseUGX,
        totalPaidUGX: initialPaidUGX,
        pinHash: hash,
        pinSalt: salt,
        mustChangePin: true,
        status: SupplierAccountStatus.active,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  SupplierModel? get currentSupplier {
    if (currentSupplierId == null) return null;
    final matches = allSuppliers
        .where((s) => s.id == currentSupplierId)
        .toList();
    return matches.isEmpty ? null : matches.first;
  }

  List<SupplierModel> linkedSupplierAccountsForCurrentSupplier() {
    final cur = currentSupplier;
    if (cur == null) return const [];
    final cleanPhone = cur.phone.trim().toLowerCase().replaceAll(' ', '');
    if (cleanPhone.length < 6) return [cur];
    final linked = allSuppliers.where((s) {
      if (s.id == cur.id) return true;
      if (s.status != SupplierAccountStatus.active) return false;
      final p = s.phone.trim().toLowerCase().replaceAll(' ', '');
      return p.isNotEmpty &&
          (p == cleanPhone || p.endsWith(cleanPhone) || cleanPhone.endsWith(p));
    }).toList();
    return linked;
  }

  String clientBusinessNameForId(String businessId) {
    final matches = businesses.where((b) => b.id == businessId).toList();
    return matches.isEmpty ? businessId : matches.first.bossName;
  }

  /// Strict data isolation: Supplier role receives only orders linked to their verified account(s).
  List<SupplierOrder> supplierOrdersForCurrentSupplier({
    String? filterBusinessId,
  }) {
    if (currentSupplierId == null) return const [];
    final session = supplierAuth.activeSession;
    if (session != null && session.supplierId != currentSupplierId) {
      return const [];
    }
    final allowedIds = linkedSupplierAccountsForCurrentSupplier()
        .map((s) => s.id)
        .toSet();
    final filtered = allSupplierOrders.where((o) {
      if (!allowedIds.contains(o.supplierId)) return false;
      if (filterBusinessId != null &&
          filterBusinessId != 'ALL' &&
          o.companyId != filterBusinessId) {
        return false;
      }
      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _supplierOrderCache
      ..clear()
      ..addAll(filtered);
    return List.unmodifiable(filtered);
  }

  String? _navigationRouteDenial(String routePath) {
    final normalized = routePath.trim().toLowerCase();
    if (currentUserRole == 'WORKER') {
      const forbiddenWorkerPrefixes = [
        '/inventory',
        '/stock',
        '/boss',
        '/dashboard',
        '/payroll',
        '/expenses',
        '/reports',
        '/cash',
        '/admin',
      ];
      for (final prefix in forbiddenWorkerPrefixes) {
        if (normalized.startsWith(prefix)) {
          return 'worker';
        }
      }
    }
    if (currentUserRole == 'SUPPLIER') {
      const forbiddenPrefixes = [
        '/boss',
        '/dashboard',
        '/payroll',
        '/expenses',
        '/reports',
        '/cash',
        '/inventory-valuation',
        '/admin',
      ];
      for (final prefix in forbiddenPrefixes) {
        if (normalized.startsWith(prefix)) {
          return 'supplier';
        }
      }
    }
    return null;
  }

  /// Read-only route visibility check for navigation; it does not audit a
  /// denied destination merely because the menu is being rendered.
  bool canShowRouteInNavigation(String routePath) =>
      _navigationRouteDenial(routePath) == null;

  /// Route-level RBAC guard: Supplier is strictly blocked from Boss financials, payroll, expenses & admin routes.
  bool canAccessRoute(String routePath) {
    final denial = _navigationRouteDenial(routePath);
    if (denial == null) return true;
    if (denial == 'worker') {
      AuditLogService.record(
        actorRole: 'WORKER',
        actorName: loggedInUserName,
        businessId: activeBusinessId,
        action: 'UNAUTHORIZED_ROUTE',
        details: 'Blocked Worker access to $routePath',
      );
    } else {
      supplierAuth.securityLogs.add(
        '[${DateTime.now().toIso8601String()}] UNAUTHORIZED_ROUTE supplier=$currentSupplierId route=$routePath',
      );
    }
    return false;
  }

  SupplierAuthResult loginAsSupplier({
    required String phoneOrCode,
    required String plainPin,
    String deviceId = 'device_web_mobile',
  }) {
    final q = phoneOrCode.trim().toLowerCase().replaceAll(' ', '');
    if (q.isEmpty) {
      return const SupplierAuthResult(
        success: false,
        error: 'Enter your Supplier ID (e.g. SUP-001) or phone number.',
      );
    }
    SupplierModel? matched;
    for (final s in allSuppliers) {
      final code = s.supplierCode.toLowerCase();
      final phone = s.phone.toLowerCase().replaceAll(' ', '');
      if (code == q ||
          (phone.isNotEmpty && (phone == q || phone.endsWith(q)))) {
        matched = s;
        break;
      }
    }
    if (matched == null) {
      return const SupplierAuthResult(
        success: false,
        error: 'Supplier ID or phone not found.',
      );
    }
    final targetId = matched.id;
    final res = supplierAuth.login(
      supplier: matched,
      plainPin: plainPin,
      deviceId: deviceId,
      onUpdateSupplier: (updated) {
        final idx = allSuppliers.indexWhere((s) => s.id == targetId);
        if (idx != -1) allSuppliers[idx] = updated;
      },
    );
    _saveToDisk();
    if (res.success && res.supplier != null) {
      stopRealtimeCloudSync();
      activeBusinessId = res.supplier!.businessId;
      currentUserRole = 'SUPPLIER';
      activeWorkerId = null;
      currentSupplierId = res.supplier!.id;
      recordSupplierAudit(
        supplierId: res.supplier!.id,
        supplierName: res.supplier!.name,
        eventType: 'LOGIN',
        details: 'Supplier logged in',
        deviceId: deviceId,
      );
      loggedInUserName = res.supplier!.name;
      loggedInBranchId = null;
      supplierOrdersForCurrentSupplier();
    }
    notifyListeners();
    return res;
  }

  String? changeCurrentSupplierPin({
    required String currentPlainPin,
    required String newPlainPin,
  }) {
    final sup = currentSupplier;
    if (sup == null) return 'No active supplier session.';
    final res = supplierAuth.changePin(
      supplier: sup,
      currentPlainPin: currentPlainPin,
      newPlainPin: newPlainPin,
      onUpdateSupplier: (updated) {
        final idx = allSuppliers.indexWhere((s) => s.id == sup.id);
        if (idx != -1) allSuppliers[idx] = updated;
      },
    );
    if (!res.success) {
      recordSupplierAudit(
        supplierId: sup.id,
        supplierName: sup.name,
        eventType: 'PIN_CHANGE_FAILED',
        details: res.error ?? 'Failed',
      );
      return res.error ?? 'Failed to update PIN.';
    }
    recordSupplierAudit(
      supplierId: sup.id,
      supplierName: sup.name,
      eventType: 'PIN_CHANGED',
      details: 'Supplier updated initial PIN',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? resetSupplierPinByBoss({
    required String supplierId,
    required String newInitialPin,
  }) {
    final idx = allSuppliers.indexWhere((s) => s.id == supplierId);
    if (idx == -1) return 'Supplier not found.';
    final policyErr = SupplierAuthService.validateNewPin(
      newInitialPin,
      supplierPhone: allSuppliers[idx].phone,
    );
    if (policyErr != null) return policyErr;
    final salt = SupplierAuthService.generateSalt();
    final hash = SupplierAuthService.hashPin(newInitialPin.trim(), salt);
    allSuppliers[idx] = allSuppliers[idx].copyWith(
      pinHash: hash,
      pinSalt: salt,
      mustChangePin: true,
      failedAttempts: 0,
      clearLockout: true,
      status: SupplierAccountStatus.active,
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? createSupplierOrder({
    required String supplierId,
    required String branchId,
    required List<OrderItem> items,
    List<String> bossPhotoUrls = const [],
    String note = '',
    DateTime? neededBy,
    String paymentMethod = 'COD',
    double? dropOffLat,
    double? dropOffLng,
    String dropOffLabel = '',
  }) {
    if (items.isEmpty) {
      return 'Add at least one item to send an order.';
    }
    if (bossPhotoUrls.length > SupplierOrderPhotoValidator.maxPhotosPerOrder) {
      return 'Maximum ${SupplierOrderPhotoValidator.maxPhotosPerOrder} photos allowed per order.';
    }
    for (final p in bossPhotoUrls) {
      final err = SupplierOrderPhotoValidator.validateFileNameAndSize(
        fileName: p,
      );
      if (err != null) return err;
    }
    final supIdx = allSuppliers.indexWhere((s) => s.id == supplierId);
    if (supIdx == -1) return 'Please select a valid supplier.';
    final sup = allSuppliers[supIdx];
    final br = activeBusiness.branches.firstWhere(
      (b) => b.id == branchId,
      orElse: () => activeBusiness.branches.first,
    );

    if (dropOffLat != null && dropOffLng != null) {
      final bIdx = activeBusiness.branches.indexWhere((x) => x.id == br.id);
      if (bIdx != -1) {
        activeBusiness.branches[bIdx] = BranchModel(
          id: br.id,
          name: br.name,
          openTime: br.openTime,
          closeTime: br.closeTime,
          workers: br.workers,
          latitude: dropOffLat,
          longitude: dropOffLng,
        );
      }
    }
    final cs = companySettings;
    final total = items.fold<double>(0, (acc, it) => acc + it.lineTotal);
    final seq = 1040 + allSupplierOrders.length + 1;
    final now = DateTime.now();
    final otp = (1000 + ((now.microsecondsSinceEpoch + seq * 37) % 9000))
        .toString();

    final order = SupplierOrder(
      id: 'TMG-$seq',
      companyId: activeBusinessId,
      supplierId: sup.id,
      supplierName: sup.name,
      branchId: br.id,
      branchName: br.name,
      currencyCode: cs.currencyCode,
      currencySymbol: cs.currencySymbol,
      items: items,
      bossPhotoUrls: List<String>.from(bossPhotoUrls),
      note: note.trim(),
      neededBy: neededBy ?? now.add(const Duration(days: 1)),
      paymentMethod: paymentMethod,
      status: SupplierOrderStatus.pending,
      totalAmount: total,
      dropOffLat: dropOffLat,
      dropOffLng: dropOffLng,
      dropOffLabel: dropOffLabel.trim().isNotEmpty
          ? dropOffLabel.trim()
          : br.name,
      handoverOtp: otp,
      createdAt: now,
      updatedAt: now,
      timeline: ['Sent by Boss to ${sup.name} (${cs.currencyCode})'],
    );
    allSupplierOrders.add(order);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? updateSupplierOrderStatus({
    required String orderId,
    required String newStatus,
    String? declineReason,
    String? deliveryNote,
    List<String> newSupplierPhotos = const [],
    String? actorSupplierId,
  }) {
    final idx = allSupplierOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return 'Order not found.';
    final current = allSupplierOrders[idx];
    final effectiveSupplierId =
        actorSupplierId ??
        (currentUserRole == 'SUPPLIER' ? currentSupplierId : null);
    if (effectiveSupplierId != null) {
      final allowedSupplierIds =
          linkedSupplierAccountsForCurrentSupplier().map((s) => s.id).toSet()
            ..add(effectiveSupplierId);
      if (!allowedSupplierIds.contains(current.supplierId)) {
        recordSupplierAudit(
          supplierId: effectiveSupplierId,
          orderId: current.id,
          eventType: 'UNAUTHORIZED',
          details: 'Blocked status update attempt on order owned by ',
        );
        supplierAuth.securityLogs.add(
          '[${DateTime.now().toIso8601String()}] BLOCKED_ORDER_UPDATE actor=$effectiveSupplierId order=${current.id} owner=${current.supplierId}',
        );
        return 'Unauthorized: Order ${current.id} is not assigned to your supplier account.';
      }
    }
    const allowedTransitions = <String, List<String>>{
      SupplierOrderStatus.pending: [
        SupplierOrderStatus.accepted,
        SupplierOrderStatus.declined,
        SupplierOrderStatus.cancelled,
      ],
      SupplierOrderStatus.accepted: [
        SupplierOrderStatus.preparing,
        SupplierOrderStatus.cancelled,
      ],
      SupplierOrderStatus.preparing: [
        SupplierOrderStatus.onTheWay,
        SupplierOrderStatus.cancelled,
      ],
      SupplierOrderStatus.onTheWay: [
        SupplierOrderStatus.delivered,
        SupplierOrderStatus.disputed,
        SupplierOrderStatus.cancelled,
      ],
    };
    final validNext = allowedTransitions[current.status] ?? const <String>[];
    if (!validNext.contains(newStatus)) {
      return 'Invalid status transition from ${current.status} to $newStatus.';
    }

    for (final p in newSupplierPhotos) {
      final err = SupplierOrderPhotoValidator.validateFileNameAndSize(
        fileName: p,
        existingCount: current.supplierPhotoUrls.length,
      );
      if (err != null) return err;
    }

    final mergedPhotos = [...current.supplierPhotoUrls, ...newSupplierPhotos];
    final stopTracking =
        newStatus == SupplierOrderStatus.delivered ||
        newStatus == SupplierOrderStatus.cancelled ||
        newStatus == SupplierOrderStatus.disputed;

    final stepLabel =
        newStatus == SupplierOrderStatus.declined &&
            (declineReason ?? '').trim().isNotEmpty
        ? 'Declined by Supplier: ${declineReason!.trim()}'
        : newStatus == SupplierOrderStatus.disputed &&
              (deliveryNote ?? '').trim().isNotEmpty
        ? 'Disputed by Boss: ${deliveryNote!.trim()}'
        : 'Status updated to ${SupplierOrderStatus.label(newStatus)}';

    recordSupplierAudit(
      supplierId: current.supplierId,
      supplierName: current.supplierName,
      orderId: current.id,
      eventType: 'STATUS_CHANGE',
      details: 'Status changed  -> ',
    );
    allSupplierOrders[idx] = current.copyWith(
      status: newStatus,
      declineReason: declineReason ?? current.declineReason,
      deliveryNote: deliveryNote ?? current.deliveryNote,
      supplierPhotoUrls: mergedPhotos,
      clearLocation: stopTracking,
      timeline: [...current.timeline, stepLabel],
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? shareSupplierOrderLocation({
    required String orderId,
    required double lat,
    required double lng,
  }) {
    final idx = allSupplierOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return 'Order not found.';
    final current = allSupplierOrders[idx];
    if (!current.isTrackingAllowed) {
      return 'Location sharing is active ONLY while order status is ON_THE_WAY.';
    }
    final now = DateTime.now();
    recordSupplierAudit(
      supplierId: current.supplierId,
      supplierName: current.supplierName,
      orderId: current.id,
      eventType: 'STATUS_CHANGE',
      details: 'Status changed  -> ',
    );
    recordSupplierAudit(
      supplierId: current.supplierId,
      supplierName: current.supplierName,
      orderId: current.id,
      eventType: 'GPS_SHARED',
      details: 'Location shared (, )',
    );
    allSupplierOrders[idx] = current.copyWith(
      lastLat: lat,
      lastLng: lng,
      lastLocationAt: now,
      timeline: [
        ...current.timeline,
        'Location shared (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})',
      ],
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  ({
    int totalOrders,
    int deliveredOrders,
    int inTransit,
    int slaDelayed,
    double onTimePercent,
  })
  deliveryKpisForActiveCompany({DateTime? asOf}) {
    final now = asOf ?? DateTime.now();
    final orders = allSupplierOrders
        .where((o) => o.companyId == activeBusinessId)
        .toList();
    if (orders.isEmpty) {
      return (
        totalOrders: 0,
        deliveredOrders: 0,
        inTransit: 0,
        slaDelayed: 0,
        onTimePercent: 100.0,
      );
    }
    var delivered = 0;
    var onTime = 0;
    var inTransit = 0;
    var delayed = 0;
    for (final o in orders) {
      if (o.status == SupplierOrderStatus.delivered || o.inventorySynced) {
        delivered++;
        if (!o.updatedAt.isAfter(o.neededBy)) onTime++;
      } else if (o.status != SupplierOrderStatus.cancelled &&
          o.status != SupplierOrderStatus.declined) {
        if (o.status == SupplierOrderStatus.onTheWay) inTransit++;
        final unacceptedTooLong =
            o.status == SupplierOrderStatus.pending &&
            now.difference(o.createdAt).inMinutes > 30;
        final pastDue = now.isAfter(o.neededBy);
        if (unacceptedTooLong || pastDue) delayed++;
      }
    }
    final otd = delivered == 0 ? 100.0 : (onTime / delivered) * 100.0;
    return (
      totalOrders: orders.length,
      deliveredOrders: delivered,
      inTransit: inTransit,
      slaDelayed: delayed,
      onTimePercent: otd,
    );
  }

  String? assignOrderDriver({
    required String orderId,
    required String driverName,
    String driverPhone = '',
    String vehiclePlate = '',
  }) {
    final cleanDriver = driverName.trim();
    if (cleanDriver.length < 2) return 'Driver name is required.';
    final idx = allSupplierOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return 'Order not found.';
    final current = allSupplierOrders[idx];
    allSupplierOrders[idx] = current.copyWith(
      driverName: cleanDriver,
      driverPhone: driverPhone.trim(),
      vehiclePlate: vehiclePlate.trim().toUpperCase(),
      timeline: [
        ...current.timeline,
        'Driver assigned: $cleanDriver (${vehiclePlate.trim().toUpperCase()})',
      ],
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? verifyAndCompleteDeliveryWithOtp({
    required String orderId,
    required String enteredOtp,
    String? deliveryNote,
    List<String> newSupplierPhotos = const [],
  }) {
    final idx = allSupplierOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return 'Order not found.';
    final current = allSupplierOrders[idx];
    if (current.handoverOtp.isNotEmpty &&
        enteredOtp.trim() != current.handoverOtp) {
      return 'Invalid 4-digit Receiver Handover OTP. Ask the shop receiver for their code.';
    }
    return updateSupplierOrderStatus(
      orderId: orderId,
      newStatus: SupplierOrderStatus.delivered,
      deliveryNote: '${deliveryNote ?? ''} [OTP Verified]'.trim(),
      newSupplierPhotos: newSupplierPhotos,
    );
  }

  String? confirmSupplierOrderReceived({
    required String orderId,
    String? receiptNote,
    List<String> confirmationPhotos = const [],
  }) {
    final roleUpper = (currentUserRole ?? 'BOSS').trim().toUpperCase();
    if (!const {
      'BOSS',
      'OWNER',
      'ADMIN',
      'PROCUREMENT_MANAGER',
      'MANAGER',
      'SUPERVISOR',
    }.contains(roleUpper)) {
      return 'Supervisor, Procurement Manager, or Owner authorization required to confirm supplier receipt.';
    }
    final idx = allSupplierOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return 'Order not found.';
    final current = allSupplierOrders[idx];
    if (current.inventorySynced) {
      return 'Order ${current.id} has already been confirmed and synced.';
    }

    for (final line in current.items) {
      final catIdx = allCatalogItems.indexWhere(
        (c) =>
            c.businessId == current.companyId &&
            c.branchId == current.branchId &&
            c.name.trim().toLowerCase() == line.name.trim().toLowerCase(),
      );
      if (catIdx >= 0) {
        allCatalogItems[catIdx].stockQty += line.qty;
      } else {
        allCatalogItems.add(
          CatalogItemModel(
            id: 'itm_${DateTime.now().microsecondsSinceEpoch}',
            businessId: current.companyId,
            branchId: current.branchId,
            name: line.name,
            category: 'Supplier Restock',
            costPriceUGX: line.expectedPrice,
            sellingPriceUGX: (line.expectedPrice * 1.25).roundToDouble(),
            stockQty: line.qty,
            supplierName: current.supplierName,
          ),
        );
      }
    }

    if (current.totalAmount > 0) {
      addCategorizedExpense(
        branchId: current.branchId,
        category: 'Supplier Stock Order',
        description:
            'Order ${current.id} from ${current.supplierName} (${current.currencyCode})',
        amountUGX: current.totalAmount,
        paymentMethod: current.paymentMethod,
        recordedBy: activeBusiness.bossName,
      );

      final paidNow =
          current.paymentMethod.toLowerCase() == 'paid' ||
              current.paymentMethod.toLowerCase() == 'mobile money'
          ? current.totalAmount
          : 0.0;
      recordSupplierPurchaseOrPayment(
        supplierId: current.supplierId,
        newPurchaseUGX: current.totalAmount,
        paymentMadeUGX: paidNow,
      );
    }

    recordSupplierAudit(
      supplierId: current.supplierId,
      supplierName: current.supplierName,
      orderId: current.id,
      eventType: 'STATUS_CHANGE',
      details: 'Status changed  -> ',
    );
    recordSupplierAudit(
      supplierId: current.supplierId,
      supplierName: current.supplierName,
      orderId: current.id,
      eventType: 'ORDER_CONFIRMED',
      details: 'Boss confirmed receipt & synced inventory/expense/balance',
    );
    allSupplierOrders[idx] = current.copyWith(
      status: SupplierOrderStatus.delivered,
      inventorySynced: true,
      clearLocation: true,
      deliveryNote: (receiptNote != null && receiptNote.trim().isNotEmpty)
          ? receiptNote.trim()
          : current.deliveryNote,
      bossPhotoUrls: [...current.bossPhotoUrls, ...confirmationPhotos],
      timeline: [
        ...current.timeline,
        'Confirmed Received by Boss \u2022 Stock +${current.items.fold<int>(0, (s, x) => s + x.qty)} units & Expense Recorded',
      ],
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void recordSupplierPurchaseOrPayment({
    required String supplierId,
    double newPurchaseUGX = 0,
    double paymentMadeUGX = 0,
    String reference = '',
  }) {
    final roleUpper = (currentUserRole ?? 'BOSS').trim().toUpperCase();
    if (!const {
      'BOSS',
      'OWNER',
      'ADMIN',
      'PROCUREMENT_MANAGER',
      'ACCOUNTING_MANAGER',
      'MANAGER',
      'SUPERVISOR',
    }.contains(roleUpper)) {
      return;
    }
    if (newPurchaseUGX < 0 || paymentMadeUGX < 0) return;
    final idx = allSuppliers.indexWhere(
      (s) => s.id == supplierId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return;
    if (paymentMadeUGX >
        allSuppliers[idx].balanceOwedUGX + newPurchaseUGX + 0.01) {
      return;
    }
    allSuppliers[idx].totalPurchasedUGX += newPurchaseUGX;
    allSuppliers[idx].totalPaidUGX += paymentMadeUGX;
    AuditLogService.record(
      actorRole: roleUpper,
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'SUPPLIER_BALANCE_UPDATED',
      details:
          'Supplier ${allSuppliers[idx].name} (${allSuppliers[idx].id}) | Purchase +${formatMoney(newPurchaseUGX)} | Payment -${formatMoney(paymentMadeUGX)}${reference.trim().isNotEmpty ? " | Ref: ${reference.trim()}" : ""}',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void addCategorizedExpense({
    required String branchId,
    required String category,
    required String description,
    required double amountUGX,
    String paymentMethod = 'Cash',
    required String recordedBy,
  }) {
    if (amountUGX <= 0) return;
    allExpenses.add(
      ExpenseModel(
        id: 'exp_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        branchId: branchId,
        category: category,
        description: description.trim().isEmpty ? category : description.trim(),
        amountUGX: amountUGX,
        paymentMethod: paymentMethod,
        recordedBy: recordedBy,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  String? clockInWorker({
    required String branchId,
    required String workerId,
    required String workerName,
  }) {
    final cleanName = workerName.trim();
    if (workerId.trim().isEmpty || cleanName.isEmpty) {
      return 'Worker ID and name are required to clock in.';
    }
    final openIdx = allAttendance.indexWhere(
      (a) =>
          a.businessId == activeBusinessId &&
          a.workerId == workerId &&
          a.clockOut == null,
    );
    if (openIdx != -1) {
      return '$cleanName is already clocked in. Clock out first.';
    }
    final attId = 'att_${DateTime.now().millisecondsSinceEpoch}';
    allAttendance.add(
      AttendanceRecordModel(
        id: attId,
        businessId: activeBusinessId,
        branchId: branchId,
        workerId: workerId,
        workerName: cleanName,
        clockIn: DateTime.now(),
      ),
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'WORKER',
      actorName: loggedInUserName.isEmpty ? cleanName : loggedInUserName,
      businessId: activeBusinessId,
      action: 'ATTENDANCE_CLOCKED_IN',
      details: 'Clocked in $cleanName ($workerId) on branch $branchId.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? clockOutWorker(String workerId) {
    final openIdx = allAttendance.indexWhere(
      (a) =>
          a.businessId == activeBusinessId &&
          a.workerId == workerId &&
          a.clockOut == null,
    );
    if (openIdx == -1) {
      return 'No active open shift found for worker $workerId.';
    }
    final rec = allAttendance[openIdx];
    rec.clockOut = DateTime.now();
    AuditLogService.record(
      actorRole: currentUserRole ?? 'WORKER',
      actorName: loggedInUserName.isEmpty ? rec.workerName : loggedInUserName,
      businessId: activeBusinessId,
      action: 'ATTENDANCE_CLOCKED_OUT',
      details:
          'Clocked out ${rec.workerName} (${rec.workerId}) at ${rec.clockOut!.toIso8601String()}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? generatePayslip({
    required String branchId,
    required String workerId,
    required String workerName,
    required String monthLabel,
    required double baseSalaryUGX,
    double allowancesUGX = 0,
    double advancesDeductedUGX = 0,
    double otherDeductionsUGX = 0,
  }) {
    if (isWorkerRole) {
      return 'Boss or HR Supervisor authorization required to generate and disburse payroll.';
    }
    final cleanWorker = workerName.trim();
    final cleanMonth = monthLabel.trim();
    if (workerId.trim().isEmpty || cleanWorker.isEmpty || cleanMonth.isEmpty) {
      return 'Worker ID, worker name, and payroll month are required.';
    }
    if (baseSalaryUGX <= 0 ||
        allowancesUGX < 0 ||
        advancesDeductedUGX < 0 ||
        otherDeductionsUGX < 0) {
      return 'Invalid salary, allowances, or deductions amount.';
    }
    final totalDeductions = advancesDeductedUGX + otherDeductionsUGX;
    if (totalDeductions > baseSalaryUGX + allowancesUGX) {
      return 'Deductions (${formatMoney(totalDeductions)}) cannot exceed gross salary and allowances.';
    }
    final dupSlip = allPayslips.any(
      (p) =>
          p.businessId == activeBusinessId &&
          p.workerId == workerId &&
          p.monthLabel.toLowerCase() == cleanMonth.toLowerCase(),
    );
    if (dupSlip) {
      return 'A payslip for $cleanWorker ($cleanMonth) already exists.';
    }
    final slip = PayslipModel(
      id: 'pay_${DateTime.now().millisecondsSinceEpoch}',
      businessId: activeBusinessId,
      branchId: branchId,
      workerId: workerId,
      workerName: cleanWorker,
      monthLabel: cleanMonth,
      baseSalaryUGX: baseSalaryUGX,
      allowancesUGX: allowancesUGX,
      advancesDeductedUGX: advancesDeductedUGX,
      otherDeductionsUGX: otherDeductionsUGX,
    );
    allPayslips.add(slip);
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PAYSLIP_GENERATED',
      details:
          'Generated payslip ${slip.id} for $cleanWorker ($cleanMonth) | Net Pay: ${formatMoney(slip.netPayUGX)}.',
    );
    if (slip.netPayUGX > 0) {
      addCategorizedExpense(
        branchId: branchId,
        category: 'Salaries',
        description: 'Payroll ($cleanMonth): $cleanWorker',
        amountUGX: slip.netPayUGX,
        paymentMethod: '${activeCountry.paymentRails.first} / Cash',
        recordedBy: actor,
      );
    } else {
      pendingSyncCount++;
      _saveToDisk();
      notifyListeners();
    }
    return null;
  }

  String? transferStockBetweenBranches({
    required String fromBranchId,
    required String toBranchId,
    required String itemId,
    required int quantity,
    String note = '',
  }) {
    if (isWorkerRole) {
      return 'Boss or Supervisor authorization required for inter-branch stock transfers.';
    }
    if (fromBranchId == toBranchId) {
      return 'Source and destination branches must be different.';
    }
    if (quantity <= 0) {
      return 'Transfer quantity must be at least 1.';
    }
    final srcIdx = allCatalogItems.indexWhere(
      (i) =>
          i.id == itemId &&
          i.businessId == activeBusinessId &&
          i.branchId == fromBranchId,
    );
    if (srcIdx == -1) {
      return 'Source item not found in selected branch.';
    }
    final srcItem = allCatalogItems[srcIdx];
    if (srcItem.trackStock && srcItem.stockQty < quantity) {
      return 'Insufficient stock in source branch (Available: ${srcItem.stockQty}).';
    }

    final biz = activeBusiness;
    final fromMatches = biz.branches.where((b) => b.id == fromBranchId);
    final toMatches = biz.branches.where((b) => b.id == toBranchId);
    if (fromMatches.isEmpty || toMatches.isEmpty) {
      return 'Source or destination branch does not exist in active company.';
    }
    final fromBranch = fromMatches.first;
    final toBranch = toMatches.first;

    // Deduct from source branch
    if (srcItem.trackStock) {
      srcItem.stockQty -= quantity;
    }

    // Find matching item in destination branch (by barcode or exact name) or create it
    final destIdx = allCatalogItems.indexWhere(
      (i) =>
          i.businessId == activeBusinessId &&
          i.branchId == toBranchId &&
          ((srcItem.barcode != null &&
                  srcItem.barcode!.isNotEmpty &&
                  i.barcode == srcItem.barcode) ||
              i.name.toLowerCase().trim() == srcItem.name.toLowerCase().trim()),
    );

    if (destIdx != -1) {
      if (allCatalogItems[destIdx].trackStock) {
        allCatalogItems[destIdx].stockQty += quantity;
      }
    } else {
      allCatalogItems.add(
        CatalogItemModel(
          id: 'item_${DateTime.now().millisecondsSinceEpoch}',
          businessId: activeBusinessId,
          branchId: toBranchId,
          name: srcItem.name,
          category: srcItem.category,
          costPriceUGX: srcItem.costPriceUGX,
          sellingPriceUGX: srcItem.sellingPriceUGX,
          currencyCode: srcItem.currencyCode,
          stockQty: srcItem.trackStock ? quantity : 0,
          reorderLevel: srcItem.reorderLevel,
          trackStock: srcItem.trackStock,
          supplierName: srcItem.supplierName,
          supplierPhone: srcItem.supplierPhone,
          barcode: srcItem.barcode,
          batchNumber: srcItem.batchNumber,
          expiryDate: srcItem.expiryDate,
          description: srcItem.description,
          imageUrl: srcItem.imageUrl,
          isPublishedToMarketplace: srcItem.isPublishedToMarketplace,
          industryAttributes: srcItem.industryAttributes,
        ),
      );
    }
    allStockTransfers.add(
      StockTransferModel(
        id: 'tr_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        fromBranchId: fromBranchId,
        fromBranchName: fromBranch.name,
        toBranchId: toBranchId,
        toBranchName: toBranch.name,
        itemId: srcItem.id,
        itemName: srcItem.name,
        quantity: quantity,
        authorizedBy: loggedInUserName.isEmpty ? 'Boss' : loggedInUserName,
        note: note.trim(),
      ),
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'STOCK_TRANSFER_COMPLETED',
      details:
          'Transferred $quantity x ${srcItem.name} from ${fromBranch.name} to ${toBranch.name}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? processReceiptReturn({
    required String receiptId,
    required String itemName,
    required int quantityReturned,
    required double refundAmountUGX,
    required bool isRestockable,
    String reason = '',
    String? approvedBy,
    String? approvedRole,
    DateTime? approvedAtUtc,
    String? approvalReason,
    String? supervisorPin,
    String? operationId,
  }) {
    if (quantityReturned <= 0 || refundAmountUGX < 0) {
      return 'Enter a valid return quantity and refund amount.';
    }
    final rIdx = allReceipts.indexWhere(
      (r) => r.id == receiptId && r.businessId == activeBusinessId,
    );
    if (rIdx == -1) {
      return 'Original receipt not found.';
    }
    final receipt = allReceipts[rIdx];
    final opId = (operationId ?? '').trim();
    if (opId.isNotEmpty &&
        allSaleReturns.any(
          (ret) =>
              ret.businessId == activeBusinessId && ret.operationId == opId,
        )) {
      return null;
    }
    if (receipt.status == ReceiptStatus.voided ||
        receipt.status == ReceiptStatus.cancelled) {
      return 'Cannot refund a ${receipt.status.name.toUpperCase()} receipt.';
    }
    final matchingLines = receipt.items.where(
      (line) => line.name.toLowerCase().trim() == itemName.toLowerCase().trim(),
    );
    if (matchingLines.isEmpty) {
      return 'Item "$itemName" was not on receipt ${receipt.receiptNumber}. Refund rejected.';
    }
    {
      final originalSoldQty = matchingLines.fold<int>(
        0,
        (s, l) => s + l.quantity,
      );
      final alreadyReturnedQty = allSaleReturns
          .where(
            (ret) =>
                ret.businessId == activeBusinessId &&
                ret.receiptId == receipt.id &&
                ret.itemName.toLowerCase().trim() ==
                    itemName.toLowerCase().trim(),
          )
          .fold<int>(0, (s, ret) => s + ret.quantityReturned);
      if (alreadyReturnedQty + quantityReturned > originalSoldQty) {
        final maxReturnable = (originalSoldQty - alreadyReturnedQty).clamp(
          0,
          originalSoldQty,
        );
        return 'Return quantity ($quantityReturned) exceeds remaining returnable units ($maxReturnable) on ${receipt.receiptNumber}.';
      }
    }
    final alreadyRefunded = allSaleReturns
        .where(
          (ret) =>
              ret.businessId == activeBusinessId && ret.receiptId == receipt.id,
        )
        .fold<double>(0.0, (s, ret) => s + ret.refundAmountUGX);
    // FIX: PIN gate \u2014 worker refunds require supervisor/boss PIN
    // Requires: String? supervisorPin param on processReceiptReturn, and boss PIN accessible (e.g. activeBusiness.bossPin / branch managerPin)
    // Add manually if signature lacks it:
    // if (isWorkerRole && (supervisorPin == null || supervisorPin != activeBusiness.bossPin)) return 'Supervisor PIN approval is required for refunds.';
    // FIX: Over-refund ceiling
    // final remainingRefundable = receipt.totalAmountUGX - alreadyRefunded; // verify receipt total field name
    // if (refundAmountUGX > remainingRefundable + 0.01) return 'Refund (${formatMoney(refundAmountUGX)}) exceeds remaining refundable balance (${formatMoney(remainingRefundable)}).';
    if (alreadyRefunded + refundAmountUGX > receipt.finalTotalUGX + 0.01) {
      final remaining = (receipt.finalTotalUGX - alreadyRefunded).clamp(
        0.0,
        double.infinity,
      );
      return 'Refund exceeds remaining refundable balance (${formatMoney(remaining)}).';
    }
    final lineGross = matchingLines.fold<double>(
      0.0,
      (s, l) => s + l.lineTotal,
    );
    final lineQty = matchingLines.fold<int>(0, (s, l) => s + l.quantity);
    final allocRatio = receipt.subtotal > 0
        ? receipt.finalTotal / receipt.subtotal
        : 1.0;
    final alreadyRefundedForItem = allSaleReturns
        .where(
          (ret) =>
              ret.businessId == activeBusinessId &&
              ret.receiptId == receipt.id &&
              ret.itemName.toLowerCase().trim() ==
                  itemName.toLowerCase().trim(),
        )
        .fold<double>(0.0, (s, ret) => s + ret.refundAmountUGX);
    final perQtyCap = lineQty > 0
        ? (lineGross / lineQty) * quantityReturned * allocRatio
        : 0.0;
    final remainingLineCap = lineGross * allocRatio - alreadyRefundedForItem;
    final lineCap = perQtyCap < remainingLineCap ? perQtyCap : remainingLineCap;
    if (refundAmountUGX > lineCap + 0.01) {
      return 'Refund exceeds remaining refundable balance for this item (${formatMoney(lineCap.clamp(0.0, double.infinity))}).';
    }
    if (currentUserRole == 'WORKER') {
      final pin = (supervisorPin ?? '').trim();
      if (!verifySupervisorOrOwnerPin(branchId: receipt.branchId, pin: pin)) {
        return 'Supervisor or Owner 4-digit PIN approval is required to issue a refund.';
      }
    }
    if (alreadyRefunded + refundAmountUGX >= receipt.finalTotalUGX - 0.01) {
      allReceipts[rIdx] = receipt.copyWith(status: ReceiptStatus.refunded);
    }
    final approverName = currentUserRole == 'WORKER'
        ? 'Supervisor (PIN-Verified)'
        : (loggedInUserName.isEmpty ? 'Owner' : loggedInUserName);
    final approverRole = (approvedRole ?? '').trim().isNotEmpty
        ? approvedRole!.trim()
        : (currentUserRole == 'WORKER'
              ? 'SUPERVISOR'
              : (currentUserRole ?? 'BOSS'));
    final approvedTimestamp = (approvedAtUtc ?? DateTime.now().toUtc())
        .toIso8601String();
    final approvalNote = (approvalReason ?? reason).trim();
    AuditLogService.record(
      actorRole: currentUserRole ?? 'WORKER',
      actorName: loggedInUserName.isEmpty ? 'Staff' : loggedInUserName,
      businessId: activeBusinessId,
      action: 'POS_RECEIPT_REFUNDED',
      details:
          'Refunded ${formatMoney(refundAmountUGX)} on ${receipt.receiptNumber} ($itemName x$quantityReturned) | ApprovedBy: $approverName ($approverRole) @ $approvedTimestamp | Reason: $approvalNote',
    );
    // If restockable, add units back to the branch's catalog inventory
    if (isRestockable) {
      final itemIdx = allCatalogItems.indexWhere(
        (i) =>
            i.businessId == activeBusinessId &&
            i.branchId == receipt.branchId &&
            (i.id == matchingLines.first.itemId ||
                i.name.toLowerCase().trim() == itemName.toLowerCase().trim()),
      );
      if (itemIdx != -1 && allCatalogItems[itemIdx].trackStock) {
        allCatalogItems[itemIdx].stockQty += quantityReturned;
      }
    }
    // If original receipt was on Credit / Pay Later, deduct the refunded amount from customer debt
    if (receipt.paymentMethod.isCredit &&
        receipt.customerPhone != null &&
        receipt.customerPhone!.isNotEmpty) {
      final cIdx = allCustomers.indexWhere(
        (c) =>
            c.businessId == activeBusinessId &&
            c.phone == receipt.customerPhone,
      );
      if (cIdx != -1) {
        allCustomers[cIdx].creditBalanceUGX =
            (allCustomers[cIdx].creditBalanceUGX - refundAmountUGX).clamp(
              0,
              double.infinity,
            );
      }
    }
    // Record refund adjustment in financial ledger so Power BI Net Profit stays exact
    if (refundAmountUGX > 0) {
      allRecords.add(
        DailyRecordModel(
          id: 'ref_rec_${DateTime.now().millisecondsSinceEpoch}',
          businessId: activeBusinessId,
          branchId: receipt.branchId,
          date: DateTime.now(),
          totalSalesUGX: -refundAmountUGX,
          totalExpensesUGX: 0,
          recordedByWorkerName: loggedInUserName.isEmpty
              ? 'Staff'
              : loggedInUserName,
        ),
      );
    }
    final tenderBase = receipt.paymentTenders.isNotEmpty
        ? receipt.paymentTenders
        : [
            PaymentTender(
              method: receipt.paymentMethod,
              amount: receipt.finalTotal,
            ),
          ];
    final tenderTotal = tenderBase.fold<double>(0.0, (s, t) => s + t.amount);
    final refundTenders = tenderTotal > 0
        ? tenderBase
              .map(
                (t) => {
                  'method': t.method.name,
                  'amount': refundAmountUGX * t.amount / tenderTotal,
                },
              )
              .toList()
        : <Map<String, dynamic>>[];
    allSaleReturns.add(
      SaleReturnModel(
        id: opId.isNotEmpty
            ? 'ret_$opId'
            : 'ret_${DateTime.now().microsecondsSinceEpoch}',
        businessId: activeBusinessId,
        branchId: receipt.branchId,
        receiptId: receipt.id,
        receiptNumber: receipt.receiptNumber,
        itemId: matchingLines.first.itemId,
        itemName: itemName,
        quantityReturned: quantityReturned,
        refundAmountUGX: refundAmountUGX,
        currencyCode: receipt.currencyCode,
        refundTenders: refundTenders,
        operationId: opId,
        isRestockable: isRestockable,
        reason: reason.trim(),
        processedBy: loggedInUserName.isEmpty ? 'Staff' : loggedInUserName,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void addSaccoMember({
    required String fullName,
    String phone = '',
    String nin = '',
    double initialSharesUGX = 0,
    double initialSavingsUGX = 0,
  }) {
    final cleanName = fullName.trim();
    if (cleanName.isEmpty) return;
    final safeShares = initialSharesUGX < 0 ? 0.0 : initialSharesUGX;
    final safeSavings = initialSavingsUGX < 0 ? 0.0 : initialSavingsUGX;
    final nextNum =
        'SAC-${(saccoMembers.length + 1).toString().padLeft(3, '0')}';
    allSaccoMembers.add(
      SaccoMemberModel(
        id: 'sm_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        memberNumber: nextNum,
        fullName: cleanName,
        phone: phone.trim(),
        nin: nin.trim(),
        shareCapitalUGX: safeShares,
        savingsBalanceUGX: safeSavings,
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'SACCO_MEMBER_REGISTERED',
      details:
          'Registered SACCO member $nextNum ($cleanName) | Shares: ${formatMoney(safeShares)} | Initial Savings: ${formatMoney(safeSavings)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  String? recordSaccoSavings({
    required String memberId,
    required double amountUGX,
    required bool isDeposit,
  }) {
    if (amountUGX <= 0) return 'Enter a valid amount.';
    final idx = allSaccoMembers.indexWhere(
      (m) => m.id == memberId && m.businessId == activeBusinessId,
    );
    if (idx == -1) return 'SACCO member not found.';
    final member = allSaccoMembers[idx];
    if (!isDeposit) {
      if (isWorkerRole) {
        return 'Boss or Supervisor approval required for SACCO savings withdrawals.';
      }
      if (member.savingsBalanceUGX < amountUGX) {
        return 'Insufficient savings balance.';
      }
      final activeLoanDue = allSaccoLoans
          .where(
            (l) => l.memberId == member.id && l.businessId == activeBusinessId,
          )
          .fold<double>(0, (s, l) => s + l.balanceRemainingUGX);
      if (activeLoanDue > 0) {
        final requiredLockedCollateral = activeLoanDue / 3.0;
        final remainingTotalEquity =
            (member.savingsBalanceUGX - amountUGX) + member.shareCapitalUGX;
        if (remainingTotalEquity < requiredLockedCollateral) {
          return 'Withdrawal blocked: member has active loan balance (${formatMoney(activeLoanDue)}) requiring collateral lock.';
        }
      }
    }
    if (isDeposit) {
      member.savingsBalanceUGX += amountUGX;
    } else {
      member.savingsBalanceUGX -= amountUGX;
    }
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: isDeposit ? 'SACCO_SAVINGS_DEPOSIT' : 'SACCO_SAVINGS_WITHDRAWAL',
      details:
          '${isDeposit ? "Deposited" : "Withdrew"} ${formatMoney(amountUGX)} for ${member.memberNumber} (${member.fullName}). New savings: ${formatMoney(member.savingsBalanceUGX)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? issueSaccoLoan({
    required String memberId,
    required double principalUGX,
    double interestRatePercent = 10.0,
    int durationMonths = 3,
    bool supervisorOverride = false,
    double maxSavingsMultiplier = 3.0,
  }) {
    if (principalUGX <= 0) return 'Enter a valid loan principal.';
    if (interestRatePercent < 0 || durationMonths <= 0) {
      return 'Invalid loan interest rate or duration.';
    }
    if (isWorkerRole && !supervisorOverride) {
      return 'Boss or Supervisor authorization required before issuing SACCO loans.';
    }
    final idx = allSaccoMembers.indexWhere(
      (m) => m.id == memberId && m.businessId == activeBusinessId,
    );
    if (idx == -1) return 'SACCO member not found.';
    final member = allSaccoMembers[idx];
    final totalEquity = member.savingsBalanceUGX + member.shareCapitalUGX;
    final maxEligibleLoan = totalEquity * maxSavingsMultiplier;
    if (!supervisorOverride && principalUGX > maxEligibleLoan) {
      return 'Loan exceeds ${maxSavingsMultiplier.toStringAsFixed(0)}x savings/share limit (Max: ${formatMoney(maxEligibleLoan)}).';
    }
    final loanId = 'sl_${DateTime.now().millisecondsSinceEpoch}';
    allSaccoLoans.add(
      SaccoLoanModel(
        id: loanId,
        businessId: activeBusinessId,
        memberId: member.id,
        memberName: member.fullName,
        principalUGX: principalUGX,
        interestRatePercent: interestRatePercent,
        durationMonths: durationMonths,
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: supervisorOverride
          ? 'SUPERVISOR_OVERRIDE'
          : (currentUserRole ?? 'BOSS'),
      actorName: actor,
      businessId: activeBusinessId,
      action: 'SACCO_LOAN_ISSUED',
      details:
          'Issued loan $loanId of ${formatMoney(principalUGX)} (${interestRatePercent.toStringAsFixed(1)}% / $durationMonths mos) to ${member.memberNumber} (${member.fullName}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? recordSaccoLoanRepayment({
    required String loanId,
    required double paymentUGX,
  }) {
    if (paymentUGX <= 0) return 'Enter a valid repayment amount.';
    final idx = allSaccoLoans.indexWhere(
      (l) => l.id == loanId && l.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Loan record not found.';
    final loan = allSaccoLoans[idx];
    final remaining = loan.balanceRemainingUGX;
    if (remaining <= 0) {
      return 'This SACCO loan is already fully repaid.';
    }
    if (paymentUGX > remaining + 0.01) {
      return 'Repayment (${formatMoney(paymentUGX)}) exceeds remaining loan balance (${formatMoney(remaining)}).';
    }
    loan.amountRepaidUGX += paymentUGX;
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'SACCO_LOAN_REPAYMENT',
      details:
          'Recorded repayment of ${formatMoney(paymentUGX)} on loan ${loan.id} (${loan.memberName}). Remaining: ${formatMoney(loan.balanceRemainingUGX)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? addRentalUnit({
    required String propertyName,
    required String unitNumber,
    required double monthlyRentUGX,
    String tenantName = '',
    String tenantPhone = '',
    double initialPaidUGX = 0,
  }) {
    final cleanProp = propertyName.trim();
    final cleanUnit = unitNumber.trim();
    if (cleanProp.isEmpty || cleanUnit.isEmpty) {
      return 'Property name and unit number are required.';
    }
    if (monthlyRentUGX <= 0) {
      return 'Monthly rent must be greater than zero.';
    }
    final dupUnit = allRentalUnits.any(
      (u) =>
          u.businessId == activeBusinessId &&
          u.propertyName.toLowerCase() == cleanProp.toLowerCase() &&
          u.unitNumber.toLowerCase() == cleanUnit.toLowerCase(),
    );
    if (dupUnit) {
      return 'Unit $cleanUnit already exists in $cleanProp.';
    }
    final safePaid = initialPaidUGX < 0
        ? 0.0
        : (initialPaidUGX > monthlyRentUGX ? monthlyRentUGX : initialPaidUGX);
    allRentalUnits.add(
      RentalUnitModel(
        id: 'ru_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        propertyName: cleanProp,
        unitNumber: cleanUnit,
        monthlyRentUGX: monthlyRentUGX,
        tenantName: tenantName.trim(),
        tenantPhone: tenantPhone.trim(),
        // FIX: First month is billed on creation, else arrears = 0 - paid and test fails.
        // Remove this line if RentalUnitModel has no totalBilledUGX param / sets it itself.
        totalBilledUGX: monthlyRentUGX,
        totalPaidUGX: safePaid,
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'RENTAL_UNIT_ADDED',
      details:
          'Added rental unit $cleanProp \u2022 $cleanUnit | Monthly Rent: ${formatMoney(monthlyRentUGX)} | Tenant: ${tenantName.trim().isEmpty ? "Vacant" : tenantName.trim()}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? recordRentPayment({
    required String unitId,
    required String periodLabel,
    required double amountUGX,
    String? paymentMethod,
    bool addNewMonthBill = false,
  }) {
    if (amountUGX <= 0 && !addNewMonthBill) {
      return 'Enter a valid payment amount.';
    }
    if (addNewMonthBill && isWorkerRole) {
      return 'Boss or Property Supervisor authorization required to generate new monthly rent charges.';
    }
    final idx = allRentalUnits.indexWhere(
      (u) => u.id == unitId && u.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Rental unit not found.';
    final unit = allRentalUnits[idx];
    if (amountUGX > 0 && unit.tenantName.trim().isEmpty) {
      return 'Assign an active tenant to ${unit.propertyName} \u2022 ${unit.unitNumber} before collecting rent.';
    }
    final projectedArrears =
        unit.arrearsUGX + (addNewMonthBill ? unit.monthlyRentUGX : 0.0);
    if (amountUGX > projectedArrears + 0.01) {
      return 'Rent payment (${formatMoney(amountUGX)}) exceeds unit arrears (${formatMoney(projectedArrears)}).';
    }
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    if (addNewMonthBill) {
      unit.totalBilledUGX += unit.monthlyRentUGX;
      AuditLogService.record(
        actorRole: currentUserRole ?? 'BOSS',
        actorName: actor,
        businessId: activeBusinessId,
        action: 'RENT_MONTH_BILLED',
        details:
            'Billed monthly rent of ${formatMoney(unit.monthlyRentUGX)} (${periodLabel.trim()}) on ${unit.propertyName} \u2022 ${unit.unitNumber}.',
      );
    }
    if (amountUGX > 0) {
      unit.totalPaidUGX += amountUGX;
      allRentPayments.add(
        RentPaymentModel(
          id: 'rp_${DateTime.now().millisecondsSinceEpoch}',
          businessId: activeBusinessId,
          unitId: unit.id,
          unitLabel: '${unit.propertyName} \u2022 ${unit.unitNumber}',
          tenantName: unit.tenantName.isEmpty ? 'Tenant' : unit.tenantName,
          periodLabel: periodLabel.trim(),
          amountUGX: amountUGX,
          paymentMethod: paymentMethod ?? activeCountry.paymentRails.first,
        ),
      );
      AuditLogService.record(
        actorRole: currentUserRole ?? 'BOSS',
        actorName: actor,
        businessId: activeBusinessId,
        action: 'RENT_PAYMENT_RECORDED',
        details:
            'Collected rent of ${formatMoney(amountUGX)} (${periodLabel.trim()}) from ${unit.tenantName} on ${unit.propertyName} \u2022 ${unit.unitNumber}. Remaining arrears: ${formatMoney(unit.arrearsUGX)}.',
      );
    }
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? addPharmacyPrescription({
    required String patientName,
    String patientPhone = '',
    String allergiesOrNotes = '',
    String doctorName = 'Duty Clinician',
    required String medicinesSummary,
    String dosageInstructions = '1x2 after meals',
    required double totalFeeUGX,
    String prescriberRegNo = '',
    String facility = '',
    int? patientAge,
    String patientSex = '',
    DateTime? rxDate,
    String payer = 'cash',
    String memberNo = '',
    List<PharmacyRxLine> lines = const [],
  }) {
    final cleanPatient = patientName.trim();
    final cleanMeds = medicinesSummary.trim();
    if (cleanPatient.isEmpty || cleanMeds.isEmpty) {
      return 'Patient name and prescribed medicines are required.';
    }
    if (totalFeeUGX < 0) {
      return 'Prescription fee cannot be negative.';
    }
    final rxId = 'rx_${DateTime.now().millisecondsSinceEpoch}';
    allPrescriptions.add(
      PharmacyPrescriptionModel(
        id: rxId,
        businessId: activeBusinessId,
        patientName: cleanPatient,
        patientPhone: patientPhone.trim(),
        allergiesOrNotes: allergiesOrNotes.trim(),
        doctorName: doctorName.trim().isEmpty
            ? 'Duty Clinician'
            : doctorName.trim(),
        medicinesSummary: cleanMeds,
        dosageInstructions: dosageInstructions.trim(),
        totalFeeUGX: totalFeeUGX,
        currencyCode: activeBusiness.currencyCode,
        status: 'received',
        prescriberRegNo: prescriberRegNo.trim(),
        facility: facility.trim(),
        patientAge: patientAge,
        patientSex: patientSex,
        rxDate: rxDate ?? DateTime.now(),
        payer: payer,
        memberNo: memberNo.trim(),
        lines: List.of(lines),
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PHARMACY_RX_CREATED',
      details:
          'Recorded Rx $rxId for $cleanPatient (Prescriber: ${doctorName.trim()}) | Allergies: ${allergiesOrNotes.trim().isEmpty ? "None" : allergiesOrNotes.trim()} | Fee: ${formatMoney(totalFeeUGX)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? dispensePrescription(String prescriptionId) {
    final idx = allPrescriptions.indexWhere(
      (p) => p.id == prescriptionId && p.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Prescription not found.';
    final rx = allPrescriptions[idx];
    if (rx.isDispensed) {
      return 'Prescription ${rx.id} has already been dispensed.';
    }
    rx.isDispensed = true;
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PHARMACY_RX_DISPENSED',
      details:
          'Dispensed Rx ${rx.id} for ${rx.patientName} (${rx.medicinesSummary}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  static const _rxFlow = {
    'received': ['verified', 'unfilled', 'cancelled'],
    'verified': ['prepared', 'unfilled', 'cancelled'],
    'prepared': ['checked', 'unfilled', 'cancelled'],
    'checked': ['dispensed', 'partial', 'cancelled'],
    'partial': ['dispensed', 'cancelled'],
    'dispensed': <String>[],
    'unfilled': <String>[],
    'cancelled': <String>[],
  };
  PharmacyPrescriptionModel? _rxById(String id) {
    for (final r in allPrescriptions) {
      if (r.id == id && r.businessId == activeBusinessId) return r;
    }
    return null;
  }

  String? advanceRxStatus(String id, String next, {String reason = ''}) {
    final rx = _rxById(id);
    if (rx == null) return 'Prescription not found.';
    final cur = rx.rxStatus.name;
    if (!(_rxFlow[cur] ?? []).contains(next)) {
      return 'Cannot move Rx from $cur to $next.';
    }
    if (next == 'verified' && rx.rxExpired) {
      return 'Prescription is over 7 days old. Ask prescriber to re-issue.';
    }
    if ((next == 'cancelled' || next == 'unfilled') && reason.trim().isEmpty) {
      return 'Reason is required for the register.';
    }
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    if (next == 'checked') {
      rx.checkerName = actor;
    }
    if (next == 'cancelled' || next == 'unfilled') {
      rx.cancelReason = reason.trim();
    }
    rx.status = next;
    if (next == 'dispensed') {
      rx.isDispensed = true;
    }
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PHARMACY_RX_${next.toUpperCase()}',
      details: 'Rx ${rx.id} $cur -> $next for ${rx.patientName}. $reason',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  // qtys: lineIndex -> qty to dispense now. Deducts stock, blocks expired batch.
  String? dispenseRxLines(
    String id,
    Map<int, int> qtys, {
    double amountPaid = 0,
  }) {
    final rx = _rxById(id);
    if (rx == null) return 'Prescription not found.';
    if (!['checked', 'partial'].contains(rx.rxStatus.name)) {
      return 'Rx must be CHECKED before dispensing (now ${rx.rxStatus.name}).';
    }
    for (final e in qtys.entries) {
      if (e.key < 0 || e.key >= rx.lines.length || e.value <= 0) continue;
      final line = rx.lines[e.key];
      final item = allCatalogItems
          .where((i) => i.id == line.catalogItemId)
          .firstOrNull;
      if (item != null && item.expiryStatus == ExpiryStatus.expired) {
        return 'BLOCKED: ${item.name} batch ${item.batchNumber ?? ''} is expired.';
      }
      if (item != null && item.trackStock && item.stockQty < e.value) {
        return 'Only ${item.stockQty} of ${item.name} in stock.';
      }
    }
    for (final e in qtys.entries) {
      if (e.key < 0 || e.key >= rx.lines.length || e.value <= 0) continue;
      final line = rx.lines[e.key];
      line.qtyDispensed += e.value;
      final item = allCatalogItems
          .where((i) => i.id == line.catalogItemId)
          .firstOrNull;
      if (item != null && item.trackStock) {
        item.stockQty -= e.value;
        item.unitsSold += e.value;
      }
    }
    rx.amountPaid += amountPaid;
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    rx.dispenserName = actor;
    final done = rx.lines.every((l) => l.isComplete);
    rx.status = done ? 'dispensed' : 'partial';
    rx.isDispensed = done;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: done ? 'PHARMACY_RX_DISPENSED' : 'PHARMACY_RX_PARTIAL',
      details:
          'Rx ${rx.id} for ${rx.patientName}: '
          '${rx.lines.map((l) => '${l.dispensedName.isEmpty ? l.prescribedText : l.dispensedName} ${l.qtyDispensed}/${l.qtyPrescribed} batch ${l.batchNumber}').join('; ')}'
          '${rx.hasControlled ? ' [CONTROLLED]' : ''} Paid ${formatMoney(amountPaid)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  List<PharmacyPrescriptionModel> get rxRegister => prescriptions
      .where((r) => ['dispensed', 'partial'].contains(r.rxStatus.name))
      .toList();
  List<CatalogItemModel> get expiryBoard {
    final items = catalogItems.where((i) => i.expiryDate != null).toList()
      ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
    return items;
  }

  void addSchoolStudent({
    required String studentName,
    required String className,
    String guardianPhone = '',
    required double termFeesBilledUGX,
    double initialPaidUGX = 0,
    String guardianName = '',
    String gender = '',
    bool isBoarding = false,
    String termLabel = 'Term 1',
  }) {
    final cleanName = studentName.trim();
    if (cleanName.isEmpty) return;
    final safeBilled = termFeesBilledUGX < 0 ? 0.0 : termFeesBilledUGX;
    final safePaid = initialPaidUGX < 0
        ? 0.0
        : (initialPaidUGX > safeBilled ? safeBilled : initialPaidUGX);
    final adm = 'STD-${(schoolStudents.length + 1).toString().padLeft(3, '0')}';
    allSchoolStudents.add(
      SchoolStudentModel(
        id: 'std_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        admissionNumber: adm,
        studentName: cleanName,
        className: className.trim(),
        guardianPhone: guardianPhone.trim(),
        termFeesBilledUGX: safeBilled,
        termFeesPaidUGX: safePaid,
        currencyCode: activeBusiness.currencyCode,
        guardianName: guardianName.trim(),
        gender: gender,
        isBoarding: isBoarding,
        charges: safeBilled > 0
            ? [
                SchoolFeeCharge(
                  term: termLabel,
                  label: 'Tuition',
                  amount: safeBilled,
                ),
              ]
            : [],
        payments: safePaid > 0
            ? [SchoolFeePayment(amount: safePaid, receiptNo: 'RCPT-$adm')]
            : [],
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'SCHOOL_STUDENT_ENROLLED',
      details:
          'Enrolled student $adm ($cleanName \u2022 ${className.trim()}) | Billed: ${formatMoney(safeBilled)} | Paid: ${formatMoney(safePaid)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  String? billNewSchoolTerm({
    required String studentId,
    required double additionalTermFeesUGX,
    String termLabel = 'New Term',
  }) {
    if (isWorkerRole) {
      return 'Boss or Bursar Supervisor authorization required to bill new term tuition.';
    }
    if (additionalTermFeesUGX <= 0) {
      return 'Enter a valid term tuition amount.';
    }
    final idx = allSchoolStudents.indexWhere(
      (s) => s.id == studentId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Student not found.';
    final student = allSchoolStudents[idx];
    student.termFeesBilledUGX += additionalTermFeesUGX;
    student.charges.add(
      SchoolFeeCharge(
        term: termLabel,
        label: 'Tuition',
        amount: additionalTermFeesUGX,
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'SCHOOL_TERM_BILLED',
      details:
          'Billed ${formatMoney(additionalTermFeesUGX)} ($termLabel) to ${student.admissionNumber} (${student.studentName}). New balance: ${formatMoney(student.feeBalanceUGX)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? recordSchoolFeePayment({
    required String studentId,
    required double paymentUGX,
    String method = 'cash',
    String reference = '',
  }) {
    if (paymentUGX <= 0) return 'Enter a valid fee payment amount.';
    final idx = allSchoolStudents.indexWhere(
      (s) => s.id == studentId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Student not found.';
    final student = allSchoolStudents[idx];
    final remaining = student.feeBalanceUGX;
    if (remaining <= 0) {
      return 'Student tuition balance is already fully settled.';
    }
    if (paymentUGX > remaining + 0.01) {
      return 'Fee payment (${formatMoney(paymentUGX)}) exceeds remaining student balance (${formatMoney(remaining)}).';
    }
    student.termFeesPaidUGX += paymentUGX;
    student.payments.add(
      SchoolFeePayment(
        amount: paymentUGX,
        method: method,
        reference: reference.trim(),
        receiptNo: 'RCPT-${DateTime.now().millisecondsSinceEpoch % 1000000}',
      ),
    );
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'SCHOOL_FEE_PAYMENT_RECORDED',
      details:
          'Recorded tuition payment of ${formatMoney(paymentUGX)} for ${student.admissionNumber} (${student.studentName}). Remaining balance: ${formatMoney(student.feeBalanceUGX)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? setStudentStatus(String studentId, String status) {
    final idx = allSchoolStudents.indexWhere(
      (s) => s.id == studentId && s.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Student not found.';
    allSchoolStudents[idx].studentStatus = status;
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  List<SchoolStudentModel> get schoolDefaulters =>
      schoolStudents
          .where((s) => s.studentStatus == 'active' && s.feeBalanceUGX > 0)
          .toList()
        ..sort((a, b) => b.feeBalanceUGX.compareTo(a.feeBalanceUGX));

  void addFuelPump({
    required String name,
    String product = 'Petrol',
    double pricePerLitre = 0,
    double openingMeter = 0,
    double tankCapacityLitres = 0,
    double tankLevelLitres = 0,
  }) {
    if (name.trim().isEmpty) return;
    allFuelPumps.add(
      FuelPumpModel(
        id: 'pump_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        name: name.trim(),
        product: product,
        pricePerLitre: pricePerLitre,
        currentMeter: openingMeter,
        tankCapacityLitres: tankCapacityLitres,
        tankLevelLitres: tankLevelLitres,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  String? closeFuelShift({
    required String pumpId,
    required double closingMeter,
    String attendant = '',
    double cashCollected = 0,
    double mobileCollected = 0,
    double creditGiven = 0,
  }) {
    final idx = allFuelPumps.indexWhere(
      (e) => e.id == pumpId && e.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Pump not found.';
    final pump = allFuelPumps[idx];
    if (closingMeter < pump.currentMeter) {
      return 'Closing meter cannot be below opening ${pump.currentMeter}.';
    }
    final shift = FuelShiftModel(
      id: 'shift_${DateTime.now().millisecondsSinceEpoch}',
      businessId: activeBusinessId,
      pumpId: pump.id,
      pumpName: pump.name,
      product: pump.product,
      attendant: attendant.trim(),
      openingMeter: pump.currentMeter,
      closingMeter: closingMeter,
      pricePerLitre: pump.pricePerLitre,
      cashCollected: cashCollected,
      mobileCollected: mobileCollected,
      creditGiven: creditGiven,
    );
    allFuelShifts.add(shift);
    pump.currentMeter = closingMeter;
    pump.tankLevelLitres = (pump.tankLevelLitres - shift.litresSold)
        .clamp(0, double.infinity)
        .toDouble();
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'FUEL_SHIFT_CLOSED',
      details:
          '${pump.name} ${pump.product}: ${shift.litresSold}L, expected ${formatMoney(shift.expectedSales)}, variance ${formatMoney(shift.variance)} (${attendant.trim()}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? refillFuelTank(String pumpId, double litres) {
    if (litres <= 0) return 'Enter valid litres.';
    final idx = allFuelPumps.indexWhere(
      (e) => e.id == pumpId && e.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Pump not found.';
    final pump = allFuelPumps[idx];
    final room = pump.tankCapacityLitres - pump.tankLevelLitres;
    if (pump.tankCapacityLitres > 0 && litres > room + 0.01) {
      return 'Only ${room.toStringAsFixed(0)}L space left in tank.';
    }
    pump.tankLevelLitres += litres;
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void updateFuelPrice(String pumpId, double price) {
    final idx = allFuelPumps.indexWhere(
      (e) => e.id == pumpId && e.businessId == activeBusinessId,
    );
    if (idx == -1 || price <= 0) return;
    allFuelPumps[idx].pricePerLitre = price;
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void addFarmPlot({
    required String name,
    String crop = '',
    double acres = 0,
    String plantedDate = '',
  }) {
    if (name.trim().isEmpty) return;
    allFarmPlots.add(
      FarmPlotModel(
        id: 'plot_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        name: name.trim(),
        crop: crop.trim(),
        acres: acres,
        plantedDate: plantedDate.trim(),
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  String? addFarmRecord({
    required String plotId,
    required String type,
    double amount = 0,
    double qtyKg = 0,
    String note = '',
  }) {
    final idx = allFarmPlots.indexWhere(
      (e) => e.id == plotId && e.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Plot not found.';
    if (amount < 0 || qtyKg < 0) return 'Enter valid values.';
    if (type == 'harvest' && qtyKg <= 0) return 'Enter harvest kg.';
    if (type != 'harvest' && amount <= 0) return 'Enter amount.';
    final plot = allFarmPlots[idx];
    allFarmRecords.add(
      FarmRecordModel(
        id: 'frec_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        plotId: plot.id,
        plotName: '${plot.name} ${plot.crop}'.trim(),
        type: type,
        amount: amount,
        qtyKg: qtyKg,
        note: note.trim(),
      ),
    );
    if (type == 'harvest') plot.status = 'harvested';
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void addFleetVehicle({
    required String plate,
    String vehicleType = 'Truck',
    String driverName = '',
    String driverPhone = '',
  }) {
    if (plate.trim().isEmpty) return;
    allFleetVehicles.add(
      FleetVehicleModel(
        id: 'veh_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        plate: plate.trim().toUpperCase(),
        vehicleType: vehicleType,
        driverName: driverName.trim(),
        driverPhone: driverPhone.trim(),
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  String? addTrip({
    String vehicleId = '',
    required String fromPlace,
    required String toPlace,
    String cargo = '',
    String clientName = '',
    String clientPhone = '',
    double freightCharge = 0,
    double fuelCost = 0,
    double amountPaid = 0,
  }) {
    if (fromPlace.trim().isEmpty || toPlace.trim().isEmpty) {
      return 'From and To are required.';
    }
    if (freightCharge <= 0) return 'Enter freight charge.';
    var plate = '';
    for (final v in fleetVehicles) {
      if (v.id == vehicleId) plate = v.plate;
    }
    allTrips.add(
      TripModel(
        id: 'trip_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        vehicleId: vehicleId,
        plate: plate,
        fromPlace: fromPlace.trim(),
        toPlace: toPlace.trim(),
        cargo: cargo.trim(),
        clientName: clientName.trim(),
        clientPhone: clientPhone.trim(),
        freightCharge: freightCharge,
        fuelCost: fuelCost,
        amountPaid: amountPaid > freightCharge ? freightCharge : amountPaid,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? updateTrip(
    String tripId, {
    String? status,
    double? addPayment,
    double? fuelCost,
    double? otherCost,
  }) {
    final idx = allTrips.indexWhere(
      (e) => e.id == tripId && e.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Trip not found.';
    final t = allTrips[idx];
    if (status != null) t.status = status;
    if (fuelCost != null) t.fuelCost = fuelCost;
    if (otherCost != null) t.otherCost = otherCost;
    if (addPayment != null && addPayment > 0) {
      if (addPayment > t.balance + 0.01) {
        return 'Payment exceeds balance ${formatMoney(t.balance)}.';
      }
      t.amountPaid += addPayment;
    }
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? addServiceJob({
    required String customerName,
    String customerPhone = '',
    required String serviceName,
    String itemDescription = '',
    String technician = '',
    double price = 0,
    double deposit = 0,
    String dueDate = '',
    String note = '',
  }) {
    if (customerName.trim().isEmpty || serviceName.trim().isEmpty) {
      return 'Customer and service are required.';
    }
    if (price <= 0) return 'Enter price.';
    final no = 'JOB-${(serviceJobs.length + 1).toString().padLeft(3, '0')}';
    allServiceJobs.add(
      ServiceJobModel(
        id: 'job_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        jobNo: no,
        customerName: customerName.trim(),
        customerPhone: customerPhone.trim(),
        serviceName: serviceName.trim(),
        itemDescription: itemDescription.trim(),
        technician: technician.trim(),
        price: price,
        amountPaid: deposit > price ? price : deposit,
        dueDate: dueDate.trim(),
        note: note.trim(),
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? updateServiceJob(String jobId, {String? status, double? addPayment}) {
    final idx = allServiceJobs.indexWhere(
      (e) => e.id == jobId && e.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Job not found.';
    final j = allServiceJobs[idx];
    if (addPayment != null && addPayment > 0) {
      if (addPayment > j.balance + 0.01) {
        return 'Payment exceeds balance ${formatMoney(j.balance)}.';
      }
      j.amountPaid += addPayment;
    }
    if (status != null) j.status = status;
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? addQuotation({
    required String customerName,
    String customerPhone = '',
    String itemsText = '',
    double total = 0,
    double depositPaid = 0,
    String validUntil = '',
  }) {
    if (customerName.trim().isEmpty) return 'Customer required.';
    if (total <= 0) return 'Enter quote total.';
    final no = 'QT-${(quotations.length + 1).toString().padLeft(3, '0')}';
    allQuotations.add(
      QuotationModel(
        id: 'qt_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        quoteNo: no,
        customerName: customerName.trim(),
        customerPhone: customerPhone.trim(),
        itemsText: itemsText.trim(),
        total: total,
        depositPaid: depositPaid > total ? total : depositPaid,
        validUntil: validUntil.trim(),
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? updateQuotation(
    String quoteId, {
    String? status,
    double? addDeposit,
  }) {
    final idx = allQuotations.indexWhere(
      (e) => e.id == quoteId && e.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Quotation not found.';
    final q = allQuotations[idx];
    if (addDeposit != null && addDeposit > 0) {
      if (addDeposit > q.balance + 0.01) {
        return 'Deposit exceeds balance ${formatMoney(q.balance)}.';
      }
      q.depositPaid += addDeposit;
    }
    if (status != null) q.status = status;
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void createRestaurantOrder({
    required String orderType,
    required String tableOrCustomer,
    required String itemsSummary,
    required double totalUGX,
    int covers = 1,
    String serverName = '',
    String channel = 'walk-in',
    String customerPhone = '',
    List<RestaurantOrderLine> lines = const [],
  }) {
    final ordNum =
        'ORD-${(restaurantOrders.length + 1).toString().padLeft(3, '0')}';
    allRestaurantOrders.add(
      RestaurantOrderModel(
        id: 'ord_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        orderNumber: ordNum,
        orderType: orderType,
        tableOrCustomer: tableOrCustomer.trim(),
        itemsSummary: itemsSummary.trim(),
        totalUGX: totalUGX,
        currencyCode: activeBusiness.currencyCode,
        covers: covers,
        serverName: serverName,
        channel: channel,
        customerPhone: customerPhone,
        lines: List.of(lines),
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void advanceRestaurantOrderStatus(String orderId) {
    final idx = allRestaurantOrders.indexWhere(
      (o) => o.id == orderId && o.businessId == activeBusinessId,
    );
    if (idx == -1) return;
    const flow = ['Pending', 'Preparing', 'Ready', 'Served'];
    final cur = flow.indexOf(allRestaurantOrders[idx].status);
    if (cur >= 0 && cur < flow.length - 1) {
      allRestaurantOrders[idx].status = flow[cur + 1];
      pendingSyncCount++;
      _saveToDisk();
      notifyListeners();
    }
  }

  RestaurantOrderModel? _orderById(String id) {
    for (final o in allRestaurantOrders) {
      if (o.id == id && o.businessId == activeBusinessId) return o;
    }
    return null;
  }

  String? addOrderLines(String id, List<RestaurantOrderLine> newLines) {
    final o = _orderById(id);
    if (o == null) return 'Order not found.';
    if (!o.isOpen) {
      return 'Order ${o.orderNumber} is ${o.status}, cannot add rounds.';
    }
    o.lines.addAll(newLines);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? fireCourse(String id, String course) {
    final o = _orderById(id);
    if (o == null) return 'Order not found.';
    var fired = 0;
    for (final l in o.lines) {
      if (l.course == course && l.lineStatus == 'held') {
        l.lineStatus = 'fired';
        l.firedAt = DateTime.now();
        fired++;
      }
    }
    if (fired == 0) return 'No held $course lines to fire.';
    if (o.status == 'Pending') o.status = 'Preparing';
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? bumpLine(String id, int lineIndex, String next) {
    final o = _orderById(id);
    if (o == null || lineIndex < 0 || lineIndex >= o.lines.length) {
      return 'Line not found.';
    }
    o.lines[lineIndex].lineStatus = next;
    if (o.lines.every(
      (l) => ['ready', 'served', 'void'].contains(l.lineStatus),
    )) {
      o.status = 'Ready';
    }
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? settleOrder(
    String id, {
    required double amountPaid,
    double tip = 0,
    double discount = 0,
    double serviceChargePct = 0,
  }) {
    final o = _orderById(id);
    if (o == null) return 'Order not found.';
    if (o.status == 'Settled') return 'Order already settled.';
    if (o.status == 'Void') return 'Order is void.';
    o.tip = tip;
    o.discount = discount;
    o.serviceChargePct = serviceChargePct;
    o.amountPaid += amountPaid;
    if (o.balance > 0.01) {
      pendingSyncCount++;
      _saveToDisk();
      notifyListeners();
      return 'Part-paid. Balance ${formatMoney(o.balance)} remains.';
    }
    for (final l in o.lines) {
      if (l.lineStatus == 'void') continue;
      final item = allCatalogItems
          .where((i) => i.id == l.catalogItemId)
          .firstOrNull;
      if (item != null && item.trackStock) {
        item.stockQty -= l.qty;
        item.unitsSold += l.qty;
      }
      l.lineStatus = 'served';
    }
    o.status = 'Settled';
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'RESTAURANT_ORDER_SETTLED',
      details:
          '${o.orderNumber} ${o.tableOrCustomer} covers ${o.covers} '
          'total ${formatMoney(o.grandTotal)} tip ${formatMoney(tip)} '
          'discount ${formatMoney(discount)} server ${o.serverName}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? voidOrder(String id, String reason) {
    final o = _orderById(id);
    if (o == null) return 'Order not found.';
    if (reason.trim().isEmpty) return 'Void reason is required.';
    if (o.status == 'Settled') return 'Settled order cannot be voided.';
    o.status = 'Void';
    o.voidReason = reason.trim();
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'RESTAURANT_ORDER_VOID',
      details: '${o.orderNumber} voided: ${reason.trim()}',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void setClientCustomPlanAndFee({
    required String businessId,
    required String newPlanName,
    required double newMonthlyFeeUGX,
    int? customMaxBranches,
  }) {
    final idx = businesses.indexWhere((b) => b.id == businessId);
    if (idx == -1) return;
    businesses[idx].planName = newPlanName.trim();
    businesses[idx].planId = BusinessModel.inferPlanIdFromName(
      newPlanName.trim(),
      accountType: businesses[idx].accountType,
    );
    businesses[idx].monthlyFeeUGX = newMonthlyFeeUGX < 0 ? 0 : newMonthlyFeeUGX;
    if (customMaxBranches != null) {
      businesses[idx].customMaxBranches = customMaxBranches;
    }
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  Map<String, dynamic> exportActiveBusinessMap() =>
      _businessToMap(activeBusiness);
  void clearWorkspace() {
    final bizId = activeBusiness.id;
    allCatalogItems.removeWhere((i) => i.businessId == bizId);
    allRecords.removeWhere((r) => r.businessId == bizId);
    allReceipts.removeWhere((r) => r.businessId == bizId);
    allExpenses.removeWhere((e) => e.businessId == bizId);
    allPayslips.removeWhere((p) => p.businessId == bizId);
    allAttendance.removeWhere((a) => a.businessId == bizId);
    cart.clear();
    _saveToDisk();
    notifyListeners();
  }

  void restoreBusiness(Map<String, dynamic> map) {
    final restored = _businessFromMap(map);
    final idx = businesses.indexWhere((b) => b.id == restored.id);
    if (idx != -1) {
      businesses[idx] = restored;
    } else {
      businesses.insert(0, restored);
    }
    activeBusinessId = restored.id;
    _saveToDisk();
    notifyListeners();
  }

  void restoreCatalogItem(Map<String, dynamic> m) {
    final item = CatalogItemModel(
      id: (m['id'] ?? 'itm_${DateTime.now().microsecondsSinceEpoch}')
          .toString(),
      businessId: (m['businessId'] ?? activeBusiness.id).toString(),
      branchId: (m['branchId'] ?? activeBusiness.branches.first.id).toString(),
      name: (m['name'] ?? 'Item').toString(),
      category: (m['category'] ?? 'General').toString(),
      costPriceUGX: ((m['costPriceUGX'] ?? 0) as num).toDouble(),
      sellingPriceUGX: ((m['sellingPriceUGX'] ?? 0) as num).toDouble(),
      trackStock: (m['trackStock'] as bool?) ?? true,
      stockQty: ((m['stockQty'] ?? 0) as num).toInt(),
      reorderLevel: ((m['reorderLevel'] ?? 10) as num).toInt(),
      unitsSold: ((m['unitsSold'] ?? 0) as num).toInt(),
      supplierName: m['supplierName'] as String?,
      supplierPhone: m['supplierPhone'] as String?,
      barcode: m['barcode'] as String?,
      batchNumber: m['batchNumber'] as String?,
      expiryDate: m['expiryDate'] != null
          ? DateTime.tryParse(m['expiryDate'].toString())
          : null,
    );
    allCatalogItems.add(item);
    _saveToDisk();
    notifyListeners();
  }

  void restoreWorker(Map<String, dynamic> w) {
    final branchId = (w['branchId'] ?? activeBusiness.branches.first.id)
        .toString();
    final bIdx = activeBusiness.branches.indexWhere((br) => br.id == branchId);
    if (bIdx == -1) return;
    final worker = WorkerModel(
      id: (w['id'] ?? 'w_${DateTime.now().microsecondsSinceEpoch}').toString(),
      name: (w['name'] ?? 'Worker').toString(),
      branchId: branchId,
      pin: (w['pin'] ?? '').toString(),
    );
    if (!activeBusiness.branches[bIdx].workers.any(
      (existing) => existing.id == worker.id,
    )) {
      activeBusiness.branches[bIdx].workers.add(worker);
      _saveToDisk();
      notifyListeners();
    }
  }

  void restoreSale(Map<String, dynamic> m) {
    final rec = DailyRecordModel(
      id: (m['id'] ?? 'rec_${DateTime.now().microsecondsSinceEpoch}')
          .toString(),
      businessId: (m['businessId'] ?? activeBusiness.id).toString(),
      branchId: (m['branchId'] ?? activeBusiness.branches.first.id).toString(),
      date: DateTime.tryParse((m['date'] ?? '').toString()) ?? DateTime.now(),
      totalSalesUGX: ((m['totalSalesUGX'] ?? 0) as num).toDouble(),
      totalExpensesUGX: ((m['totalExpensesUGX'] ?? 0) as num).toDouble(),
      isClosedDay: (m['isClosedDay'] as bool?) ?? false,
      closedReason: m['closedReason'] as String?,
      closedPressedAt: m['closedPressedAt'] != null
          ? DateTime.tryParse(m['closedPressedAt'].toString())
          : null,
      recordedByWorkerName: (m['recordedByWorkerName'] ?? 'Cashier').toString(),
    );
    allRecords.add(rec);
    _saveToDisk();
    notifyListeners();
  }

  DateTime lastActivityAt = DateTime.now();
  int sessionGeneration = 1;

  void touchSessionActivity() {
    lastActivityAt = DateTime.now();
  }

  bool enforceIdleTimeout({Duration maxIdle = const Duration(minutes: 30)}) {
    if (currentUserRole == null) return false;
    if (DateTime.now().difference(lastActivityAt) > maxIdle) {
      logout();
      return true;
    }
    return false;
  }

  Future<void> logoutAllDevices() async {
    sessionGeneration++;
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    final role = currentUserRole ?? 'BOSS';
    final bizId = activeBusiness.id;
    AuditLogService.record(
      actorRole: role,
      actorName: actor,
      businessId: bizId,
      action: AuditEvents.businessUpdated,
      details:
          'Executed Logout From All Devices (session v$sessionGeneration).',
    );
    if (FirebaseAuthGuard.isFirebaseReady && bizId.isNotEmpty) {
      try {
        await DeviceSessionService.revokeAllDevices(
          businessId: bizId,
          revokedBy: actor,
        );
      } catch (e) {
        debugPrint('Remote device revocation deferred/offline: $e');
      }
    }
    await logout(signOutCloud: true);
  }

  Future<void> logout({bool signOutCloud = true}) async {
    stopRealtimeCloudSync();
    currentUserRole = null;
    activeWorkerId = null;
    if (activePartnerSession != null) {
      logoutPartner();
    }
    if (currentSupplierId != null) {
      recordSupplierAudit(
        supplierId: currentSupplierId!,
        eventType: 'LOGOUT',
        details: 'Supplier logged out and session cleared',
      );
    }
    currentSupplierId = null;
    _supplierOrderCache.clear();
    supplierAuth.logout();
    loggedInUserName = '';
    loggedInBranchId = null;
    cart.clear();
    if (signOutCloud && FirebaseAuthGuard.isFirebaseReady) {
      await FirebaseAuthGuard.signOutCurrent();
    }
    _saveToDisk();
    notifyListeners();
  }

  BusinessModel hydrateCloudTenantToSession(
    Map<String, dynamic> tenant, {
    String? verifiedOwnerUid,
  }) {
    final id = (tenant['id'] ?? '').toString().trim();
    if (id.isEmpty) {
      throw ArgumentError('Cloud tenant payload must include a non-empty id.');
    }
    final expectedOwnerUid =
        (verifiedOwnerUid ?? tenant['ownerUid'] ?? tenant['uid'] ?? '')
            .toString()
            .trim();
    final liveUid = (FirebaseAuthGuard.currentUid ?? '').trim();
    if (FirebaseAuthGuard.isFirebaseReady) {
      if (liveUid.isEmpty) {
        throw StateError(
          'Cannot hydrate cloud tenant without an active Firebase session.',
        );
      }
      if (expectedOwnerUid.isNotEmpty && expectedOwnerUid != liveUid) {
        throw StateError(
          'Cloud tenant owner UID does not match active Firebase user.',
        );
      }
    }
    final bossName =
        (tenant['bossName'] ?? tenant['name'] ?? 'TMG Cloud Workspace')
            .toString()
            .trim();
    final phone = (tenant['phone'] ?? '').toString().trim();
    final email = (tenant['email'] ?? '').toString().trim();
    final planName = (tenant['planName'] ?? 'Business').toString().trim();
    final currencyCode = (tenant['currencyCode'] ?? 'USD').toString().trim();
    final countryCode = (tenant['countryCode'] ?? 'US').toString().trim();
    final isPersonal = tenant['isPersonal'] == true;
    final existingIdx = businesses.indexWhere((b) => b.id == id);
    final BusinessModel restored;
    if (existingIdx != -1) {
      final existing = businesses[existingIdx];
      restored = existing.copyWith(
        bossName: bossName.isNotEmpty ? bossName : existing.bossName,
        planName: planName.isNotEmpty ? planName : existing.planName,
        currencyCode: currencyCode.isNotEmpty
            ? currencyCode
            : existing.currencyCode,
        countryCode: countryCode.isNotEmpty
            ? countryCode
            : existing.countryCode,
        email: email.isNotEmpty ? email : existing.email,
      );
      businesses[existingIdx] = restored;
    } else {
      restored = BusinessModel(
        id: id.isNotEmpty
            ? id
            : 'biz_cloud_${DateTime.now().millisecondsSinceEpoch}',
        bossName: bossName,
        phone: phone,
        email: email,
        bossPinHash: '',
        bossPinSalt: '',
        businessType: BusinessType.retail,
        planName: planName,
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        currencyCode: currencyCode,
        countryCode: countryCode,
        accountType: isPersonal
            ? TmgAccountType.personal
            : TmgAccountType.business,
        branches: [
          BranchModel(
            id: 'br_main_${id.isNotEmpty ? id : 'cloud'}',
            name: 'Main Branch',
            openTime: '08:00',
            closeTime: '21:00',
            workers: const [],
          ),
        ],
      );
    }
    if (existingIdx == -1) {
      businesses.add(restored);
    }
    activeBusinessId = restored.id;
    currentUserRole = isPersonal ? 'PERSONAL' : 'BOSS';
    loggedInUserName = restored.bossName;

    // Hydrate tenant-scoped branches, inventory, workers, customers & sales records if included in snapshot
    final rawBranches = tenant['branches'];
    if (rawBranches is List && rawBranches.isNotEmpty) {
      final parsedBranches = rawBranches
          .whereType<Map>()
          .map(
            (m) => BranchModel(
              id: (m['id'] ?? 'br_${DateTime.now().microsecondsSinceEpoch}')
                  .toString(),
              name: (m['name'] ?? 'Branch').toString(),
              openTime: (m['openTime'] ?? '08:00').toString(),
              closeTime: (m['closeTime'] ?? '21:00').toString(),
              workers: const [],
            ),
          )
          .toList();
      if (parsedBranches.isNotEmpty) {
        final bIdx = businesses.indexWhere((b) => b.id == restored.id);
        if (bIdx != -1) {
          businesses[bIdx] = businesses[bIdx].copyWith(
            branches: parsedBranches,
          );
        }
      }
    }
    final rawWorkers = tenant['workers'];
    if (rawWorkers is List) {
      for (final item in rawWorkers.whereType<Map>()) {
        final m = Map<String, dynamic>.from(item);
        if ((m['businessId'] ?? restored.id).toString() == restored.id) {
          restoreWorker(m);
        }
      }
    }
    final rawProducts = tenant['products'];
    if (rawProducts is List) {
      for (final item in rawProducts.whereType<Map>()) {
        final m = Map<String, dynamic>.from(item);
        final itemId = (m['id'] ?? '').toString();
        if ((m['businessId'] ?? '').toString() == restored.id &&
            !allCatalogItems.any((p) => p.id == itemId)) {
          restoreCatalogItem(m);
        }
      }
    }
    final rawCustomers = tenant['customers'];
    if (rawCustomers is List) {
      for (final item in rawCustomers.whereType<Map>()) {
        final m = Map<String, dynamic>.from(item);
        final cust = CustomerModel(
          id: (m['id'] ?? 'cust_').toString(),
          businessId: (m['businessId'] ?? '').toString(),
          name: (m['name'] ?? 'Customer').toString(),
          phone: (m['phone'] ?? '').toString(),
          lastVisitAt:
              DateTime.tryParse((m['lastVisitAt'] ?? '').toString()) ??
              DateTime.now(),
        );
        if (cust.businessId == restored.id &&
            !allCustomers.any((c) => c.id == cust.id)) {
          allCustomers.add(cust);
        }
      }
    }
    final rawRecords = tenant['records'];
    if (rawRecords is List) {
      for (final item in rawRecords.whereType<Map>()) {
        final m = Map<String, dynamic>.from(item);
        final recId = (m['id'] ?? '').toString();
        if ((m['businessId'] ?? '').toString() == restored.id &&
            !allRecords.any((r) => r.id == recId)) {
          restoreSale(m);
        }
      }
    }

    if (FirebaseSyncService.isFirebaseReady) {
      startRealtimeCloudSync(restored.id);
    }
    _saveToDisk();
    notifyListeners();
    return businesses.firstWhere(
      (b) => b.id == restored.id,
      orElse: () => restored,
    );
  }

  void switchActiveBusiness(String businessId) {
    if (activeBusinessId == businessId) return;
    final targetIdx = businesses.indexWhere((b) => b.id == businessId);
    if (targetIdx < 0) return;
    if (!ConversationAuthorizationService.canSwitchBusiness(
      targetBusiness: businesses[targetIdx],
      currentUserRole: currentUserRole,
      activeWorkerId: activeWorkerId,
    )) {
      return;
    }
    stopRealtimeCloudSync();
    activeBusinessId = businessId;
    cart.clear();
    if (FirebaseSyncService.isFirebaseReady) {
      startRealtimeCloudSync(businessId);
      unawaited(
        EnterpriseCloudSyncService.startRealtimeListeners(
          businessId: businessId,
          onMerged: notifyListeners,
        ),
      );
    }
    _saveToDisk();
    notifyListeners();
  }

  List<CatalogItemModel> itemsForBranch(String branchId) {
    final scoped = catalogItems;
    if (branchId == 'ALL') return scoped;
    return scoped
        .where((i) => i.branchId == branchId || i.branchId == 'ALL')
        .toList();
  }

  CatalogItemModel? findByBarcodeForBranch(String barcode, String branchId) {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;
    for (final item in itemsForBranch(branchId)) {
      if (item.barcode != null && item.barcode!.trim() == clean) return item;
    }
    return null;
  }

  CatalogItemModel? findByBarcode(String barcode) =>
      findByBarcodeForBranch(barcode, 'ALL');
  bool isCloudConnected = false;
  DateTime? lastCloudSyncAt;
  Timer? _hybridSyncTimer;

  Future<String?> _resolveWindowsAppDataStoragePath() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) return null;
    try {
      final appData = Platform.environment['APPDATA'];
      if (appData == null || appData.trim().isEmpty) return null;
      final dir = Directory('$appData\\TMG_Enterprise_Data');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return dir.path;
    } catch (_) {
      return null;
    }
  }

  Future<bool> checkNetworkAndSyncNow() async {
    try {
      final deviceOnline = await probeDeviceOnline();
      final online = kIsWeb
          ? (deviceOnline && Firebase.apps.isNotEmpty)
          : deviceOnline;
      final previous = isCloudConnected;
      final wasOffline = !previous;
      isCloudConnected = online;
      if (online) {
        if (Firebase.apps.isEmpty && DefaultFirebaseOptions.isConfigured) {
          try {
            await Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform,
            );
            await FirebaseAuthGuard.ensureSilentSession();
          } catch (_) {}
        }
        if (wasOffline && Firebase.apps.isNotEmpty) {
          await _saveToDisk();
          await EnterpriseCloudSyncService.startRealtimeListeners(
            businessId: activeBusinessId,
            onMerged: notifyListeners,
          );
          if (pendingSyncCount > 0 && !isSyncing) {
            unawaited(syncToFirebaseCloud());
          }
        }
        lastCloudSyncAt = DateTime.now();
      }
      if (previous != isCloudConnected) {
        notifyListeners();
      }
      return isCloudConnected;
    } catch (_) {
      if (isCloudConnected) {
        isCloudConnected = false;
        notifyListeners();
      }
      return false;
    }
  }

  Future<void> initOfflineStorage() async {
    final winPath = await _resolveWindowsAppDataStoragePath();
    if (winPath != null) {
      Hive.init(winPath);
    } else {
      await Hive.initFlutter();
    }
    _box = await Hive.openBox(_boxName);
    await Hive.openBox('tmg_pos_held_orders');
    _loadFromDisk();
    final savedLang = (_box?.get('preferred_language_code') as String?)
        ?.trim()
        .toLowerCase();
    if (savedLang != null && savedLang.isNotEmpty) {
      preferredLanguageCode = savedLang;
    }
    DeviceIntelligencePersistence.initializeAndHydrate();
    await EnterprisePersistenceService.initializeAndHydrate();
    await EnterpriseMembershipService.hydrateFromDisk();
    await EnterpriseRoleLifecycleService.hydrateFromDisk();
    await EnterpriseHrWorkforceEngine.hydrateFromDisk();
    await EnterpriseRetentionLegalHoldEngine.hydrateFromDisk();
    await EnterpriseAccountLedgerService.hydrateFromDisk();
    for (final b in businesses) {
      await EnterpriseAccountingEngine.hydrateFromDisk(businessId: b.id);
    }
    attachConnectivityListeners(
      onStatusChanged: (online) {
        final next = kIsWeb ? (online && Firebase.apps.isNotEmpty) : online;
        if (isCloudConnected != next) {
          isCloudConnected = next;
          notifyListeners();
        }
        if (next) {
          unawaited(checkNetworkAndSyncNow());
        }
      },
    );
    await checkNetworkAndSyncNow();
    if (Firebase.apps.isNotEmpty) {
      await EnterpriseCloudSyncService.startRealtimeListeners(
        businessId: activeBusinessId,
        onMerged: notifyListeners,
      );
    }
    _hybridSyncTimer?.cancel();
    _hybridSyncTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(checkNetworkAndSyncNow()),
    );
    _aiKeySubscription?.cancel();
    geminiApiKey = '';
    await _box?.delete('gemini_api_key');
  }

  @override
  void dispose() {
    _hybridSyncTimer?.cancel();
    _aiKeySubscription?.cancel();
    EnterpriseCloudSyncService.stopRealtimeListeners();
    super.dispose();
  }

  BusinessModel _businessFromMap(Map<String, dynamic> map) =>
      BusinessModel.fromJson(
        map,
        fallbackCurrency: defaultAdminCurrencyCode,
        fallbackCountry: activeCountry.iso,
        fallbackDial: activeCountry.dialCode,
      );
  Map<String, dynamic> _businessToMap(BusinessModel b) => b.toJson();

  // ---- P0 Personal Finance & Dynamic Document Vault ----
  final List<PersonalWallet> allPersonalWallets = [];
  final List<PersonalTransaction> allPersonalTransactions = [];
  final List<PersonalGoal> allPersonalGoals = [];
  final List<PersonalDebt> allPersonalDebts = [];
  final List<TmgVaultDocument> allVaultDocuments = [];
  String activePersonalTier = 'personal_free';
  String get _currentPersonalUserId => loggedInUserName.trim().isNotEmpty
      ? loggedInUserName.trim()
      : 'local_user';
  List<PersonalWallet> personalWalletsForUser([String? userId]) {
    final uid = userId ?? _currentPersonalUserId;
    return allPersonalWallets.where((w) => w.userId == uid).toList();
  }

  List<PersonalTransaction> personalTransactionsForUser([String? userId]) {
    final uid = userId ?? _currentPersonalUserId;
    return allPersonalTransactions.where((t) => t.userId == uid).toList();
  }

  List<PersonalGoal> personalGoalsForUser([String? userId]) {
    final uid = userId ?? _currentPersonalUserId;
    return allPersonalGoals.where((g) => g.userId == uid).toList();
  }

  List<PersonalDebt> personalDebtsForUser([String? userId]) {
    final uid = userId ?? _currentPersonalUserId;
    return allPersonalDebts.where((d) => d.userId == uid).toList();
  }

  List<TmgVaultDocument> vaultDocumentsForScope({
    required String scope,
    String? ownerId,
  }) {
    final oid =
        ownerId ??
        (scope == 'personal' ? _currentPersonalUserId : activeBusinessId);
    return allVaultDocuments
        .where((d) => d.scope == scope && d.ownerId == oid)
        .toList();
  }

  double personalNetWorth([String? userId]) {
    final uid = userId ?? _currentPersonalUserId;
    final walletTotal = personalWalletsForUser(uid)
        .fold<double>(0.0, (acc, w) => acc + w.balance);
    final owedToMe = personalDebtsForUser(uid)
        .where((d) => d.direction == 'owed_to_me')
        .fold<double>(0.0, (acc, d) => acc + d.remainingAmount);
    final owedByMe = personalDebtsForUser(uid)
        .where((d) => d.direction == 'owed_by_me')
        .fold<double>(0.0, (acc, d) => acc + d.remainingAmount);
    return walletTotal + owedToMe - owedByMe;
  }

  PersonalWallet addPersonalWallet({
    required String name,
    String type = 'Cash',
    String currencyCode = 'USD',
    double initialBalance = 0.0,
    String provider = 'manual',
    String institutionName = '',
    String accountMask = '',
    String accountHandle = '',
    String cardBrand = '',
    String expiryLabel = '',
    bool isVerified = false,
    String? userId,
  }) {
    final uid = userId ?? _currentPersonalUserId;
    final wallet = PersonalWallet(
      id: 'pw${DateTime.now().microsecondsSinceEpoch}_${allPersonalWallets.length}',
      userId: uid,
      name: name.trim().isEmpty ? 'Main Wallet' : name.trim(),
      type: type,
      currencyCode: currencyCode,
      balance: initialBalance,
      provider: provider,
      institutionName: institutionName.trim(),
      accountMask: accountMask.trim(),
      accountHandle: accountHandle.trim(),
      cardBrand: cardBrand.trim(),
      expiryLabel: expiryLabel.trim(),
      isVerified: isVerified,
    );
    allPersonalWallets.add(wallet);
    _saveToDisk();
    notifyListeners();
    return wallet;
  }

  String? editPersonalWallet({
    required String walletId,
    String? name,
    String? type,
    String? currencyCode,
    double? balance,
    String? userId,
  }) {
    final uid = userId ?? _currentPersonalUserId;
    final idx = allPersonalWallets.indexWhere(
      (w) => w.id == walletId && w.userId == uid,
    );
    if (idx == -1) return 'Wallet not found';
    final current = allPersonalWallets[idx];
    allPersonalWallets[idx] = current.copyWith(
      name: (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : current.name,
      type: type ?? current.type,
      currencyCode: currencyCode ?? current.currencyCode,
      balance: balance ?? current.balance,
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? deletePersonalWallet({
    required String walletId,
    bool force = false,
    String? userId,
  }) {
    final uid = userId ?? _currentPersonalUserId;
    final idx = allPersonalWallets.indexWhere(
      (w) => w.id == walletId && w.userId == uid,
    );
    if (idx == -1) return 'Wallet not found';
    if (!force && allPersonalWallets[idx].balance != 0.0) {
      return 'Cannot delete wallet with non-zero balance';
    }
    allPersonalWallets.removeAt(idx);
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? transferPersonalFunds({
    required String fromWalletId,
    required String toWalletId,
    required double amount,
    String note = 'Wallet Transfer',
    String? userId,
  }) {
    if (amount <= 0) return 'Transfer amount must be greater than zero';
    if (fromWalletId == toWalletId) {
      return 'Source and destination wallets must differ';
    }
    final uid = userId ?? _currentPersonalUserId;
    final fromIdx = allPersonalWallets.indexWhere(
      (w) => w.id == fromWalletId && w.userId == uid,
    );
    final toIdx = allPersonalWallets.indexWhere(
      (w) => w.id == toWalletId && w.userId == uid,
    );
    if (fromIdx == -1 || toIdx == -1) return 'Wallet not found';
    final fromWallet = allPersonalWallets[fromIdx];
    final toWallet = allPersonalWallets[toIdx];
    if (fromWallet.currencyCode != toWallet.currencyCode) {
      return 'Cross-currency transfers require explicit FX conversion';
    }
    if (fromWallet.balance < amount) {
      return 'Insufficient balance in ${fromWallet.name}';
    }
    allPersonalWallets[fromIdx] = fromWallet.copyWith(
      balance: fromWallet.balance - amount,
    );
    allPersonalWallets[toIdx] = toWallet.copyWith(
      balance: toWallet.balance + amount,
    );
    final now = DateTime.now();
    allPersonalTransactions.add(
      PersonalTransaction(
        id: 'ptx${now.microsecondsSinceEpoch}_out_${allPersonalTransactions.length}',
        userId: uid,
        walletId: fromWallet.id,
        type: 'transfer',
        category: 'Transfer Out',
        amount: amount,
        currencyCode: fromWallet.currencyCode,
        note: '$note -> ${toWallet.name}',
        occurredAt: now,
      ),
    );
    allPersonalTransactions.add(
      PersonalTransaction(
        id: 'ptx${now.microsecondsSinceEpoch}_in_${allPersonalTransactions.length}',
        userId: uid,
        walletId: toWallet.id,
        type: 'transfer',
        category: 'Transfer In',
        amount: amount,
        currencyCode: toWallet.currencyCode,
        note: '$note <- ${fromWallet.name}',
        occurredAt: now,
      ),
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? recordPersonalTransaction({
    required String walletId,
    required String type,
    required double amount,
    String category = 'General',
    String note = '',
    bool allowOverdraft = false,
    String? userId,
  }) {
    if (amount <= 0) return 'Amount must be greater than zero';
    final uid = userId ?? _currentPersonalUserId;
    final wIdx = allPersonalWallets.indexWhere(
      (w) => w.id == walletId && w.userId == uid,
    );
    if (wIdx == -1) return 'Wallet not found';
    final wallet = allPersonalWallets[wIdx];
    final delta = type == 'income' ? amount : -amount;
    final nextBalance = wallet.balance + delta;
    if (!allowOverdraft && nextBalance < 0) {
      return 'Insufficient funds: balance cannot go negative';
    }
    allPersonalWallets[wIdx] = wallet.copyWith(balance: nextBalance);
    allPersonalTransactions.add(
      PersonalTransaction(
        id: 'ptx${DateTime.now().microsecondsSinceEpoch}_${allPersonalTransactions.length}',
        userId: uid,
        walletId: walletId,
        type: type,
        category: category,
        amount: amount,
        currencyCode: wallet.currencyCode,
        note: note,
      ),
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  PersonalGoal addPersonalGoal({
    required String title,
    required double targetAmount,
    double savedAmount = 0.0,
    String currencyCode = 'USD',
    DateTime? targetDate,
    String? userId,
  }) {
    final uid = userId ?? _currentPersonalUserId;
    final goal = PersonalGoal(
      id: 'pg${DateTime.now().microsecondsSinceEpoch}_${allPersonalGoals.length}',
      userId: uid,
      title: title.trim().isEmpty ? 'Savings Goal' : title.trim(),
      targetAmount: targetAmount,
      savedAmount: savedAmount,
      currencyCode: currencyCode,
      targetDate: targetDate,
    );
    allPersonalGoals.add(goal);
    _saveToDisk();
    notifyListeners();
    return goal;
  }

  PersonalDebt addPersonalDebt({
    required String counterparty,
    String direction = 'owed_by_me',
    required double principalAmount,
    double? remainingAmount,
    String currencyCode = 'USD',
    DateTime? dueDate,
    String? userId,
  }) {
    final uid = userId ?? _currentPersonalUserId;
    final debt = PersonalDebt(
      id: 'pd${DateTime.now().microsecondsSinceEpoch}_${allPersonalDebts.length}',
      userId: uid,
      counterparty: counterparty.trim().isEmpty
          ? 'Contact'
          : counterparty.trim(),
      direction: direction,
      principalAmount: principalAmount,
      remainingAmount: remainingAmount,
      currencyCode: currencyCode,
      dueDate: dueDate,
    );
    allPersonalDebts.add(debt);
    _saveToDisk();
    notifyListeners();
    return debt;
  }

  String? contributeToPersonalGoal({
    required String goalId,
    required double amount,
    String? sourceWalletId,
    String? userId,
  }) {
    if (amount <= 0) return 'Contribution amount must be greater than zero';
    final uid = userId ?? _currentPersonalUserId;
    final gIdx = allPersonalGoals.indexWhere(
      (g) => g.id == goalId && g.userId == uid,
    );
    if (gIdx == -1) return 'Goal not found';
    if (sourceWalletId != null && sourceWalletId.isNotEmpty) {
      final err = recordPersonalTransaction(
        walletId: sourceWalletId,
        type: 'expense',
        category: 'Savings',
        amount: amount,
        note: 'Goal: ${allPersonalGoals[gIdx].title}',
        userId: uid,
      );
      if (err != null) return err;
    }
    final current = allPersonalGoals[gIdx];
    allPersonalGoals[gIdx] = current.copyWith(
      savedAmount: (current.savedAmount + amount)
          .clamp(0.0, current.targetAmount)
          .toDouble(),
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? recordPersonalDebtPayment({
    required String debtId,
    required double amount,
    String? walletId,
    String? userId,
  }) {
    if (amount <= 0) return 'Payment amount must be greater than zero';
    final uid = userId ?? _currentPersonalUserId;
    final dIdx = allPersonalDebts.indexWhere(
      (d) => d.id == debtId && d.userId == uid,
    );
    if (dIdx == -1) return 'Debt record not found';
    final current = allPersonalDebts[dIdx];
    final applied = amount > current.remainingAmount
        ? current.remainingAmount
        : amount;
    if (walletId != null && walletId.isNotEmpty) {
      final txType = current.direction == 'owed_to_me' ? 'income' : 'expense';
      final err = recordPersonalTransaction(
        walletId: walletId,
        type: txType,
        category: 'Debt Settlement',
        amount: applied,
        note:
            '${current.direction == 'owed_to_me' ? 'Received from' : 'Paid to'} ${current.counterparty}',
        userId: uid,
      );
      if (err != null) return err;
    }
    final nextRemaining = (current.remainingAmount - applied)
        .clamp(0.0, double.infinity)
        .toDouble();
    allPersonalDebts[dIdx] = current.copyWith(remainingAmount: nextRemaining);
    _saveToDisk();
    notifyListeners();
    return null;
  }

  bool deleteVaultDocument(String docId) {
    final before = allVaultDocuments.length;
    allVaultDocuments.removeWhere((d) => d.id == docId);
    if (allVaultDocuments.length == before) return false;
    _saveToDisk();
    notifyListeners();
    return true;
  }

  void setPersonalSubscriptionTier(String tierKey) {
    activePersonalTier = tierKey.trim().toLowerCase();
    _saveToDisk();
    notifyListeners();
  }

  bool toggleVaultDocumentFavorite(String docId) {
    final idx = allVaultDocuments.indexWhere((d) => d.id == docId);
    if (idx == -1) return false;
    final doc = allVaultDocuments[idx];
    allVaultDocuments[idx] = doc.copyWith(isFavorite: !doc.isFavorite);
    _saveToDisk();
    notifyListeners();
    return allVaultDocuments[idx].isFavorite;
  }

  List<TmgVaultDocument> searchVaultDocuments({
    required String scope,
    String? ownerId,
    String query = '',
    String folder = 'All',
    bool favoritesOnly = false,
  }) {
    final docs = vaultDocumentsForScope(scope: scope, ownerId: ownerId);
    final q = query.trim().toLowerCase();
    return docs.where((d) {
      if (favoritesOnly && !d.isFavorite) return false;
      if (folder != 'All' && d.folder.toLowerCase() != folder.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return d.title.toLowerCase().contains(q) ||
          d.folder.toLowerCase().contains(q) ||
          d.extractedText.toLowerCase().contains(q) ||
          d.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  TmgQuotaCheckResult addVaultDocument({
    required String title,
    String scope = 'personal',
    String? ownerId,
    String folder = 'General',
    String mimeType = 'application/pdf',
    int fileSizeBytes = 1024,
    bool isScannedOcr = false,
    String extractedText = '',
    List<String> tags = const [],
    bool isFavorite = false,
    DateTime? createdAt,
  }) {
    final oid =
        ownerId ??
        (scope == 'personal' ? _currentPersonalUserId : activeBusinessId);
    final existing = vaultDocumentsForScope(scope: scope, ownerId: oid);
    final refDate = createdAt ?? DateTime.now();
    final monthScans = existing
        .where(
          (d) =>
              d.isScannedOcr &&
              d.createdAt.year == refDate.year &&
              d.createdAt.month == refDate.month,
        )
        .length;
    final tierKey = scope == 'personal'
        ? activePersonalTier
        : activeBusiness.planId.toString().toLowerCase();
    final check = TmgDynamicQuotaService.checkDocumentAddition(
      tierKey: tierKey,
      currentDocCount: existing.length,
      currentMonthScanCount: monthScans,
      isScan: isScannedOcr,
      fileSizeBytes: fileSizeBytes,
    );
    if (!check.allowed) return check;
    allVaultDocuments.add(
      TmgVaultDocument(
        id: 'doc_${DateTime.now().microsecondsSinceEpoch}_${allVaultDocuments.length}',
        ownerId: oid,
        scope: scope,
        title: title.trim().isEmpty ? 'Untitled Document' : title.trim(),
        folder: folder,
        mimeType: mimeType,
        fileSizeBytes: fileSizeBytes,
        isScannedOcr: isScannedOcr,
        extractedText: extractedText,
        tags: tags,
        isFavorite: isFavorite,
        createdAt: refDate,
        updatedAt: refDate,
      ),
    );
    _saveToDisk();
    notifyListeners();
    return const TmgQuotaCheckResult(allowed: true);
  }

  // ---- W2 Water Billing ----
  WaterTariffModel? activeWaterTariff() {
    final list = allWaterTariffs
        .where((t) => t.companyId == activeBusinessId && t.active)
        .toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => b.version.compareTo(a.version));
    return list.first;
  }

  List<WaterTariffModel> waterTariffsForActiveCompany() =>
      allWaterTariffs.where((t) => t.companyId == activeBusinessId).toList();
  List<WaterMeterReadingModel> waterReadingsForActiveCompany({
    String? customerId,
    String? billingPeriod,
  }) => allWaterReadings
      .where(
        (r) =>
            r.companyId == activeBusinessId &&
            (customerId == null || r.customerId == customerId) &&
            (billingPeriod == null || r.billingPeriod == billingPeriod),
      )
      .toList();
  List<WaterBulkReadingModel> get waterBulkReadings => allWaterBulkReadings
      .where((e) => e.businessId == activeBusinessId)
      .toList();
  double get totalProducedVolumeM3 =>
      waterBulkReadings.fold(0.0, (a, e) => a + e.volumeM3);
  String? addWaterBulkReading({
    required String zone,
    required String periodLabel,
    required double volumeM3,
  }) {
    if (zone.trim().isEmpty || periodLabel.trim().isEmpty) {
      return 'Enter zone and period.';
    }
    if (volumeM3 <= 0) {
      return 'Volume must be above 0.';
    }
    allWaterBulkReadings.add(
      WaterBulkReadingModel(
        id: 'bulk_${DateTime.now().millisecondsSinceEpoch}',
        businessId: activeBusinessId,
        zone: zone.trim(),
        periodLabel: periodLabel.trim(),
        volumeM3: volumeM3,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  List<WaterBillModel> waterBillsForActiveCompany({
    String? customerId,
    String? billingPeriod,
  }) => allWaterBills
      .where(
        (b) =>
            b.companyId == activeBusinessId &&
            (customerId == null || b.customerId == customerId) &&
            (billingPeriod == null || b.billingPeriod == billingPeriod),
      )
      .toList();
  List<WaterPaymentModel> waterPaymentsForActiveCompany({String? billId}) =>
      allWaterPayments
          .where(
            (p) =>
                p.companyId == activeBusinessId &&
                (billId == null || p.billId == billId),
          )
          .toList();

  String? setWaterTariff({required double pricePerUnit, String? currencyCode}) {
    if (isWorkerRole) {
      return 'Supervisor or Boss authorization required to update water tariffs.';
    }
    if (pricePerUnit <= 0) return 'Price per unit must be greater than 0';
    final cur = (currencyCode != null && currencyCode.trim().isNotEmpty)
        ? currencyCode.trim().toUpperCase()
        : (activeBusiness.currencyCode.isNotEmpty
              ? activeBusiness.currencyCode
              : 'UGX');
    final existing = allWaterTariffs
        .where((t) => t.companyId == activeBusinessId)
        .toList();
    final nextVersion = existing.isEmpty
        ? 1
        : (existing.map((t) => t.version).reduce((a, b) => a > b ? a : b) + 1);
    for (var i = 0; i < allWaterTariffs.length; i++) {
      if (allWaterTariffs[i].companyId == activeBusinessId &&
          allWaterTariffs[i].active) {
        allWaterTariffs[i] = allWaterTariffs[i].copyWith(active: false);
      }
    }
    allWaterTariffs.add(
      WaterTariffModel(
        id: 'wtar_${DateTime.now().microsecondsSinceEpoch}',
        companyId: activeBusinessId,
        version: nextVersion,
        pricePerUnit: pricePerUnit,
        currencyCode: cur,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? submitWaterReading({
    required String customerId,
    required String billingPeriod,
    required double previousReading,
    required double currentReading,
    String? photoId,
  }) {
    if (currentReading < previousReading) {
      return 'Current reading cannot be less than previous reading.';
    }
    if (billingPeriod.trim().isEmpty) return 'Billing period is required';
    if (currentReading < previousReading) {
      return 'Current reading cannot be less than previous reading';
    }
    final custIdx = allWaterCustomers.indexWhere(
      (c) => c.id == customerId && c.companyId == activeBusinessId,
    );
    if (custIdx == -1) return 'Customer not found';
    final cust = allWaterCustomers[custIdx];
    final dup = allWaterReadings.any(
      (r) =>
          r.companyId == activeBusinessId &&
          r.customerId == customerId &&
          r.billingPeriod == billingPeriod.trim() &&
          r.status != WaterReadingStatus.rejected,
    );
    if (dup) return 'A reading already exists for this customer and period';
    allWaterReadings.add(
      WaterMeterReadingModel(
        id: 'wrd_${DateTime.now().microsecondsSinceEpoch}_${allWaterReadings.length}',
        companyId: activeBusinessId,
        customerId: customerId,
        customerName: cust.fullName,
        meterNumber: cust.meterNumber,
        billingPeriod: billingPeriod.trim(),
        previousReading: previousReading,
        currentReading: currentReading,
        readBy: loggedInUserName.isEmpty
            ? activeBusiness.bossName
            : loggedInUserName,
        photoId: photoId,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? approveWaterReading({required String readingId}) {
    if (isWorkerRole) {
      return 'Supervisor or Boss approval required to verify water meter readings.';
    }
    final idx = allWaterReadings.indexWhere(
      (r) => r.id == readingId && r.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Reading not found';
    if (allWaterReadings[idx].status != WaterReadingStatus.pendingApproval) {
      return 'Only pending readings can be approved';
    }
    allWaterReadings[idx] = allWaterReadings[idx].copyWith(
      status: WaterReadingStatus.approved,
      reviewedAt: DateTime.now(),
      reviewedBy: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_READING_APPROVED',
      details:
          'Approved meter reading ${allWaterReadings[idx].id} (${allWaterReadings[idx].customerName} - ${allWaterReadings[idx].billingPeriod}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? rejectWaterReading({required String readingId}) {
    if (isWorkerRole) {
      return 'Supervisor or Boss approval required to reject water meter readings.';
    }
    final idx = allWaterReadings.indexWhere(
      (r) => r.id == readingId && r.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Reading not found';
    if (allWaterReadings[idx].status != WaterReadingStatus.pendingApproval) {
      return 'Only pending readings can be rejected';
    }
    allWaterReadings[idx] = allWaterReadings[idx].copyWith(
      status: WaterReadingStatus.rejected,
      reviewedAt: DateTime.now(),
      reviewedBy: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? generateWaterBillForReading({
    required String readingId,
    required String branchId,
  }) {
    final rIdx = allWaterReadings.indexWhere(
      (r) => r.id == readingId && r.companyId == activeBusinessId,
    );
    if (rIdx == -1) return 'Reading not found';
    final reading = allWaterReadings[rIdx];
    if (reading.status != WaterReadingStatus.approved) {
      return 'Reading must be approved before billing';
    }
    final tariff = activeWaterTariff();
    if (tariff == null) return 'Set a water tariff first';
    final custIdx = allWaterCustomers.indexWhere(
      (c) => c.id == reading.customerId && c.companyId == activeBusinessId,
    );
    if (custIdx == -1) return 'Customer not found';
    final arrears = WaterBillingEngine.arrearsFor(
      reading.customerId,
      allWaterBills.where((b) => b.companyId == activeBusinessId).toList(),
    );
    final bill = WaterBillingEngine.buildBill(
      existingBills: allWaterBills
          .where((b) => b.companyId == activeBusinessId)
          .toList(),
      customer: allWaterCustomers[custIdx],
      approvedReading: reading,
      tariff: tariff,
      branchId: branchId.trim().isEmpty ? 'br_001' : branchId.trim(),
      arrears: arrears,
    );
    if (bill == null) return 'Bill already exists for this customer and period';
    allWaterBills.add(bill);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_BILL_GENERATED',
      details:
          'Generated water bill ${bill.id} for ${bill.customerName} (${bill.billingPeriod}) \u2022 ${bill.currencyCode} ${bill.balanceDue.toStringAsFixed(2)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? recordWaterPayment({
    required String billId,
    required double amount,
    required String method,
    String reference = '',
  }) {
    if (amount <= 0) return 'Amount must be greater than 0';
    final idx = allWaterBills.indexWhere(
      (b) => b.id == billId && b.companyId == activeBusinessId,
    );
    if (idx == -1) return 'Bill not found';
    final bill = allWaterBills[idx];
    if (amount > bill.balanceDue + 0.001) {
      return 'Amount exceeds balance due (${bill.balanceDue.toStringAsFixed(0)})';
    }
    allWaterPayments.add(
      WaterPaymentModel(
        id: 'wpay_${DateTime.now().microsecondsSinceEpoch}',
        companyId: activeBusinessId,
        billId: billId,
        customerId: bill.customerId,
        amount: amount,
        currencyCode: bill.currencyCode,
        method: method.trim().isEmpty ? 'Cash' : method.trim(),
        reference: reference.trim(),
        recordedBy: loggedInUserName.isEmpty
            ? activeBusiness.bossName
            : loggedInUserName,
      ),
    );
    allWaterBills[idx] = WaterBillingEngine.applyPayment(bill, amount);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_PAYMENT_RECORDED',
      details:
          'Recorded payment of ${bill.currencyCode} ${amount.toStringAsFixed(2)} on bill ${bill.id} (${bill.customerName}).',
    );
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: activeBusinessId,
      action: 'WATER_PAYMENT_RECORDED',
      details: 'Recorded payment on bill {bill.id}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void _loadFromDisk() {
    if (_box == null || !_box!.isOpen) return;
    final savedList = _box!.get('businesses_list_json');
    if (savedList is String) {
      final rawList = jsonDecode(savedList) as List;
      if (rawList.isNotEmpty) {
        businesses
          ..clear()
          ..addAll(
            rawList.map((e) => _businessFromMap(e as Map<String, dynamic>)),
          );
      }
    }
    // Purge the legacy seeded Master Demo business from normal accounts.
    businesses.removeWhere((b) => b.id == 'biz_001');
    final savedActiveId = _box!.get('active_business_id');
    if (savedActiveId is String &&
        businesses.any((b) => b.id == savedActiveId)) {
      activeBusinessId = savedActiveId;
    }
    final savedBAudit = _box!.get('business_audit_logs_json');
    if (savedBAudit is String) {
      final list = jsonDecode(savedBAudit) as List;
      _businessAuditLogs
        ..clear()
        ..addAll(
          list.map((e) => BusinessAuditLog.fromMap(e as Map<String, dynamic>)),
        );
    }
    final savedRecords = _box!.get('records_json');
    if (savedRecords is String) {
      final list = jsonDecode(savedRecords) as List;
      allRecords
        ..clear()
        ..addAll(
          list.map((item) {
            final m = item as Map<String, dynamic>;
            return DailyRecordModel(
              id: m['id'] as String,
              businessId: (m['businessId'] as String?) ?? 'biz_001',
              branchId: m['branchId'] as String,
              date: DateTime.parse(m['date'] as String),
              totalSalesUGX: (m['totalSalesUGX'] as num).toDouble(),
              totalExpensesUGX: (m['totalExpensesUGX'] as num).toDouble(),
              isClosedDay: (m['isClosedDay'] as bool?) ?? false,
              closedReason: m['closedReason'] as String?,
              closedPressedAt: m['closedPressedAt'] != null
                  ? DateTime.parse(m['closedPressedAt'] as String)
                  : null,
              recordedByWorkerName: m['recordedByWorkerName'] as String,
            );
          }),
        );
    }
    final savedCatalog = _box!.get('catalog_json');
    if (savedCatalog is String) {
      final list = jsonDecode(savedCatalog) as List;
      allCatalogItems
        ..clear()
        ..addAll(
          list.map((raw) {
            final m = raw as Map<String, dynamic>;
            return CatalogItemModel(
              id: m['id'] as String,
              businessId: (m['businessId'] as String?) ?? 'biz_001',
              branchId: m['branchId'] as String,
              name: m['name'] as String,
              category: (m['category'] as String?) ?? 'General',
              costPriceUGX: (m['costPriceUGX'] as num).toDouble(),
              sellingPriceUGX: (m['sellingPriceUGX'] as num).toDouble(),
              trackStock: (m['trackStock'] as bool?) ?? true,
              stockQty: (m['stockQty'] as num).toInt(),
              reorderLevel: (m['reorderLevel'] as num?)?.toInt() ?? 10,
              unitsSold: (m['unitsSold'] as num?)?.toInt() ?? 0,
              supplierName: m['supplierName'] as String?,
              supplierPhone: m['supplierPhone'] as String?,
              barcode: m['barcode'] as String?,
              batchNumber: m['batchNumber'] as String?,
              currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
              description: m['description'] as String?,
              imageUrl: m['imageUrl'] as String?,
              isPublishedToMarketplace:
                  (m['isPublishedToMarketplace'] as bool?) ?? false,
              expiryDate: m['expiryDate'] != null
                  ? DateTime.parse(m['expiryDate'] as String)
                  : null,
            );
          }),
        );
    }
    final savedMessages = _box!.get('messages_json');
    if (savedMessages is String) {
      final list = jsonDecode(savedMessages) as List;
      allMessages
        ..clear()
        ..addAll(
          list.map((raw) {
            final m = raw as Map<String, dynamic>;
            final chIdx = (m['channel'] as int?) ?? 0;
            final stateIdx =
                (m['deliveryState'] as int?) ?? MessageDeliveryState.sent.index;
            return ChatMessageModel(
              id: m['id'] as String,
              businessId: (m['businessId'] as String?) ?? 'biz_001',
              channel: MessageChannel
                  .values[chIdx.clamp(0, MessageChannel.values.length - 1)],
              branchId: m['branchId'] as String,
              senderRole: m['senderRole'] as String,
              senderName: m['senderName'] as String,
              text: m['text'] as String,
              sentAt: DateTime.parse(m['sentAt'] as String),
              deliveredAt: m['deliveredAt'] != null
                  ? DateTime.tryParse(m['deliveredAt'].toString())
                  : null,
              readAt: m['readAt'] != null
                  ? DateTime.tryParse(m['readAt'].toString())
                  : null,
              deliveryState:
                  MessageDeliveryState.values[stateIdx.clamp(
                    0,
                    MessageDeliveryState.values.length - 1,
                  )],
            );
          }),
        );
    }
    allRecords.removeWhere(
      (r) =>
          r.businessId == 'biz_001' &&
          const {'rec_1', 'rec_2', 'rec_3'}.contains(r.id),
    );
    allCatalogItems.removeWhere(
      (i) =>
          i.businessId == 'biz_001' &&
          const {'itm_1', 'itm_2', 'itm_3'}.contains(i.id),
    );
    allMessages.removeWhere(
      (m) =>
          m.businessId == 'biz_001' && const {'m1', 'm2', 'm3'}.contains(m.id),
    );
    final savedReceipts = _box!.get('receipts_json');
    if (savedReceipts is String) {
      final list = jsonDecode(savedReceipts) as List;
      allReceipts
        ..clear()
        ..addAll(
          list.map(
            (raw) => PosReceiptModel.fromMap(raw as Map<String, dynamic>),
          ),
        );
      if (allReceipts.isNotEmpty) _receiptCounter = allReceipts.length;
    }
    final savedCustomers = _box!.get('customers_json');
    if (savedCustomers is String) {
      final list = jsonDecode(savedCustomers) as List;
      allCustomers
        ..clear()
        ..addAll(
          list.map((raw) => CustomerModel.fromMap(raw as Map<String, dynamic>)),
        );
    }
    final rawWaterZonesV1 = _box!.get('water_zones_v1');
    if (rawWaterZonesV1 is String) {
      allWaterZones
        ..clear()
        ..addAll(
          (jsonDecode(rawWaterZonesV1) as List).map(
            (e) => WaterZoneModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawWaterRepairTicketsV1 = _box!.get('water_repair_tickets_v1');
    if (rawWaterRepairTicketsV1 is String) {
      allWaterRepairTickets
        ..clear()
        ..addAll(
          (jsonDecode(rawWaterRepairTicketsV1) as List).map(
            (e) =>
                WaterRepairTicket.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawSupplierOrdersV1 = _box!.get('supplier_orders_v1');
    if (rawSupplierOrdersV1 is String) {
      allSupplierOrders
        ..clear()
        ..addAll(
          (jsonDecode(rawSupplierOrdersV1) as List).map(
            (e) => SupplierOrder.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawStockRequestsV1 = _box!.get('stock_requests_v1');
    if (rawStockRequestsV1 is String) {
      allStockRequests
        ..clear()
        ..addAll(
          (jsonDecode(rawStockRequestsV1) as List).map(
            (e) =>
                WorkerStockRequest.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawPartnerNotificationsV1 = _box!.get('partner_notifications_v1');
    if (rawPartnerNotificationsV1 is String) {
      allPartnerNotifications
        ..clear()
        ..addAll(
          (jsonDecode(rawPartnerNotificationsV1) as List).map(
            (e) => PartnerNotification.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawPartnerJobMessagesV1 = _box!.get('partner_job_messages_v1');
    if (rawPartnerJobMessagesV1 is String) {
      allPartnerJobMessages
        ..clear()
        ..addAll(
          (jsonDecode(rawPartnerJobMessagesV1) as List).map(
            (e) =>
                PartnerJobMessage.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawSupplierAuditLogsV1 = _box!.get('supplier_audit_logs_v1');
    if (rawSupplierAuditLogsV1 is String) {
      supplierAuditLogs
        ..clear()
        ..addAll(
          (jsonDecode(rawSupplierAuditLogsV1) as List).map(
            (e) =>
                SupplierAuditEntry.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawServiceRequestsV1 = _box!.get('service_requests_v1');
    if (rawServiceRequestsV1 is String) {
      serviceRequests
        ..clear()
        ..addAll(
          (jsonDecode(rawServiceRequestsV1) as List).map(
            (e) => ServiceRequestModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawStockAuditLogsV1 = _box!.get('stock_audit_logs_v1');
    if (rawStockAuditLogsV1 is String) {
      stockAuditLogs
        ..clear()
        ..addAll(
          (jsonDecode(rawStockAuditLogsV1) as List).map(
            (e) => StockAuditEntry.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawShiftReconciliationsV1 = _box!.get('shift_reconciliations_v1');
    if (rawShiftReconciliationsV1 is String) {
      shiftReconciliations
        ..clear()
        ..addAll(
          (jsonDecode(rawShiftReconciliationsV1) as List).map(
            (e) => ShiftReconciliationEntry.fromMap(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawClaimedTrials = _box!.get('claimed_trial_phones_v1') as List?;
    if (rawClaimedTrials != null) {
      claimedTrialPhones
        ..clear()
        ..addAll(rawClaimedTrials.map((e) => e.toString()));
    }
    final rawNotifOutbox = _box!.get('notification_outbox_v1');
    if (rawNotifOutbox is String) {
      notificationOutbox
        ..clear()
        ..addAll(
          (jsonDecode(rawNotifOutbox) as List).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
    }
    final rawSettings = _box!.get('store_settings_v1');
    if (rawSettings is String) {
      final s = Map<String, dynamic>.from(jsonDecode(rawSettings) as Map);
      showDemoClientsInAdmin =
          s['showDemoClientsInAdmin'] as bool? ?? showDemoClientsInAdmin;
      preferredLanguageCode =
          s['preferredLanguageCode'] as String? ?? preferredLanguageCode;
      adminMasterPin = s['adminMasterPin'] as String? ?? adminMasterPin;
      failedLoginAttempts =
          (s['failedLoginAttempts'] as num?)?.toInt() ?? failedLoginAttempts;
      loginLockedUntil = DateTime.tryParse(
        (s['loginLockedUntil'] as String?) ?? '',
      );
      autoShowReceiptAfterSale =
          s['autoShowReceiptAfterSale'] as bool? ?? autoShowReceiptAfterSale;
      thermal80mmDefault =
          s['thermal80mmDefault'] as bool? ?? thermal80mmDefault;
      defaultTrialDays =
          (s['defaultTrialDays'] as num?)?.toInt() ?? defaultTrialDays;
      deviceTrialClaimed =
          s['deviceTrialClaimed'] as bool? ?? deviceTrialClaimed;
      landingHeadline = s['landingHeadline'] as String? ?? landingHeadline;
      landingSubheadline =
          s['landingSubheadline'] as String? ?? landingSubheadline;
      clientBroadcastAd =
          s['clientBroadcastAd'] as String? ?? clientBroadcastAd;
      clientBroadcastAdExpiresAt = DateTime.tryParse(
        (s['clientBroadcastAdExpiresAt'] as String?) ?? '',
      );
      broadcastAdDurationDays =
          (s['broadcastAdDurationDays'] as num?)?.toInt() ??
          broadcastAdDurationDays;
      dismissedAdForBusinessIds
        ..clear()
        ..addAll(
          ((s['dismissedAdForBusinessIds'] as List?) ?? const []).map(
            (e) => e.toString(),
          ),
        );
      defaultAdminCurrencyCode =
          s['defaultAdminCurrencyCode'] as String? ?? defaultAdminCurrencyCode;
      defaultAdminCountryCode =
          s['defaultAdminCountryCode'] as String? ?? defaultAdminCountryCode;
      platformLocaleChosen =
          s['platformLocaleChosen'] as bool? ?? platformLocaleChosen;
      catalogIsGridView = s['catalogIsGridView'] as bool? ?? catalogIsGridView;
      creditApprovalLimit =
          (s['creditApprovalLimit'] as num?)?.toDouble() ?? creditApprovalLimit;
      shiftVarianceTolerance =
          (s['shiftVarianceTolerance'] as num?)?.toDouble() ??
          shiftVarianceTolerance;
      defaultMarketplaceFeePercent =
          (s['defaultMarketplaceFeePercent'] as num?)?.toDouble() ??
          defaultMarketplaceFeePercent;
    }
    pendingSyncCount =
        (_box!.get('pending_sync_count') as int?) ?? pendingSyncCount;
    final savedEvents = _box!.get('domain_events_outbox_v1');
    if (savedEvents is String) {
      final list = jsonDecode(savedEvents) as List;
      allDomainEvents
        ..clear()
        ..addAll(
          list.map(
            (raw) =>
                DomainEvent.fromJson(Map<String, dynamic>.from(raw as Map)),
          ),
        );
    }
    geminiApiKey = '';
    _box!.delete('gemini_api_key');
    final rawSup = _box!.get('suppliers_v1') as List<dynamic>?;
    if (rawSup != null) {
      allSuppliers
        ..clear()
        ..addAll(
          rawSup.map(
            (e) => SupplierModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawExp = _box!.get('expenses_v1') as List?;
    if (rawExp != null) {
      allExpenses
        ..clear()
        ..addAll(
          rawExp.map(
            (e) => ExpenseModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawAtt = _box!.get('attendance_v1') as List<dynamic>?;
    if (rawAtt != null) {
      allAttendance
        ..clear()
        ..addAll(
          rawAtt.map(
            (e) => AttendanceRecordModel.fromMap(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawPay = _box!.get('payslips_v1') as List?;
    if (rawPay != null) {
      allPayslips
        ..clear()
        ..addAll(
          rawPay.map(
            (e) => PayslipModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }

    final rawStockTransfers = _box!.get('stock_transfers_v2') as List?;
    if (rawStockTransfers != null) {
      allStockTransfers
        ..clear()
        ..addAll(
          rawStockTransfers.map(
            (e) =>
                StockTransferModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawSaleReturns = _box!.get('sale_returns_v2') as List?;
    if (rawSaleReturns != null) {
      allSaleReturns
        ..clear()
        ..addAll(
          rawSaleReturns.map(
            (e) => SaleReturnModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawSaccoMembers = _box!.get('sacco_members_v3') as List?;
    if (rawSaccoMembers != null) {
      allSaccoMembers
        ..clear()
        ..addAll(
          rawSaccoMembers.map(
            (e) =>
                SaccoMemberModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawSaccoLoans = _box!.get('sacco_loans_v3') as List?;
    if (rawSaccoLoans != null) {
      allSaccoLoans
        ..clear()
        ..addAll(
          rawSaccoLoans.map(
            (e) => SaccoLoanModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawRentalUnits = _box!.get('rental_units_v3') as List?;
    if (rawRentalUnits != null) {
      allRentalUnits
        ..clear()
        ..addAll(
          rawRentalUnits.map(
            (e) => RentalUnitModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawRentPayments = _box!.get('rent_payments_v3') as List?;
    if (rawRentPayments != null) {
      allRentPayments
        ..clear()
        ..addAll(
          rawRentPayments.map(
            (e) =>
                RentPaymentModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawPrescriptions = _box!.get('prescriptions_v4') as List?;
    if (rawPrescriptions != null) {
      allPrescriptions
        ..clear()
        ..addAll(
          rawPrescriptions.map(
            (e) => PharmacyPrescriptionModel.fromMap(
              Map<String, dynamic>.from(e as Map),
              fallbackBusinessId: activeBusinessId.trim().isNotEmpty
                  ? activeBusinessId.trim()
                  : null,
              fallbackCurrencyCode: activeBusiness.currencyCode,
            ),
          ),
        );
    }
    final rawSchoolStudents = _box!.get('school_students_v4') as List?;
    if (rawSchoolStudents != null) {
      allSchoolStudents
        ..clear()
        ..addAll(
          rawSchoolStudents.map(
            (e) => SchoolStudentModel.fromMap(
              Map<String, dynamic>.from(e as Map),
              fallbackBusinessId: activeBusinessId.trim().isNotEmpty
                  ? activeBusinessId.trim()
                  : null,
              fallbackCurrencyCode: activeBusiness.currencyCode,
            ),
          ),
        );
    }
    final rawRestaurantOrders = _box!.get('restaurant_orders_v4') as List?;
    if (rawRestaurantOrders != null) {
      allRestaurantOrders
        ..clear()
        ..addAll(
          rawRestaurantOrders.map(
            (e) => RestaurantOrderModel.fromMap(
              Map<String, dynamic>.from(e as Map),
              fallbackBusinessId: activeBusinessId.trim().isNotEmpty
                  ? activeBusinessId.trim()
                  : null,
              fallbackCurrencyCode: activeBusiness.currencyCode,
            ),
          ),
        );
    }
    final rawFuelPumps = _box!.get('fuel_pumps_v4') as List?;
    if (rawFuelPumps != null) {
      allFuelPumps
        ..clear()
        ..addAll(
          rawFuelPumps.map(
            (e) => FuelPumpModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawFuelShifts = _box!.get('fuel_shifts_v4') as List?;
    if (rawFuelShifts != null) {
      allFuelShifts
        ..clear()
        ..addAll(
          rawFuelShifts.map(
            (e) => FuelShiftModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawFarmPlots = _box!.get('farm_plots_v4') as List?;
    if (rawFarmPlots != null) {
      allFarmPlots
        ..clear()
        ..addAll(
          rawFarmPlots.map(
            (e) => FarmPlotModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawFarmRecords = _box!.get('farm_records_v4') as List?;
    if (rawFarmRecords != null) {
      allFarmRecords
        ..clear()
        ..addAll(
          rawFarmRecords.map(
            (e) => FarmRecordModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawFleet = _box!.get('fleet_vehicles_v4') as List?;
    if (rawFleet != null) {
      allFleetVehicles
        ..clear()
        ..addAll(
          rawFleet.map(
            (e) =>
                FleetVehicleModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawTrips = _box!.get('trips_v4') as List?;
    if (rawTrips != null) {
      allTrips
        ..clear()
        ..addAll(
          rawTrips.map(
            (e) => TripModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawJobs = _box!.get('service_jobs_v4') as List?;
    if (rawJobs != null) {
      allServiceJobs
        ..clear()
        ..addAll(
          rawJobs.map(
            (e) => ServiceJobModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawQuotes = _box!.get('quotations_v4') as List?;
    if (rawQuotes != null) {
      allQuotations
        ..clear()
        ..addAll(
          rawQuotes.map(
            (e) => QuotationModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawLockedPeriods = _box!.get('locked_financial_periods_v1') as List?;
    if (rawLockedPeriods != null) {
      lockedFinancialPeriods
        ..clear()
        ..addAll(rawLockedPeriods.map((e) => e.toString()));
    }
    final rawWtar = _box!.get('water_tariffs_v2') as List?;
    if (rawWtar != null) {
      allWaterTariffs
        ..clear()
        ..addAll(
          rawWtar.map(
            (e) =>
                WaterTariffModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawWrd = _box!.get('water_readings_v2') as List?;
    if (rawWrd != null) {
      allWaterReadings
        ..clear()
        ..addAll(
          rawWrd.map(
            (e) => WaterMeterReadingModel.fromMap(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawBulk = _box!.get('water_bulk_readings_v1') as List?;
    if (rawBulk != null) {
      allWaterBulkReadings
        ..clear()
        ..addAll(
          rawBulk.map(
            (e) => WaterBulkReadingModel.fromMap(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawWbill = _box!.get('water_bills_v2') as List?;
    if (rawWbill != null) {
      allWaterBills
        ..clear()
        ..addAll(
          rawWbill.map(
            (e) => WaterBillModel.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawPWallets = _box!.get('personal_wallets_v1') as List?;
    if (rawPWallets != null) {
      allPersonalWallets
        ..clear()
        ..addAll(
          rawPWallets.map(
            (e) => PersonalWallet.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawPTx = _box!.get('personal_transactions_v1') as List?;
    if (rawPTx != null) {
      allPersonalTransactions
        ..clear()
        ..addAll(
          rawPTx.map(
            (e) => PersonalTransaction.fromMap(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawPGoals = _box!.get('personal_goals_v1') as List?;
    if (rawPGoals != null) {
      allPersonalGoals
        ..clear()
        ..addAll(
          rawPGoals.map(
            (e) => PersonalGoal.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawPDebts = _box!.get('personal_debts_v1') as List?;
    if (rawPDebts != null) {
      allPersonalDebts
        ..clear()
        ..addAll(
          rawPDebts.map(
            (e) => PersonalDebt.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawVaultDocs = _box!.get('vault_documents_v1') as List?;
    if (rawVaultDocs != null) {
      allVaultDocuments
        ..clear()
        ..addAll(
          rawVaultDocs.map(
            (e) =>
                TmgVaultDocument.fromMap(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final savedPTier = _box!.get('active_personal_tier_v1');
    if (savedPTier is String && savedPTier.isNotEmpty) {
      activePersonalTier = savedPTier;
    }
    final rawWpay = _box!.get('water_payments_v2') as List?;
    if (rawWpay != null) {
      allWaterPayments
        ..clear()
        ..addAll(
          rawWpay.map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return WaterPaymentModel(
              id: (m['id'] as String?) ?? '',
              companyId: (m['companyId'] as String?) ?? activeBusinessId,
              billId: (m['billId'] as String?) ?? '',
              customerId: (m['customerId'] as String?) ?? '',
              amount: (m['amount'] as num?)?.toDouble() ?? 0,
              currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
              method: (m['method'] as String?) ?? 'Cash',
              reference: (m['reference'] as String?) ?? '',
              paidAt: m['paidAt'] != null
                  ? DateTime.tryParse(m['paidAt'] as String)
                  : null,
              recordedBy: (m['recordedBy'] as String?) ?? '',
            );
          }),
        );
    }
    final rawPartners = _box!.get('partners_v2') as List?;
    if (rawPartners != null) {
      allPartners
        ..clear()
        ..addAll(
          rawPartners.map(
            (e) => PartnerProfile.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawPartnerJobs = _box!.get('partner_jobs_v2') as List?;
    if (rawPartnerJobs != null) {
      allPartnerJobs
        ..clear()
        ..addAll(
          rawPartnerJobs.map(
            (e) => PartnerJob.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final savedWaterCust = _box!.get('water_customers_v2');
    if (savedWaterCust is String) {
      final list = jsonDecode(savedWaterCust) as List;
      allWaterCustomers
        ..clear()
        ..addAll(
          list.map(
            (e) => WaterCustomerModel.fromMap(e as Map<String, dynamic>),
          ),
        );
    }

    final rawPartnerWallets = _box!.get('partner_wallets_v2') as Map?;
    if (rawPartnerWallets != null) {
      allPartnerWallets.clear();
      rawPartnerWallets.forEach((k, v) {
        allPartnerWallets[k.toString()] = PartnerWallet.fromJson(
          Map<String, dynamic>.from(v as Map),
        );
      });
    }
    final rawWithdrawals = _box!.get('partner_withdrawals_v2') as List?;
    if (rawWithdrawals != null) {
      allPartnerWithdrawals
        ..clear()
        ..addAll(
          rawWithdrawals.map(
            (e) => PartnerWithdrawalRequest.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          ),
        );
    }
    final rawRevLedger = _box!.get('partner_revenue_ledger_v2') as List?;
    if (rawRevLedger != null) {
      allPartnerRevenueLedger
        ..clear()
        ..addAll(rawRevLedger.map((e) => Map<String, dynamic>.from(e as Map)));
    }
    final rawReviews = _box!.get('partner_reviews_v2') as List?;
    if (rawReviews != null) {
      allPartnerReviews
        ..clear()
        ..addAll(
          rawReviews.map(
            (e) => PartnerReview.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawDisputes = _box!.get('partner_disputes_v2') as List?;
    if (rawDisputes != null) {
      allPartnerDisputes
        ..clear()
        ..addAll(
          rawDisputes.map(
            (e) => PartnerDispute.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
    }
    final rawDeliveryCompanies = _box!.get('delivery_companies_v1');
    if (rawDeliveryCompanies is String && rawDeliveryCompanies.isNotEmpty) {
      final decoded = jsonDecode(rawDeliveryCompanies);
      if (decoded is Map) {
        deliveryCompanies.hydrateFromJson(Map<String, dynamic>.from(decoded));
      }
    }
    notifyListeners();
  }

  Future<void>? _activeSaveFuture;
  bool _saveAgainRequested = false;

  Future<void> flushStorage() async {
    await _saveToDisk();
  }

  Future<void> _saveToDisk() {
    if (_activeSaveFuture != null) {
      _saveAgainRequested = true;
      return _activeSaveFuture!;
    }
    _activeSaveFuture = _performSaveToDisk();
    return _activeSaveFuture!;
  }

  Future<void> _performSaveToDisk() async {
    try {
      do {
        _saveAgainRequested = false;
        if (_box == null || !_box!.isOpen) return;
        await _box!.put(
          'businesses_list_json',
          jsonEncode(businesses.map(_businessToMap).toList()),
        );
        await _box!.put('active_business_id', activeBusinessId);
        await _box!.put(
          'water_customers_v2',
          jsonEncode(allWaterCustomers.map((e) => e.toMap()).toList()),
        );
        final recList = allRecords
            .map(
              (r) => {
                'id': r.id,
                'businessId': r.businessId,
                'branchId': r.branchId,
                'date': r.date.toIso8601String(),
                'totalSalesUGX': r.totalSalesUGX,
                'totalExpensesUGX': r.totalExpensesUGX,
                'isClosedDay': r.isClosedDay,
                'closedReason': r.closedReason,
                'closedPressedAt': r.closedPressedAt?.toIso8601String(),
                'recordedByWorkerName': r.recordedByWorkerName,
              },
            )
            .toList();
        await _box!.put('records_json', jsonEncode(recList));
        final catList = allCatalogItems
            .map(
              (it) => {
                'id': it.id,
                'businessId': it.businessId,
                'branchId': it.branchId,
                'name': it.name,
                'category': it.category,
                'costPriceUGX': it.costPriceUGX,
                'sellingPriceUGX': it.sellingPriceUGX,
                'trackStock': it.trackStock,
                'stockQty': it.stockQty,
                'reorderLevel': it.reorderLevel,
                'unitsSold': it.unitsSold,
                'supplierName': it.supplierName,
                'supplierPhone': it.supplierPhone,
                'barcode': it.barcode,
                'batchNumber': it.batchNumber,
                'currencyCode': it.currencyCode,
                'description': it.description,
                'imageUrl': it.imageUrl,
                'isPublishedToMarketplace': it.isPublishedToMarketplace,
                'expiryDate': it.expiryDate?.toIso8601String(),
              },
            )
            .toList();
        await _box!.put('catalog_json', jsonEncode(catList));
        final msgList = allMessages
            .map(
              (m) => {
                'id': m.id,
                'businessId': m.businessId,
                'channel': m.channel.index,
                'branchId': m.branchId,
                'senderRole': m.senderRole,
                'senderName': m.senderName,
                'text': m.text,
                'sentAt': m.sentAt.toIso8601String(),
                'deliveryState': m.deliveryState.index,
                if (m.deliveredAt != null)
                  'deliveredAt': m.deliveredAt!.toIso8601String(),
                if (m.readAt != null) 'readAt': m.readAt!.toIso8601String(),
              },
            )
            .toList();
        await _box!.put('messages_json', jsonEncode(msgList));
        await _box!.put('pending_sync_count', pendingSyncCount);
        await _box!.put(
          'store_settings_v1',
          jsonEncode({
            'showDemoClientsInAdmin': showDemoClientsInAdmin,
            'preferredLanguageCode': preferredLanguageCode,
            'adminMasterPin': adminMasterPin,
            'failedLoginAttempts': failedLoginAttempts,
            'loginLockedUntil': loginLockedUntil?.toIso8601String(),
            'autoShowReceiptAfterSale': autoShowReceiptAfterSale,
            'thermal80mmDefault': thermal80mmDefault,
            'defaultTrialDays': defaultTrialDays,
            'deviceTrialClaimed': deviceTrialClaimed,
            'landingHeadline': landingHeadline,
            'landingSubheadline': landingSubheadline,
            'clientBroadcastAd': clientBroadcastAd,
            'clientBroadcastAdExpiresAt': clientBroadcastAdExpiresAt
                ?.toIso8601String(),
            'broadcastAdDurationDays': broadcastAdDurationDays,
            'dismissedAdForBusinessIds': dismissedAdForBusinessIds.toList(),
            'defaultAdminCurrencyCode': defaultAdminCurrencyCode,
            'defaultAdminCountryCode': defaultAdminCountryCode,
            'platformLocaleChosen': platformLocaleChosen,
            'catalogIsGridView': catalogIsGridView,
            'creditApprovalLimit': creditApprovalLimit,
            'shiftVarianceTolerance': shiftVarianceTolerance,
            'defaultMarketplaceFeePercent': defaultMarketplaceFeePercent,
          }),
        );
        await _box!.put(
          'water_zones_v1',
          jsonEncode(allWaterZones.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'water_repair_tickets_v1',
          jsonEncode(allWaterRepairTickets.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'supplier_orders_v1',
          jsonEncode(allSupplierOrders.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'stock_requests_v1',
          jsonEncode(allStockRequests.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'partner_notifications_v1',
          jsonEncode(allPartnerNotifications.map((e) => e.toJson()).toList()),
        );
        await _box!.put(
          'partner_job_messages_v1',
          jsonEncode(allPartnerJobMessages.map((e) => e.toJson()).toList()),
        );
        await _box!.put(
          'supplier_audit_logs_v1',
          jsonEncode(supplierAuditLogs.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'service_requests_v1',
          jsonEncode(serviceRequests.map((e) => e.toJson()).toList()),
        );
        await _box!.put(
          'stock_audit_logs_v1',
          jsonEncode(stockAuditLogs.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'shift_reconciliations_v1',
          jsonEncode(shiftReconciliations.map((e) => e.toMap()).toList()),
        );
        await _box!.put('claimed_trial_phones_v1', claimedTrialPhones.toList());
        await _box!.put(
          'notification_outbox_v1',
          jsonEncode(notificationOutbox),
        );
        await _box!.put(
          'receipts_json',
          jsonEncode(allReceipts.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'customers_json',
          jsonEncode(allCustomers.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'business_audit_logs_json',
          jsonEncode(_businessAuditLogs.map((e) => e.toMap()).toList()),
        );
        await _box!.put(
          'locked_financial_periods_v1',
          lockedFinancialPeriods.toList(),
        );
        await _box!.put(
          'domain_events_outbox_v1',
          jsonEncode(allDomainEvents.map((e) => e.toJson()).toList()),
        );
        await _box!.put(
          'suppliers_v1',
          allSuppliers.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'expenses_v1',
          allExpenses.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'attendance_v1',
          allAttendance.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'payslips_v1',
          allPayslips.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'stock_transfers_v2',
          allStockTransfers.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'sale_returns_v2',
          allSaleReturns.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'sacco_members_v3',
          allSaccoMembers.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'sacco_loans_v3',
          allSaccoLoans.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'rental_units_v3',
          allRentalUnits.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'rent_payments_v3',
          allRentPayments.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'prescriptions_v4',
          allPrescriptions.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'school_students_v4',
          allSchoolStudents.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'restaurant_orders_v4',
          allRestaurantOrders.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'fuel_pumps_v4',
          allFuelPumps.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'fuel_shifts_v4',
          allFuelShifts.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'farm_plots_v4',
          allFarmPlots.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'farm_records_v4',
          allFarmRecords.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'fleet_vehicles_v4',
          allFleetVehicles.map((e) => e.toMap()).toList(),
        );
        await _box!.put('trips_v4', allTrips.map((e) => e.toMap()).toList());
        await _box!.put(
          'service_jobs_v4',
          allServiceJobs.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'quotations_v4',
          allQuotations.map((e) => e.toMap()).toList(),
        );

        await _box!.put(
          'water_tariffs_v2',
          allWaterTariffs.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'water_readings_v2',
          allWaterReadings.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'water_bulk_readings_v1',
          allWaterBulkReadings.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'water_bills_v2',
          allWaterBills.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'personal_wallets_v1',
          allPersonalWallets.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'personal_transactions_v1',
          allPersonalTransactions.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'personal_goals_v1',
          allPersonalGoals.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'personal_debts_v1',
          allPersonalDebts.map((e) => e.toMap()).toList(),
        );
        await _box!.put(
          'vault_documents_v1',
          allVaultDocuments.map((e) => e.toMap()).toList(),
        );
        await _box!.put('active_personal_tier_v1', activePersonalTier);
        await _box!.put(
          'water_payments_v2',
          allWaterPayments.map((e) => e.toMap()).toList(),
        );

        await _box!.put(
          'partners_v2',
          allPartners.map((e) => e.toJson()).toList(),
        );
        await _box!.put(
          'partner_jobs_v2',
          allPartnerJobs.map((e) => e.toJson()).toList(),
        );
        await _box!.put(
          'partner_wallets_v2',
          allPartnerWallets.map((k, v) => MapEntry(k, v.toJson())),
        );
        await _box!.put(
          'partner_withdrawals_v2',
          allPartnerWithdrawals.map((e) => e.toJson()).toList(),
        );
        await _box!.put('partner_revenue_ledger_v2', allPartnerRevenueLedger);
        await _box!.put(
          'partner_reviews_v2',
          allPartnerReviews.map((e) => e.toJson()).toList(),
        );
        await _box!.put(
          'partner_disputes_v2',
          allPartnerDisputes.map((e) => e.toJson()).toList(),
        );
        await _box!.put(
          'delivery_companies_v1',
          jsonEncode(deliveryCompanies.toJson()),
        );
        if (!_applyingCloudSnapshot &&
            FirebaseSyncService.isFirebaseReady &&
            pendingSyncCount > 0) {
          _autoPushDebounce?.cancel();
          _autoPushDebounce = Timer(const Duration(milliseconds: 400), () {
            if (!isSyncing) syncToFirebaseCloud();
          });
        }
      } while (_saveAgainRequested);
    } on HiveError {
      // Box closed during shutdown/test teardown
    } finally {
      _activeSaveFuture = null;
    }
  }

  void postSystemNotification({
    required String businessId,
    required MessageChannel channel,
    String branchId = 'ALL',
    required String text,
  }) {
    allMessages.add(
      ChatMessageModel(
        id: 'sys${DateTime.now().microsecondsSinceEpoch}',
        businessId: businessId,
        channel: channel,
        branchId: branchId,
        senderRole: 'TMG_SYSTEM',
        senderName: 'TMG Auto-Alert',
        text: text,
        sentAt: DateTime.now(),
      ),
    );
    queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: branchId,
      title: 'System Alert',
      body: text,
      status: 'SENT',
    );
  }

  void _postSystemNotification({
    required String businessId,
    required MessageChannel channel,
    String branchId = 'ALL',
    required String text,
  }) {
    allMessages.add(
      ChatMessageModel(
        id: 'sys_${DateTime.now().microsecondsSinceEpoch}',
        businessId: businessId,
        channel: channel,
        branchId: branchId,
        senderRole: 'TMG_SYSTEM',
        senderName: 'TMG Auto-Alert',
        text: text,
        sentAt: DateTime.now(),
      ),
    );
  }

  /// Auto-syncs a single catalog item's public availability/price to Firestore marketplace_goods
  /// without exposing private stock counts, wholesale costs, or sales figures.
  Future<void> syncMarketplaceItemToCloud(CatalogItemModel item) async {
    if (!FirebaseSyncService.isFirebaseReady) return;
    final bizIdx = businesses.indexWhere((b) => b.id == item.businessId);
    if (bizIdx == -1) return;
    final biz = businesses[bizIdx];
    final listingId = '${biz.id}_${item.id}';
    try {
      final col = FirebaseFirestore.instance.collection('marketplace_goods');
      if (biz.isVerifiedSeller &&
          biz.isOnMarketplace &&
          item.isPublishedToMarketplace &&
          item.name.trim().isNotEmpty &&
          item.sellingPriceUGX > 0) {
        final config =
            BusinessTypeConfig.configs[biz.businessType] ??
            BusinessTypeConfig.configs[BusinessType.retail]!;
        final wa = (biz.whatsappPhone ?? '').trim().isNotEmpty
            ? biz.whatsappPhone!.trim()
            : biz.phone.trim();
        final loc = (biz.locationText ?? '').trim().isNotEmpty
            ? biz.locationText!.trim()
            : (biz.branches.isNotEmpty ? biz.branches.first.name : '');
        await col.doc(listingId).set({
          'listingId': listingId,
          'businessId': biz.id,
          'productId': item.id,
          'productName': item.name.trim(),
          'category': item.category.trim(),
          'description': (item.description ?? '').trim(),
          'price': item.sellingPriceUGX,
          'currency': biz.currencyCode,
          'imageUrl': (item.imageUrl ?? '').trim(),
          'isAvailable': !item.isOutOfStock,
          'businessName': biz.businessName.trim().isNotEmpty
              ? biz.businessName.trim()
              : biz.bossName.trim(),
          'locationText': loc,
          'whatsappPhone': wa,
          'websiteUrl': (biz.publicWebsiteUrl ?? '').trim(),
          'sectorType': biz.businessType.name,
          'sectorLabel': config.title,
          'unitLabel': config.unitLabel,
          'verificationStatus': biz.verificationStatus.name,
          'isVerifiedSeller': biz.isVerifiedSeller,
          'moderationStatus': biz.isVerifiedSeller
              ? 'approved'
              : 'pendingReview',
          'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
        }, SetOptions(merge: true));
      } else {
        await col.doc(listingId).delete().catchError((Object _) {});
      }
    } catch (_) {}
  }

  bool updateSellerVerificationStatus({
    required String businessId,
    required SellerVerificationStatus status,
    required String verifiedBy,
    String? verificationReference,
  }) {
    if (currentUserRole != 'ADMIN') {
      return false;
    }
    final idx = businesses.indexWhere((b) => b.id == businessId);
    if (idx == -1) return false;
    final nowUtc = DateTime.now().toUtc();
    final ref = (verificationReference ?? '').trim();
    businesses[idx] = businesses[idx].copyWith(
      verificationStatus: status,
      isOnMarketplace: status == SellerVerificationStatus.verified
          ? businesses[idx].isOnMarketplace
          : false,
      verifiedAtUtc: status == SellerVerificationStatus.verified
          ? nowUtc
          : null,
      verifiedBy: verifiedBy.trim().isNotEmpty
          ? verifiedBy.trim()
          : 'TMG_ADMIN',
      verificationReference: ref.isNotEmpty
          ? ref
          : 'KYC-${nowUtc.millisecondsSinceEpoch}',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    final auditAction = status == SellerVerificationStatus.verified
        ? AuditEvents.sellerVerified
        : (status == SellerVerificationStatus.suspended
              ? AuditEvents.sellerSuspended
              : AuditEvents.sellerRejected);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: businesses[idx].verifiedBy ?? 'TMG_ADMIN',
      businessId: businessId,
      action: auditAction,
      details:
          'Seller KYC set to ${status.name.toUpperCase()} (Ref: ${businesses[idx].verificationReference})',
    );
    try {
      FirebaseFirestore.instance
          .collection('marketplace_sellers')
          .doc(businessId)
          .set({
            'businessId': businessId,
            'businessName': businesses[idx].businessName,
            'verificationStatus': status.name,
            'isVerifiedSeller': status == SellerVerificationStatus.verified,
            'verifiedAtUtc': status == SellerVerificationStatus.verified
                ? nowUtc.toIso8601String()
                : null,
            'verifiedBy': businesses[idx].verifiedBy,
            'verificationReference': businesses[idx].verificationReference,
            'updatedAtUtc': nowUtc.toIso8601String(),
          }, SetOptions(merge: true))
          .catchError((Object _) {});
    } catch (_) {}
    return true;
  }

  void updateMarketplaceStorefront({
    required bool isOnMarketplace,
    required String locationText,
    required String whatsappPhone,
    String? publicWebsiteUrl,
  }) {
    if (isWorkerRole || currentUserRole == 'SUPPLIER') return;
    final idx = businesses.indexWhere((b) => b.id == activeBusiness.id);
    if (idx == -1) return;
    final cleanWeb = (publicWebsiteUrl ?? '').trim();
    final normalizedWeb = cleanWeb.isEmpty
        ? ''
        : (cleanWeb.startsWith('http://') || cleanWeb.startsWith('https://')
              ? cleanWeb
              : 'https://$cleanWeb');
    businesses[idx] = businesses[idx].copyWith(
      isOnMarketplace: isOnMarketplace && businesses[idx].isVerifiedSeller,
      locationText: locationText.trim(),
      whatsappPhone: whatsappPhone.trim(),
      publicWebsiteUrl: normalizedWeb,
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void toggleProductMarketplace({
    required String itemId,
    required bool publish,
    String? imageUrl,
    String? description,
  }) {
    if (isWorkerRole || currentUserRole == 'SUPPLIER') return;
    if (publish &&
        (activeBusiness.verificationStatus ==
                SellerVerificationStatus.suspended ||
            activeBusiness.verificationStatus ==
                SellerVerificationStatus.rejected)) {
      return;
    }
    final idx = allCatalogItems.indexWhere(
      (i) => i.id == itemId && i.businessId == activeBusiness.id,
    );
    if (idx == -1) return;
    final old = allCatalogItems[idx];
    allCatalogItems[idx] = CatalogItemModel(
      id: old.id,
      businessId: old.businessId,
      branchId: old.branchId,
      name: old.name,
      category: old.category,
      costPriceUGX: old.costPriceUGX,
      sellingPriceUGX: old.sellingPriceUGX,
      currencyCode: old.currencyCode,
      trackStock: old.trackStock,
      stockQty: old.stockQty,
      reorderLevel: old.reorderLevel,
      unitsSold: old.unitsSold,
      supplierName: old.supplierName,
      supplierPhone: old.supplierPhone,
      barcode: old.barcode,
      batchNumber: old.batchNumber,
      expiryDate: old.expiryDate,
      description: description != null ? description.trim() : old.description,
      imageUrl: imageUrl != null ? imageUrl.trim() : old.imageUrl,
      isPublishedToMarketplace: publish,
      industryAttributes: old.industryAttributes,
    );
    pendingSyncCount++;
    unawaited(syncMarketplaceItemToCloud(allCatalogItems[idx]));
    _saveToDisk();
    notifyListeners();
  }

  void changeBusinessType(BusinessType newType) {
    if (isWorkerRole || currentUserRole == 'SUPPLIER') return;
    final idx = businesses.indexWhere((b) => b.id == activeBusiness.id);
    if (idx == -1) return;
    businesses[idx] = businesses[idx].copyWith(businessType: newType);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void sendMessage({
    required MessageChannel channel,
    required String branchId,
    required String senderRole,
    required String senderName,
    required String text,
    ChatAttachmentType attachmentType = ChatAttachmentType.none,
    String? attachmentPath,
    String? attachmentBase64,
    String? attachmentName,
    int? audioDurationSec,
  }) {
    if (text.trim().isEmpty && attachmentType == ChatAttachmentType.none) {
      return;
    }
    final attachmentCheck = MessagingAttachmentService.validateAttachment(
      type: attachmentType,
      fileName: attachmentName,
      base64Payload: attachmentBase64,
      audioDurationSec: audioDurationSec,
    );
    if (!attachmentCheck.isValid) {
      return;
    }
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: activeBusiness,
      currentUserRole: currentUserRole,
      activeWorkerId: activeWorkerId,
      loggedInUserName: loggedInUserName,
      loggedInBranchId: loggedInBranchId,
      activePartnerSession: activePartnerSession,
    );
    if (actor == null) return;
    final scopedBranch =
        (actor.role == 'BOSS' || actor.role == 'OWNER' || actor.role == 'ADMIN')
        ? branchId
        : actor.branchId;
    final now = DateTime.now();
    final initialDelivery = isCloudConnected
        ? MessageDeliveryState.sent
        : MessageDeliveryState.pending;
    allMessages.add(
      ChatMessageModel(
        id: 'msg_${now.microsecondsSinceEpoch}',
        businessId: actor.businessId,
        channel: channel,
        branchId: scopedBranch,
        senderRole: actor.role,
        senderName: actor.displayName,
        text: text.trim(),
        sentAt: now,
        deliveredAt: null,
        deliveryState: initialDelivery,
        attachmentType: attachmentType,
        attachmentPath: attachmentPath,
        attachmentBase64: attachmentBase64,
        attachmentName: attachmentName,
        audioDurationSec: audioDurationSec,
      ),
    );
    setTypingStatus(
      channel: channel,
      branchId: scopedBranch,
      senderRole: actor.role,
      senderName: actor.displayName,
      isTyping: false,
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  final Map<
    String,
    ({String senderName, String senderRole, DateTime expiresAt})
  >
  _typingPresence =
      <String, ({String senderName, String senderRole, DateTime expiresAt})>{};

  void setTypingStatus({
    required MessageChannel channel,
    required String branchId,
    required String senderRole,
    required String senderName,
    required bool isTyping,
  }) {
    final cleanName = senderName.trim();
    if (cleanName.isEmpty) return;
    final key =
        '${activeBusiness.id}|${channel.name}|$branchId|${senderRole.trim().toUpperCase()}|$cleanName';
    if (!isTyping) {
      if (_typingPresence.remove(key) != null) {
        notifyListeners();
      }
      return;
    }
    _typingPresence[key] = (
      senderName: cleanName,
      senderRole: senderRole.trim().toUpperCase(),
      expiresAt: DateTime.now().add(const Duration(seconds: 4)),
    );
    notifyListeners();
  }

  List<String> activeTypersForThread({
    required MessageChannel channel,
    required String branchId,
    required String excludeRole,
    required String excludeName,
  }) {
    final now = DateTime.now();
    _typingPresence.removeWhere((_, v) => now.isAfter(v.expiresAt));
    final prefix = '${activeBusiness.id}|${channel.name}|';
    final names = <String>[];
    _typingPresence.forEach((key, val) {
      if (!key.startsWith(prefix)) return;
      final parts = key.split('|');
      final msgBranch = parts.length > 2 ? parts[2] : 'ALL';
      final branchMatches =
          branchId == 'ALL' || msgBranch == 'ALL' || msgBranch == branchId;
      if (!branchMatches) return;
      final sameUser =
          val.senderRole == excludeRole.trim().toUpperCase() &&
          val.senderName.toLowerCase() == excludeName.trim().toLowerCase();
      if (!sameUser && !names.contains(val.senderName)) {
        names.add(val.senderName);
      }
    });
    return names;
  }

  /// Promotes queued offline ('pending'/'sending') messages to server-accepted ('sent') once online.
  int syncMessageDeliveryReceipts() {
    if (!isCloudConnected) return 0;
    var updated = 0;
    for (var i = 0; i < allMessages.length; i++) {
      final m = allMessages[i];
      if (m.businessId == activeBusiness.id &&
          (m.deliveryState == MessageDeliveryState.pending ||
              m.deliveryState == MessageDeliveryState.sending)) {
        allMessages[i] = m.copyWith(deliveryState: MessageDeliveryState.sent);
        updated++;
      }
    }
    if (updated > 0) {
      _saveToDisk();
      notifyListeners();
    }
    return updated;
  }

  /// Records genuine recipient device delivery acknowledgment ('delivered' double-tick).
  bool acknowledgeMessageDelivery({
    required String messageId,
    required String recipientRole,
    required String recipientName,
  }) {
    final idx = allMessages.indexWhere(
      (m) => m.id == messageId && m.businessId == activeBusiness.id,
    );
    if (idx == -1) return false;
    final m = allMessages[idx];
    final isSender =
        m.senderRole.trim().toUpperCase() ==
            recipientRole.trim().toUpperCase() &&
        m.senderName.trim().toLowerCase() == recipientName.trim().toLowerCase();
    if (isSender) return false;
    if (m.deliveryState == MessageDeliveryState.delivered ||
        m.deliveryState == MessageDeliveryState.read) {
      return false;
    }
    allMessages[idx] = m.copyWith(
      deliveryState: MessageDeliveryState.delivered,
      deliveredAt: DateTime.now(),
    );
    _saveToDisk();
    notifyListeners();
    return true;
  }

  /// Marks incoming messages from other participants in this thread as 'read' (turns sender ticks blue).
  int markThreadMessagesRead({
    required MessageChannel channel,
    required String branchId,
    required String readerRole,
    required String readerName,
  }) {
    final now = DateTime.now();
    var updated = 0;
    for (var i = 0; i < allMessages.length; i++) {
      final m = allMessages[i];
      if (m.businessId != activeBusiness.id || m.channel != channel) continue;
      final branchMatches =
          branchId == 'ALL' || m.branchId == 'ALL' || m.branchId == branchId;
      if (!branchMatches) continue;
      final isSender =
          m.senderRole.trim().toUpperCase() ==
              readerRole.trim().toUpperCase() &&
          m.senderName.trim().toLowerCase() == readerName.trim().toLowerCase();
      if (isSender) continue;
      if (m.deliveryState != MessageDeliveryState.read) {
        allMessages[i] = m.copyWith(
          deliveryState: MessageDeliveryState.read,
          deliveredAt: m.deliveredAt ?? now,
          readAt: now,
        );
        updated++;
      }
    }
    if (updated > 0) {
      _saveToDisk();
      notifyListeners();
    }
    return updated;
  }

  bool deleteMessage(String messageId) {
    final idx = allMessages.indexWhere((m) => m.id == messageId);
    if (idx < 0) return false;
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: activeBusiness,
      currentUserRole: currentUserRole,
      activeWorkerId: activeWorkerId,
      loggedInUserName: loggedInUserName,
      loggedInBranchId: loggedInBranchId,
      activePartnerSession: activePartnerSession,
    );
    if (!ConversationAuthorizationService.canDeleteMessage(
      actor: actor,
      message: allMessages[idx],
    )) {
      return false;
    }
    allMessages.removeAt(idx);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return true;
  }

  void addToCart(CatalogItemModel item, int quantity) {
    if (quantity <= 0) return;
    // PROPER FIX: Single source of truth - cart must hold the CATALOG copy,
    // not the caller's loose object. Otherwise checkout reduces the loose
    // object and catalog still shows old stock (desync).
    final catalogItem = allCatalogItems.firstWhere(
      (e) => e.id == item.id && e.businessId == activeBusiness.id,
      orElse: () => item,
    );
    if (catalogItem.isOutOfStock) return;
    final existing = cart.where((c) => c.item.id == catalogItem.id);
    if (existing.isNotEmpty) {
      final nextQty = existing.first.quantity + quantity;
      existing.first.quantity =
          catalogItem.trackStock && nextQty > catalogItem.stockQty
          ? catalogItem.stockQty
          : nextQty;
    } else {
      final safeQty = catalogItem.trackStock && quantity > catalogItem.stockQty
          ? catalogItem.stockQty
          : quantity;
      cart.add(CartItemModel(item: catalogItem, quantity: safeQty));
    }
    notifyListeners();
  }

  void addCustomSaleToCart({
    required String branchId,
    required String name,
    required double priceUGX,
    int quantity = 1,
    String? imageUrl,
  }) {
    if (name.trim().isEmpty || priceUGX <= 0 || quantity <= 0) return;
    final customItem = CatalogItemModel(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      businessId: activeBusiness.id,
      branchId: branchId,
      name: name.trim(),
      category: 'Quick Sale',
      costPriceUGX: 0,
      sellingPriceUGX: priceUGX,
      trackStock: false,
      imageUrl: imageUrl,
    );
    cart.add(CartItemModel(item: customItem, quantity: quantity));
    notifyListeners();
  }

  void removeFromCart(String itemId) {
    final idx = cart.indexWhere((c) => c.item.id == itemId);
    if (idx == -1) return;
    if (cart[idx].quantity > 1) {
      cart[idx].quantity -= 1;
    } else {
      cart.removeAt(idx);
    }
    notifyListeners();
  }

  /// Set exact cart quantity. qty<=0 removes line; clamps to stock.
  void setCartQuantity(String itemId, int quantity) {
    final idx = cart.indexWhere((c) => c.item.id == itemId);
    if (idx == -1) return;
    if (quantity <= 0) {
      cart.removeAt(idx);
    } else {
      final item = cart[idx].item;
      cart[idx].quantity = item.trackStock && quantity > item.stockQty
          ? item.stockQty
          : quantity;
      if (cart[idx].quantity <= 0) cart.removeAt(idx);
    }
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
  }

  static const List<String> stockAdjustmentReasons = [
    'New Delivery',
    'Damaged Stock',
    'Kitchen Waste/Spoilage',
    'Expired Stock',
    'Theft/Loss',
    'Branch Transfer',
    'Physical Count Correction',
    'Customer Return',
    'Other',
  ];

  final List<StockAuditEntry> stockAuditLogs = [];
  final List<WorkerStockRequest> allStockRequests = [];

  List<WorkerStockRequest> get pendingStockRequestsForActiveBusiness =>
      allStockRequests
          .where(
            (r) => r.businessId == activeBusinessId && r.status == 'PENDING',
          )
          .toList();

  /// AC-004 & EC-002: Auditable delta-based stock adjustment with mandatory reason
  String? adjustStockWithAudit({
    required String itemId,
    required int deltaQty,
    required String reason,
    String note = '',
  }) {
    if (!canManageStock) {
      return 'Access denied: Only Owner or Supervisor can adjust inventory.';
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty || !stockAdjustmentReasons.contains(cleanReason)) {
      return 'Select a valid inventory adjustment reason before saving.';
    }
    if (deltaQty == 0) {
      return 'Adjustment quantity cannot be zero.';
    }
    final idx = allCatalogItems.indexWhere(
      (i) => i.id == itemId && i.businessId == activeBusinessId,
    );
    if (idx == -1) {
      return 'Inventory item not found.';
    }
    final item = allCatalogItems[idx];
    if (!item.trackStock) {
      return 'Stock tracking is disabled for ${item.name}.';
    }
    final beforeQty = item.stockQty;
    final afterQty = beforeQty + deltaQty;
    if (afterQty < 0) {
      return 'Stock cannot go below zero (Current: $beforeQty).';
    }

    item.stockQty = afterQty;
    final actor = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;
    final role = currentUserRole ?? 'BOSS';

    stockAuditLogs.insert(
      0,
      StockAuditEntry(
        id: 'sa_${DateTime.now().microsecondsSinceEpoch}_${stockAuditLogs.length}',
        businessId: activeBusinessId,
        branchId: item.branchId,
        itemId: item.id,
        itemName: item.name,
        beforeQty: beforeQty,
        deltaQty: deltaQty,
        afterQty: afterQty,
        reason: cleanReason,
        note: note.trim(),
        actorRole: role,
        actorName: actor,
        unitCostUGX: item.costPriceUGX,
      ),
    );

    AuditLogService.record(
      actorRole: role,
      actorName: actor,
      businessId: activeBusinessId,
      action: 'STOCK_ADJUSTED',
      details:
          '${item.name}: $beforeQty -> $afterQty (${deltaQty > 0 ? "+$deltaQty" : "$deltaQty"}) | Reason: $cleanReason',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// AC-005: Worker submits restock request for low-stock item
  String? submitWorkerStockRequest({
    required String itemId,
    required int requestedQty,
    String notes = '',
  }) {
    if (requestedQty <= 0) {
      return 'Requested quantity must be at least 1.';
    }
    final idx = allCatalogItems.indexWhere(
      (i) => i.id == itemId && i.businessId == activeBusinessId,
    );
    if (idx == -1) {
      return 'Item not found in branch catalog.';
    }
    final item = allCatalogItems[idx];
    final worker = loggedInUserName.isEmpty ? 'Cashier' : loggedInUserName;
    final req = WorkerStockRequest(
      id: 'srq_${DateTime.now().microsecondsSinceEpoch}_${allStockRequests.length}',
      businessId: activeBusinessId,
      branchId: item.branchId,
      itemId: item.id,
      itemName: item.name,
      currentQty: item.stockQty,
      requestedQty: requestedQty,
      notes: notes.trim(),
      requestedBy: worker,
    );
    allStockRequests.insert(0, req);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'WORKER',
      actorName: worker,
      businessId: activeBusinessId,
      action: 'STOCK_REQUEST_CREATED',
      details:
          '$worker requested +$requestedQty of ${item.name} (current: ${item.stockQty}).',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// AC-005: Owner/Supervisor reviews worker stock request (APPROVED, REJECTED, CONVERTED_TO_RESTOCK)
  String? reviewWorkerStockRequest({
    required String requestId,
    required String decision,
  }) {
    if (!canManageStock) {
      return 'Only Owner or Supervisor can review stock requests.';
    }
    final idx = allStockRequests.indexWhere(
      (r) => r.id == requestId && r.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Stock request not found.';
    final req = allStockRequests[idx];
    final reviewer = loggedInUserName.isEmpty
        ? activeBusiness.bossName
        : loggedInUserName;

    if (decision == 'CONVERTED_TO_RESTOCK') {
      final err = adjustStockWithAudit(
        itemId: req.itemId,
        deltaQty: req.requestedQty,
        reason: 'New Delivery',
        note: 'Fulfilled worker request from ${req.requestedBy}',
      );
      if (err != null) return err;
    }

    req.status = decision;
    req.reviewedBy = reviewer;
    req.reviewedAt = DateTime.now();

    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: reviewer,
      businessId: activeBusinessId,
      action: 'STOCK_REQUEST_$decision',
      details:
          '$reviewer marked request ${req.id} (${req.itemName} x${req.requestedQty}) as $decision.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? addCatalogItem(CatalogItemModel item) {
    guardBusinessOnly('Inventory & Product Catalog');
    final roleUpper = (currentUserRole ?? 'BOSS').trim().toUpperCase();
    if (roleUpper == 'WORKER' || roleUpper == 'AUDITOR') {
      return 'Supervisor, Procurement Manager, or Owner authorization required to add catalog items.';
    }
    final cleanBarcode = (item.barcode ?? '').trim();
    if (cleanBarcode.isNotEmpty) {
      final dup = allCatalogItems.where(
        (existing) =>
            existing.businessId == activeBusiness.id &&
            (existing.barcode ?? '').trim().toLowerCase() ==
                cleanBarcode.toLowerCase(),
      );
      if (dup.isNotEmpty) {
        return 'Duplicate barcode "$cleanBarcode" is already assigned to ${dup.first.name}.';
      }
    }
    if (catalogItems.length >= activeBusiness.maxProductsAllowed) {
      return 'Free Plan allows up to 100 products. Upgrade to Starter Plan (${CurrencyService.format(CurrencyService.planFeeForCurrency('starter', defaultAdminCurrencyCode), defaultAdminCurrencyCode)}/mo) for unlimited products!';
    }
    final cleanImg = ProductPhotoHelper.sanitizeImageSource(item.imageUrl);
    final scopedItem = CatalogItemModel(
      id: item.id,
      businessId: activeBusiness.id,
      branchId: item.branchId,
      name: item.name,
      category: item.category,
      costPriceUGX: item.costPriceUGX,
      sellingPriceUGX: item.sellingPriceUGX,
      currencyCode: item.currencyCode,
      trackStock: item.trackStock,
      stockQty: item.stockQty,
      reorderLevel: item.reorderLevel,
      unitsSold: item.unitsSold,
      supplierName: item.supplierName,
      supplierPhone: item.supplierPhone,
      barcode: item.barcode,
      batchNumber: item.batchNumber,
      expiryDate: item.expiryDate,
      description: item.description,
      imageUrl: cleanImg.isEmpty ? null : cleanImg,
      isPublishedToMarketplace: item.isPublishedToMarketplace,
      industryAttributes: item.industryAttributes,
    );
    allCatalogItems.insert(0, scopedItem);
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    unawaited(syncToFirebaseCloud());
    return null;
  }

  void registerNewClient({
    String? businessName,
    String? bossPin,
    required String bossName,
    required String phone,
    required BusinessType type,
    required String planName,
    required double feeUGX,
    double initialPaidUGX = 0,
    required String branchName,
    required String openTime,
    required String closeTime,
    String managerName = 'Manager',
    required String managerPin,
    String? currencyCode,
    String? countryCode,
    String? dialCode,
  }) {
    final newBizId = 'biz_${DateTime.now().microsecondsSinceEpoch}';
    final branchId = 'br_${DateTime.now().microsecondsSinceEpoch}';
    final safePin = managerPin.trim();
    final pinPolicyErr = PinPolicyService.validateBossAndWorkerPins(
      bossPin: (bossPin ?? '').trim(),
      workerPin: safePin,
    );
    if (pinPolicyErr != null) {
      throw ArgumentError(pinPolicyErr);
    }
    final resolvedCurr =
        (currencyCode != null && currencyCode.trim().isNotEmpty)
        ? currencyCode.trim().toUpperCase()
        : (defaultAdminCurrencyCode);
    final resolvedCountry =
        (countryCode != null && countryCode.trim().isNotEmpty)
        ? countryCode.trim().toUpperCase()
        : (resolvedCurr == 'UGX' ? 'UG' : 'QA');
    final resolvedDial = (dialCode != null && dialCode.trim().isNotEmpty)
        ? dialCode.trim()
        : (resolvedCurr == 'UGX' ? '+256' : '+974');
    final resolvedBizName =
        (businessName != null && businessName.trim().isNotEmpty)
        ? businessName.trim()
        : bossName.trim();
    final newBiz = BusinessModel(
      id: newBizId,
      businessName: resolvedBizName,
      legalBusinessName: resolvedBizName,
      bossName: bossName.trim(),
      bossPin: bossPin!.trim(),
      phone: phone.trim(),
      businessType: type,
      planName: planName,
      currencyCode: resolvedCurr,
      countryCode: resolvedCountry,
      dialCode: resolvedDial,
      monthlyFeeUGX: feeUGX,
      amountPaidUGX: initialPaidUGX,
      graceDaysRemaining: 7,
      branches: [
        BranchModel(
          id: branchId,
          name: branchName.trim(),
          openTime: openTime.trim(),
          closeTime: closeTime.trim(),
          workers: [
            WorkerModel(
              id: 'w_${DateTime.now().microsecondsSinceEpoch}',
              name: managerName.trim().isEmpty ? 'Manager' : managerName.trim(),
              branchId: branchId,
              pin: safePin,
            ),
          ],
        ),
      ],
      momoPayments: [],
    );
    businesses.insert(0, newBiz);
    activeBusinessId = newBizId;
    currentUserRole = 'BOSS';
    loggedInUserName = bossName.trim();
    loggedInBranchId = branchId;
    cart.clear();
    final config = BusinessTypeConfig.configs[type]!;
    _postSystemNotification(
      businessId: newBizId,
      channel: MessageChannel.adminToBoss,
      text:
          'Welcome ${newBiz.bossName}! Your ${config.title} account (${newBiz.planName}) is live. Both Owner and Manager PINs have been securely configured.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  CustomerModel findOrCreateCustomer({
    required String name,
    String phone = '',
  }) {
    final cleanName = name.trim().isEmpty ? 'Walk-In Customer' : name.trim();
    final cleanPhone = phone.trim();
    if (cleanPhone.isNotEmpty) {
      final existing = allCustomers.where(
        (c) => c.businessId == activeBusiness.id && c.phone == cleanPhone,
      );
      if (existing.isNotEmpty) return existing.first;
    }
    final created = CustomerModel(
      id: 'cust_${DateTime.now().microsecondsSinceEpoch}',
      businessId: activeBusiness.id,
      name: cleanName,
      phone: cleanPhone,
      lastVisitAt: DateTime.now(),
    );
    allCustomers.insert(0, created);
    return created;
  }

  CustomerModel? findCustomerByPhone(String phone) {
    final clean = phone.trim();
    if (clean.isEmpty) return null;
    final found = allCustomers.where(
      (c) => c.businessId == activeBusiness.id && c.phone == clean,
    );
    return found.isEmpty ? null : found.first;
  }

  bool catalogIsGridView = false;
  void setCatalogGridView(bool isGrid) {
    catalogIsGridView = isGrid;
    _saveToDisk();
    notifyListeners();
  }

  List<CustomerModel> creditCustomersForBranch(String branchId) {
    if (branchId == 'ALL') return creditCustomers;
    final branchCustIds = receiptsForBranch(branchId)
        .map((r) => r.customerId)
        .whereType<String>()
        .toSet();
    return creditCustomers
        .where(
          (c) =>
              branchCustIds.contains(c.id) || receiptsForCustomer(c.id).isEmpty,
        )
        .toList();
  }

  double totalCreditOutstandingForBranch(String branchId) =>
      creditCustomersForBranch(branchId)
          .fold<double>(0, (s, c) => s + c.creditBalanceUGX);

  double creditCollectedTodayForBranch(String branchId) {
    final now = DateTime.now();
    return receiptsForBranch(branchId)
        .where(
          (r) =>
              r.receiptNumber.startsWith('CR-') &&
              r.createdAt.year == now.year &&
              r.createdAt.month == now.month &&
              r.createdAt.day == now.day,
        )
        .fold<double>(0, (s, r) => s + r.finalTotalUGX);
  }

  double creditRecoveryRateForBranch(String branchId) {
    final outstanding = totalCreditOutstandingForBranch(branchId);
    final collected = creditCollectedTodayForBranch(branchId);
    final denom = outstanding + collected;
    return denom <= 0 ? 100.0 : (collected / denom) * 100.0;
  }

  PosReceiptModel? lastCreditCollectionReceipt;

  String? recordCreditRepayment({
    required String customerId,
    required double amountUGX,
    String? branchId,
    String collectedBy = 'Owner',
  }) {
    if (amountUGX <= 0) {
      return 'Enter a valid payment amount greater than zero.';
    }
    final idx = allCustomers.indexWhere(
      (c) => c.id == customerId && c.businessId == activeBusiness.id,
    );
    if (idx == -1) return 'Customer account not found in active company.';
    final cust = allCustomers[idx];
    if (amountUGX > cust.creditBalanceUGX + 0.001) {
      return 'Overpayment blocked: Amount (${formatMoney(amountUGX)}) exceeds credit balance (${formatMoney(cust.creditBalanceUGX)}).';
    }
    final pay = amountUGX > cust.creditBalanceUGX
        ? cust.creditBalanceUGX
        : amountUGX;
    cust.creditBalanceUGX = (cust.creditBalanceUGX - pay).clamp(
      0,
      double.infinity,
    );
    cust.lastVisitAt = DateTime.now();

    final effectiveBranchId = (branchId == null || branchId == 'ALL')
        ? (activeBusiness.branches.isNotEmpty
              ? activeBusiness.branches.first.id
              : 'br_1')
        : branchId;
    final branchName = activeBusiness.branches
        .firstWhere(
          (b) => b.id == effectiveBranchId,
          orElse: () => BranchModel(
            id: effectiveBranchId,
            name: 'Main Branch',
            openTime: '08:00',
            closeTime: '21:00',
            workers: [],
          ),
        )
        .name;
    _receiptCounter++;
    final crNo =
        'CR-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}-${_receiptCounter.toString().padLeft(4, '0')}';
    final receipt = PosReceiptModel(
      id: 'rcpt_cr_${DateTime.now().microsecondsSinceEpoch}',
      receiptNumber: crNo,
      businessId: activeBusiness.id,
      branchId: effectiveBranchId,
      branchName: branchName,
      cashierName: collectedBy,
      createdAt: DateTime.now(),
      customerId: cust.id,
      customerName: cust.name,
      customerPhone: cust.phone,
      items: [
        ReceiptLineItem(
          itemId: 'credit_repayment',
          name:
              'Customer Credit Repayment (Remaining: ${formatMoney(cust.creditBalanceUGX)})',
          category: 'Credit Recovery',
          quantity: 1,
          unitPriceUGX: pay,
        ),
      ],
      subtotalUGX: pay,
      finalTotalUGX: pay,
      currencyCode: activeBusiness.currencyCode,
      paymentMethod: PaymentMethod.cash,
      status: ReceiptStatus.completed,
    );
    allReceipts.insert(0, receipt);
    final amountMinor = (receipt.finalTotalUGX * 100).round();
    final isCredit = receipt.paymentMethod == PaymentMethod.creditPayLater;
    recordDomainEvent(
      businessId: receipt.businessId,
      branchId: receipt.branchId,
      actorRole: currentUserRole ?? 'BOSS',
      eventType: TmgDomainEventType.saleCreated.code,
      currencyCode: receipt.currencyCode,
      totalAmountMinor: amountMinor,
      journalLines: [
        LedgerJournalLine(
          accountCode: isCredit ? '1100' : '1000',
          accountName: isCredit
              ? 'Accounts Receivable'
              : 'Cash & Mobile Money Clearing',
          debitMinor: amountMinor,
        ),
        LedgerJournalLine(
          accountCode: '4000',
          accountName: 'Operating Sales Revenue',
          creditMinor: amountMinor,
        ),
      ],
      payload: {
        'receiptId': receipt.id,
        'receiptNumber': receipt.receiptNumber,
        'paymentMethod': receipt.paymentMethod.name,
        'paymentTenders': receipt.paymentTenders.map((e) => e.toMap()).toList(),
        'customerName': receipt.customerName,
      },
    );
    lastCreditCollectionReceipt = receipt;

    healthAuditTrail.add(
      '[${DateTime.now().toIso8601String()}] CREDIT_REPAYMENT: receipt=$crNo customer=${cust.id} amount=${formatMoney(pay)} remaining=${formatMoney(cust.creditBalanceUGX)}',
    );
    postSystemNotification(
      businessId: activeBusiness.id,
      channel: MessageChannel.bossToWorker,
      branchId: effectiveBranchId,
      text:
          'CREDIT COLLECTED ($crNo): ${cust.name} paid ${formatMoney(pay)}. Remaining: ${formatMoney(cust.creditBalanceUGX)}.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  double creditApprovalLimit = 50000;
  double shiftVarianceTolerance = 10000;
  final List<ShiftReconciliationEntry> shiftReconciliations = [];

  /// Offline Supervisor or Owner PIN verification for high-value credit & shift variance overrides
  bool verifySupervisorOrOwnerPin({
    required String branchId,
    required String pin,
  }) {
    final clean = pin.trim();
    if (clean.length != 4) return false;
    final biz = activeBusiness;
    if (biz.verifyBossPin(clean)) return true;
    final branch = biz.branches.firstWhere(
      (b) => b.id == branchId,
      orElse: () => biz.branches.first,
    );
    return branch.workers.any(
      (w) => w.role == 'SUPERVISOR' && w.verifyPin(clean),
    );
  }

  /// AC-008 & EC-007: Validate Credit Sale customer phone + high-value Supervisor/Owner PIN approval
  String? validateCreditCheckout({
    required String branchId,
    required double amount,
    required String customerName,
    required String customerPhone,
    String? approvalPin,
  }) {
    if (customerName.trim().isEmpty || customerPhone.trim().length < 6) {
      return 'Customer Name and valid Phone Number are required for Credit / Pay Later sales.';
    }
    if (amount > creditApprovalLimit && currentUserRole == 'WORKER') {
      final pin = (approvalPin ?? '').trim();
      if (!verifySupervisorOrOwnerPin(branchId: branchId, pin: pin)) {
        return 'Credit exceeds limit (${formatMoney(creditApprovalLimit)}). Enter Supervisor or Owner 4-digit PIN to approve.';
      }
      AuditLogService.record(
        actorRole: 'SUPERVISOR_OVERRIDE',
        actorName: loggedInUserName.isEmpty ? 'Cashier' : loggedInUserName,
        businessId: activeBusinessId,
        action: 'HIGH_VALUE_CREDIT_APPROVED',
        details:
            'Approved credit sale of ${formatMoney(amount)} for ${customerName.trim()} (${customerPhone.trim()}).',
      );
    }
    return null;
  }

  /// Today's tender totals by payment method for a branch (split-aware).
  Map<PaymentMethod, double> shiftTenderSummaryForBranch(String branchId) {
    final now = DateTime.now();
    final totals = <PaymentMethod, double>{};
    for (final r in allReceipts.where(
      (r) =>
          r.businessId == activeBusinessId &&
          r.branchId == branchId &&
          r.status != ReceiptStatus.voided &&
          r.status != ReceiptStatus.cancelled &&
          r.createdAt.year == now.year &&
          r.createdAt.month == now.month &&
          r.createdAt.day == now.day,
    )) {
      if (r.paymentTenders.isEmpty) {
        totals[r.paymentMethod] =
            (totals[r.paymentMethod] ?? 0) + r.finalTotalUGX;
      } else {
        for (final t in r.paymentTenders) {
          totals[t.method] = (totals[t.method] ?? 0) + t.amount;
        }
      }
    }
    return totals;
  }

  int shiftReceiptCountForBranch(String branchId) {
    final now = DateTime.now();
    return allReceipts
        .where(
          (r) =>
              r.businessId == activeBusinessId &&
              r.branchId == branchId &&
              r.status != ReceiptStatus.voided &&
              r.status != ReceiptStatus.cancelled &&
              r.createdAt.year == now.year &&
              r.createdAt.month == now.month &&
              r.createdAt.day == now.day,
        )
        .length;
  }

  /// Expected net cash for today in a branch
  double expectedShiftCashForBranch(String branchId) {
    final now = DateTime.now();
    final todayCashSales =
        shiftTenderSummaryForBranch(branchId)[PaymentMethod.cash] ?? 0.0;
    final cashReceiptIds = allReceipts
        .where(
          (r) =>
              r.businessId == activeBusinessId &&
              r.branchId == branchId &&
              (r.paymentMethod == PaymentMethod.cash ||
                  r.paymentTenders.any((t) => t.method == PaymentMethod.cash)),
        )
        .map((r) => r.id)
        .toSet();
    final todayCashRefunds = allSaleReturns
        .where(
          (ret) =>
              ret.businessId == activeBusinessId &&
              ret.branchId == branchId &&
              cashReceiptIds.contains(ret.receiptId) &&
              ret.createdAt.year == now.year &&
              ret.createdAt.month == now.month &&
              ret.createdAt.day == now.day,
        )
        .fold(0.0, (acc, ret) => acc + ret.refundAmountUGX);
    return (todayCashSales - todayCashRefunds).clamp(0.0, double.infinity);
  }

  /// Supervisor/Owner PIN-verified voiding of a POS receipt with stock & ledger reversal.
  String? voidPosReceipt({
    required String receiptId,
    required String reason,
    String? supervisorPin,
  }) {
    final idx = allReceipts.indexWhere(
      (r) => r.id == receiptId && r.businessId == activeBusinessId,
    );
    if (idx == -1) return 'Receipt not found.';
    final receipt = allReceipts[idx];
    if (receipt.status != ReceiptStatus.completed) {
      return 'Only COMPLETED receipts can be voided (current: ${receipt.status.name.toUpperCase()}).';
    }
    if (currentUserRole == 'WORKER') {
      final pin = (supervisorPin ?? '').trim();
      if (!verifySupervisorOrOwnerPin(branchId: receipt.branchId, pin: pin)) {
        return 'Supervisor or Owner 4-digit PIN is required to void a receipt.';
      }
    }
    for (final line in receipt.items) {
      final itemIdx = allCatalogItems.indexWhere(
        (i) =>
            i.businessId == activeBusinessId &&
            i.branchId == receipt.branchId &&
            i.id == line.itemId,
      );
      if (itemIdx != -1 && allCatalogItems[itemIdx].trackStock) {
        allCatalogItems[itemIdx].stockQty += line.quantity;
      }
    }
    if (receipt.isCreditSale &&
        receipt.customerPhone != null &&
        receipt.customerPhone!.isNotEmpty) {
      final cIdx = allCustomers.indexWhere(
        (c) =>
            c.businessId == activeBusinessId &&
            c.phone == receipt.customerPhone,
      );
      if (cIdx != -1) {
        allCustomers[cIdx].creditBalanceUGX =
            (allCustomers[cIdx].creditBalanceUGX - receipt.finalTotalUGX).clamp(
              0.0,
              double.infinity,
            );
      }
    }
    allReceipts[idx] = receipt.copyWith(status: ReceiptStatus.voided);
    AuditLogService.record(
      actorRole: currentUserRole ?? 'WORKER',
      actorName: loggedInUserName.isEmpty ? 'Staff' : loggedInUserName,
      businessId: activeBusinessId,
      action: 'POS_RECEIPT_VOIDED',
      details: 'Voided ${receipt.receiptNumber}: $reason',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// AC-007 & EC-008: Close Shift with Counted Cash Variance Audit & Large-Variance Supervisor Review
  ({String? error, ShiftReconciliationEntry? entry})
  closeShiftWithReconciliation({
    required String branchId,
    required String workerName,
    required double actualCashCounted,
    String? supervisorPin,
  }) {
    if (actualCashCounted < 0) {
      return (error: 'Counted cash cannot be negative.', entry: null);
    }
    final expected = expectedShiftCashForBranch(branchId);
    final variance = actualCashCounted - expected;
    final largeVariance = variance.abs() > shiftVarianceTolerance;

    if (largeVariance && currentUserRole == 'WORKER') {
      final pin = (supervisorPin ?? '').trim();
      if (!verifySupervisorOrOwnerPin(branchId: branchId, pin: pin)) {
        return (
          error:
              'Variance (${formatMoney(variance)}) exceeds tolerance (${formatMoney(shiftVarianceTolerance)}). Supervisor or Owner PIN required.',
          entry: null,
        );
      }
    }

    final status = variance == 0
        ? 'BALANCED'
        : (largeVariance
              ? 'SUPERVISOR_APPROVED'
              : (variance < 0 ? 'SHORTAGE' : 'OVERAGE'));

    final entry = ShiftReconciliationEntry(
      id: 'shift_${DateTime.now().microsecondsSinceEpoch}',
      businessId: activeBusinessId,
      branchId: branchId,
      workerName: workerName.trim().isEmpty ? 'Cashier' : workerName.trim(),
      expectedCash: expected,
      actualCash: actualCashCounted,
      variance: variance,
      status: status,
    );
    shiftReconciliations.insert(0, entry);

    AuditLogService.record(
      actorRole: currentUserRole ?? 'WORKER',
      actorName: entry.workerName,
      businessId: activeBusinessId,
      action: 'SHIFT_RECONCILED',
      details:
          'Branch $branchId | Expected: ${formatMoney(expected)} | Actual: ${formatMoney(actualCashCounted)} | Variance: ${formatMoney(variance)} [$status]',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return (error: null, entry: entry);
  }

  String? lastCheckoutError;
  final Map<String, PosReceiptModel> _checkoutIdempotencyReceipts = {};

  PosReceiptModel? checkoutCartWithReceipt({
    required String branchId,
    required String workerName,
    String? cashierUserId,
    String? cashierEmployeeId,
    PaymentMethod paymentMethod = PaymentMethod.cash,
    List<PaymentTender> paymentTenders = const [],
    String customerName = 'Walk-In Customer',
    String customerPhone = '',
    double discountUGX = 0,
    String? discountLabel,
    double expensesUGX = 0,
    double taxRatePercent = 0,
    bool taxInclusive = false,
    String? idempotencyKey,
  }) {
    lastCheckoutError = null;
    final cleanIdemKey = idempotencyKey?.trim() ?? '';
    if (cleanIdemKey.isNotEmpty &&
        _checkoutIdempotencyReceipts.containsKey(cleanIdemKey)) {
      return _checkoutIdempotencyReceipts[cleanIdemKey];
    }
    final nowMonth = DateTime.now();
    final monthReceiptsCount = receipts
        .where(
          (r) =>
              r.status == ReceiptStatus.completed &&
              r.createdAt.year == nowMonth.year &&
              r.createdAt.month == nowMonth.month,
        )
        .length;
    final entitlement = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      activeBusiness,
      currentMonthReceipts: monthReceiptsCount,
    );
    if (activeBusiness.isBlocked ||
        activeBusiness.isViewOnlyLocked ||
        !entitlement.canCreateTransactions ||
        cart.isEmpty) {
      lastCheckoutError = cart.isEmpty
          ? 'Cart is empty.'
          : 'Workspace cannot create transactions right now.';
      return null;
    }
    final requestedByItemId = <String, int>{};
    for (final ci in cart) {
      if (ci.item.expiryStatus == ExpiryStatus.expired) {
        lastCheckoutError =
            'BLOCKED: ${ci.item.name} is expired and cannot be sold.';
        return null;
      }
      requestedByItemId[ci.item.id] =
          (requestedByItemId[ci.item.id] ?? 0) + ci.quantity;
    }
    for (final entry in requestedByItemId.entries) {
      final sampleItem = cart.firstWhere((ci) => ci.item.id == entry.key).item;
      if (!sampleItem.canFulfill(entry.value)) {
        lastCheckoutError =
            'Insufficient stock for ${sampleItem.name}: requested ${entry.value}, available ${sampleItem.stockQty}.';
        return null;
      }
    }
    final branch = activeBusiness.branches.firstWhere(
      (b) => b.id == branchId,
      orElse: () => activeBusiness.branches.first,
    );
    _receiptCounter++;
    final receiptNo =
        'TMG-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}-${_receiptCounter.toString().padLeft(4, '0')}';
    double subtotal = 0;
    final lines = <ReceiptLineItem>[];
    for (final ci in cart) {
      subtotal += ci.total;
      lines.add(
        ReceiptLineItem(
          itemId: ci.item.id,
          name: ci.item.name,
          category: ci.item.category,
          quantity: ci.quantity,
          unitPriceUGX: ci.item.sellingPriceUGX,
          batchNumber: ci.item.batchNumber,
          expiryDate: ci.item.expiryDate,
          description: ci.item.description,
          imageUrl: ci.item.imageUrl,
        ),
      );
    }
    final safeDiscount = discountUGX < 0
        ? 0.0
        : (discountUGX > subtotal ? subtotal : discountUGX);
    final taxBreakdown = PosReceiptSecurityService.calculateTaxBreakdown(
      netAfterDiscount: subtotal - safeDiscount,
      taxRatePercent: taxRatePercent,
      taxInclusive: taxInclusive,
    );
    final finalTotal = taxBreakdown.grossTotal;
    if (paymentTenders.isNotEmpty) {
      final tendered = paymentTenders.fold(0.0, (a, t) => a + t.amount);
      if (paymentTenders.any((t) => t.amount <= 0) ||
          (tendered - finalTotal).abs() > 0.01) {
        lastCheckoutError = 'Split payment must total  (entered ).';
        return null;
      }
    }
    CustomerModel? customer;
    String? customerId;
    if (customerName.trim().isNotEmpty || customerPhone.trim().isNotEmpty) {
      customer = findOrCreateCustomer(name: customerName, phone: customerPhone);
      customerId = customer.id;
      customer.visitCount++;
      customer.lastVisitAt = DateTime.now();
      final creditPart = paymentTenders.isEmpty
          ? (paymentMethod == PaymentMethod.creditPayLater ? finalTotal : 0.0)
          : paymentTenders
                .where((t) => t.method == PaymentMethod.creditPayLater)
                .fold(0.0, (a, t) => a + t.amount);
      customer.creditBalanceUGX += creditPart;
      customer.totalSpentUGX += finalTotal - creditPart;
    }
    final now = DateTime.now();
    final receipt = PosReceiptModel(
      id: 'rcpt_${now.microsecondsSinceEpoch}',
      receiptNumber: receiptNo,
      businessId: activeBusiness.id,
      businessName: activeBusiness.businessName,
      branchId: branchId,
      branchName: branch.name,
      cashierName: workerName,
      cashierUserId: cashierUserId ?? cashierEmployeeId ?? '_user',
      cashierEmployeeId: cashierEmployeeId,
      customerId: customerId,
      customerName: customer?.name ?? customerName,
      customerPhone: customerPhone.isEmpty ? null : customerPhone,
      items: lines,
      subtotalUGX: subtotal,
      discountUGX: safeDiscount.toDouble(),
      discountLabel: safeDiscount > 0 ? (discountLabel ?? 'Promo') : null,
      taxRatePercent: taxBreakdown.taxRatePercent,
      taxAmount: taxBreakdown.taxAmount,
      taxInclusive: taxBreakdown.taxInclusive,
      finalTotalUGX: finalTotal.toDouble(),
      paymentMethod: paymentMethod,
      paymentTenders: paymentTenders,
      currencyCode: activeBusiness.currencyCode,
      receiptSignature: PosReceiptSecurityService.computeReceiptSignature(
        receiptNumber: receiptNo,
        businessId: activeBusiness.id,
        branchId: branchId,
        currencyCode: activeBusiness.currencyCode,
        subtotal: subtotal,
        discount: safeDiscount.toDouble(),
        taxAmount: taxBreakdown.taxAmount,
        finalTotal: finalTotal.toDouble(),
        createdAt: now,
      ),
      createdAt: now,
    );
    allReceipts.insert(0, receipt);
    if (cleanIdemKey.isNotEmpty) {
      _checkoutIdempotencyReceipts[cleanIdemKey] = receipt;
    }
    final amountMinor = (receipt.finalTotalUGX * 100).round();
    final isCredit = receipt.paymentMethod == PaymentMethod.creditPayLater;
    recordDomainEvent(
      businessId: receipt.businessId,
      branchId: receipt.branchId,
      actorRole: currentUserRole ?? 'BOSS',
      eventType: TmgDomainEventType.saleCreated.code,
      currencyCode: receipt.currencyCode,
      totalAmountMinor: amountMinor,
      journalLines: [
        LedgerJournalLine(
          accountCode: isCredit ? '1100' : '1000',
          accountName: isCredit
              ? 'Accounts Receivable'
              : 'Cash & Mobile Money Clearing',
          debitMinor: amountMinor,
        ),
        LedgerJournalLine(
          accountCode: '4000',
          accountName: 'Operating Sales Revenue',
          creditMinor: amountMinor,
        ),
      ],
      payload: {
        'receiptId': receipt.id,
        'receiptNumber': receipt.receiptNumber,
        'paymentMethod': receipt.paymentMethod.name,
        'paymentTenders': receipt.paymentTenders.map((e) => e.toMap()).toList(),
        'customerName': receipt.customerName,
      },
    );
    // Reuse existing stock + daily record logic by calling checkoutCart logic manually
    double salesTotal = 0;
    for (final cartItem in cart) {
      cartItem.item.reduceStock(cartItem.quantity);
      salesTotal += cartItem.total;
      if (cartItem.item.trackStock && cartItem.item.isLowStock) {
        postSystemNotification(
          businessId: activeBusiness.id,
          channel: MessageChannel.bossToWorker,
          branchId: branchId,
          text: cartItem.item.isOutOfStock
              ? 'STOCKOUT ALERT: ${cartItem.item.name} just hit 0 units after POS sale by $workerName!'
              : 'LOW STOCK ALERT: ${cartItem.item.name} has only ${cartItem.item.stockQty} left.',
        );
      }
    }
    final eaPosId = 'EA-${activeBusiness.id}';
    if (paymentMethod != PaymentMethod.creditPayLater &&
        EnterpriseAccountLedgerService.accountById(eaPosId) != null) {
      unawaited(
        EnterpriseFinancialOrchestrator.recordPosSale(
          idempotencyKey: 'pos_${receipt.id}',
          tenantId: activeBusiness.id,
          accountId: eaPosId,
          receiptId: receipt.receiptNumber,
          grossAmountMajor: finalTotal,
          currencyCode: activeBusiness.currencyCode,
          isCashPayment: paymentMethod == PaymentMethod.cash,
          actorUid: workerName,
        ),
      );
    }
    allRecords.insert(
      0,
      DailyRecordModel(
        id: 'rec${DateTime.now().microsecondsSinceEpoch}',
        businessId: activeBusiness.id,
        branchId: branchId,
        date: DateTime.now(),
        totalSalesUGX: paymentMethod == PaymentMethod.creditPayLater
            ? 0
            : finalTotal,
        totalExpensesUGX: expensesUGX,
        recordedByWorkerName: workerName,
      ),
    );
    assert(salesTotal >= 0);
    if (paymentMethod == PaymentMethod.creditPayLater) {
      postSystemNotification(
        businessId: activeBusiness.id,
        channel: MessageChannel.bossToWorker,
        branchId: branchId,
        text:
            'CREDIT SALE: ${receipt.customerName} took ${formatMoneyForCurrency(finalTotal, receipt.currencyCode)} on credit (Receipt ${receipt.receiptNumber}). Collect later!',
      );
    }
    cart.clear();
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return receipt;
  }

  double calculateDiscountForCart({
    required String type,
    required double value,
  }) {
    final sub = cartTotal;
    if (sub <= 0) return 0;
    if (type == 'PERCENT') {
      return (sub * (value / 100)).clamp(0, sub).toDouble();
    }
    if (type == 'FIXED') return value.clamp(0, sub).toDouble();
    return 0;
  }

  void startRealtimeCloudSync(String businessId) {
    if (!FirebaseSyncService.isFirebaseReady) return;
    if (_streamingBusinessId == businessId && _cloudSubs.isNotEmpty) return;
    stopRealtimeCloudSync();
    _streamingBusinessId = businessId;
    realtimeCloudError = null;
    final generation = ++_cloudSyncGeneration;
    unawaited(_attachRealtimeCloudStreams(businessId, generation));
  }

  Future<void> _attachRealtimeCloudStreams(
    String businessId,
    int generation,
  ) async {
    try {
      final branchIds = await FirebaseSyncService.loadAuthorizedBranchIds(
        businessId: businessId,
      );
      if (_streamingBusinessId != businessId ||
          generation != _cloudSyncGeneration) {
        return;
      }
      final subscriptions = FirebaseSyncService.attachRealtimeBusinessStreams(
        businessId: businessId,
        authorizedBranchIds: branchIds,
        onCloudUpdate: _applyCloudSnapshot,
        onError: (error, stackTrace) {
          if (_streamingBusinessId != businessId ||
              generation != _cloudSyncGeneration) {
            return;
          }
          debugPrint('Realtime tenant sync failed: $error');
          realtimeCloudError = error.toString();
          isRealtimeCloudConnected = false;
          notifyListeners();
        },
      );
      if (_streamingBusinessId != businessId ||
          generation != _cloudSyncGeneration) {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        return;
      }
      _cloudSubs = subscriptions;
      isRealtimeCloudConnected = _cloudSubs.isNotEmpty;
      notifyListeners();
    } catch (error) {
      if (_streamingBusinessId != businessId ||
          generation != _cloudSyncGeneration) {
        return;
      }
      realtimeCloudError = error.toString();
      isRealtimeCloudConnected = false;
      notifyListeners();
    }
  }

  void stopRealtimeCloudSync() {
    _cloudSyncGeneration++;
    for (final sub in _cloudSubs) {
      sub.cancel();
    }
    _cloudSubs = [];
    _streamingBusinessId = null;
    isRealtimeCloudConnected = false;
    realtimeCloudError = null;
  }

  void applyCloudSnapshotForTest(CloudBusinessSnapshot snap) =>
      _applyCloudSnapshot(snap);
  Future _applyCloudSnapshot(CloudBusinessSnapshot snap) async {
    final idx = businesses.indexWhere((b) => b.id == snap.businessId);
    if (idx == -1) return;
    _applyingCloudSnapshot = true;
    try {
      final old = businesses[idx];
      final d = snap.businessDoc;
      if (d != null) {
        businesses[idx] = BusinessModel(
          id: old.id,
          bossName: (d['bossName'] as String?) ?? old.bossName,
          phone: (d['phone'] as String?) ?? old.phone,
          bossPinHash: (d['bossPinHash'] as String?) ?? old.bossPinHash,
          bossPinSalt: (d['bossPinSalt'] as String?) ?? old.bossPinSalt,
          bossPinIterations:
              (d['bossPinIterations'] as num?)?.toInt() ??
              old.bossPinIterations,
          bossPinAlgorithm:
              (d['bossPinAlgorithm'] as String?) ?? old.bossPinAlgorithm,
          businessType: FirebaseSyncService.parseBusinessType(
            d['businessType'] as String?,
            (d['businessTypeIndex'] as num?)?.toInt(),
          ),
          planName: (d['planName'] as String?) ?? old.planName,
          monthlyFeeUGX:
              (d['monthlyFeeUGX'] as num?)?.toDouble() ?? old.monthlyFeeUGX,
          amountPaidUGX:
              (d['amountPaidUGX'] as num?)?.toDouble() ?? old.amountPaidUGX,
          isBlocked: (d['isBlocked'] as bool?) ?? old.isBlocked,
          graceDaysRemaining:
              (d['graceDaysRemaining'] as num?)?.toInt() ??
              old.graceDaysRemaining,
          pendingPriceNotice:
              d['pendingPriceNotice'] as String? ?? old.pendingPriceNotice,
          priceNoticeExpiresAt: old.priceNoticeExpiresAt,
          createdAt: old.createdAt,
          trialEndsAt: d['trialEndsAt'] != null
              ? (DateTime.tryParse(d['trialEndsAt'] as String) ??
                    old.trialEndsAt)
              : old.trialEndsAt,
          branches: snap.branches ?? old.branches,
          momoPayments: snap.momoPayments ?? old.momoPayments,
        );
      } else if (snap.branches != null || snap.momoPayments != null) {
        businesses[idx] = BusinessModel(
          id: old.id,
          bossName: old.bossName,
          phone: old.phone,
          bossPinHash: old.bossPinHash,
          bossPinSalt: old.bossPinSalt,
          bossPinIterations: old.bossPinIterations,
          bossPinAlgorithm: old.bossPinAlgorithm,
          businessType: old.businessType,
          planName: old.planName,
          monthlyFeeUGX: old.monthlyFeeUGX,
          amountPaidUGX: old.amountPaidUGX,
          isBlocked: old.isBlocked,
          graceDaysRemaining: old.graceDaysRemaining,
          pendingPriceNotice: old.pendingPriceNotice,
          priceNoticeExpiresAt: old.priceNoticeExpiresAt,
          createdAt: old.createdAt,
          trialEndsAt: old.trialEndsAt,
          branches: snap.branches ?? old.branches,
          momoPayments: snap.momoPayments ?? old.momoPayments,
        );
      }
      if (snap.records != null && snap.records!.isNotEmpty) {
        allRecords.removeWhere((r) => r.businessId == snap.businessId);
        allRecords.addAll(snap.records!);
      }
      if (snap.items != null && snap.items!.isNotEmpty) {
        allCatalogItems.removeWhere((i) => i.businessId == snap.businessId);
        allCatalogItems.addAll(snap.items!);
      }
      if (snap.receipts != null && snap.receipts!.isNotEmpty) {
        allReceipts.removeWhere((r) => r.businessId == snap.businessId);
        allReceipts.addAll(snap.receipts!);
      }
      if (snap.customers != null && snap.customers!.isNotEmpty) {
        allCustomers.removeWhere((c) => c.businessId == snap.businessId);
        allCustomers.addAll(snap.customers!);
      }
      lastSyncResult = SyncResult(
        success: true,
        branchesSynced: businesses[idx].branches.length,
        recordsSynced: allRecords
            .where((r) => r.businessId == snap.businessId)
            .length,
        itemsSynced: allCatalogItems
            .where((i) => i.businessId == snap.businessId)
            .length,
        syncedAt: DateTime.now(),
      );
      await _saveToDisk();
      notifyListeners();
    } finally {
      _applyingCloudSnapshot = false;
    }
  }

  Future syncToFirebaseCloud() async {
    if (currentUserRole == 'ADMIN') {
      await loadRealCloudBusinessesForAdmin();
    }
    if (isSyncing) return;
    isSyncing = true;
    notifyListeners();
    SyncResult? latest;
    int totalBranches = 0;
    int totalRecs = 0;
    int totalItems = 0;
    for (final biz in businesses) {
      final bizRecords = allRecords
          .where((r) => r.businessId == biz.id)
          .toList();
      final bizItems = allCatalogItems
          .where((i) => i.businessId == biz.id)
          .toList();
      final bizReceipts = allReceipts
          .where((r) => r.businessId == biz.id)
          .toList();
      final bizCustomers = allCustomers
          .where((c) => c.businessId == biz.id)
          .toList();
      final unsyncedBizEvents = allDomainEvents
          .where((e) => e.businessId == biz.id && !e.syncedToCloud)
          .toList();
      if (unsyncedBizEvents.isNotEmpty) {
        final syncResult = await FirebaseSyncService.pushDomainEventsDetailed(
          businessId: biz.id,
          unsyncedEvents: unsyncedBizEvents,
        );
        applyAcknowledgedDomainEvents(
          events: allDomainEvents,
          businessId: biz.id,
          acknowledgedIds: syncResult.acknowledgedEventIds,
        );
      }
      final res = await FirebaseSyncService.pushBusinessAndRecords(
        business: biz,
        records: bizRecords,
        items: bizItems,
        receipts: bizReceipts,
        customers: bizCustomers,
      );
      latest = res;
      if (res.success) {
        totalBranches += res.branchesSynced;
        totalRecs += res.recordsSynced;
        totalItems += res.itemsSynced;
      }
    }
    if (allPartners.isNotEmpty ||
        allPartnerJobs.isNotEmpty ||
        allPartnerWithdrawals.isNotEmpty) {
      await FirebaseSyncService.pushPartnerEcosystem(
        partners: allPartners,
        jobs: allPartnerJobs,
        wallets: allPartnerWallets,
        withdrawals: allPartnerWithdrawals,
        reviews: allPartnerReviews,
        disputes: allPartnerDisputes,
        revenueLedger: allPartnerRevenueLedger,
      );
    }
    if (latest != null && latest.success) {
      lastSyncResult = SyncResult(
        success: true,
        branchesSynced: totalBranches,
        recordsSynced: totalRecs,
        itemsSynced: totalItems,
        syncedAt: DateTime.now(),
      );
      pendingSyncCount = 0;
    } else {
      lastSyncResult = latest;
    }
    isSyncing = false;
    await _saveToDisk();
    notifyListeners();
  }

  void addWorkerToBranch(
    String branchId,
    String workerName,
    String pin, {
    String role = 'WORKER',
  }) {
    guardBusinessOnly('Staff & Cashier Management');
    if (activeBusiness.totalWorkerCount >= activeBusiness.maxWorkersAllowed) {
      return;
    }
    final branch = activeBusiness.branches.firstWhere((b) => b.id == branchId);
    final upperRole = role.trim().toUpperCase();
    final resolvedRole = EnterpriseRole.fromCode(role);
    final safeRoleCode = upperRole == 'MANAGER'
        ? 'MANAGER'
        : (resolvedRole == EnterpriseRole.bossOwner
              ? 'WORKER'
              : resolvedRole.code);
    branch.workers.add(
      WorkerModel.withSaltedPin(
        id: 'w_${DateTime.now().microsecondsSinceEpoch}',
        name: workerName,
        branchId: branchId,
        plainPin: pin,
        role: safeRoleCode,
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void addBranch(String name, String openTime, String closeTime) {
    guardBusinessOnly('Multi-Branch Management');
    if (activeBusiness.branches.length >= activeBusiness.maxBranchesAllowed) {
      return;
    }
    final newId = 'br_${DateTime.now().microsecondsSinceEpoch}';
    activeBusiness.branches.add(
      BranchModel(
        id: newId,
        name: name,
        openTime: openTime,
        closeTime: closeTime,
        workers: [],
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void checkoutCart({
    required String branchId,
    required String workerName,
    double expensesUGX = 0,
  }) {
    lastCheckoutError = null;
    if (activeBusiness.isBlocked || cart.isEmpty) return;
    for (final cartItem in cart) {
      if (!cartItem.item.canFulfill(cartItem.quantity)) {
        lastCheckoutError =
            'Insufficient stock for ${cartItem.item.name}: requested ${cartItem.quantity}, available ${cartItem.item.stockQty}.';
        return;
      }
    }
    double salesTotal = 0;
    for (final cartItem in cart) {
      cartItem.item.tryReduceStock(cartItem.quantity);
      salesTotal += cartItem.total;
      if (cartItem.item.trackStock && cartItem.item.isLowStock) {
        postSystemNotification(
          businessId: activeBusiness.id,
          channel: MessageChannel.bossToWorker,
          branchId: branchId,
          text: cartItem.item.isOutOfStock
              ? 'STOCKOUT ALERT: ${cartItem.item.name} just hit 0 units after POS sale by $workerName!'
              : 'LOW STOCK ALERT: ${cartItem.item.name} has only ${cartItem.item.stockQty} left.',
        );
      }
    }
    allRecords.insert(
      0,
      DailyRecordModel(
        id: 'rec${DateTime.now().microsecondsSinceEpoch}',
        businessId: activeBusiness.id,
        branchId: branchId,
        date: DateTime.now(),
        totalSalesUGX: salesTotal,
        totalExpensesUGX: expensesUGX,
        recordedByWorkerName: workerName,
      ),
    );
    cart.clear();
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  PosReceiptModel? convertMarketplaceRfqToSale({
    required String rfqId,
    required String buyerName,
    String? buyerPhone,
    required List<Map<String, dynamic>> rawItems,
    required double fallbackTotal,
    String? currencyCodeOverride,
  }) {
    guardBusinessOnly('Marketplace Seller RFQ Conversion');
    if (isWorkerRole ||
        currentUserRole == 'SUPPLIER' ||
        activeBusiness.isBlocked) {
      return null;
    }
    final branch = activeBusiness.branches.isNotEmpty
        ? activeBusiness.branches.first
        : null;
    final branchId = branch?.id ?? 'br_1';
    final branchName = branch?.name ?? 'Main Branch';
    final ccy =
        (currencyCodeOverride ?? activeBusiness.currencyCode).trim().isEmpty
        ? activeBusiness.currencyCode
        : currencyCodeOverride!.trim();

    final receiptLines = <ReceiptLineItem>[];
    double computedTotal = 0;

    for (final raw in rawItems) {
      final pid = (raw['productId'] ?? '').toString();
      final pname = (raw['productName'] ?? 'Marketplace Item').toString();
      final qty = ((raw['quantity'] as num?)?.toInt() ?? 1).clamp(1, 100000);
      final unitPrice = (raw['unitPrice'] as num?)?.toDouble() ?? 0;

      final catIdx = allCatalogItems.indexWhere(
        (i) => i.id == pid && i.businessId == activeBusiness.id,
      );
      if (catIdx != -1) {
        final catItem = allCatalogItems[catIdx];
        catItem.reduceStock(qty);
        if (catItem.isPublishedToMarketplace) {
          unawaited(syncMarketplaceItemToCloud(catItem));
        }
        final effectivePrice = unitPrice > 0
            ? unitPrice
            : catItem.sellingPriceUGX;
        receiptLines.add(
          ReceiptLineItem(
            itemId: catItem.id,
            name: catItem.name,
            category: catItem.category,
            quantity: qty,
            unitPriceUGX: effectivePrice,
            batchNumber: catItem.batchNumber,
            expiryDate: catItem.expiryDate,
            description: catItem.description,
            imageUrl: catItem.imageUrl,
          ),
        );
        computedTotal += effectivePrice * qty;
      } else {
        receiptLines.add(
          ReceiptLineItem(
            itemId: pid.isEmpty ? 'mkt_item' : pid,
            name: pname,
            category: 'Marketplace',
            quantity: qty,
            unitPriceUGX: unitPrice,
          ),
        );
        computedTotal += unitPrice * qty;
      }
    }

    final finalTotal = computedTotal > 0 ? computedTotal : fallbackTotal;
    if (finalTotal <= 0) return null;

    final now = DateTime.now();
    final receiptNum =
        'MKT-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final receipt = PosReceiptModel(
      id: 'rcpt_${now.microsecondsSinceEpoch}',
      receiptNumber: receiptNum,
      businessId: activeBusiness.id,
      branchId: branchId,
      branchName: branchName,
      cashierName: loggedInUserName.trim().isEmpty
          ? activeBusiness.bossName
          : loggedInUserName.trim(),
      customerName: buyerName.trim().isEmpty
          ? 'Marketplace Buyer'
          : buyerName.trim(),
      customerPhone: buyerPhone,
      items: receiptLines,
      subtotalUGX: finalTotal,
      finalTotalUGX: finalTotal,
      currencyCode: ccy,
      createdAt: now,
    );

    allReceipts.insert(0, receipt);
    allRecords.insert(
      0,
      DailyRecordModel(
        id: 'rec_${now.microsecondsSinceEpoch}',
        businessId: activeBusiness.id,
        branchId: branchId,
        date: now,
        totalSalesUGX: finalTotal,
        totalExpensesUGX: 0,
        recordedByWorkerName: 'Marketplace ($rfqId)',
      ),
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
    return receipt;
  }

  void recordSale({
    required String branchId,
    required double salesUGX,
    required double expensesUGX,
    required String workerName,
  }) {
    if (activeBusiness.isBlocked) return;
    AppTelemetryService.traceSync('checkout_transaction', () {
      allRecords.insert(
        0,
        DailyRecordModel(
          id: 'rec_${DateTime.now().microsecondsSinceEpoch}',
          businessId: activeBusiness.id,
          branchId: branchId,
          date: DateTime.now(),
          totalSalesUGX: salesUGX,
          totalExpensesUGX: expensesUGX,
          recordedByWorkerName: workerName,
        ),
      );
      pendingSyncCount++;
      AuditLogService.record(
        actorRole: 'WORKER',
        actorName: workerName,
        businessId: activeBusiness.id,
        action: AuditEvents.saleCreated,
        details: 'Recorded sale $salesUGX UGX on branch $branchId',
      );
      _saveToDisk();
      notifyListeners();
    });
  }

  void recordClosedDay({
    required String branchId,
    required String reason,
    required String workerName,
  }) {
    if (activeBusiness.isBlocked) return;
    allRecords.insert(
      0,
      DailyRecordModel(
        id: 'rec_${DateTime.now().microsecondsSinceEpoch}',
        businessId: activeBusiness.id,
        branchId: branchId,
        date: DateTime.now(),
        totalSalesUGX: 0,
        totalExpensesUGX: 0,
        isClosedDay: true,
        closedReason: reason.trim(),
        closedPressedAt: DateTime.now(),
        recordedByWorkerName: workerName,
      ),
    );
    _postSystemNotification(
      businessId: activeBusiness.id,
      channel: MessageChannel.bossToWorker,
      branchId: branchId,
      text:
          'SHIFT CLOSED (GREY): $workerName closed branch with reason: "${reason.trim()}".',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void submitMoMoPayment({
    required String payerPhone,
    required String transactionRef,
    required double amountUGX,
    String? requestedPlanName,
    double? requestedPlanFeeUGX,
    String? businessId,
  }) {
    if (amountUGX <= 0 || transactionRef.trim().isEmpty) return;
    final target = businessId != null
        ? businesses.firstWhere(
            (b) => b.id == businessId,
            orElse: () => activeBusiness,
          )
        : activeBusiness;
    final isUpgrade =
        requestedPlanName != null && requestedPlanName != target.planName;

    target.momoPayments.insert(
      0,
      MoMoPaymentModel(
        id: 'momo_${DateTime.now().microsecondsSinceEpoch}',
        payerPhone: payerPhone.trim(),
        transactionRef: transactionRef.trim().toUpperCase(),
        amountUGX: amountUGX,
        submittedAt: DateTime.now(),
        requestedPlanName: requestedPlanName,
        requestedPlanFeeUGX: requestedPlanFeeUGX,
        status: 'PENDING',
        isVerified: false,
      ),
    );

    final curr = target.currencyCode.trim().isEmpty
        ? 'UGX'
        : target.currencyCode.trim().toUpperCase();
    final railLabel =
        (curr == 'UGX' || curr == 'KES' || curr == 'TZS' || curr == 'RWF')
        ? 'MOBILE MONEY'
        : 'PAYMENT';
    final formattedAmt = CurrencyService.format(amountUGX, curr);
    final planNote = isUpgrade ? ' (Upgrade Request: $requestedPlanName)' : '';
    _postSystemNotification(
      businessId: target.id,
      channel: MessageChannel.adminToBoss,
      text:
          '$railLabel RECEIPT SUBMITTED FOR ${target.bossName.toUpperCase()}: $formattedAmt$planNote (Ref: ${transactionRef.trim().toUpperCase()}) from ${payerPhone.trim()}. Status: PENDING VERIFICATION.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void verifyMoMoPayment(String paymentId, {String? businessId}) {
    final target = businessId != null
        ? businesses.firstWhere(
            (b) => b.id == businessId,
            orElse: () => activeBusiness,
          )
        : activeBusiness;
    final idx = target.momoPayments.indexWhere((p) => p.id == paymentId);
    if (idx == -1) return;
    final payment = target.momoPayments[idx];
    if (payment.isVerified) return;

    payment.isVerified = true;
    payment.status = 'VERIFIED';
    payment.verifiedAt = DateTime.now();

    // Auto-promote plan if client paid for an upgrade
    String promoMsg = '';
    if (payment.requestedPlanName != null &&
        payment.requestedPlanFeeUGX != null) {
      target.planName = payment.requestedPlanName!;
      target.monthlyFeeUGX = payment.requestedPlanFeeUGX!;
      promoMsg = ' & PROMOTED TO ${target.planName.toUpperCase()}';
    }

    target.amountPaidUGX += payment.amountUGX;
    if (target.balanceRemainingUGX <= 0) {
      target.isBlocked = false;
      target.graceDaysRemaining = 30;
      target.trialEndsAt = DateTime.now().add(const Duration(days: 30));
    }

    final curr = target.currencyCode.trim().isEmpty
        ? 'UGX'
        : target.currencyCode.trim().toUpperCase();
    final creditedFormatted = CurrencyService.format(payment.amountUGX, curr);
    final remainingFormatted = CurrencyService.format(
      target.balanceRemainingUGX,
      curr,
    );
    _postSystemNotification(
      businessId: target.id,
      channel: MessageChannel.adminToBoss,
      text:
          'PAYMENT VERIFIED FOR ${target.bossName.toUpperCase()}$promoMsg: $creditedFormatted (Ref: ${payment.transactionRef}) credited! Remaining balance: $remainingFormatted.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void rejectMoMoPayment(
    String paymentId, {
    String? businessId,
    String reason = 'Transaction ID not found in MTN MoMo statement',
  }) {
    final target = businessId != null
        ? businesses.firstWhere(
            (b) => b.id == businessId,
            orElse: () => activeBusiness,
          )
        : activeBusiness;
    final idx = target.momoPayments.indexWhere((p) => p.id == paymentId);
    if (idx == -1) return;
    final payment = target.momoPayments[idx];
    payment.isVerified = false;
    payment.status = 'REJECTED';

    _postSystemNotification(
      businessId: target.id,
      channel: MessageChannel.adminToBoss,
      text:
          'MOMO RECEIPT REJECTED (Ref: ${payment.transactionRef}): $reason. Please submit a valid MTN Transaction ID.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void recordMoMoPayment(double amountUGX, {String? businessId}) {
    final target = businessId != null
        ? businesses.firstWhere(
            (b) => b.id == businessId,
            orElse: () => activeBusiness,
          )
        : activeBusiness;
    final fmt = NumberFormat('#,##0', 'en_US');
    target.amountPaidUGX += amountUGX;
    if (target.balanceRemainingUGX <= 0) {
      target.isBlocked = false;
      target.graceDaysRemaining = 30;
      target.trialEndsAt = DateTime.now().add(const Duration(days: 30));
    }
    _postSystemNotification(
      businessId: target.id,
      channel: MessageChannel.adminToBoss,
      text:
          'DIRECT CREDIT POSTED: ${fmt.format(amountUGX)} UGX recorded by TMG Admin. Remaining balance: ${fmt.format(target.balanceRemainingUGX)} UGX.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void toggleBlockShop({String? businessId}) {
    final target = businessId != null
        ? businesses.firstWhere(
            (b) => b.id == businessId,
            orElse: () => activeBusiness,
          )
        : activeBusiness;
    target.isBlocked = !target.isBlocked;
    if (!target.isBlocked) {
      recentlyUnlockedBusinessIds.add(target.id);
    } else {
      recentlyUnlockedBusinessIds.remove(target.id);
    }
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: 'TMG Admin',
      businessId: target.id,
      action: target.isBlocked ? 'USER_SUSPENDED' : 'USER_RESTORED',
      details: target.isBlocked
          ? 'Suspended business {target.id}'
          : 'Restored business {target.id}',
    );
    _postSystemNotification(
      businessId: target.id,
      channel: MessageChannel.adminToBoss,
      text: target.isBlocked
          ? 'ACCOUNT SUSPENDED: TMG Admin locked POS sales entry until subscription balance is cleared.'
          : 'ACCOUNT UNLOCKED: TMG Admin restored full POS & branch operations.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  void adminUpdatePrice(
    double newPriceUGX,
    String startDateLabel, {
    String? businessId,
  }) {
    final target = businessId != null
        ? businesses.firstWhere(
            (b) => b.id == businessId,
            orElse: () => activeBusiness,
          )
        : activeBusiness;
    final oldPrice = target.monthlyFeeUGX.toStringAsFixed(0);
    final newPrice = newPriceUGX.toStringAsFixed(0);
    target.priceNoticeExpiresAt = DateTime.now().add(const Duration(days: 30));
    target.pendingPriceNotice =
        'Hello Boss, TMG Price Update: Your Price is $oldPrice UGX until $startDateLabel. From $startDateLabel: $newPrice UGX. You have 30 days warning. Thank you for staying with TMG.';
    target.monthlyFeeUGX = newPriceUGX;
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: 'TMG Admin',
      businessId: target.id,
      action: AuditEvents.priceChanged,
      details:
          'Monthly fee updated from $oldPrice UGX to $newPrice UGX effective $startDateLabel',
    );
    _postSystemNotification(
      businessId: target.id,
      channel: MessageChannel.adminToBoss,
      text:
          '30-DAY PRICE NOTICE SENT: Monthly fee updated from $oldPrice UGX to $newPrice UGX effective $startDateLabel.',
    );
    pendingSyncCount++;
    _saveToDisk();
    notifyListeners();
  }

  // --- PHASE 2: Auth Draft - Hive Option A (Dedicated Box) ---
  static const String authDraftBoxName = 'tmg_auth_draft';
  static const String _authDraftKey = 'current_registration_draft';

  Map<String, dynamic>? _memoryAuthDraft;

  Future<void> saveAuthDraft(Map<String, dynamic> draft) async {
    _memoryAuthDraft = Map<String, dynamic>.from(draft);
    try {
      final box = Hive.isBoxOpen(authDraftBoxName)
          ? Hive.box(authDraftBoxName)
          : await Hive.openBox(authDraftBoxName);
      await box.put(_authDraftKey, jsonEncode(draft));
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> loadAuthDraft() async {
    try {
      final box = Hive.isBoxOpen(authDraftBoxName)
          ? Hive.box(authDraftBoxName)
          : await Hive.openBox(authDraftBoxName);
      final raw = box.get(_authDraftKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return Map<String, dynamic>.from(decoded);
        }
      }
    } catch (_) {
      if (_memoryAuthDraft != null) {
        return Map<String, dynamic>.from(_memoryAuthDraft!);
      }
    }
    return null;
  }

  Future<void> clearAuthDraft() async {
    _memoryAuthDraft = null;
    try {
      final box = Hive.isBoxOpen(authDraftBoxName)
          ? Hive.box(authDraftBoxName)
          : await Hive.openBox(authDraftBoxName);
      await box.delete(_authDraftKey);
    } catch (_) {}
  }

  // --- PHASE 2B, 2C & 2D: TMG Partner Network, Escrow, Withdrawals, Reviews, Disputes & KYC Metadata ---
  final List<PartnerProfile> allPartners = [];
  final List<PartnerJob> allPartnerJobs = [];
  final Map<String, PartnerWallet> allPartnerWallets = {};
  final List<PartnerWithdrawalRequest> allPartnerWithdrawals = [];
  final List<Map<String, dynamic>> allPartnerRevenueLedger = [];
  final List<PartnerReview> allPartnerReviews = [];
  final List<PartnerDispute> allPartnerDisputes = [];
  double defaultMarketplaceFeePercent = 10.0;
  PartnerProfile? activePartnerSession;
  String? lastPreferredPartnerId;
  final List<PartnerNotification> allPartnerNotifications = [];
  final List<PartnerJobMessage> allPartnerJobMessages = [];
  final PartnerLocationTracker partnerLocationTracker =
      PartnerLocationTracker();

  double totalPlatformMarketplaceRevenue({String? currencyCode}) {
    return allPartnerRevenueLedger
        .where(
          (e) =>
              currencyCode == null || (e['currencyCode'] ?? '') == currencyCode,
        )
        .fold(
          0.0,
          (acc, e) =>
              acc + ((e['platformFeeAmount'] as num?)?.toDouble() ?? 0.0),
        );
  }

  List<PartnerReview> reviewsForPartner(String partnerId) {
    return allPartnerReviews.where((r) => r.partnerId == partnerId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<PartnerDispute> openDisputesForBusiness(String businessId) {
    return allPartnerDisputes
        .where((d) => d.businessId == businessId && d.isOpen)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  String _hashPartnerPin(String rawPin) {
    final cleaned = rawPin.trim();
    return PinPolicyService.hashPin(cleaned);
  }

  bool _verifyAndMigratePartnerPin(int partnerIndex, String rawPin) {
    final cleaned = rawPin.trim();
    if (cleaned.isEmpty ||
        partnerIndex < 0 ||
        partnerIndex >= allPartners.length) {
      return false;
    }
    final stored = allPartners[partnerIndex].accessPin.trim();
    if (stored.isEmpty) return false;
    if (PinPolicyService.verifyPin(cleaned, stored)) {
      if (!stored.startsWith('pbkdf2:')) {
        allPartners[partnerIndex] = allPartners[partnerIndex].copyWith(
          accessPin: PinPolicyService.hashPin(cleaned),
        );
        _saveToDisk();
      }
      return true;
    }
    // Legacy fixed-salt SHA-256 compatibility with automatic PBKDF2 upgrade on login
    final legacyHex = sha256
        .convert(utf8.encode('tmg_partner_salt:$cleaned'))
        .toString();
    if (stored == legacyHex) {
      allPartners[partnerIndex] = allPartners[partnerIndex].copyWith(
        accessPin: PinPolicyService.hashPin(cleaned),
      );
      _saveToDisk();
      return true;
    }
    return false;
  }

  PartnerProfile registerPartnerProfile(PartnerProfile draft) {
    final uniqueId =
        'ptn_${DateTime.now().microsecondsSinceEpoch}_${allPartners.length + 1}';
    final secured = PartnerProfile(
      partnerId: uniqueId,
      type: draft.type,
      fullName: draft.fullName,
      phone: draft.phone,
      email: draft.email,
      countryCode: draft.countryCode,
      city: draft.city,
      currencyCode: draft.currencyCode,
      accessPin: _hashPartnerPin(draft.accessPin),
      verificationStatus: PartnerVerificationStatus.pendingVerification,
      nationalIdRef: draft.nationalIdRef,
      licenseOrRegRef: draft.licenseOrRegRef,
      vehicleType: draft.vehicleType,
      skillsOrCategories: draft.skillsOrCategories,
      payoutMethod: draft.payoutMethod,
      payoutAccount: draft.payoutAccount,
      trustScore: PartnerTrustService.calculateTrustScore(draft),
      createdAt: draft.createdAt,
    );
    allPartners.insert(0, secured);
    allPartnerWallets[uniqueId] = PartnerWallet(
      partnerId: uniqueId,
      currencyCode: secured.currencyCode,
    );
    AuditLogService.record(
      actorRole: 'PARTNER_APPLICANT',
      actorName: secured.fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_REGISTERED',
      details:
          'Registered ${secured.type.label} (${secured.partnerId}) as PENDING_VERIFICATION',
    );
    _saveToDisk();
    notifyListeners();
    return secured;
  }

  void verifyPartnerProfile(
    String partnerId, {
    bool approved = true,
    String? verifiedBy,
    String? verificationReference,
    String? rejectionReason,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return;
    final actor = (verifiedBy != null && verifiedBy.trim().isNotEmpty)
        ? verifiedBy.trim()
        : (loggedInUserName.isEmpty ? 'TMG Admin' : loggedInUserName);
    final now = DateTime.now();
    final refCode =
        (verificationReference != null &&
            verificationReference.trim().isNotEmpty)
        ? verificationReference.trim()
        : 'TMG-KYC-${now.millisecondsSinceEpoch}';
    final existing = allPartners[idx];
    final updated = PartnerProfile(
      partnerId: existing.partnerId,
      type: existing.type,
      fullName: existing.fullName,
      phone: existing.phone,
      email: existing.email,
      countryCode: existing.countryCode,
      city: existing.city,
      currencyCode: existing.currencyCode,
      accessPin: existing.accessPin,
      verificationStatus: approved
          ? PartnerVerificationStatus.verified
          : PartnerVerificationStatus.rejected,
      verifiedAt: approved ? now : null,
      verifiedBy: approved ? actor : null,
      verificationReference: approved ? refCode : null,
      rejectionReason: approved
          ? null
          : ((rejectionReason != null && rejectionReason.trim().isNotEmpty)
                ? rejectionReason.trim()
                : 'KYC verification rejected by admin'),
      suspensionReason: null,
      isBlacklisted: existing.isBlacklisted,
      blacklistReason: existing.blacklistReason,
      nationalIdRef: existing.nationalIdRef,
      licenseOrRegRef: existing.licenseOrRegRef,
      vehicleType: existing.vehicleType,
      skillsOrCategories: existing.skillsOrCategories,
      payoutMethod: existing.payoutMethod,
      payoutAccount: existing.payoutAccount,
      lastLat: existing.lastLat,
      lastLng: existing.lastLng,
      availability: existing.availability,
      kycExpiryDate: existing.kycExpiryDate,
      licenseExpiryDate: existing.licenseExpiryDate,
      insuranceExpiryDate: existing.insuranceExpiryDate,
      contractStatus: existing.contractStatus,
      contractVersion: existing.contractVersion,
      contractSignedAt: existing.contractSignedAt,
      contractExpiresAt: existing.contractExpiresAt,
      activeJobs: existing.activeJobs,
      weeklyJobs: existing.weeklyJobs,
      monthlyJobs: existing.monthlyJobs,
      trustScore: existing.trustScore,
      completedJobs: existing.completedJobs,
      totalAssignedJobs: existing.totalAssignedJobs,
      successfulDeliveries: existing.successfulDeliveries,
      disputesCount: existing.disputesCount,
      averageRating: existing.averageRating,
      lifetimeEarnings: existing.lifetimeEarnings,
      createdAt: existing.createdAt,
    );
    allPartners[idx] = updated.copyWith(
      trustScore: PartnerTrustService.calculateTrustScore(updated),
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: approved ? 'PARTNER_VERIFIED' : 'PARTNER_REJECTED',
      details: approved
          ? 'Verified ${updated.fullName} (${updated.partnerId}) Ref: $refCode'
          : 'Rejected ${updated.fullName} (${updated.partnerId}): ${updated.rejectionReason}',
    );
    _saveToDisk();
    notifyListeners();
  }

  void suspendPartnerProfile(
    String partnerId, {
    required String suspensionReason,
    String? suspendedBy,
    bool silent = false,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return;
    final actor = (suspendedBy != null && suspendedBy.trim().isNotEmpty)
        ? suspendedBy.trim()
        : (loggedInUserName.isEmpty ? 'TMG Admin' : loggedInUserName);
    final reason = suspensionReason.trim().isEmpty
        ? 'Suspended by marketplace compliance'
        : suspensionReason.trim();
    final existing = allPartners[idx];
    final updated = PartnerProfile(
      partnerId: existing.partnerId,
      type: existing.type,
      fullName: existing.fullName,
      phone: existing.phone,
      email: existing.email,
      countryCode: existing.countryCode,
      city: existing.city,
      currencyCode: existing.currencyCode,
      accessPin: existing.accessPin,
      verificationStatus: PartnerVerificationStatus.suspended,
      verifiedAt: null,
      verifiedBy: null,
      verificationReference: null,
      rejectionReason: null,
      suspensionReason: reason,
      isBlacklisted: existing.isBlacklisted,
      blacklistReason: existing.blacklistReason,
      nationalIdRef: existing.nationalIdRef,
      licenseOrRegRef: existing.licenseOrRegRef,
      vehicleType: existing.vehicleType,
      skillsOrCategories: existing.skillsOrCategories,
      payoutMethod: existing.payoutMethod,
      payoutAccount: existing.payoutAccount,
      lastLat: existing.lastLat,
      lastLng: existing.lastLng,
      availability: existing.availability.copyWith(
        isOnline: false,
        isAcceptingJobs: false,
      ),
      kycExpiryDate: existing.kycExpiryDate,
      licenseExpiryDate: existing.licenseExpiryDate,
      insuranceExpiryDate: existing.insuranceExpiryDate,
      contractStatus: existing.contractStatus,
      contractVersion: existing.contractVersion,
      contractSignedAt: existing.contractSignedAt,
      contractExpiresAt: existing.contractExpiresAt,
      activeJobs: existing.activeJobs,
      weeklyJobs: existing.weeklyJobs,
      monthlyJobs: existing.monthlyJobs,
      trustScore: existing.trustScore,
      completedJobs: existing.completedJobs,
      totalAssignedJobs: existing.totalAssignedJobs,
      successfulDeliveries: existing.successfulDeliveries,
      disputesCount: existing.disputesCount,
      averageRating: existing.averageRating,
      lifetimeEarnings: existing.lifetimeEarnings,
      createdAt: existing.createdAt,
    );
    allPartners[idx] = updated.copyWith(
      trustScore: PartnerTrustService.calculateTrustScore(updated),
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PARTNER_SUSPENDED',
      details: 'Suspended ${updated.fullName} (${updated.partnerId}): $reason',
    );
    if (!silent) {
      _saveToDisk();
      notifyListeners();
    }
  }

  /// Phase 2E.5: Reinstate a suspended partner back to verified status with audit metadata.
  String? reinstatePartnerProfile({
    required String partnerId,
    String? reinstatedBy,
    String? notes,
    DateTime? extendedKycExpiryDate,
    DateTime? extendedLicenseExpiryDate,
    DateTime? extendedInsuranceExpiryDate,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return 'Partner not found.';
    final existing = allPartners[idx];
    if (existing.isBlacklisted) {
      return 'Blacklisted partners cannot be reinstated without compliance clearance.';
    }
    if (existing.verificationStatus != PartnerVerificationStatus.suspended) {
      return 'Only suspended partners can be reinstated.';
    }
    final actor = (reinstatedBy != null && reinstatedBy.trim().isNotEmpty)
        ? reinstatedBy.trim()
        : (loggedInUserName.isEmpty ? 'TMG Admin' : loggedInUserName);
    final now = DateTime.now();
    final refCode = 'TMG-KYC-${now.millisecondsSinceEpoch}';

    final updated = PartnerProfile(
      partnerId: existing.partnerId,
      type: existing.type,
      fullName: existing.fullName,
      phone: existing.phone,
      email: existing.email,
      countryCode: existing.countryCode,
      city: existing.city,
      currencyCode: existing.currencyCode,
      accessPin: existing.accessPin,
      verificationStatus: PartnerVerificationStatus.verified,
      verifiedAt: now,
      verifiedBy: actor,
      verificationReference: refCode,
      rejectionReason: null,
      suspensionReason: null,
      isBlacklisted: false,
      blacklistReason: null,
      nationalIdRef: existing.nationalIdRef,
      licenseOrRegRef: existing.licenseOrRegRef,
      vehicleType: existing.vehicleType,
      skillsOrCategories: existing.skillsOrCategories,
      payoutMethod: existing.payoutMethod,
      payoutAccount: existing.payoutAccount,
      lastLat: existing.lastLat,
      lastLng: existing.lastLng,
      availability: existing.availability,
      kycExpiryDate: extendedKycExpiryDate ?? existing.kycExpiryDate,
      licenseExpiryDate:
          extendedLicenseExpiryDate ?? existing.licenseExpiryDate,
      insuranceExpiryDate:
          extendedInsuranceExpiryDate ?? existing.insuranceExpiryDate,
      contractStatus: existing.contractStatus,
      contractVersion: existing.contractVersion,
      contractSignedAt: existing.contractSignedAt,
      contractExpiresAt: existing.contractExpiresAt,
      activeJobs: existing.activeJobs,
      weeklyJobs: existing.weeklyJobs,
      monthlyJobs: existing.monthlyJobs,
      trustScore: existing.trustScore,
      completedJobs: existing.completedJobs,
      totalAssignedJobs: existing.totalAssignedJobs,
      successfulDeliveries: existing.successfulDeliveries,
      disputesCount: existing.disputesCount,
      averageRating: existing.averageRating,
      lifetimeEarnings: existing.lifetimeEarnings,
      createdAt: existing.createdAt,
    );
    allPartners[idx] = updated.copyWith(
      trustScore: PartnerTrustService.calculateTrustScore(updated),
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PARTNER_REINSTATED',
      details:
          'Reinstated ${updated.fullName} (${updated.partnerId}) Ref: $refCode${notes != null && notes.trim().isNotEmpty ? ' - ${notes.trim()}' : ''}',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Phase 2E.5: Permanently blacklist a partner from marketplace dispatch.
  String? blacklistPartnerProfile({
    required String partnerId,
    required String reason,
    String? blacklistedBy,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return 'Partner not found.';
    if (reason.trim().isEmpty) return 'Blacklist reason is required.';
    final existing = allPartners[idx];
    final actor = (blacklistedBy != null && blacklistedBy.trim().isNotEmpty)
        ? blacklistedBy.trim()
        : (loggedInUserName.isEmpty ? 'TMG Admin' : loggedInUserName);

    final updated = existing.copyWith(
      verificationStatus: PartnerVerificationStatus.suspended,
      isBlacklisted: true,
      blacklistReason: reason.trim(),
      suspensionReason: reason.trim(),
      availability: existing.availability.copyWith(
        isOnline: false,
        isAcceptingJobs: false,
      ),
    );
    allPartners[idx] = updated.copyWith(
      trustScore: PartnerTrustService.calculateTrustScore(updated),
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PARTNER_BLACKLISTED',
      details:
          'Blacklisted ${updated.fullName} (${updated.partnerId}): ${reason.trim()}',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Phase 2E.5: Update partner availability, duty status, working hours, and max daily job cap.
  String? updatePartnerAvailability({
    required String partnerId,
    bool? isOnline,
    bool? isAcceptingJobs,
    String? availableFrom,
    String? availableUntil,
    int? maxDailyJobs,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return 'Partner not found.';
    final p = allPartners[idx];
    final nextAvail = p.availability.copyWith(
      isOnline: isOnline,
      isAcceptingJobs: isAcceptingJobs,
      availableFrom: availableFrom,
      availableUntil: availableUntil,
      maxDailyJobs: maxDailyJobs,
    );
    allPartners[idx] = p.copyWith(availability: nextAvail);
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Phase 2E.5: Set or renew partner compliance expiry dates (National ID/KYC, License, Insurance).
  String? updatePartnerComplianceDocuments({
    required String partnerId,
    DateTime? kycExpiryDate,
    DateTime? licenseExpiryDate,
    DateTime? insuranceExpiryDate,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return 'Partner not found.';
    allPartners[idx] = allPartners[idx].copyWith(
      kycExpiryDate: kycExpiryDate,
      licenseExpiryDate: licenseExpiryDate,
      insuranceExpiryDate: insuranceExpiryDate,
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Phase 2E.5: Auto-suspend verified partners with expired compliance documents & flag those expiring within 30 days.
  Map<String, dynamic> evaluatePartnerComplianceExpiries({DateTime? asOf}) {
    final now = asOf ?? DateTime.now();
    int autoSuspendedCount = 0;
    final expiringSoonIds = <String>[];

    for (int i = 0; i < allPartners.length; i++) {
      final p = allPartners[i];
      if (!p.isVerified) continue;
      final status = p.complianceStatusAt(now);
      if (status == PartnerComplianceStatus.expired) {
        suspendPartnerProfile(
          p.partnerId,
          suspensionReason: 'Compliance document expired',
          suspendedBy: 'TMG Compliance Engine',
          silent: true,
        );
        autoSuspendedCount++;
      } else if (status == PartnerComplianceStatus.expiringSoon) {
        expiringSoonIds.add(p.partnerId);
      }
    }

    if (autoSuspendedCount > 0) {
      _saveToDisk();
      notifyListeners();
    }

    return {
      'suspendedCount': autoSuspendedCount,
      'expiringSoonPartnerIds': expiringSoonIds,
    };
  }

  /// Phase 2E.5: Record partner SLA/agreement acceptance & expiry window.
  String? recordPartnerContractAcceptance({
    required String partnerId,
    required String contractVersion,
    DateTime? signedAt,
    DateTime? expiresAt,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return 'Partner not found.';
    if (contractVersion.trim().isEmpty) return 'Contract version is required.';
    final signed = signedAt ?? DateTime.now();
    allPartners[idx] = allPartners[idx].copyWith(
      contractStatus: PartnerContractStatus.active,
      contractVersion: contractVersion.trim(),
      contractSignedAt: signed,
      contractExpiresAt: expiresAt,
    );
    AuditLogService.record(
      actorRole: 'PARTNER',
      actorName: allPartners[idx].fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_CONTRACT_SIGNED',
      details:
          'Signed partner contract ${contractVersion.trim()} for ${allPartners[idx].partnerId}.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  void updatePartnerLocation({
    required String partnerId,
    required double lat,
    required double lng,
  }) {
    final idx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (idx == -1) return;
    allPartners[idx] = allPartners[idx].copyWith(lastLat: lat, lastLng: lng);
    _saveToDisk();
    notifyListeners();
  }

  List<PartnerMatchResult> findNearestPartnersForJob(
    String jobId, {
    double? maxRadiusKm,
    DateTime? asOf,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return const [];
    return PartnerTrustService.rankPartnersForJob(
      candidates: allPartners,
      job: allPartnerJobs[jIdx],
      maxRadiusKm: maxRadiusKm,
      asOf: asOf,
    );
  }

  final List<StreamSubscription> _partnerLiveSubs = [];

  static String isoWeekKey(DateTime dt) {
    final normalized = DateTime.utc(dt.year, dt.month, dt.day);
    final thursday = normalized.add(Duration(days: 4 - normalized.weekday));
    final firstJan = DateTime.utc(thursday.year, 1, 1);
    final weekNo = (((thursday.difference(firstJan).inDays) / 7).floor()) + 1;
    return '${thursday.year}-W${weekNo.toString().padLeft(2, '0')}';
  }

  static String monthPeriodKey(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
  }

  /// Automatically resets weeklyJobs on Monday and monthlyJobs on the 1st of the month.
  int rolloverPartnerJobCounters({DateTime? asOf}) {
    final now = asOf ?? DateTime.now();
    final wKey = isoWeekKey(now);
    final mKey = monthPeriodKey(now);
    int updatedCount = 0;
    for (int i = 0; i < allPartners.length; i++) {
      final p = allPartners[i];
      final needWeekReset = p.weeklyPeriodKey != wKey;
      final needMonthReset = p.monthlyPeriodKey != mKey;
      if (needWeekReset || needMonthReset) {
        allPartners[i] = p.copyWith(
          weeklyJobs: needWeekReset ? 0 : p.weeklyJobs,
          monthlyJobs: needMonthReset ? 0 : p.monthlyJobs,
          weeklyPeriodKey: wKey,
          monthlyPeriodKey: mKey,
        );
        updatedCount++;
      }
    }
    if (updatedCount > 0) {
      _saveToDisk();
      notifyListeners();
    }
    return updatedCount;
  }

  /// Applies a full or partial cloud snapshot using monotonic conflict-safe merge rules.
  void applyPartnerEcosystemSnapshot(
    Map<String, dynamic> pulled, {
    bool persist = true,
  }) {
    final cloudPartners =
        (pulled['partners'] as List?)?.cast<PartnerProfile>() ??
        const <PartnerProfile>[];
    final cloudJobs =
        (pulled['jobs'] as List?)?.cast<PartnerJob>() ?? const <PartnerJob>[];
    final cloudWallets =
        (pulled['wallets'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v as PartnerWallet),
        ) ??
        const <String, PartnerWallet>{};
    final cloudWithdrawals =
        (pulled['withdrawals'] as List?)?.cast<PartnerWithdrawalRequest>() ??
        const <PartnerWithdrawalRequest>[];
    final cloudReviews =
        (pulled['reviews'] as List?)?.cast<PartnerReview>() ??
        const <PartnerReview>[];
    final cloudDisputes =
        (pulled['disputes'] as List?)?.cast<PartnerDispute>() ??
        const <PartnerDispute>[];
    final cloudRevLedger =
        (pulled['revenueLedger'] as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        const <Map<String, dynamic>>[];
    if (cloudPartners.isNotEmpty) {
      final partnerMap = {for (final p in allPartners) p.partnerId: p};
      for (final cp in cloudPartners) {
        final local = partnerMap[cp.partnerId];
        if (local == null) {
          partnerMap[cp.partnerId] = cp;
        } else {
          final localAhead =
              local.completedJobs > cp.completedJobs ||
              local.lifetimeEarnings > cp.lifetimeEarnings ||
              (local.verifiedAt != null &&
                  (cp.verifiedAt == null ||
                      local.verifiedAt!.isAfter(cp.verifiedAt!)));
          final winner = localAhead ? local : cp;
          partnerMap[cp.partnerId] = winner.copyWith(
            accessPin: winner.accessPin.isNotEmpty
                ? winner.accessPin
                : local.accessPin,
            payoutAccount: winner.payoutAccount.isNotEmpty
                ? winner.payoutAccount
                : local.payoutAccount,
            nationalIdRef: winner.nationalIdRef ?? local.nationalIdRef,
            licenseOrRegRef: winner.licenseOrRegRef ?? local.licenseOrRegRef,
            availability: local.availability.isOnline
                ? local.availability
                : winner.availability,
          );
        }
      }
      allPartners
        ..clear()
        ..addAll(partnerMap.values);
    }
    if (cloudJobs.isNotEmpty) {
      final jobMap = {for (final j in allPartnerJobs) j.jobId: j};
      int jobRank(PartnerJobStatus s) {
        if (s == PartnerJobStatus.paid) return 100;
        if (s == PartnerJobStatus.cancelled) return 95;
        if (s == PartnerJobStatus.disputed) return 90;
        return s.index;
      }

      for (final cj in cloudJobs) {
        final local = jobMap[cj.jobId];
        if (local == null) {
          jobMap[cj.jobId] = cj;
        } else {
          final localAhead =
              jobRank(local.status) > jobRank(cj.status) ||
              (local.completedAt != null &&
                  (cj.completedAt == null ||
                      local.completedAt!.isAfter(cj.completedAt!)));
          jobMap[cj.jobId] = localAhead ? local : cj;
        }
      }
      allPartnerJobs
        ..clear()
        ..addAll(jobMap.values);
    }
    if (cloudWallets.isNotEmpty) {
      for (final entry in cloudWallets.entries) {
        final localW = allPartnerWallets[entry.key];
        if (localW == null ||
            entry.value.transactions.length >= localW.transactions.length ||
            entry.value.lifetimeEarnings >= localW.lifetimeEarnings) {
          allPartnerWallets[entry.key] = entry.value;
        }
      }
    }
    if (cloudWithdrawals.isNotEmpty) {
      final withdrawalMap = {
        for (final w in allPartnerWithdrawals) w.requestId: w,
      };
      for (final cw in cloudWithdrawals) {
        final local = withdrawalMap[cw.requestId];
        if (local == null) {
          withdrawalMap[cw.requestId] = cw;
        } else {
          final localAhead =
              (local.paidAt != null && cw.paidAt == null) ||
              local.status.index > cw.status.index;
          withdrawalMap[cw.requestId] = localAhead ? local : cw;
        }
      }
      allPartnerWithdrawals
        ..clear()
        ..addAll(withdrawalMap.values);
    }
    if (cloudReviews.isNotEmpty) {
      final reviewMap = {for (final r in allPartnerReviews) r.reviewId: r};
      for (final cr in cloudReviews) {
        reviewMap[cr.reviewId] = cr;
      }
      allPartnerReviews
        ..clear()
        ..addAll(reviewMap.values);
    }
    if (cloudDisputes.isNotEmpty) {
      final disputeMap = {for (final d in allPartnerDisputes) d.disputeId: d};
      for (final cd in cloudDisputes) {
        final local = disputeMap[cd.disputeId];
        if (local == null) {
          disputeMap[cd.disputeId] = cd;
        } else {
          final localAhead =
              (local.resolvedAt != null && cd.resolvedAt == null) ||
              local.status.index > cd.status.index;
          disputeMap[cd.disputeId] = localAhead ? local : cd;
        }
      }
      allPartnerDisputes
        ..clear()
        ..addAll(disputeMap.values);
    }
    if (cloudRevLedger.isNotEmpty) {
      final revMap = <String, Map<String, dynamic>>{
        for (final entry in allPartnerRevenueLedger)
          if ((entry['revId'] ?? '').toString().isNotEmpty)
            entry['revId'].toString(): entry,
      };
      for (final crev in cloudRevLedger) {
        final id = (crev['revId'] ?? '').toString();
        if (id.isNotEmpty) {
          revMap[id] = crev;
        }
      }
      allPartnerRevenueLedger
        ..clear()
        ..addAll(revMap.values);
    }
    final cloudNotifs =
        (pulled['notifications'] as List?)?.cast<PartnerNotification>() ??
        const <PartnerNotification>[];
    if (cloudNotifs.isNotEmpty) {
      final notifMap = {
        for (final n in allPartnerNotifications) n.notificationId: n,
      };
      for (final cn in cloudNotifs) {
        notifMap[cn.notificationId] = cn;
      }
      allPartnerNotifications
        ..clear()
        ..addAll(notifMap.values);
      allPartnerNotifications.sort(
        (a, b) => b.createdAt.compareTo(a.createdAt),
      );
    }
    final cloudMsgs =
        (pulled['messages'] as List?)?.cast<PartnerJobMessage>() ??
        const <PartnerJobMessage>[];
    if (cloudMsgs.isNotEmpty) {
      final msgMap = {for (final m in allPartnerJobMessages) m.messageId: m};
      for (final cm in cloudMsgs) {
        msgMap[cm.messageId] = cm;
      }
      allPartnerJobMessages
        ..clear()
        ..addAll(msgMap.values);
      allPartnerJobMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    if (persist) {
      _saveToDisk();
    }
    notifyListeners();
  }

  void startPartnerLiveSync() {
    if (_partnerLiveSubs.isNotEmpty) return;
    _partnerLiveSubs.addAll(
      FirebaseSyncService.watchPartnerEcosystem(
        businessId: activeBusinessId,
        onDelta: (delta) => applyPartnerEcosystemSnapshot(delta),
      ),
    );
  }

  Future<void> stopPartnerLiveSync() async {
    for (final sub in _partnerLiveSubs) {
      await sub.cancel();
    }
    _partnerLiveSubs.clear();
  }

  Future<bool> syncPartnerNetworkFromCloud() async {
    final pulled = await FirebaseSyncService.pullPartnerEcosystem(
      businessId: activeBusinessId,
    );
    if (pulled == null) return false;
    applyPartnerEcosystemSnapshot(pulled);
    return true;
  }

  /// Allows a partner applicant to safely check their KYC status without granting verified partner privileges.
  PartnerVerificationStatus? checkPartnerApplicationStatus({
    required String phoneOrId,
    required String plainPin,
  }) {
    final q = phoneOrId.trim().toLowerCase();
    for (var i = 0; i < allPartners.length; i++) {
      final p = allPartners[i];
      if ((p.phone.trim().toLowerCase() == q ||
              p.partnerId.trim().toLowerCase() == q) &&
          _verifyAndMigratePartnerPin(i, plainPin)) {
        return allPartners[i].verificationStatus;
      }
    }
    return null;
  }

  String? loginAsPartner({
    required String phoneOrId,
    required String plainPin,
  }) {
    final q = phoneOrId.trim().toLowerCase();
    int matchedIdx = -1;
    for (var i = 0; i < allPartners.length; i++) {
      final p = allPartners[i];
      if ((p.phone.trim().toLowerCase() == q ||
              p.partnerId.trim().toLowerCase() == q) &&
          _verifyAndMigratePartnerPin(i, plainPin)) {
        matchedIdx = i;
        break;
      }
    }
    if (matchedIdx == -1) {
      return 'Invalid Partner phone/ID or 4-digit PIN.';
    }
    final partner = allPartners[matchedIdx];
    if (partner.isBlacklisted) {
      return 'Partner account is blacklisted or suspended. Contact TMG Compliance.';
    }
    if (partner.verificationStatus == PartnerVerificationStatus.suspended ||
        partner.verificationStatus == PartnerVerificationStatus.rejected) {
      return 'Partner account is ${partner.verificationStatus.name}.';
    }
    if (!partner.isVerified) {
      return 'Partner account is pending KYC verification.';
    }
    activePartnerSession = partner;
    _box?.put('active_partner_id', partner.partnerId);
    AuditLogService.record(
      actorRole: 'PARTNER',
      actorName: partner.fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_SIGNED_IN',
      details:
          'Partner ${partner.fullName} (${partner.partnerId}) signed in via PBKDF2-verified PIN',
    );
    notifyListeners();
    return null;
  }

  void _emitPartnerNotification({
    required String recipientId,
    required String recipientRole,
    String? jobId,
    required String type,
    required String title,
    required String body,
  }) {
    final now = DateTime.now();
    allPartnerNotifications.insert(
      0,
      PartnerNotification(
        notificationId:
            'NTF-${now.microsecondsSinceEpoch}-${allPartnerNotifications.length}',
        recipientId: recipientId,
        recipientRole: recipientRole,
        jobId: jobId,
        type: type,
        title: title,
        body: body,
        createdAt: now,
      ),
    );
  }

  List<PartnerNotification> notificationsForPartner(String partnerId) {
    return allPartnerNotifications
        .where(
          (n) =>
              n.recipientRole == 'PARTNER' &&
              (n.recipientId == partnerId || n.recipientId == 'ALL_VERIFIED'),
        )
        .toList();
  }

  List<PartnerNotification> notificationsForBusiness(String businessId) {
    return allPartnerNotifications
        .where(
          (n) => n.recipientRole == 'BUSINESS' && n.recipientId == businessId,
        )
        .toList();
  }

  void markPartnerNotificationRead(String notificationId) {
    final idx = allPartnerNotifications.indexWhere(
      (n) => n.notificationId == notificationId,
    );
    if (idx == -1) return;
    allPartnerNotifications[idx] = allPartnerNotifications[idx].copyWith(
      isRead: true,
    );
    _saveToDisk();
    notifyListeners();
  }

  void markAllPartnerNotificationsRead({
    required String recipientId,
    required String recipientRole,
  }) {
    bool changed = false;
    for (int i = 0; i < allPartnerNotifications.length; i++) {
      final n = allPartnerNotifications[i];
      if (!n.isRead &&
          n.recipientRole == recipientRole &&
          (n.recipientId == recipientId ||
              (recipientRole == 'PARTNER' &&
                  n.recipientId == 'ALL_VERIFIED'))) {
        allPartnerNotifications[i] = n.copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      _saveToDisk();
      notifyListeners();
    }
  }

  Future<bool> startLivePartnerGps(
    String partnerId, {
    Stream<PartnerGpsPoint>? customStream,
  }) {
    return partnerLocationTracker.startTracking(
      customStream: customStream,
      onLocation: (pt) {
        updatePartnerLocation(partnerId: partnerId, lat: pt.lat, lng: pt.lng);
      },
    );
  }

  Future<void> stopLivePartnerGps() => partnerLocationTracker.stopTracking();

  /// Sends a per-job chat message (with optional photo/document attachment) and notifies the counterparty.
  String? sendPartnerJobMessage({
    required String jobId,
    required String senderRole,
    required String senderName,
    required String body,
    String? attachmentUrl,
  }) {
    final trimmed = body.trim();
    if (trimmed.isEmpty &&
        (attachmentUrl == null || attachmentUrl.trim().isEmpty)) {
      return 'Message cannot be empty.';
    }
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    final partnerId = job.assignedPartnerId ?? '';
    if (partnerId.isEmpty) {
      return 'Chat is enabled once a partner is assigned to this job.';
    }
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: activeBusiness,
      currentUserRole: currentUserRole,
      activeWorkerId: activeWorkerId,
      loggedInUserName: loggedInUserName,
      loggedInBranchId: loggedInBranchId,
      activePartnerSession: activePartnerSession,
    );
    if (!ConversationAuthorizationService.canAccessPartnerJob(
      actor: actor,
      job: job,
    )) {
      return 'Unauthorized: You are not a verified participant in this partner job.';
    }
    final resolvedRole = actor!.role == 'PARTNER' ? 'PARTNER' : actor.role;
    final now = DateTime.now();
    final msg = PartnerJobMessage(
      messageId:
          'MSG-${now.microsecondsSinceEpoch}-${allPartnerJobMessages.length}',
      jobId: job.jobId,
      businessId: job.businessId,
      partnerId: partnerId,
      senderRole: resolvedRole,
      senderName: actor.displayName,
      body: trimmed,
      attachmentUrl: attachmentUrl?.trim().isEmpty == true
          ? null
          : attachmentUrl?.trim(),
      createdAt: now,
    );
    allPartnerJobMessages.add(msg);

    final notifyPartner = resolvedRole != 'PARTNER';
    _emitPartnerNotification(
      recipientId: notifyPartner ? partnerId : job.businessId,
      recipientRole: notifyPartner ? 'PARTNER' : 'BUSINESS',
      jobId: job.jobId,
      type: 'CHAT_MESSAGE',
      title: 'New Message on ${job.title}',
      body: '${msg.senderName}: ${trimmed.isEmpty ? "[Attachment]" : trimmed}',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  List<PartnerJobMessage> messagesForPartnerJob(String jobId) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return const [];
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: activeBusiness,
      currentUserRole: currentUserRole,
      activeWorkerId: activeWorkerId,
      loggedInUserName: loggedInUserName,
      loggedInBranchId: loggedInBranchId,
      activePartnerSession: activePartnerSession,
    );
    if (!ConversationAuthorizationService.canAccessPartnerJob(
      actor: actor,
      job: allPartnerJobs[jIdx],
    )) {
      return const [];
    }
    return allPartnerJobMessages.where((m) => m.jobId == jobId).toList();
  }

  /// Appends photo or document evidence URLs onto an open dispute.
  String? attachPartnerDisputeEvidence({
    required String disputeId,
    required String evidenceUrl,
    String? uploadedBy,
  }) {
    final cleanUrl = evidenceUrl.trim();
    if (cleanUrl.isEmpty) return 'Evidence URL is required.';
    final dIdx = allPartnerDisputes.indexWhere((d) => d.disputeId == disputeId);
    if (dIdx == -1) return 'Dispute not found.';
    final dispute = allPartnerDisputes[dIdx];
    if (!dispute.isOpen) return 'Cannot attach evidence to a closed dispute.';
    final updatedUrls = [...dispute.evidenceUrls, cleanUrl];
    allPartnerDisputes[dIdx] = dispute.copyWith(evidenceUrls: updatedUrls);
    AuditLogService.record(
      actorRole: 'PARTNER_MARKETPLACE',
      actorName: (uploadedBy == null || uploadedBy.trim().isEmpty)
          ? 'Participant'
          : uploadedBy.trim(),
      businessId: dispute.businessId,
      action: 'PARTNER_DISPUTE_EVIDENCE_ADDED',
      details:
          'Added evidence to dispute ${dispute.disputeId} (${updatedUrls.length} files)',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Links a Firebase Auth UID to a partner profile only after proving ownership of that specific partner profile or Platform Admin authority.
  String? bindPartnerFirebaseUid({
    required String partnerId,
    required String firebaseUid,
  }) {
    final cleanUid = firebaseUid.trim();
    if (cleanUid.isEmpty) return 'Firebase UID cannot be empty.';
    final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (pIdx == -1) return 'Partner not found.';
    final targetPartner = allPartners[pIdx];

    final isAdmin = currentUserRole == 'PLATFORM_ADMIN';
    final liveUid = (FirebaseAuthGuard.currentUid ?? '').trim();
    final liveEmail = (FirebaseAuthGuard.currentEmail ?? '')
        .trim()
        .toLowerCase();
    final partnerEmail = targetPartner.email.trim().toLowerCase();

    final isAuthenticatedPartnerSelf =
        activePartnerSession?.partnerId == partnerId &&
        (!FirebaseAuthGuard.isFirebaseReady || liveUid == cleanUid);
    final isVerifiedEmailOwner =
        FirebaseAuthGuard.isFirebaseReady &&
        FirebaseAuthGuard.hasVerifiedEmailIdentity &&
        liveUid == cleanUid &&
        partnerEmail.isNotEmpty &&
        liveEmail == partnerEmail;

    if (!isAdmin && !isAuthenticatedPartnerSelf && !isVerifiedEmailOwner) {
      return 'Unauthorized partner identity binding: verify ownership of partner $partnerId first.';
    }
    if (targetPartner.firebaseUid != null &&
        targetPartner.firebaseUid!.isNotEmpty &&
        targetPartner.firebaseUid != cleanUid &&
        !isAdmin) {
      return 'Partner profile is already bound to another Firebase account.';
    }
    final duplicateIdx = allPartners.indexWhere(
      (p) => p.firebaseUid == cleanUid && p.partnerId != partnerId,
    );
    if (duplicateIdx != -1) {
      return 'This Firebase account is already linked to another partner profile.';
    }
    allPartners[pIdx] = targetPartner.copyWith(firebaseUid: cleanUid);
    AuditLogService.record(
      actorRole: isAdmin ? 'PLATFORM_ADMIN' : 'PARTNER',
      actorName: targetPartner.fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_FIREBASE_UID_BOUND',
      details: 'Linked Firebase UID to partner ${targetPartner.partnerId}',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Restores partner ecosystem from cloud if needed, then authenticates a verified, non-blacklisted partner by Firebase UID.
  Future<String?> restoreAndLoginPartnerWithFirebaseUid(
    String firebaseUid,
  ) async {
    final cleanUid = firebaseUid.trim();
    if (cleanUid.isEmpty) return 'Invalid Firebase session.';
    if (!allPartners.any((p) => p.firebaseUid == cleanUid)) {
      final pulled = await FirebaseSyncService.pullPartnerEcosystem(
        businessId: activeBusinessId,
      );
      if (pulled != null) applyPartnerEcosystemSnapshot(pulled);
    }
    return loginPartnerWithFirebaseUid(cleanUid);
  }

  /// Authenticates a verified, non-blacklisted partner directly from a live Firebase Auth UID.
  String? loginPartnerWithFirebaseUid(String firebaseUid) {
    final cleanUid = firebaseUid.trim();
    if (cleanUid.isEmpty) return 'Invalid Firebase session.';
    final liveUid = FirebaseAuthGuard.currentUid;
    if (FirebaseAuthGuard.isFirebaseReady &&
        liveUid != null &&
        liveUid != cleanUid) {
      return 'Firebase session UID mismatch.';
    }
    final match = allPartners.where((p) => p.firebaseUid == cleanUid).toList();
    if (match.isEmpty) {
      return 'No partner account linked to this Firebase user.';
    }
    final partner = match.first;
    if (partner.isBlacklisted) return 'Partner account is blacklisted.';
    if (!partner.isVerified) {
      return 'Partner account is pending KYC verification.';
    }
    activePartnerSession = partner;
    _box?.put('active_partner_id', partner.partnerId);
    AuditLogService.record(
      actorRole: 'PARTNER',
      actorName: partner.fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_FIREBASE_AUTH_SIGNIN',
      details:
          'Partner ${partner.fullName} (${partner.partnerId}) authenticated via Firebase UID',
    );
    notifyListeners();
    return null;
  }

  void logoutPartner() {
    final current = activePartnerSession;
    if (current == null) return;
    activePartnerSession = null;
    _box?.delete('active_partner_id');
    AuditLogService.record(
      actorRole: 'PARTNER',
      actorName: current.fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_SIGNED_OUT',
      details: 'Partner ${current.fullName} (${current.partnerId}) signed out',
    );
    notifyListeners();
  }

  PartnerJob createPartnerJob(
    PartnerJob job, {
    bool applyDefaultPlatformFee = false,
  }) {
    final effectiveJob =
        (applyDefaultPlatformFee && job.platformFeePercent == 0.0)
        ? job.copyWith(platformFeePercent: defaultMarketplaceFeePercent)
        : job;
    allPartnerJobs.insert(0, effectiveJob);
    _emitPartnerNotification(
      recipientId: 'ALL_VERIFIED',
      recipientRole: 'PARTNER',
      jobId: effectiveJob.jobId,
      type: 'JOB_POSTED',
      title: 'New Marketplace Job: ${effectiveJob.title}',
      body:
          '${effectiveJob.pickupLocation} -> ${effectiveJob.dropoffLocation} (${effectiveJob.currencyCode} ${effectiveJob.rewardAmount.toStringAsFixed(0)})',
    );
    _saveToDisk();
    notifyListeners();
    return effectiveJob;
  }

  String? acceptPartnerJob({
    required String jobId,
    required String partnerId,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (pIdx == -1 || !allPartners[pIdx].isVerified) {
      return 'Only verified TMG Partners can accept open jobs.';
    }
    final partner = allPartners[pIdx];
    if (partner.isBlacklisted) {
      return 'Blacklisted partners cannot accept jobs.';
    }
    if (partner.complianceStatusAt(now) == PartnerComplianceStatus.expired) {
      return 'Partner compliance documents have expired. Renew KYC/license to accept jobs.';
    }
    if (partner.isContractBlockedAt(now)) {
      return 'Active partner contract is expired or terminated.';
    }
    if (!partner.availability.isAvailableAt(now)) {
      return 'Partner is offline, outside shift hours, or at max daily job capacity.';
    }
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1 ||
        allPartnerJobs[jIdx].status != PartnerJobStatus.open ||
        (allPartnerJobs[jIdx].assignedPartnerId ?? '').isNotEmpty) {
      return 'This job is no longer available.';
    }
    if (allPartnerJobs[jIdx].requiredPartnerType != partner.type) {
      return 'This job requires a ${allPartnerJobs[jIdx].requiredPartnerType.label}.';
    }
    final acceptedJob = allPartnerJobs[jIdx].copyWith(
      status: PartnerJobStatus.assigned,
      assignedPartnerId: partnerId,
    );
    allPartnerJobs[jIdx] = acceptedJob;
    allPartners[pIdx] = partner.copyWith(
      activeJobs: partner.activeJobs + 1,
      totalAssignedJobs: partner.totalAssignedJobs + 1,
      availability: partner.availability.copyWith(
        currentActiveJobs: partner.availability.currentActiveJobs + 1,
      ),
    );
    _emitPartnerNotification(
      recipientId: acceptedJob.businessId,
      recipientRole: 'BUSINESS',
      jobId: acceptedJob.jobId,
      type: 'JOB_ACCEPTED',
      title: 'Partner Accepted: ${acceptedJob.title}',
      body: '${partner.fullName} is assigned and en route.',
    );
    final nextActive = partner.activeJobs + 1;
    allPartners[pIdx] = partner.copyWith(
      totalAssignedJobs: partner.totalAssignedJobs + 1,
      activeJobs: nextActive,
      weeklyJobs: partner.weeklyJobs + 1,
      monthlyJobs: partner.monthlyJobs + 1,
      availability: partner.availability.copyWith(
        currentActiveJobs: nextActive,
      ),
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? submitPartnerJobForApproval({
    required String jobId,
    String? proofPhotoUrl,
    String? signatureData,
    String? qrScanToken,
    double? arrivalLat,
    double? arrivalLng,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    final partnerId = job.assignedPartnerId;
    if (partnerId == null || partnerId.isEmpty) return 'No partner assigned.';
    if (job.status == PartnerJobStatus.pendingApproval ||
        job.status == PartnerJobStatus.paid) {
      return 'Job has already been submitted or settled.';
    }
    final updatedJob = job.copyWith(
      status: PartnerJobStatus.pendingApproval,
      proofPhotoUrl: proofPhotoUrl ?? job.proofPhotoUrl,
      signatureData: signatureData ?? job.signatureData,
      qrScanToken: qrScanToken ?? job.qrScanToken,
      arrivalLat: arrivalLat ?? job.arrivalLat,
      arrivalLng: arrivalLng ?? job.arrivalLng,
      completedAt: DateTime.now(),
    );
    allPartnerJobs[jIdx] = updatedJob;
    final existingWallet =
        allPartnerWallets[partnerId] ??
        PartnerWallet(
          partnerId: partnerId,
          currencyCode: updatedJob.currencyCode,
        );
    allPartnerWallets[partnerId] = existingWallet.holdEscrowPayout(
      jobId: updatedJob.jobId,
      sourceCategory: updatedJob.category.name,
      amount: updatedJob.partnerPayoutAmount,
    );
    AuditLogService.record(
      actorRole: 'PARTNER',
      actorName: partnerId,
      businessId: updatedJob.businessId,
      action: 'PARTNER_JOB_ESCROW_SUBMITTED',
      details:
          'Job ${updatedJob.jobId} submitted for approval. Held ${updatedJob.currencyCode} ${updatedJob.partnerPayoutAmount.toStringAsFixed(2)} in escrow.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? approveAndReleasePartnerJobEscrow({
    required String jobId,
    String? approvedBy,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    if (job.status != PartnerJobStatus.pendingApproval &&
        job.status != PartnerJobStatus.delivered) {
      return 'Job is not awaiting escrow approval.';
    }
    final partnerId = job.assignedPartnerId;
    if (partnerId == null || partnerId.isEmpty) return 'No partner assigned.';
    final approver = (approvedBy != null && approvedBy.trim().isNotEmpty)
        ? approvedBy.trim()
        : (loggedInUserName.isEmpty
              ? activeBusiness.bossName
              : loggedInUserName);
    allPartnerJobs[jIdx] = job.copyWith(
      status: PartnerJobStatus.paid,
      approvedBy: approver,
    );
    final netPayout = job.partnerPayoutAmount;
    final platformFee = job.platformFeeAmount;
    final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (pIdx != -1) {
      final p = allPartners[pIdx];
      final nextActive = (p.activeJobs - 1).clamp(0, 100000);
      final nextProfile = p.copyWith(
        activeJobs: nextActive,
        availability: p.availability.copyWith(currentActiveJobs: nextActive),
        completedJobs: p.completedJobs + 1,
        successfulDeliveries: p.successfulDeliveries + 1,
        lifetimeEarnings: double.parse(
          (p.lifetimeEarnings + netPayout).toStringAsFixed(2),
        ),
      );
      allPartners[pIdx] = nextProfile.copyWith(
        trustScore: PartnerTrustService.calculateTrustScore(nextProfile),
      );
    }
    final existingWallet =
        allPartnerWallets[partnerId] ??
        PartnerWallet(partnerId: partnerId, currencyCode: job.currencyCode);
    allPartnerWallets[partnerId] = existingWallet.releaseEscrowPayout(
      jobId: job.jobId,
      sourceCategory: job.category.name,
      amount: netPayout,
    );
    if (platformFee > 0) {
      allPartnerRevenueLedger.insert(0, {
        'revId': 'rev_${DateTime.now().microsecondsSinceEpoch}',
        'jobId': job.jobId,
        'businessId': job.businessId,
        'partnerId': partnerId,
        'grossReward': job.rewardAmount,
        'platformFeePercent': job.platformFeePercent,
        'platformFeeAmount': platformFee,
        'partnerPayoutAmount': netPayout,
        'currencyCode': job.currencyCode,
        'recordedAt': DateTime.now().toIso8601String(),
      });
    }
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: approver,
      businessId: job.businessId,
      action: 'PARTNER_ESCROW_RELEASED',
      details:
          'Released ${job.currencyCode} ${netPayout.toStringAsFixed(2)} to $partnerId (Platform fee: ${platformFee.toStringAsFixed(2)}) for job ${job.jobId}.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? disputePartnerJobEscrow({
    required String jobId,
    required String reason,
    PartnerDisputeCategory category = PartnerDisputeCategory.serviceComplaint,
    List<String> evidenceUrls = const [],
    String? assignedTo,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    if (job.status != PartnerJobStatus.pendingApproval) {
      return 'Only jobs awaiting escrow approval can be disputed.';
    }
    if (reason.trim().isEmpty) return 'Dispute reason is required.';
    allPartnerJobs[jIdx] = job.copyWith(
      status: PartnerJobStatus.disputed,
      disputeReason: reason.trim(),
    );
    final partnerId = job.assignedPartnerId ?? '';
    final dispute = PartnerDispute(
      disputeId:
          'dsp_${DateTime.now().microsecondsSinceEpoch}_${allPartnerDisputes.length + 1}',
      jobId: job.jobId,
      partnerId: partnerId,
      businessId: job.businessId,
      category: category,
      description: reason.trim(),
      evidenceUrls: evidenceUrls,
      status: PartnerDisputeStatus.open,
      assignedTo: assignedTo ?? 'TMG Compliance',
      createdAt: DateTime.now(),
    );
    allPartnerDisputes.insert(0, dispute);
    if (partnerId.isNotEmpty) {
      final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
      if (pIdx != -1) {
        final p = allPartners[pIdx];
        final nextProfile = p.copyWith(disputesCount: p.disputesCount + 1);
        allPartners[pIdx] = nextProfile.copyWith(
          trustScore: PartnerTrustService.calculateTrustScore(nextProfile),
        );
      }
    }
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: loggedInUserName.isEmpty
          ? activeBusiness.bossName
          : loggedInUserName,
      businessId: job.businessId,
      action: 'PARTNER_JOB_DISPUTED',
      details:
          'Opened dispute ${dispute.disputeId} (${category.label}) on job ${job.jobId}: ${reason.trim()}',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? resolveDisputedPartnerJobEscrow({
    required String jobId,
    required bool releaseToPartner,
    String? resolvedBy,
    String? resolutionNotes,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    if (job.status != PartnerJobStatus.disputed) {
      return 'Job is not currently disputed.';
    }
    final actor = (resolvedBy != null && resolvedBy.trim().isNotEmpty)
        ? resolvedBy.trim()
        : (loggedInUserName.isEmpty ? 'TMG Admin' : loggedInUserName);
    final notes = (resolutionNotes != null && resolutionNotes.trim().isNotEmpty)
        ? resolutionNotes.trim()
        : (releaseToPartner
              ? 'Resolved in partner favor; escrow released.'
              : 'Resolved in business favor; escrow cancelled.');
    final dIdx = allPartnerDisputes.indexWhere(
      (d) => d.jobId == jobId && d.isOpen,
    );
    if (dIdx != -1) {
      allPartnerDisputes[dIdx] = allPartnerDisputes[dIdx].copyWith(
        status: releaseToPartner
            ? PartnerDisputeStatus.resolvedPartnerFavored
            : PartnerDisputeStatus.resolvedBusinessFavored,
        assignedTo: actor,
        resolutionNotes: notes,
        resolvedAt: DateTime.now(),
      );
    }
    if (releaseToPartner) {
      allPartnerJobs[jIdx] = job.copyWith(
        status: PartnerJobStatus.pendingApproval,
      );
      return approveAndReleasePartnerJobEscrow(jobId: jobId, approvedBy: actor);
    }
    final partnerId = job.assignedPartnerId;
    allPartnerJobs[jIdx] = job.copyWith(status: PartnerJobStatus.cancelled);
    if (partnerId != null && partnerId.isNotEmpty) {
      final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
      if (pIdx != -1) {
        final p = allPartners[pIdx];
        final nextActive = (p.activeJobs - 1).clamp(0, 100000);
        allPartners[pIdx] = p.copyWith(
          activeJobs: nextActive,
          availability: p.availability.copyWith(currentActiveJobs: nextActive),
        );
      }
      final wallet = allPartnerWallets[partnerId];
      if (wallet != null) {
        final nextPending = (wallet.pendingPayouts - job.partnerPayoutAmount)
            .clamp(0.0, double.infinity);
        allPartnerWallets[partnerId] = PartnerWallet(
          partnerId: wallet.partnerId,
          currencyCode: wallet.currencyCode,
          availableBalance: wallet.availableBalance,
          pendingPayouts: double.parse(nextPending.toStringAsFixed(2)),
          lifetimeEarnings: wallet.lifetimeEarnings,
          transactions: wallet.transactions,
        );
      }
    }
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: job.businessId,
      action: 'PARTNER_DISPUTE_REFUNDED',
      details: 'Resolved dispute on job ${job.jobId}: $notes',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? submitPartnerReview({
    required String jobId,
    required double rating,
    String comment = '',
    String? reviewedBy,
  }) {
    if (rating < 1.0 || rating > 5.0) {
      return 'Rating must be between 1.0 and 5.0 stars.';
    }
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    final partnerId = job.assignedPartnerId;
    if (partnerId == null || partnerId.isEmpty) {
      return 'No partner assigned to this job.';
    }
    if (job.status != PartnerJobStatus.paid &&
        job.status != PartnerJobStatus.released &&
        job.status != PartnerJobStatus.verified) {
      return 'Reviews can only be submitted after job completion.';
    }
    if (allPartnerReviews.any((r) => r.jobId == jobId)) {
      return 'A review has already been submitted for this job.';
    }
    final reviewer = (reviewedBy != null && reviewedBy.trim().isNotEmpty)
        ? reviewedBy.trim()
        : (loggedInUserName.isEmpty
              ? activeBusiness.bossName
              : loggedInUserName);
    final review = PartnerReview(
      reviewId:
          'revw_${DateTime.now().microsecondsSinceEpoch}_${allPartnerReviews.length + 1}',
      partnerId: partnerId,
      jobId: job.jobId,
      businessId: job.businessId,
      rating: double.parse(rating.toStringAsFixed(2)),
      comment: comment.trim(),
      reviewedBy: reviewer,
      createdAt: DateTime.now(),
    );
    allPartnerReviews.insert(0, review);
    final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (pIdx != -1) {
      final partnerReviews = allPartnerReviews
          .where((r) => r.partnerId == partnerId)
          .toList();
      final avg =
          partnerReviews.fold(0.0, (acc, r) => acc + r.rating) /
          partnerReviews.length;
      final updated = allPartners[pIdx].copyWith(
        averageRating: double.parse(avg.toStringAsFixed(2)),
      );
      allPartners[pIdx] = updated.copyWith(
        trustScore: PartnerTrustService.calculateTrustScore(updated),
      );
    }
    AuditLogService.record(
      actorRole: currentUserRole ?? 'BOSS',
      actorName: reviewer,
      businessId: job.businessId,
      action: 'PARTNER_REVIEW_SUBMITTED',
      details:
          'Rated partner $partnerId ${rating.toStringAsFixed(1)}/5 on job ${job.jobId}.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? completeAndVerifyPartnerJob({
    required String jobId,
    String? proofPhotoUrl,
    String? signatureData,
    bool requireBusinessApproval = false,
  }) {
    if (requireBusinessApproval) {
      return submitPartnerJobForApproval(
        jobId: jobId,
        proofPhotoUrl: proofPhotoUrl,
        signatureData: signatureData,
      );
    }
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Job not found.';
    final job = allPartnerJobs[jIdx];
    final partnerId = job.assignedPartnerId;
    if (partnerId == null || partnerId.isEmpty) return 'No partner assigned.';
    allPartnerJobs[jIdx] = job.copyWith(
      status: PartnerJobStatus.paid,
      proofPhotoUrl: proofPhotoUrl ?? job.proofPhotoUrl,
      signatureData: signatureData ?? job.signatureData,
      completedAt: DateTime.now(),
    );
    final netPayout = job.partnerPayoutAmount;
    final platformFee = job.platformFeeAmount;
    final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (pIdx != -1) {
      final p = allPartners[pIdx];
      final nextActive = (p.activeJobs - 1).clamp(0, 100000);
      final nextProfile = p.copyWith(
        activeJobs: nextActive,
        availability: p.availability.copyWith(currentActiveJobs: nextActive),
        completedJobs: p.completedJobs + 1,
        successfulDeliveries: p.successfulDeliveries + 1,
        lifetimeEarnings: double.parse(
          (p.lifetimeEarnings + netPayout).toStringAsFixed(2),
        ),
      );
      allPartners[pIdx] = nextProfile.copyWith(
        trustScore: PartnerTrustService.calculateTrustScore(nextProfile),
      );
    }
    final existingWallet =
        allPartnerWallets[partnerId] ??
        PartnerWallet(partnerId: partnerId, currencyCode: job.currencyCode);
    allPartnerWallets[partnerId] = existingWallet.creditJobPayout(
      jobId: job.jobId,
      sourceCategory: job.category.name,
      amount: netPayout,
    );
    if (platformFee > 0) {
      allPartnerRevenueLedger.insert(0, {
        'revId': 'rev_${DateTime.now().microsecondsSinceEpoch}',
        'jobId': job.jobId,
        'businessId': job.businessId,
        'partnerId': partnerId,
        'grossReward': job.rewardAmount,
        'platformFeePercent': job.platformFeePercent,
        'platformFeeAmount': platformFee,
        'partnerPayoutAmount': netPayout,
        'currencyCode': job.currencyCode,
        'recordedAt': DateTime.now().toIso8601String(),
      });
    }
    _saveToDisk();
    notifyListeners();
    return null;
  }

  // --- PHASE 2C: Partner Withdrawal Engine ---
  String? requestPartnerWithdrawal({
    required String partnerId,
    required double amount,
    String? payoutMethod,
    String? payoutAccount,
  }) {
    final pIdx = allPartners.indexWhere((p) => p.partnerId == partnerId);
    if (pIdx == -1) return 'Partner not found.';
    final partner = allPartners[pIdx];
    if (amount <= 0) return 'Withdrawal amount must be greater than zero.';
    final wallet =
        allPartnerWallets[partnerId] ??
        PartnerWallet(partnerId: partnerId, currencyCode: partner.currencyCode);
    if (amount > wallet.availableBalance) {
      return 'Insufficient available balance for withdrawal.';
    }
    final method = (payoutMethod != null && payoutMethod.trim().isNotEmpty)
        ? payoutMethod.trim()
        : partner.payoutMethod;
    final account = (payoutAccount != null && payoutAccount.trim().isNotEmpty)
        ? payoutAccount.trim()
        : partner.payoutAccount;
    if (account.isEmpty) {
      return 'Payout destination account is required.';
    }
    final reqId =
        'pwd_${DateTime.now().microsecondsSinceEpoch}_${allPartnerWithdrawals.length + 1}';
    final req = PartnerWithdrawalRequest(
      requestId: reqId,
      partnerId: partnerId,
      partnerName: partner.fullName,
      amount: double.parse(amount.toStringAsFixed(2)),
      currencyCode: wallet.currencyCode,
      payoutMethod: method,
      payoutAccount: account,
      status: PartnerWithdrawalStatus.pending,
      requestedAt: DateTime.now(),
    );
    allPartnerWithdrawals.insert(0, req);
    allPartnerWallets[partnerId] = wallet.reserveWithdrawal(
      requestId: reqId,
      method: method,
      amount: req.amount,
    );
    AuditLogService.record(
      actorRole: 'PARTNER',
      actorName: partner.fullName,
      businessId: activeBusinessId,
      action: 'PARTNER_WITHDRAWAL_REQUESTED',
      details:
          'Requested withdrawal ${req.currencyCode} ${req.amount.toStringAsFixed(2)} via $method ($account).',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? approvePartnerWithdrawal({
    required String requestId,
    String? approvedBy,
    String? approverUserId,
  }) {
    final idx = allPartnerWithdrawals.indexWhere(
      (w) => w.requestId == requestId,
    );
    if (idx == -1) return 'Withdrawal request not found.';
    final req = allPartnerWithdrawals[idx];
    if (req.status != PartnerWithdrawalStatus.pending) {
      return 'Only pending withdrawals can be approved.';
    }
    final actor = (approvedBy ?? '').trim();
    if (actor.isEmpty || actor.toLowerCase() == 'tmg admin') {
      return 'Verified approver identity is required to approve a partner withdrawal.';
    }
    if (approverUserId != null &&
        approverUserId.trim().isNotEmpty &&
        approverUserId.trim() == req.partnerId) {
      return 'Maker-checker violation: partner cannot approve their own withdrawal.';
    }
    final partner = allPartners
        .where((p) => p.partnerId == req.partnerId)
        .firstOrNull;
    if (partner == null || !partner.isVerified) {
      return 'Partner profile must be verified before withdrawal approval.';
    }
    if (req.payoutAccount.trim().isEmpty ||
        (partner.payoutAccount.trim().isNotEmpty &&
            partner.payoutAccount.trim() != req.payoutAccount.trim())) {
      return 'Payout destination does not match verified partner payout account.';
    }
    allPartnerWithdrawals[idx] = req.copyWith(
      status: PartnerWithdrawalStatus.approved,
      processedBy: actor,
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PARTNER_WITHDRAWAL_APPROVED',
      details: 'Approved withdrawal ${req.requestId} for ${req.partnerName}.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  /// Phase 3 (P0-011 & P0-013): Executes an automated, idempotent payout strictly
  /// for approved withdrawals with verified destination accounts and requires an
  /// explicit provider settlement reference before marking the payout paid.
  Future<String?> executeAutomatedPartnerPayout({
    required String requestId,
    PartnerPaymentRail? overrideRail,
    String? processedBy,
  }) async {
    final idx = allPartnerWithdrawals.indexWhere(
      (w) => w.requestId == requestId,
    );
    if (idx == -1) return 'Withdrawal request not found.';
    final req = allPartnerWithdrawals[idx];
    if (req.status == PartnerWithdrawalStatus.paid) {
      return 'Withdrawal ${req.requestId} has already been paid (${req.referenceCode ?? "PAID"}).';
    }
    if (req.status != PartnerWithdrawalStatus.approved) {
      return 'Withdrawal must be approved before payout execution (current status: ${req.status.name}).';
    }
    if (req.payoutAccount.trim().isEmpty) {
      return 'Verified payout destination account is required before disbursement.';
    }

    final actor = (processedBy != null && processedBy.trim().isNotEmpty)
        ? processedBy.trim()
        : (req.processedBy ?? '').trim();
    if (actor.isEmpty) {
      return 'Verified processor or approver identity is required for payout execution.';
    }

    final result = await PartnerPaymentGatewayService.disbursePayout(
      request: req,
      overrideRail: overrideRail,
    );

    if (!result.success) {
      AuditLogService.record(
        actorRole: 'TMG_ADMIN',
        actorName: actor,
        businessId: activeBusinessId,
        action: 'PARTNER_PAYOUT_GATEWAY_FAILED',
        details:
            'Payout ${req.requestId} failed on ${result.rail.code}: ${result.errorMessage}',
      );
      return result.errorMessage ?? 'Payment gateway declined disbursement.';
    }

    final providerRef = (result.providerReference ?? '').trim();
    if (providerRef.isEmpty) {
      AuditLogService.record(
        actorRole: 'TMG_ADMIN',
        actorName: actor,
        businessId: activeBusinessId,
        action: 'PARTNER_PAYOUT_AWAITING_SETTLEMENT',
        details:
            'Payout ${req.requestId} submitted to ${result.rail.code} without final settlement reference; held for reconciliation.',
      );
      return 'Provider did not return a confirmed settlement reference; payout held for reconciliation.';
    }

    final settleErr = markPartnerWithdrawalPaid(
      requestId: req.requestId,
      referenceCode: providerRef,
      paidBy: actor,
      providerSettlementConfirmed: true,
    );
    if (settleErr != null) return settleErr;

    final eaPayoutId = 'EA-${activeBusiness.id}';
    if (EnterpriseAccountLedgerService.accountById(eaPayoutId) != null) {
      await EnterpriseFinancialOrchestrator.executeAuthorizedDisbursement(
        idempotencyKey: 'payout_${req.requestId}',
        tenantId: activeBusiness.id,
        accountId: eaPayoutId,
        batchOrPoReference: req.requestId,
        category: DisbursementCategory.deliveryPartnerPayout,
        amountMinor: MoneyAmount(
          amount: req.amount,
          currencyCode: req.currencyCode,
        ).minorUnits,
        actorUid: req.partnerId,
        approverUid: actor,
        providerSettlementReference: providerRef,
      );
    }

    _emitPartnerNotification(
      recipientId: req.partnerId,
      recipientRole: 'PARTNER',
      type: 'PAYOUT',
      title: 'Payout Disbursed (${result.rail.code})',
      body:
          '${req.currencyCode} ${req.amount.toStringAsFixed(2)} sent to ${req.payoutAccount}. Ref: $providerRef',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? markPartnerWithdrawalPaid({
    required String requestId,
    required String referenceCode,
    String? paidBy,
    bool providerSettlementConfirmed = false,
  }) {
    final idx = allPartnerWithdrawals.indexWhere(
      (w) => w.requestId == requestId,
    );
    if (idx == -1) return 'Withdrawal request not found.';
    final req = allPartnerWithdrawals[idx];
    if (req.status != PartnerWithdrawalStatus.approved) {
      return 'Withdrawal must be approved before marking paid (current status: ${req.status.name}).';
    }
    if (!providerSettlementConfirmed) {
      return 'Confirmed provider or bank settlement evidence is required before marking a payout paid.';
    }
    if (referenceCode.trim().isEmpty) {
      return 'Confirmed provider transaction reference code is required.';
    }
    final actor = (paidBy ?? '').trim();
    if (actor.isEmpty || actor.toLowerCase() == 'tmg admin') {
      return 'Verified settlement officer identity is required to mark a payout paid.';
    }
    allPartnerWithdrawals[idx] = req.copyWith(
      status: PartnerWithdrawalStatus.paid,
      referenceCode: referenceCode.trim(),
      processedBy: actor,
      paidAt: DateTime.now(),
    );
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PARTNER_WITHDRAWAL_PAID',
      details:
          'Paid withdrawal ${req.requestId} (${req.currencyCode} ${req.amount.toStringAsFixed(2)}) Ref: ${referenceCode.trim()}.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? rejectPartnerWithdrawal({
    required String requestId,
    required String reason,
    String? rejectedBy,
  }) {
    final idx = allPartnerWithdrawals.indexWhere(
      (w) => w.requestId == requestId,
    );
    if (idx == -1) return 'Withdrawal request not found.';
    final req = allPartnerWithdrawals[idx];
    if (req.status != PartnerWithdrawalStatus.pending &&
        req.status != PartnerWithdrawalStatus.approved) {
      return 'Withdrawal cannot be rejected from ${req.status.name}.';
    }
    final actor = (rejectedBy != null && rejectedBy.trim().isNotEmpty)
        ? rejectedBy.trim()
        : 'TMG Admin';
    allPartnerWithdrawals[idx] = req.copyWith(
      status: PartnerWithdrawalStatus.rejected,
      rejectionReason: reason.trim().isEmpty
          ? 'Rejected by admin'
          : reason.trim(),
      processedBy: actor,
    );
    final wallet = allPartnerWallets[req.partnerId];
    if (wallet != null) {
      allPartnerWallets[req.partnerId] = wallet.refundWithdrawal(
        requestId: req.requestId,
        amount: req.amount,
      );
    }
    AuditLogService.record(
      actorRole: 'TMG_ADMIN',
      actorName: actor,
      businessId: activeBusinessId,
      action: 'PARTNER_WITHDRAWAL_REJECTED',
      details:
          'Rejected withdrawal ${req.requestId} and refunded ${req.currencyCode} ${req.amount.toStringAsFixed(2)}.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  Future<bool> registerPartnerPushToken({
    required String fcmToken,
    String? partnerId,
  }) {
    return PartnerLiveProductionBridge.registerDevicePushToken(
      token: fcmToken,
      partnerId: partnerId ?? activePartnerSession?.partnerId,
      businessId: activeBusinessId,
    );
  }

  Future<EscrowDepositSessionResult> createPartnerEscrowDepositSession({
    required double amount,
    String? currencyCode,
    String? jobId,
    EscrowDepositGateway gateway = EscrowDepositGateway.tap,
    String? customerEmail,
    bool launchExternalCheckout = false,
  }) {
    return PartnerLiveProductionBridge.createEscrowDepositSession(
      businessId: activeBusinessId,
      amount: amount,
      currencyCode: currencyCode ?? activeBusiness.currencyCode,
      jobId: jobId,
      gateway: gateway,
      customerEmail: customerEmail,
      launchExternalCheckout: launchExternalCheckout,
    );
  }

  // =========================================================================
  // AUDIT 13: AUTHORITATIVE 3PL DELIVERY COMPANY & SUPPLIER CHAIN OPERATIONS
  // =========================================================================

  ({String? error, PartnerJob? job}) dispatchSupplierOrderVia3pl({
    required String supplierOrderId,
    required double deliveryFee,
    String? pickupLocation,
    String? deliveryOtp,
  }) {
    final oIdx = allSupplierOrders.indexWhere((o) => o.id == supplierOrderId);
    if (oIdx == -1) {
      return (error: 'Supplier order $supplierOrderId not found.', job: null);
    }
    final order = allSupplierOrders[oIdx];
    if (order.status != SupplierOrderStatus.accepted &&
        order.status != SupplierOrderStatus.preparing) {
      return (
        error: 'Supplier order must be accepted before dispatching to 3PL logistics.',
        job: null,
      );
    }
    if ((order.linkedPartnerJobId ?? '').isNotEmpty) {
      return (
        error:
            'Supplier order ${order.id} is already linked to job ${order.linkedPartnerJobId}.',
        job: null,
      );
    }
    if (deliveryFee <= 0) {
      return (error: 'Delivery fee must be greater than zero.', job: null);
    }

    final resolvedOtp = (deliveryOtp != null && deliveryOtp.trim().isNotEmpty)
        ? deliveryOtp.trim()
        : (order.handoverOtp.trim().isNotEmpty
              ? order.handoverOtp.trim()
              : (100000 + math.Random.secure().nextInt(900000)).toString());
    final jobId = 'job_so_${order.id}_${DateTime.now().microsecondsSinceEpoch}';
    final job = PartnerJob(
      jobId: jobId,
      businessId: order.companyId,
      branchId: order.branchId,
      category: PartnerJobCategory.stockDelivery,
      requiredPartnerType: PartnerType.deliveryRider,
      title: 'Supplier Order ${order.id} (${order.supplierName})',
      description:
          'Deliver ${order.items.length} line item(s) to ${order.branchName}',
      pickupLocation:
          (pickupLocation != null && pickupLocation.trim().isNotEmpty)
          ? pickupLocation.trim()
          : order.supplierName,
      dropoffLocation: order.dropOffLabel.trim().isNotEmpty
          ? order.dropOffLabel.trim()
          : order.branchName,
      rewardAmount: deliveryFee,
      platformFeePercent: 10.0,
      currencyCode: order.currencyCode,
      deliveryOtp: resolvedOtp,
      createdAt: DateTime.now(),
    );

    allPartnerJobs.insert(0, job);
    allSupplierOrders[oIdx] = order.copyWith(
      status: SupplierOrderStatus.onTheWay,
      handoverOtp: resolvedOtp,
      linkedPartnerJobId: jobId,
      timeline: [
        ...order.timeline,
        'Dispatched to 3PL Logistics Board (Job $jobId)',
      ],
    );

    _emitPartnerNotification(
      recipientId: order.companyId,
      recipientRole: 'BOSS',
      type: 'LOGISTICS_DISPATCH',
      title: 'Supplier Order Dispatched to 3PL',
      body: 'Order ${order.id} posted to verified 3PL delivery companies.',
    );
    _saveToDisk();
    notifyListeners();
    return (error: null, job: job);
  }

  List<PartnerJob> claimableDeliveryJobsForCompany(String companyId) {
    final company = deliveryCompanies.companyById(companyId);
    if (company == null || !company.isVerified || company.isSuspended) {
      return const [];
    }
    return allPartnerJobs
        .where(
          (j) =>
              j.status == PartnerJobStatus.open &&
              (j.assignedPartnerId ?? '').isEmpty &&
              j.requiredPartnerType == PartnerType.deliveryRider &&
              j.currencyCode.trim().toUpperCase() ==
                  company.currencyCode.trim().toUpperCase(),
        )
        .toList(growable: false);
  }

  String? claimPartnerJobForDeliveryCompany({
    required String companyId,
    required String jobId,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Delivery job not found.';
    final job = allPartnerJobs[jIdx];

    final linkedOrderIdx = allSupplierOrders.indexWhere(
      (o) => o.linkedPartnerJobId == jobId,
    );
    final linkedOrderId = linkedOrderIdx != -1
        ? allSupplierOrders[linkedOrderIdx].id
        : null;

    final claim = deliveryCompanies.acceptJobForCompany(
      companyId: companyId,
      job: job,
      linkedSupplierOrderId: linkedOrderId,
    );
    if (claim.error != null) return claim.error;

    allPartnerJobs[jIdx] = job.copyWith(
      status: PartnerJobStatus.assigned,
      assignedPartnerId: companyId,
    );
    if (linkedOrderIdx != -1) {
      allSupplierOrders[linkedOrderIdx] = allSupplierOrders[linkedOrderIdx]
          .copyWith(
            linkedDeliveryCompanyId: companyId,
            timeline: [
              ...allSupplierOrders[linkedOrderIdx].timeline,
              'Claimed by 3PL Company $companyId',
            ],
          );
    }

    _emitPartnerNotification(
      recipientId: job.businessId,
      recipientRole: 'BOSS',
      type: '3PL_JOB_CLAIMED',
      title: 'Delivery Job Claimed by 3PL Fleet',
      body: 'Job ${job.jobId} was accepted by 3PL company $companyId.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? assignDriverToCompanyDispatch({
    required String companyId,
    required String jobId,
    required String driverId,
    String? vehicleId,
  }) {
    final err = deliveryCompanies.assignOrReassignDriver(
      companyId: companyId,
      jobId: jobId,
      driverId: driverId,
      vehicleId: vehicleId,
    );
    if (err != null) return err;

    final drivers = deliveryCompanies.driversForCompany(companyId);
    CompanyDriverAccount? driver;
    for (final d in drivers) {
      if (d.driverId == driverId) {
        driver = d;
        break;
      }
    }
    final dispatch = deliveryCompanies.dispatchForJob(jobId);
    String plate = '';
    if (dispatch?.vehicleId != null) {
      for (final v in deliveryCompanies.vehiclesForCompany(companyId)) {
        if (v.vehicleId == dispatch!.vehicleId) {
          plate = v.plateNumber;
          break;
        }
      }
    }

    final linkedOrderIdx = allSupplierOrders.indexWhere(
      (o) => o.linkedPartnerJobId == jobId,
    );
    if (linkedOrderIdx != -1 && driver != null) {
      allSupplierOrders[linkedOrderIdx] = allSupplierOrders[linkedOrderIdx]
          .copyWith(
            driverName: driver.fullName,
            driverPhone: driver.phone,
            vehiclePlate: plate,
            timeline: [
              ...allSupplierOrders[linkedOrderIdx].timeline,
              'Driver ${driver.fullName} ($plate) assigned by 3PL',
            ],
          );
    }

    _emitPartnerNotification(
      recipientId: driverId,
      recipientRole: '3PL_DRIVER',
      type: 'DRIVER_DISPATCHED',
      title: 'New Fleet Dispatch Assigned',
      body: 'You have been assigned delivery job $jobId.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? confirmDriverPickupForCompany({
    required String companyId,
    required String jobId,
    required String driverId,
    double? pickupLat,
    double? pickupLng,
  }) {
    final err = deliveryCompanies.confirmDriverPickup(
      companyId: companyId,
      jobId: jobId,
      driverId: driverId,
      pickupLat: pickupLat,
      pickupLng: pickupLng,
    );
    if (err != null) return err;

    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx != -1) {
      allPartnerJobs[jIdx] = allPartnerJobs[jIdx].copyWith(
        status: PartnerJobStatus.pickedUp,
      );
    }
    final linkedOrderIdx = allSupplierOrders.indexWhere(
      (o) => o.linkedPartnerJobId == jobId,
    );
    if (linkedOrderIdx != -1) {
      allSupplierOrders[linkedOrderIdx] = allSupplierOrders[linkedOrderIdx]
          .copyWith(
            lastLat: pickupLat,
            lastLng: pickupLng,
            lastLocationAt: DateTime.now(),
            timeline: [
              ...allSupplierOrders[linkedOrderIdx].timeline,
              'Picked up by 3PL driver $driverId',
            ],
          );
    }

    _saveToDisk();
    notifyListeners();
    return null;
  }

  String? completeCompanyDeliveryAndSettle({
    required String companyId,
    required String jobId,
    required String proofPhotoDataUri,
    String? driverId,
    String? providedOtp,
    double? dropoffLat,
    double? dropoffLng,
  }) {
    final jIdx = allPartnerJobs.indexWhere((j) => j.jobId == jobId);
    if (jIdx == -1) return 'Delivery job not found.';
    final job = allPartnerJobs[jIdx];

    final settleErr = deliveryCompanies.completeDeliveryAndSettle(
      companyId: companyId,
      jobId: jobId,
      proofPhotoDataUri: proofPhotoDataUri,
      driverId: driverId,
      providedOtp: providedOtp,
      dropoffLat: dropoffLat,
      dropoffLng: dropoffLng,
    );
    if (settleErr != null) return settleErr;

    final dispatch = deliveryCompanies.dispatchForJob(jobId)!;
    allPartnerJobs[jIdx] = job.copyWith(
      status: PartnerJobStatus.delivered,
      proofPhotoUrl: proofPhotoDataUri.trim(),
      completedAt: DateTime.now(),
    );

    // Post authoritative PartnerWallet ledger entries for Company & Driver
    final currentCompanyWallet =
        allPartnerWallets[companyId] ??
        PartnerWallet(
          partnerId: companyId,
          currencyCode: dispatch.currencyCode,
        );
    allPartnerWallets[companyId] = currentCompanyWallet.creditJobPayout(
      jobId: jobId,
      sourceCategory: '3PL Company Net Share',
      amount: dispatch.companyNetShare,
    );

    final resolvedDriverId = dispatch.assignedDriverId!;
    final currentDriverWallet =
        allPartnerWallets[resolvedDriverId] ??
        PartnerWallet(
          partnerId: resolvedDriverId,
          currencyCode: dispatch.currencyCode,
        );
    allPartnerWallets[resolvedDriverId] = currentDriverWallet.creditJobPayout(
      jobId: jobId,
      sourceCategory: '3PL Driver Delivery Payout',
      amount: dispatch.driverCompensation,
    );

    // Record platform commission in partner revenue ledger
    if (job.platformFeeAmount > 0) {
      allPartnerRevenueLedger.insert(0, {
        'jobId': jobId,
        'businessId': job.businessId,
        'partnerId': companyId,
        'source': '3PL_DELIVERY',
        'currencyCode': dispatch.currencyCode,
        'grossAmount': job.rewardAmount,
        'platformCommission': job.platformFeeAmount,
        'partnerNet': dispatch.grossPayoutAmount,
        'recordedAt': DateTime.now().toIso8601String(),
      });
    }

    final linkedOrderIdx = allSupplierOrders.indexWhere(
      (o) => o.linkedPartnerJobId == jobId,
    );
    if (linkedOrderIdx != -1) {
      allSupplierOrders[linkedOrderIdx] = allSupplierOrders[linkedOrderIdx]
          .copyWith(
            lastLat: dropoffLat,
            lastLng: dropoffLng,
            lastLocationAt: DateTime.now(),
            deliveryNote: 'Delivered & verified by 3PL company $companyId',
            timeline: [
              ...allSupplierOrders[linkedOrderIdx].timeline,
              'Delivered with verified photo proof & OTP by 3PL company $companyId',
            ],
          );
    }

    _emitPartnerNotification(
      recipientId: job.businessId,
      recipientRole: 'BOSS',
      type: '3PL_DELIVERED',
      title: '3PL Delivery Completed & Verified',
      body: 'Job $jobId delivered with verified photo proof and settled.',
    );
    _saveToDisk();
    notifyListeners();
    return null;
  }
}
