import 'dart:convert';
import 'package:hive/hive.dart';
import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../governance/approval_workflow_engine.dart';
import '../procurement/procurement_engine.dart';

class EnterprisePersistenceService {
  static const String boxProcurement = 'procurement_requests';
  static const String boxAssets = 'asset_registry';
  static const String boxMaintenance = 'maintenance_jobs';
  static const String boxCrm = 'crm_pipeline';
  static const String boxApprovals = 'approval_queue';

  static Box<String>? _prBox;
  static Box<String>? _assetBox;
  static Box<String>? _maintBox;
  static Box<String>? _crmBox;
  static Box<String>? _aprBox;

  static Future<Box<String>> _ensureBox(String name, Box<String>? current) async {
    if (current != null && current.isOpen) return current;
    return await Hive.openBox<String>(name);
  }

  static Future<void> initializeAndHydrate() async {
    _prBox = await _ensureBox(boxProcurement, _prBox);
    _assetBox = await _ensureBox(boxAssets, _assetBox);
    _maintBox = await _ensureBox(boxMaintenance, _maintBox);
    _crmBox = await _ensureBox(boxCrm, _crmBox);
    _aprBox = await _ensureBox(boxApprovals, _aprBox);

    final prs = <ProcurementRequisition>[];
    for (final raw in _prBox!.values) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      prs.add(ProcurementRequisition.fromMap(map));
    }
    ProcurementEngine.hydrateFromDisk(prs);

    final assets = <EnterpriseAsset>[];
    for (final raw in _assetBox!.values) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      assets.add(EnterpriseAsset.fromMap(map));
    }
    final tickets = <MaintenanceTicket>[];
    for (final raw in _maintBox!.values) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      tickets.add(MaintenanceTicket.fromMap(map));
    }
    AssetMaintenanceEngine.hydrateFromDisk(assets: assets, tickets: tickets);

    final opps = <CrmOpportunity>[];
    for (final raw in _crmBox!.values) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      opps.add(CrmOpportunity.fromMap(map));
    }
    CrmPipelineEngine.hydrateFromDisk(opps);

    final aprs = <GovernanceApprovalRequest>[];
    for (final raw in _aprBox!.values) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      aprs.add(GovernanceApprovalRequest.fromMap(map));
    }
    ApprovalWorkflowEngine.hydrateFromDisk(aprs);
  }

  static void saveProcurement(ProcurementRequisition req) {
    if (_prBox != null && _prBox!.isOpen) {
      _prBox!.put(req.id, jsonEncode(req.toMap()));
    }
  }

  static void saveAsset(EnterpriseAsset asset) {
    if (_assetBox != null && _assetBox!.isOpen) {
      _assetBox!.put(asset.id, jsonEncode(asset.toMap()));
    }
  }

  static void saveMaintenanceTicket(MaintenanceTicket ticket) {
    if (_maintBox != null && _maintBox!.isOpen) {
      _maintBox!.put(ticket.id, jsonEncode(ticket.toMap()));
    }
  }

  static void saveCrmOpportunity(CrmOpportunity opp) {
    if (_crmBox != null && _crmBox!.isOpen) {
      _crmBox!.put(opp.id, jsonEncode(opp.toMap()));
    }
  }

  static void saveApprovalRequest(GovernanceApprovalRequest req) {
    if (_aprBox != null && _aprBox!.isOpen) {
      _aprBox!.put(req.id, jsonEncode(req.toMap()));
    }
  }

  static Map<String, dynamic> exportEnterpriseBackup() {
    return {
      'procurement_requests': _prBox?.values.toList() ?? const <String>[],
      'asset_registry': _assetBox?.values.toList() ?? const <String>[],
      'maintenance_jobs': _maintBox?.values.toList() ?? const <String>[],
      'crm_pipeline': _crmBox?.values.toList() ?? const <String>[],
      'approval_queue': _aprBox?.values.toList() ?? const <String>[],
    };
  }

  static Future<void> clearAllBoxesForTest() async {
    if (_prBox != null && _prBox!.isOpen) await _prBox!.clear();
    if (_assetBox != null && _assetBox!.isOpen) await _assetBox!.clear();
    if (_maintBox != null && _maintBox!.isOpen) await _maintBox!.clear();
    if (_crmBox != null && _crmBox!.isOpen) await _crmBox!.clear();
    if (_aprBox != null && _aprBox!.isOpen) await _aprBox!.clear();
  }
}
