// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';
import '../../widgets/country_phone_field.dart';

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

  /// TMG-014: Explicit branch resolution without fabricating 'br_001'.
  String get _resolvedBranchId {
    final biz = widget.store.activeBusiness;
    final requested = widget.branchId.trim();
    if (requested.isNotEmpty &&
        requested != 'ALL' &&
        biz.branches.any((b) => b.id == requested)) {
      return requested;
    }
    final sessionBranch = (widget.store.loggedInBranchId ?? '').trim();
    if (sessionBranch.isNotEmpty &&
        sessionBranch != 'ALL' &&
        biz.branches.any((b) => b.id == sessionBranch)) {
      return sessionBranch;
    }
    if (biz.branches.isNotEmpty) {
      return biz.branches.first.id;
    }
    return '';
  }

  bool get _hasValidBranch => _resolvedBranchId.isNotEmpty;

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
          initialQty: widget.prefillQty,
          initialUnitCost: widget.prefillUnitCost,
        );
      }
    });
  }

  Future<bool> _confirmFinancialAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool isDestructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive
                  ? TmgColors.statusRed
                  : TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () => Navigator.pop(dCtx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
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
          if (!_hasValidBranch)
            Container(
              key: const Key('missing_branch_warning_banner'),
              width: double.infinity,
              color: TmgColors.warningSurface,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: const Text(
                'No active branch configured for this business. Configure a branch before creating operational records.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: TmgColors.textPrimary,
                ),
              ),
            ),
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
              key: const Key('new_purchase_request_btn'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: _hasValidBranch ? () => _showCreatePrDialog() : null,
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
                        '${r.id} • ${r.supplierName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Chip(
                        label: Text(
                          r.stage.toString().split('.').last.toUpperCase(),
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  Text(
                    'Total: ${widget.store.formatMoney(r.totalAmount)} • ${r.items.length} item(s)${r.linkedOrderId != null ? " • PO: ${r.linkedOrderId}" : ""}',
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
                          onPressed: () async {
                            final ok = await _confirmFinancialAction(
                              title: 'Approve Purchase Request',
                              message:
                                  'Approve ${r.id} for ${widget.store.formatMoney(r.totalAmount)}?',
                              confirmLabel: 'Approve',
                            );
                            if (!ok || !mounted) return;
                            final err = ProcurementEngine.approveRequisition(
                              store: widget.store,
                              requisitionId: r.id,
                            );
                            if (mounted) {
                              TmgMessenger.info(
                                context,
                                err ?? 'Purchase request ${r.id} approved.',
                              );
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
                          onPressed: () async {
                            final ok = await _confirmFinancialAction(
                              title: 'Issue Purchase Order',
                              message:
                                  'Issue official PO to ${r.supplierName} for ${widget.store.formatMoney(r.totalAmount)}?',
                              confirmLabel: 'Issue PO',
                            );
                            if (!ok || !mounted) return;
                            final po = ProcurementEngine.issuePurchaseOrder(
                              store: widget.store,
                              requisitionId: r.id,
                            );
                            if (mounted) {
                              TmgMessenger.info(
                                context,
                                po == null
                                    ? 'Could not issue PO. Only Boss or Supervisor, on an approved request.'
                                    : 'Purchase Order ${po.id} issued.',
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
                            if (mounted) {
                              TmgMessenger.info(
                                context,
                                err ??
                                    'Delivery received and stock updated for ${r.id}.',
                              );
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
                          onPressed: () async {
                            final ok = await _confirmFinancialAction(
                              title: 'Settle Supplier Invoice',
                              message:
                                  'Record payment of ${widget.store.formatMoney(r.balanceDue)} to ${r.supplierName}?',
                              confirmLabel: 'Confirm Payment',
                            );
                            if (!ok || !mounted) return;
                            final err = ProcurementEngine.settleSupplierInvoice(
                              store: widget.store,
                              requisitionId: r.id,
                              paymentAmount: r.balanceDue,
                            );
                            if (mounted) {
                              TmgMessenger.info(
                                context,
                                err ??
                                    'Supplier invoice settled for ${r.id}.',
                              );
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
              key: const Key('register_asset_btn'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: _hasValidBranch ? _showRegisterAssetDialog : null,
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
                '${a.assetCode} • ${a.name}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${a.category.toString().split('.').last} • Status: ${a.status.toString().split('.').last} • Maint. Spend: ${widget.store.formatMoney(a.totalMaintenanceCost)}',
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
                  TmgMessenger.info(
                    context,
                    'Maintenance work order opened for ${a.name}.',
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
                  '${t.id} • ${t.assetName} (${t.priority})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  '${t.issueDescription} • Status: ${t.status.toString().split('.').last}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: t.status == MaintenanceTicketStatus.completed
                    ? const Icon(
                        Icons.check_circle,
                        color: TmgColors.statusGreen,
                      )
                    : ElevatedButton(
                        key: ValueKey('complete_ticket_btn_${t.id}'),
                        onPressed: () => _showCompleteWorkOrderDialog(t),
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

  /// TMG-017: Actual validated maintenance cost & resolution entry.
  void _showCompleteWorkOrderDialog(dynamic ticket) {
    final costCtrl = TextEditingController();
    final notesCtrl = TextEditingController(
      text: 'Service completed & verified.',
    );
    String? errorMsg;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Complete Work Order (${ticket.id})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('maintenance_actual_cost_field'),
                controller: costCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      'Actual Service / Repair Cost (${widget.store.activeBusiness.currencyCode}) *',
                  hintText: 'Enter 0 if covered under warranty',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('maintenance_resolution_notes_field'),
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Resolution Notes *',
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    color: TmgColors.statusRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('confirm_complete_work_order_btn'),
              onPressed: () {
                final parsedCost = double.tryParse(costCtrl.text.trim());
                if (parsedCost == null || parsedCost < 0) {
                  setDialogState(() {
                    errorMsg = 'Enter a valid non-negative repair cost.';
                  });
                  return;
                }
                final notes = notesCtrl.text.trim();
                if (notes.isEmpty) {
                  setDialogState(() {
                    errorMsg = 'Resolution notes are required.';
                  });
                  return;
                }
                AssetMaintenanceEngine.completeWorkOrder(
                  store: widget.store,
                  ticketId: ticket.id,
                  repairCost: parsedCost,
                  resolutionNotes: notes,
                );
                Navigator.pop(dCtx);
                TmgMessenger.info(
                  context,
                  'Work order ${ticket.id} completed (${widget.store.formatMoney(parsedCost)}).',
                );
                setState(() {});
              },
              child: const Text('Complete Work Order'),
            ),
          ],
        ),
      ),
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
              'CRM PIPELINE • CONVERSION: ${conv.toStringAsFixed(0)}%',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: TmgColors.textSecondary,
              ),
            ),
            ElevatedButton.icon(
              key: const Key('add_crm_lead_btn'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: _hasValidBranch ? _showAddLeadDialog : null,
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
                'No CRM leads yet. Capture prospects, track quotations, and convert won deals straight into your Customer Directory.',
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
                          l.stage.label.toUpperCase(),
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
                          key: ValueKey('mark_quote_sent_btn_${l.id}'),
                          onPressed: () {
                            // TMG-020: Accurate label matching stage transition behavior
                            CrmPipelineEngine.advanceStage(
                              store: widget.store,
                              opportunityId: l.id,
                              nextStage: CrmLeadStage.quoteSent,
                            );
                            TmgMessenger.info(
                              context,
                              'Lead "${l.contactName}" updated to Quote Sent.',
                            );
                            setState(() {});
                          },
                          child: const Text(
                            'Mark Quote Sent',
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
                            TmgMessenger.info(
                              context,
                              'Converted "${l.contactName}" to Customer Directory.',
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
                '${a.id} • ${a.title}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${a.domain.name} • ${widget.store.formatMoney(a.amount)} • Status: ${a.status.name.toUpperCase()}',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: a.status == ApprovalDecisionStatus.pending
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: ValueKey('bos_approve_btn_${a.id}'),
                          tooltip: 'Approve Request',
                          icon: const Icon(
                            Icons.check_circle,
                            color: TmgColors.statusGreen,
                          ),
                          onPressed: () async {
                            final ok = await _confirmFinancialAction(
                              title: 'Confirm Executive Approval',
                              message:
                                  'Approve "${a.title}" (${widget.store.formatMoney(a.amount)})?',
                              confirmLabel: 'Approve',
                            );
                            if (!ok || !mounted) return;
                            final err = ApprovalWorkflowEngine.decideRequest(
                              store: widget.store,
                              requestId: a.id,
                              approve: true,
                            );
                            if (mounted) {
                              TmgMessenger.info(
                                context,
                                err ?? 'Approved ${a.id}: ${a.title}.',
                              );
                            }
                            setState(() {});
                          },
                        ),
                        IconButton(
                          key: ValueKey('bos_reject_btn_${a.id}'),
                          tooltip: 'Reject Request',
                          icon: const Icon(
                            Icons.cancel,
                            color: TmgColors.statusRed,
                          ),
                          onPressed: () async {
                            final ok = await _confirmFinancialAction(
                              title: 'Confirm Rejection',
                              message:
                                  'Reject "${a.title}" (${widget.store.formatMoney(a.amount)})?',
                              confirmLabel: 'Reject',
                              isDestructive: true,
                            );
                            if (!ok || !mounted) return;
                            final err = ApprovalWorkflowEngine.decideRequest(
                              store: widget.store,
                              requestId: a.id,
                              approve: false,
                            );
                            if (mounted) {
                              TmgMessenger.info(
                                context,
                                err ?? 'Rejected ${a.id}: ${a.title}.',
                              );
                            }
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

  /// TMG-015 & TMG-016: Validated Purchase Request dialog with explicit supplier selection.
  void _showCreatePrDialog({
    String initialItemName = '',
    int? initialQty,
    double? initialUnitCost,
  }) {
    final biz = widget.store.activeBusiness;
    final itemCtrl = TextEditingController(text: initialItemName);
    final qtyCtrl = TextEditingController(
      text: initialQty != null ? '$initialQty' : '',
    );
    final priceCtrl = TextEditingController(
      text: initialUnitCost != null ? initialUnitCost.toStringAsFixed(0) : '',
    );
    final newSupNameCtrl = TextEditingController();
    final newSupPhoneCtrl = TextEditingController();

    List<SupplierModel> suppliersForBiz() => widget.store.allSuppliers
        .where((s) => s.businessId == biz.id)
        .toList();

    String? selectedSupplierId = suppliersForBiz().isNotEmpty
        ? suppliersForBiz().first.id
        : null;
    bool creatingSupplier = suppliersForBiz().isEmpty;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentSuppliers = suppliersForBiz();
          return AlertDialog(
            title: const Text('New Purchase Request'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (currentSuppliers.isNotEmpty && !creatingSupplier) ...[
                    DropdownButtonFormField<String>(
                      key: const Key('pr_supplier_dropdown'),
                      initialValue: selectedSupplierId,
                      decoration: const InputDecoration(
                        labelText: 'Verified Supplier *',
                      ),
                      items: currentSuppliers
                          .map(
                            (s) => DropdownMenuItem<String>(
                              value: s.id,
                              child: Text(s.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) =>
                          setDialogState(() => selectedSupplierId = val),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const Key('toggle_new_supplier_btn'),
                        onPressed: () =>
                            setDialogState(() => creatingSupplier = true),
                        icon: const Icon(Icons.add_business, size: 16),
                        label: const Text('Register New Supplier'),
                      ),
                    ),
                  ] else ...[
                    const Text(
                      'Register Supplier for Purchase Request',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('pr_new_supplier_name_field'),
                      controller: newSupNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Supplier Name *',
                      ),
                    ),
                    const SizedBox(height: 6),
                    CountryPhoneField(
                      controller: newSupPhoneCtrl,
                      labelText: 'Supplier Phone *',
                    ),
                    if (currentSuppliers.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () =>
                              setDialogState(() => creatingSupplier = false),
                          child: const Text('Select Existing Supplier'),
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('pr_item_name_field'),
                    controller: itemCtrl,
                    decoration: const InputDecoration(labelText: 'Item Name *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('pr_qty_field'),
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantity *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('pr_unit_cost_field'),
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Unit Cost (${biz.currencyCode}) *',
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMsg!,
                      key: const Key('pr_validation_error_text'),
                      style: const TextStyle(
                        color: TmgColors.statusRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                key: const Key('submit_pr_btn'),
                onPressed: () {
                  final name = itemCtrl.text.trim();
                  if (name.isEmpty) {
                    setDialogState(() => errorMsg = 'Item name is required.');
                    return;
                  }
                  final qty = int.tryParse(qtyCtrl.text.trim());
                  if (qty == null || qty <= 0) {
                    setDialogState(
                      () => errorMsg = 'Quantity must be a positive integer.',
                    );
                    return;
                  }
                  final unitCost = double.tryParse(priceCtrl.text.trim());
                  if (unitCost == null || unitCost <= 0) {
                    setDialogState(
                      () => errorMsg = 'Unit cost must be greater than 0.',
                    );
                    return;
                  }

                  String? finalSupplierId = selectedSupplierId;
                  if (creatingSupplier) {
                    final supName = newSupNameCtrl.text.trim();
                    final supPhone = newSupPhoneCtrl.text.trim();
                    if (supName.isEmpty) {
                      setDialogState(
                        () => errorMsg = 'Supplier name is required.',
                      );
                      return;
                    }
                    if (supPhone.replaceAll(RegExp(r'\D'), '').length < 7) {
                      setDialogState(
                        () => errorMsg =
                            'Enter a valid international supplier phone number.',
                      );
                      return;
                    }
                    final createdSup = SupplierModel(
                      id: 'sup_${biz.id}_${DateTime.now().microsecondsSinceEpoch}',
                      businessId: biz.id,
                      name: supName,
                      phone: supPhone,
                    );
                    widget.store.allSuppliers.add(createdSup);
                    finalSupplierId = createdSup.id;
                  }

                  if (finalSupplierId == null || finalSupplierId.isEmpty) {
                    setDialogState(
                      () => errorMsg = 'Select or register a supplier.',
                    );
                    return;
                  }

                  ProcurementEngine.createPurchaseRequest(
                    store: widget.store,
                    branchId: _resolvedBranchId,
                    supplierId: finalSupplierId,
                    items: [
                      OrderItem(
                        name: name,
                        qty: qty,
                        expectedPrice: unitCost,
                      ),
                    ],
                  );
                  Navigator.pop(dCtx);
                  TmgMessenger.info(
                    context,
                    'Purchase request submitted for $name ($qty units).',
                  );
                  setState(() {});
                },
                child: const Text('Submit PR'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// TMG-018: Validated asset registration with explicit category selection.
  void _showRegisterAssetDialog() {
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    AssetCategory selectedCategory = AssetCategory.machinery;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Register Operational Asset'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('asset_name_field'),
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Asset Name (e.g. Generator / Pump) *',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<AssetCategory>(
                key: const Key('asset_category_dropdown'),
                initialValue: selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Asset Category *',
                ),
                items: AssetCategory.values
                    .map(
                      (c) => DropdownMenuItem<AssetCategory>(
                        value: c,
                        child: Text(c.toString().split('.').last.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selectedCategory = val);
                  }
                },
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('asset_purchase_cost_field'),
                controller: costCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      'Purchase Cost (${widget.store.activeBusiness.currencyCode}) *',
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  key: const Key('asset_validation_error_text'),
                  style: const TextStyle(
                    color: TmgColors.statusRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('confirm_register_asset_btn'),
              onPressed: () {
                final assetName = nameCtrl.text.trim();
                if (assetName.isEmpty) {
                  setDialogState(() => errorMsg = 'Asset name is required.');
                  return;
                }
                final parsedCost = double.tryParse(costCtrl.text.trim());
                if (parsedCost == null || parsedCost < 0) {
                  setDialogState(
                    () => errorMsg = 'Enter a valid non-negative purchase cost.',
                  );
                  return;
                }
                AssetMaintenanceEngine.registerAsset(
                  store: widget.store,
                  branchId: _resolvedBranchId,
                  name: assetName,
                  category: selectedCategory,
                  purchaseCost: parsedCost,
                );
                Navigator.pop(dCtx);
                TmgMessenger.info(
                  context,
                  'Asset "$assetName" registered.',
                );
                setState(() {});
              },
              child: const Text('Register'),
            ),
          ],
        ),
      ),
    );
  }

  /// TMG-019: Validated CRM lead dialog with international phone validation.
  void _showAddLeadDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    String? errorMsg;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add CRM Sales Lead'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('crm_lead_name_field'),
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Prospect / Company Name *',
                ),
              ),
              const SizedBox(height: 8),
              CountryPhoneField(controller: phoneCtrl, labelText: 'Phone *'),
              const SizedBox(height: 8),
              TextField(
                key: const Key('crm_deal_value_field'),
                controller: valCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      'Estimated Deal Value (${widget.store.activeBusiness.currencyCode}) *',
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  key: const Key('crm_validation_error_text'),
                  style: const TextStyle(
                    color: TmgColors.statusRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('confirm_save_lead_btn'),
              onPressed: () {
                final leadName = nameCtrl.text.trim();
                if (leadName.isEmpty) {
                  setDialogState(
                    () => errorMsg = 'Prospect or company name is required.',
                  );
                  return;
                }
                final phoneDigits = phoneCtrl.text.replaceAll(
                  RegExp(r'\D'),
                  '',
                );
                if (phoneDigits.length < 7) {
                  setDialogState(
                    () => errorMsg =
                        'Enter a valid international phone number (at least 7 digits).',
                  );
                  return;
                }
                final dealVal = double.tryParse(valCtrl.text.trim());
                if (dealVal == null || dealVal < 0) {
                  setDialogState(
                    () => errorMsg =
                        'Enter a valid non-negative estimated deal value.',
                  );
                  return;
                }
                CrmPipelineEngine.createLead(
                  store: widget.store,
                  branchId: _resolvedBranchId,
                  contactName: leadName,
                  phone: phoneCtrl.text.trim(),
                  estimatedValue: dealVal,
                );
                Navigator.pop(dCtx);
                TmgMessenger.info(
                  context,
                  'CRM lead "$leadName" added to pipeline.',
                );
                setState(() {});
              },
              child: const Text('Save Lead'),
            ),
          ],
        ),
      ),
    );
  }
}


