// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';

import '../../core/constants/bos_architecture.dart';
import '../../core/theme/app_theme.dart';
import '../../models/supplier_model.dart';
import '../../models/supplier_order.dart';
import '../../services/assets/asset_maintenance_engine.dart';
import '../../services/customers/crm_pipeline_engine.dart';
import '../../services/governance/approval_workflow_engine.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/procurement/procurement_engine.dart';

import '../../widgets/tmg_messenger.dart';

enum BosEnterpriseTab { procurement, assets, crm, approvals }

class BosEnterpriseWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final BosEnterpriseTab initialTab;
  final String? prefillItemName;
  final int? prefillQty;
  final double? prefillUnitCost;
  final String? prefillAssetId;
  final String? prefillLeadId;

  const BosEnterpriseWorkspaceScreen({
    super.key,
    required this.store,
    required this.branchId,
    this.initialTab = BosEnterpriseTab.procurement,
    this.prefillItemName,
    this.prefillQty,
    this.prefillUnitCost,
    this.prefillAssetId,
    this.prefillLeadId,
  });

  @override
  State<BosEnterpriseWorkspaceScreen> createState() =>
      _BosEnterpriseWorkspaceScreenState();
}

class _BosEnterpriseWorkspaceScreenState
    extends State<BosEnterpriseWorkspaceScreen> {
  late BosEnterpriseTab _tab = widget.initialTab;
  bool _handledPrefill = false;

  String get _resolvedBranchId {
    final biz = widget.store.activeBusiness;
    if (widget.branchId != 'ALL' &&
        biz.branches.any((b) => b.id == widget.branchId)) {
      return widget.branchId;
    }
    return biz.branches.isNotEmpty ? biz.branches.first.id : 'br_001';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_handledPrefill || !mounted) return;
      _handledPrefill = true;
      if (_tab == BosEnterpriseTab.procurement &&
          widget.prefillItemName != null &&
          widget.prefillItemName!.trim().isNotEmpty) {
        _showCreatePrDialog(
          initialItemName: widget.prefillItemName!,
          initialQty: widget.prefillQty ?? 15,
          initialUnitCost: widget.prefillUnitCost ?? 25000,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final reqs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
    final tickets = AssetMaintenanceEngine.ticketsForBusiness(biz.id);
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);
    final approvals = ApprovalWorkflowEngine.requestsForBusiness(biz.id);
    final pendingApprovals = approvals
        .where((a) => a.status == ApprovalDecisionStatus.pending)
        .length;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'BOS Enterprise Workspace',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: TmgColors.onBrand,
            padding: const EdgeInsets.all(10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<BosEnterpriseTab>(
                segments: [
                  ButtonSegment(
                    value: BosEnterpriseTab.procurement,
                    label: Text(
                      'POs (${reqs.length})',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  ButtonSegment(
                    value: BosEnterpriseTab.assets,
                    label: Text(
                      'Assets (${assets.length})',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  ButtonSegment(
                    value: BosEnterpriseTab.crm,
                    label: Text(
                      'CRM (${leads.length})',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  ButtonSegment(
                    value: BosEnterpriseTab.approvals,
                    icon: const Icon(Icons.verified_user, size: 16),
                    label: Text(
                      'Approvals ($pendingApprovals)',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_tab == BosEnterpriseTab.procurement)
                  _buildProcurementTab(reqs),
                if (_tab == BosEnterpriseTab.assets)
                  _buildAssetsTab(assets, tickets),
                if (_tab == BosEnterpriseTab.crm) _buildCrmTab(leads),
                if (_tab == BosEnterpriseTab.approvals)
                  _buildApprovalsTab(approvals),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcurementTab(List<ProcurementRequisition> reqs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'BOS PILLAR: ${BosModuleMeta.shell.firstWhere((m) => m.module == BosGovernanceGuard.pillarForRoute('procurement_engine')).defaultTitle.toUpperCase()}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: TmgColors.textSecondary,
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () => _showCreatePrDialog(),
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                'New Purchase Request',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (reqs.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No purchase requests yet. Create a Purchase Request to run Approval -> Supplier PO -> Delivery & Auto-Restock -> Invoice Payment.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ...reqs.map(
          (r) => Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${r.id} â€¢ ${r.supplierName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Chip(
                        label: Text(
                          r.stage.name.toUpperCase(),
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  Text(
                    'Total: ${widget.store.formatMoney(r.totalAmount)} â€¢ ${r.items.length} item(s)${r.linkedOrderId != null ? " â€¢ PO: ${r.linkedOrderId}" : ""}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: TmgColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (r.stage == ProcurementStage.pendingApproval)
                        ElevatedButton(
                          onPressed: () {
                            final err = ProcurementEngine.approveRequisition(
                              store: widget.store,
                              requisitionId: r.id,
                            );
                            if (err != null && mounted) {
                              TmgMessenger.info(context, err);
                            }
                            setState(() {});
                          },
                          child: const Text(
                            'Approve PR',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      if (r.stage == ProcurementStage.approved)
                        ElevatedButton(
                          onPressed: () {
                            final po = ProcurementEngine.issuePurchaseOrder(
                              store: widget.store,
                              requisitionId: r.id,
                            );
                            if (po == null && mounted) {
                              TmgMessenger.info(
                                context,
                                'Could not issue PO. Only Boss or Supervisor, on an approved request.',
                              );
                            }
                            setState(() {});
                          },
                          child: const Text(
                            'Issue PO',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      if (r.stage == ProcurementStage.poIssued)
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.statusGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: () {
                            final err =
                                ProcurementEngine.receiveDeliveryAndRestock(
                                  store: widget.store,
                                  requisitionId: r.id,
                                  supplierInvoiceRef: 'INV-${r.id}',
                                );
                            if (err != null && mounted) {
                              TmgMessenger.info(context, err);
                            }
                            setState(() {});
                          },
                          child: const Text(
                            'Receive & Restock',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      if (r.stage == ProcurementStage.delivered &&
                          r.balanceDue > 0)
                        OutlinedButton(
                          onPressed: () {
                            final err = ProcurementEngine.settleSupplierInvoice(
                              store: widget.store,
                              requisitionId: r.id,
                              paymentAmount: r.balanceDue,
                            );
                            if (err != null && mounted) {
                              TmgMessenger.info(context, err);
                            }
                            setState(() {});
                          },
                          child: const Text(
                            'Pay Supplier Invoice',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssetsTab(List assets, List tickets) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'OPERATIONAL ASSETS & MAINTENANCE',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: TmgColors.textSecondary,
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: _showRegisterAssetDialog,
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                'Register Asset',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (assets.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No operational assets registered yet. Register vehicles, generators, pumps, meters, printers, or machinery to track maintenance & repair costs.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ...assets.map(
          (a) => Card(
            color: widget.prefillAssetId == a.id
                ? TmgColors.warningSurface
                : null,
            child: ListTile(
              title: Text(
                '${a.assetCode} â€¢ ${a.name}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${a.category.name} â€¢ Status: ${a.status.name} â€¢ Maint. Spend: ${widget.store.formatMoney(a.totalMaintenanceCost)}',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: TextButton(
                onPressed: () {
                  AssetMaintenanceEngine.openMaintenanceTicket(
                    store: widget.store,
                    assetId: a.id,
                    issueDescription: 'Scheduled inspection & service check',
                    isPreventive: true,
                    priority: 'MEDIUM',
                  );
                  setState(() {});
                },
                child: const Text(
                  'Log Service',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
        ),
        if (tickets.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'MAINTENANCE WORK ORDERS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...tickets.map(
            (t) => Card(
              color: t.status == MaintenanceTicketStatus.completed
                  ? TmgColors.activeSurface
                  : TmgColors.warningSurface,
              child: ListTile(
                dense: true,
                title: Text(
                  '${t.id} â€¢ ${t.assetName} (${t.priority})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  '${t.issueDescription} â€¢ Status: ${t.status.name}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: t.status == MaintenanceTicketStatus.completed
                    ? const Icon(
                        Icons.check_circle,
                        color: TmgColors.statusGreen,
                      )
                    : ElevatedButton(
                        onPressed: () {
                          AssetMaintenanceEngine.completeWorkOrder(
                            store: widget.store,
                            ticketId: t.id,
                            repairCost: 50000,
                            resolutionNotes: 'Service completed & tested.',
                          );
                          setState(() {});
                        },
                        child: const Text(
                          'Complete',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCrmTab(List leads) {
    final biz = widget.store.activeBusiness;
    final conv = CrmPipelineEngine.conversionRatePercent(biz.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'CRM PIPELINE â€¢ CONVERSION: ${conv.toStringAsFixed(0)}%',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: TmgColors.textSecondary,
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: _showAddLeadDialog,
              icon: const Icon(Icons.person_add, size: 16),
              label: const Text('Add Lead', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (leads.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No CRM leads yet. Capture prospects, send WhatsApp quotations, and convert won deals straight into your Customer Directory.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ...leads.map(
          (l) => Card(
            color: widget.prefillLeadId == l.id
                ? TmgColors.warningSurface
                : null,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${l.contactName} (${l.phone})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Chip(
                        label: Text(
                          l.stage.name.toUpperCase(),
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  Text(
                    'Est. Deal Value: ${widget.store.formatMoney(l.estimatedValue)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (l.stage == CrmLeadStage.lead ||
                          l.stage == CrmLeadStage.prospect)
                        OutlinedButton(
                          onPressed: () {
                            CrmPipelineEngine.advanceStage(
                              store: widget.store,
                              opportunityId: l.id,
                              nextStage: CrmLeadStage.quoteSent,
                            );
                            setState(() {});
                          },
                          child: const Text(
                            'Send WhatsApp Quote',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      if (!l.isWon && l.stage != CrmLeadStage.lost)
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.statusGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: () {
                            CrmPipelineEngine.convertLeadToCustomer(
                              store: widget.store,
                              opportunityId: l.id,
                            );
                            setState(() {});
                          },
                          child: const Text(
                            'Convert to Customer',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildApprovalsTab(List approvals) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'GOVERNANCE APPROVAL QUEUE (RBAC ENFORCED)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: TmgColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        if (approvals.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Zero pending approvals. High-value expenses, credit overrides, purchase orders, and large discounts appear here for Owner/Supervisor sign-off.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ...approvals.map(
          (a) => Card(
            child: ListTile(
              title: Text(
                '${a.id} â€¢ ${a.title}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${a.domain.name} â€¢ ${widget.store.formatMoney(a.amount)} â€¢ Status: ${a.status.name.toUpperCase()}',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: a.status == ApprovalDecisionStatus.pending
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.check_circle,
                            color: TmgColors.statusGreen,
                          ),
                          onPressed: () {
                            final err = ApprovalWorkflowEngine.decideRequest(
                              store: widget.store,
                              requestId: a.id,
                              approve: true,
                            );
                            if (err != null && mounted) {
                              TmgMessenger.info(context, err);
                            }
                            setState(() {});
                          },
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.cancel,
                            color: TmgColors.statusRed,
                          ),
                          onPressed: () {
                            ApprovalWorkflowEngine.decideRequest(
                              store: widget.store,
                              requestId: a.id,
                              approve: false,
                            );
                            setState(() {});
                          },
                        ),
                      ],
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  void _showCreatePrDialog({
    String initialItemName = '',
    int initialQty = 10,
    double initialUnitCost = 25000,
  }) {
    final itemCtrl = TextEditingController(text: initialItemName);
    final qtyCtrl = TextEditingController(text: '$initialQty');
    final priceCtrl = TextEditingController(
      text: initialUnitCost.toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('New Purchase Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: itemCtrl,
              decoration: const InputDecoration(labelText: 'Item Name *'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Unit Cost'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = itemCtrl.text.trim();
              if (name.isEmpty) return;
              final biz = widget.store.activeBusiness;
              if (widget.store.allSuppliers
                  .where((s) => s.businessId == biz.id)
                  .isEmpty) {
                widget.store.allSuppliers.add(
                  SupplierModel(
                    id: 'sup_default${biz.id}',
                    businessId: biz.id,
                    name: 'Primary Verified Supplier',
                    phone: biz.phone,
                  ),
                );
              }
              final sup = widget.store.allSuppliers.firstWhere(
                (s) => s.businessId == biz.id,
              );
              ProcurementEngine.createPurchaseRequest(
                store: widget.store,
                branchId: _resolvedBranchId,
                supplierId: sup.id,
                items: [
                  OrderItem(
                    name: name,
                    qty: int.tryParse(qtyCtrl.text) ?? 10,
                    expectedPrice: double.tryParse(priceCtrl.text) ?? 25000,
                  ),
                ],
              );
              Navigator.pop(dCtx);
              setState(() {});
            },
            child: const Text('Submit PR'),
          ),
        ],
      ),
    );
  }

  void _showRegisterAssetDialog() {
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '1500000');
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Register Operational Asset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Asset Name (e.g. Generator / Pump) *',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Purchase Cost'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              AssetMaintenanceEngine.registerAsset(
                store: widget.store,
                branchId: _resolvedBranchId,
                name: nameCtrl.text.trim(),
                category: AssetCategory.machinery,
                purchaseCost: double.tryParse(costCtrl.text) ?? 1500000,
              );
              Navigator.pop(dCtx);
              setState(() {});
            },
            child: const Text('Register'),
          ),
        ],
      ),
    );
  }

  void _showAddLeadDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final valCtrl = TextEditingController(text: '1000000');
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Add CRM Sales Lead'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Prospect / Company Name *',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone *'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: valCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Estimated Deal Value',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              CrmPipelineEngine.createLead(
                store: widget.store,
                branchId: _resolvedBranchId,
                contactName: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
                estimatedValue: double.tryParse(valCtrl.text) ?? 1000000,
              );
              Navigator.pop(dCtx);
              setState(() {});
            },
            child: const Text('Save Lead'),
          ),
        ],
      ),
    );
  }
}
