import '../../core/utils/currency_service.dart';
import '../../core/utils/id_generator.dart';
import '../../models/expense_model.dart';
import '../offline/tmg_store.dart';
import '../persistence/enterprise_persistence_service.dart';
import '../security/audit_log_service.dart';

enum AssetCategory {
  vehicle,
  generator,
  pumpOrBorehole,
  waterMeter,
  computerOrPrinter,
  machinery,
}

enum AssetOperationalStatus {
  operational,
  underMaintenance,
  outOfService,
  retired,
}

enum MaintenanceTicketStatus {
  open,
  assigned,
  inProgress,
  completed,
  cancelled,
}

class EnterpriseAsset {
  final String id;
  final String assetCode;
  final String businessId;
  final String branchId;
  final String name;
  final AssetCategory category;
  final String serialOrPlate;
  final double purchaseCost;
  double currentBookValue;
  double totalMaintenanceCost;
  AssetOperationalStatus status;
  final DateTime acquiredAt;
  DateTime? nextServiceDue;
  EnterpriseAsset({
    required this.id,
    required this.assetCode,
    required this.businessId,
    required this.branchId,
    required this.name,
    required this.category,
    this.serialOrPlate = '',
    required this.purchaseCost,
    double? currentBookValue,
    this.totalMaintenanceCost = 0,
    this.status = AssetOperationalStatus.operational,
    DateTime? acquiredAt,
    this.nextServiceDue,
  }) : currentBookValue = currentBookValue ?? purchaseCost,
       acquiredAt = acquiredAt ?? DateTime.now();
  bool get isServiceOverdue =>
      nextServiceDue != null && DateTime.now().isAfter(nextServiceDue!);
  Map<String, dynamic> toMap() => {
    'id': id,
    'assetCode': assetCode,
    'businessId': businessId,
    'branchId': branchId,
    'name': name,
    'category': category.name,
    'serialOrPlate': serialOrPlate,
    'purchaseCost': purchaseCost,
    'currentBookValue': currentBookValue,
    'totalMaintenanceCost': totalMaintenanceCost,
    'status': status.name,
    'acquiredAt': acquiredAt.toIso8601String(),
    'nextServiceDue': nextServiceDue?.toIso8601String(),
  };
  factory EnterpriseAsset.fromMap(Map<String, dynamic> m) => EnterpriseAsset(
    id: m['id'] as String,
    assetCode: (m['assetCode'] as String?) ?? 'AST-001',
    businessId: m['businessId'] as String,
    branchId: m['branchId'] as String,
    name: (m['name'] as String?) ?? 'Asset',
    category: AssetCategory.values.firstWhere(
      (e) => e.name == m['category'],
      orElse: () => AssetCategory.machinery,
    ),
    serialOrPlate: (m['serialOrPlate'] as String?) ?? '',
    purchaseCost: (m['purchaseCost'] as num?)?.toDouble() ?? 0,
    currentBookValue: (m['currentBookValue'] as num?)?.toDouble(),
    totalMaintenanceCost: (m['totalMaintenanceCost'] as num?)?.toDouble() ?? 0,
    status: AssetOperationalStatus.values.firstWhere(
      (e) => e.name == m['status'],
      orElse: () => AssetOperationalStatus.operational,
    ),
    acquiredAt: m['acquiredAt'] != null
        ? DateTime.tryParse(m['acquiredAt'] as String)
        : null,
    nextServiceDue: m['nextServiceDue'] != null
        ? DateTime.tryParse(m['nextServiceDue'] as String)
        : null,
  );
}

class MaintenanceTicket {
  final String id;
  final String businessId;
  final String branchId;
  final String assetId;
  final String assetName;
  final String issueDescription;
  final bool isPreventive;
  final String priority;
  String assignedTechnician;
  String technicianPhone;
  MaintenanceTicketStatus status;
  double repairCost;
  String resolutionNotes;
  final DateTime createdAt;
  DateTime? completedAt;
  MaintenanceTicket({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.assetId,
    required this.assetName,
    required this.issueDescription,
    this.isPreventive = false,
    this.priority = 'MEDIUM',
    this.assignedTechnician = '',
    this.technicianPhone = '',
    this.status = MaintenanceTicketStatus.open,
    this.repairCost = 0,
    this.resolutionNotes = '',
    DateTime? createdAt,
    this.completedAt,
  }) : createdAt = createdAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'assetId': assetId,
    'assetName': assetName,
    'issueDescription': issueDescription,
    'isPreventive': isPreventive,
    'priority': priority,
    'assignedTechnician': assignedTechnician,
    'technicianPhone': technicianPhone,
    'status': status.name,
    'repairCost': repairCost,
    'resolutionNotes': resolutionNotes,
    'createdAt': createdAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
  };
  factory MaintenanceTicket.fromMap(Map<String, dynamic> m) =>
      MaintenanceTicket(
        id: m['id'] as String,
        businessId: m['businessId'] as String,
        branchId: m['branchId'] as String,
        assetId: m['assetId'] as String,
        assetName: (m['assetName'] as String?) ?? 'Asset',
        issueDescription: (m['issueDescription'] as String?) ?? '',
        isPreventive: (m['isPreventive'] as bool?) ?? false,
        priority: (m['priority'] as String?) ?? 'MEDIUM',
        assignedTechnician: (m['assignedTechnician'] as String?) ?? '',
        technicianPhone: (m['technicianPhone'] as String?) ?? '',
        status: MaintenanceTicketStatus.values.firstWhere(
          (e) => e.name == m['status'],
          orElse: () => MaintenanceTicketStatus.open,
        ),
        repairCost: (m['repairCost'] as num?)?.toDouble() ?? 0,
        resolutionNotes: (m['resolutionNotes'] as String?) ?? '',
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
        completedAt: m['completedAt'] != null
            ? DateTime.tryParse(m['completedAt'] as String)
            : null,
      );
}

class AssetMaintenanceEngine {
  static final List _assets = [];
  static final List _tickets = [];
  static List assetsForBusiness(String businessId) =>
      _assets.where((a) => a.businessId == businessId).toList()
        ..sort((a, b) => b.acquiredAt.compareTo(a.acquiredAt));
  static List ticketsForBusiness(String businessId) =>
      _tickets.where((t) => t.businessId == businessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  static void clearForTest() {
    _assets.clear();
    _tickets.clear();
  }

  static void hydrateFromDisk({required List assets, required List tickets}) {
    _assets
      ..clear()
      ..addAll(assets);
    _tickets
      ..clear()
      ..addAll(tickets);
  }

  static EnterpriseAsset registerAsset({
    required TmgStore store,
    required String branchId,
    required String name,
    required AssetCategory category,
    String serialOrPlate = '',
    required double purchaseCost,
    int serviceIntervalDays = 90,
  }) {
    final biz = store.activeBusiness;
    final seq = _assets.where((a) => a.businessId == biz.id).length + 1;
    final code = 'AST-${seq.toString().padLeft(3, '0')}';
    final asset = EnterpriseAsset(
      id: IdGenerator.next('ast'),
      assetCode: code,
      businessId: biz.id,
      branchId: branchId,
      name: name.trim(),
      category: category,
      serialOrPlate: serialOrPlate.trim(),
      purchaseCost: purchaseCost,
      nextServiceDue: DateTime.now().add(Duration(days: serviceIntervalDays)),
    );
    _assets.insert(0, asset);
    EnterprisePersistenceService.saveAsset(asset);
    AuditLogService.record(
      businessId: biz.id,
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isEmpty
          ? biz.bossName
          : store.loggedInUserName,
      action: 'ASSET_REGISTERED',
      details:
          'Registered $code (${asset.name}) valued at ${CurrencyService.format(purchaseCost, biz.currencyCode)}.',
    );
    return asset;
  }

  static MaintenanceTicket? openMaintenanceTicket({
    required TmgStore store,
    required String assetId,
    required String issueDescription,
    bool isPreventive = false,
    String priority = 'HIGH',
  }) {
    final assetIdx = _assets.indexWhere((a) => a.id == assetId);
    if (assetIdx == -1) return null;
    final asset = _assets[assetIdx];
    final biz = store.activeBusiness;
    if (!isPreventive) {
      asset.status = AssetOperationalStatus.underMaintenance;
    }
    final ticket = MaintenanceTicket(
      id: IdGenerator.next('MNT'),
      businessId: biz.id,
      branchId: asset.branchId,
      assetId: asset.id,
      assetName: asset.name,
      issueDescription: issueDescription.trim(),
      isPreventive: isPreventive,
      priority: priority,
    );
    _tickets.insert(0, ticket);
    EnterprisePersistenceService.saveAsset(asset);
    EnterprisePersistenceService.saveMaintenanceTicket(ticket);
    store.queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: biz.phone,
      title: 'Maintenance Ticket ${ticket.id}: ${asset.name}',
      body:
          '${isPreventive ? "Scheduled Service" : "Breakdown ($priority)"}: ${ticket.issueDescription}',
    );
    return ticket;
  }

  static String? assignTechnician({
    required String ticketId,
    required String technicianName,
    String technicianPhone = '',
  }) {
    final idx = _tickets.indexWhere((t) => t.id == ticketId);
    if (idx == -1) return 'Maintenance ticket not found.';
    final ticket = _tickets[idx];
    ticket.assignedTechnician = technicianName.trim();
    ticket.technicianPhone = technicianPhone.trim();
    ticket.status = MaintenanceTicketStatus.assigned;
    EnterprisePersistenceService.saveMaintenanceTicket(ticket);
    return null;
  }

  static String? completeWorkOrder({
    required TmgStore store,
    required String ticketId,
    required double repairCost,
    required String resolutionNotes,
    int nextServiceInDays = 90,
  }) {
    final idx = _tickets.indexWhere((t) => t.id == ticketId);
    if (idx == -1) return 'Maintenance ticket not found.';
    final ticket = _tickets[idx];
    if (ticket.status == MaintenanceTicketStatus.completed) {
      return 'Work order is already completed.';
    }
    final biz = store.activeBusiness;
    ticket.status = MaintenanceTicketStatus.completed;
    ticket.repairCost = repairCost;
    ticket.resolutionNotes = resolutionNotes.trim();
    ticket.completedAt = DateTime.now();
    final assetIdx = _assets.indexWhere((a) => a.id == ticket.assetId);
    if (assetIdx != -1) {
      final asset = _assets[assetIdx];
      asset.status = AssetOperationalStatus.operational;
      asset.totalMaintenanceCost += repairCost;
      asset.nextServiceDue = DateTime.now().add(
        Duration(days: nextServiceInDays),
      );
      EnterprisePersistenceService.saveAsset(asset);
    }
    EnterprisePersistenceService.saveMaintenanceTicket(ticket);
    if (repairCost > 0) {
      store.allExpenses.add(
        ExpenseModel(
          id: IdGenerator.next('exp_mnt'),
          businessId: biz.id,
          branchId: ticket.branchId,
          category: 'Asset Maintenance',
          description:
              '${ticket.id} - ${ticket.assetName}: ${ticket.resolutionNotes}',
          amountUGX: repairCost,
          recordedBy: store.loggedInUserName.isEmpty
              ? biz.bossName
              : store.loggedInUserName,
          date: DateTime.now(),
        ),
      );
    }
    AuditLogService.record(
      businessId: biz.id,
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isEmpty
          ? biz.bossName
          : store.loggedInUserName,
      action: 'MAINTENANCE_WORK_ORDER_COMPLETED',
      details:
          'Completed ${ticket.id} on ${ticket.assetName} (${CurrencyService.format(repairCost, biz.currencyCode)}).',
    );
    return null;
  }
}
