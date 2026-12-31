// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';
import '../../widgets/country_phone_field.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tmg_components.dart';
import '../../models/supplier_model.dart';
import '../../models/supplier_order.dart';
import '../../services/assets/asset_maintenance_engine.dart';
import '../../services/customers/crm_pipeline_engine.dart';
import '../../services/governance/approval_workflow_engine.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/procurement/procurement_engine.dart';
import '../../widgets/tmg_messenger.dart';
import 'widgets/bos_module_views.dart';
import 'widgets/bos_workspace_sections.dart';

enum BosEnterpriseTab { procurement, assets, crm, approvals }

class BosEnterpriseWorkspaceScreen extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final BosEnterpriseTab initialTab;
  final bool openOnOverview;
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
    this.openOnOverview = false,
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
  // Navigation indices: 0=Overview, 1=Procurement, 2=Assets, 3=CRM, 4=Approvals
  late int _navIndex = widget.openOnOverview
      ? 0
      : switch (widget.initialTab) {
          BosEnterpriseTab.procurement => 1,
          BosEnterpriseTab.assets => 2,
          BosEnterpriseTab.crm => 3,
          BosEnterpriseTab.approvals => 4,
        };

  bool _handledPrefill = false;
  late String _activeBranchOverride = widget.branchId;
  String _searchQuery = '';
  String _prStageFilter = 'ALL';
  String? _selectedRecordId;

  String get _resolvedBranchId {
    final biz = widget.store.activeBusiness;
    final requested = _activeBranchOverride.trim();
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
      if (_navIndex == 1 &&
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

  Widget _buildDetailPanel({
    required List<ProcurementRequisition> reqs,
    required List<EnterpriseAsset> assets,
    required List<CrmOpportunity> leads,
    required List<GovernanceApprovalRequest> approvals,
  }) {
    if (_navIndex == 1 && reqs.isNotEmpty) {
      final r = reqs.firstWhere(
        (x) => x.id == _selectedRecordId,
        orElse: () => reqs.first,
      );
      return BosContextualInspectorPanel(
        title: r.id,
        category: 'Procurement Requisition • ${r.supplierName}',
        statusLabel: r.stage.toString().split('.').last,
        statusTone: TmgBadgeTone.info,
        details: {
          'Supplier': r.supplierName,
          'Total Amount': widget.store.formatMoney(r.totalAmount),
          'Balance Due': widget.store.formatMoney(r.balanceDue),
          'Items': r.items.map((i) => '${i.name} (x${i.qty})').join(', '),
          if (r.linkedOrderId != null) 'Linked PO': r.linkedOrderId!,
        },
      );
    }
    if (_navIndex == 2 && assets.isNotEmpty) {
      final a = assets.firstWhere(
        (x) => x.id == _selectedRecordId,
        orElse: () => assets.first,
      );
      return BosContextualInspectorPanel(
        title: '${a.assetCode} • ${a.name}',
        category: 'Operational Asset',
        statusLabel: a.status.toString().split('.').last,
        statusTone: TmgBadgeTone.positive,
        details: {
          'Category': a.category.toString().split('.').last.toUpperCase(),
          'Branch ID': a.branchId,
          'Purchase Cost': widget.store.formatMoney(a.purchaseCost),
          'Cumulative Maintenance': widget.store.formatMoney(
            a.totalMaintenanceCost,
          ),
        },
      );
    }
    if (_navIndex == 3 && leads.isNotEmpty) {
      final l = leads.firstWhere(
        (x) => x.id == _selectedRecordId,
        orElse: () => leads.first,
      );
      return BosContextualInspectorPanel(
        title: l.contactName,
        category: 'CRM Sales Opportunity',
        statusLabel: l.stage.label,
        statusTone: l.isWon ? TmgBadgeTone.positive : TmgBadgeTone.info,
        details: {
          'Phone': l.phone,
          'Estimated Deal Value': widget.store.formatMoney(l.estimatedValue),
          'Branch ID': l.branchId,
        },
      );
    }
    if (_navIndex == 4 && approvals.isNotEmpty) {
      final a = approvals.firstWhere(
        (x) => x.id == _selectedRecordId,
        orElse: () => approvals.first,
      );
      return BosContextualInspectorPanel(
        title: '${a.id} • ${a.title}',
        category: 'Governance Approval',
        statusLabel: a.status.toString().split('.').last,
        statusTone: a.status == ApprovalDecisionStatus.pending
            ? TmgBadgeTone.warning
            : TmgBadgeTone.positive,
        details: {
          'Domain': a.domain.toString().split('.').last.toUpperCase(),
          'Amount': widget.store.formatMoney(a.amount),
          'Requested By': a.requestedBy,
          'Required Role': a.requiredRole,
        },
      );
    }

    return BosContextualInspectorPanel(
      title: widget.store.activeBusiness.businessName,
      category: 'BOS Enterprise Workspace',
      statusLabel: 'Active',
      statusTone: TmgBadgeTone.positive,
      details: {
        'Active Branch': _hasValidBranch ? _resolvedBranchId : 'Unassigned',
        'Currency': widget.store.activeBusiness.currencyCode,
        'Open POs': '${reqs.length}',
        'Registered Assets': '${assets.length}',
        'CRM Opportunities': '${leads.length}',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final reqs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id).cast<EnterpriseAsset>();
    final tickets = AssetMaintenanceEngine.ticketsForBusiness(biz.id).cast<MaintenanceTicket>();
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id).cast<CrmOpportunity>();
    final approvals = ApprovalWorkflowEngine.requestsForBusiness(biz.id).cast<GovernanceApprovalRequest>();
    final pendingApprovals = approvals
        .where((a) => a.status == ApprovalDecisionStatus.pending)
        .length;

    return TmgAdaptiveShell(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: Row(
          children: [
            const Flexible(
              child: Text(
                'BOS Enterprise Workspace',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            if (biz.branches.isNotEmpty) ...[
              const SizedBox(width: TmgSpacing.smd),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(TmgRadius.sm),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const Key('bos_branch_selector'),
                    value: _resolvedBranchId,
                    dropdownColor: TmgColors.primaryNavy,
                    iconEnabledColor: TmgColors.onBrand,
                    style: const TextStyle(
                      color: TmgColors.onBrand,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    items: biz.branches
                        .map(
                          (b) => DropdownMenuItem<String>(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _activeBranchOverride = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      banner: !_hasValidBranch
          ? Container(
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
            )
          : null,
      destinations: [
        const TmgNavDestination(
          label: 'Overview',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
        ),
        TmgNavDestination(
          label: 'POs (${reqs.length})',
          icon: Icons.shopping_cart_outlined,
          selectedIcon: Icons.shopping_cart,
        ),
        TmgNavDestination(
          label: 'Assets (${assets.length})',
          icon: Icons.precision_manufacturing_outlined,
          selectedIcon: Icons.precision_manufacturing,
        ),
        TmgNavDestination(
          label: 'CRM (${leads.length})',
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
        ),
        TmgNavDestination(
          label: 'Approvals ($pendingApprovals)',
          icon: Icons.verified_user_outlined,
          selectedIcon: Icons.verified_user,
          badgeCount: pendingApprovals,
        ),
      ],
      selectedIndex: _navIndex,
      onDestinationSelected: (idx) => setState(() {
        _navIndex = idx;
        _searchQuery = '';
        _selectedRecordId = null;
      }),
      detailPanel: _buildDetailPanel(
        reqs: reqs,
        assets: assets,
        leads: leads,
        approvals: approvals,
      ),
      body: ListView(
        padding: const EdgeInsets.all(TmgSpacing.md),
        children: [
          if (_navIndex == 0)
            BosOperationsOverviewView(
              store: widget.store,
              reqs: reqs,
              assets: assets,
              tickets: tickets,
              leads: leads,
              approvals: approvals,
              onNavigateSection: (idx) => setState(() => _navIndex = idx),
              onNewPr: () {
                setState(() => _navIndex = 1);
                _showCreatePrDialog();
              },
              onRegisterAsset: () {
                setState(() => _navIndex = 2);
                _showRegisterAssetDialog();
              },
              onAddLead: () {
                setState(() => _navIndex = 3);
                _showAddLeadDialog();
              },
            ),
          if (_navIndex == 1)
            BosProcurementModuleView(
              store: widget.store,
              reqs: reqs,
              searchQuery: _searchQuery,
              onSearchChanged: (v) => setState(() => _searchQuery = v),
              stageFilter: _prStageFilter,
              onStageFilterChanged: (f) => setState(() => _prStageFilter = f),
              selectedId: _selectedRecordId,
              onSelect: (id) => setState(() => _selectedRecordId = id),
              hasValidBranch: _hasValidBranch,
              onCreatePr: () => _showCreatePrDialog(),
              onApprovePr: (r) async {
                final ok = await _confirmFinancialAction(
                  title: 'Approve Purchase Request',
                  message:
                      'Approve ${r.id} for ${widget.store.formatMoney(r.totalAmount)}?',
                  confirmLabel: 'Approve',
                );
                if (!ok || !context.mounted) return;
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
              onIssuePo: (r) async {
                final ok = await _confirmFinancialAction(
                  title: 'Issue Purchase Order',
                  message:
                      'Issue official PO to ${r.supplierName} for ${widget.store.formatMoney(r.totalAmount)}?',
                  confirmLabel: 'Issue PO',
                );
                if (!ok || !context.mounted) return;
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
              onReceiveDelivery: (r) {
                final err = ProcurementEngine.receiveDeliveryAndRestock(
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
              onSettleInvoice: (r) async {
                final ok = await _confirmFinancialAction(
                  title: 'Settle Supplier Invoice',
                  message:
                      'Record payment of ${widget.store.formatMoney(r.balanceDue)} to ${r.supplierName}?',
                  confirmLabel: 'Confirm Payment',
                );
                if (!ok || !context.mounted) return;
                final err = ProcurementEngine.settleSupplierInvoice(
                  store: widget.store,
                  requisitionId: r.id,
                  paymentAmount: r.balanceDue,
                );
                if (mounted) {
                  TmgMessenger.info(
                    context,
                    err ?? 'Supplier invoice settled for ${r.id}.',
                  );
                }
                setState(() {});
              },
            ),
          if (_navIndex == 2)
            BosAssetsModuleView(
              store: widget.store,
              assets: assets,
              tickets: tickets,
              searchQuery: _searchQuery,
              onSearchChanged: (v) => setState(() => _searchQuery = v),
              selectedId: _selectedRecordId,
              onSelect: (id) => setState(() => _selectedRecordId = id),
              prefillAssetId: widget.prefillAssetId,
              hasValidBranch: _hasValidBranch,
              onRegisterAsset: _showRegisterAssetDialog,
              onLogService: (a) {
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
              onCompleteTicket: _showCompleteWorkOrderDialog,
            ),
          if (_navIndex == 3)
            BosCrmModuleView(
              store: widget.store,
              leads: leads,
              searchQuery: _searchQuery,
              onSearchChanged: (v) => setState(() => _searchQuery = v),
              selectedId: _selectedRecordId,
              onSelect: (id) => setState(() => _selectedRecordId = id),
              prefillLeadId: widget.prefillLeadId,
              hasValidBranch: _hasValidBranch,
              onAddLead: _showAddLeadDialog,
              onMarkQuoteSent: (l) {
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
              onConvertCustomer: (l) {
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
            ),
          if (_navIndex == 4)
            BosApprovalsModuleView(
              store: widget.store,
              approvals: approvals,
              searchQuery: _searchQuery,
              onSearchChanged: (v) => setState(() => _searchQuery = v),
              selectedId: _selectedRecordId,
              onSelect: (id) => setState(() => _selectedRecordId = id),
              onApprove: (a) async {
                final ok = await _confirmFinancialAction(
                  title: 'Confirm Executive Approval',
                  message:
                      'Approve "${a.title}" (${widget.store.formatMoney(a.amount)})?',
                  confirmLabel: 'Approve',
                );
                if (!ok || !context.mounted) return;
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
              onReject: (a) async {
                final ok = await _confirmFinancialAction(
                  title: 'Confirm Rejection',
                  message:
                      'Reject "${a.title}" (${widget.store.formatMoney(a.amount)})?',
                  confirmLabel: 'Reject',
                  isDestructive: true,
                );
                if (!ok || !context.mounted) return;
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
      ),
    );
  }

  void _showCompleteWorkOrderDialog(MaintenanceTicket ticket) {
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


