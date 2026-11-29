import '../../core/utils/currency_service.dart';
import '../../models/expense_model.dart';
import '../offline/tmg_store.dart';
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
  })  : currentBookValue = currentBookValue ?? purchaseCost,
        acquiredAt = acquiredAt ?? DateTime.now();

  bool get isServiceOverdue =>
      nextServiceDue != null && DateTime.now().isAfter(nextServiceDue!);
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
}

class AssetMaintenanceEngine {
  static final List<EnterpriseAsset> _assets = [];
  static final List<MaintenanceTicket> _tickets = [];

  static List<EnterpriseAsset> assetsForBusiness(String businessId) =>
      _assets.where((a) => a.businessId == businessId).toList()
        ..sort((a, b) => b.acquiredAt.compareTo(a.acquiredAt));

  static List<MaintenanceTicket> ticketsForBusiness(String businessId) =>
      _tickets.where((t) => t.businessId == businessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  static void clearForTest() {
    _assets.clear();
    _tickets.clear();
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
      id: 'ast_${DateTime.now().microsecondsSinceEpoch}',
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

    AuditLogService.record(
      businessId: biz.id,
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isEmpty ? biz.bossName : store.loggedInUserName,
      action: 'ASSET_REGISTERED',
      details: 'Registered $code (${asset.name}) valued at ${CurrencyService.format(purchaseCost, biz.currencyCode)}.',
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
      id: 'MNT-${DateTime.now().microsecondsSinceEpoch % 1000000}',
      businessId: biz.id,
      branchId: asset.branchId,
      assetId: asset.id,
      assetName: asset.name,
      issueDescription: issueDescription.trim(),
      isPreventive: isPreventive,
      priority: priority,
    );
    _tickets.insert(0, ticket);

    store.queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: biz.phone,
      title: 'Maintenance Ticket ${ticket.id}: ${asset.name}',
      body: '${isPreventive ? "Scheduled Service" : "Breakdown ($priority)"}: ${ticket.issueDescription}',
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
      asset.nextServiceDue = DateTime.now().add(Duration(days: nextServiceInDays));
    }

    if (repairCost > 0) {
      store.allExpenses.add(
        ExpenseModel(
          id: 'exp_mnt_${DateTime.now().microsecondsSinceEpoch}',
          businessId: biz.id,
          branchId: ticket.branchId,
          category: 'Asset Maintenance',
          description: '${ticket.id} - ${ticket.assetName}: ${ticket.resolutionNotes}',
          amountUGX: repairCost,
          recordedBy: store.loggedInUserName.isEmpty ? biz.bossName : store.loggedInUserName,
          date: DateTime.now(),
        ),
      );
    }

    AuditLogService.record(
      businessId: biz.id,
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isEmpty ? biz.bossName : store.loggedInUserName,
      action: 'MAINTENANCE_WORK_ORDER_COMPLETED',
      details: 'Completed ${ticket.id} on ${ticket.assetName} (${CurrencyService.format(repairCost, biz.currencyCode)}).',
    );
    return null;
  }
}
