import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tmg_components.dart';
import '../../../services/assets/asset_maintenance_engine.dart';
import '../../../services/customers/crm_pipeline_engine.dart';
import '../../../services/governance/approval_workflow_engine.dart';
import '../../../services/offline/tmg_store.dart';
import '../../../services/procurement/procurement_engine.dart';

String _enumName(Object val) => val.toString().split('.').last;

/// TMG-033: Modernized Procurement View with Search, Filters & Selection
class BosProcurementModuleView extends StatelessWidget {
  const BosProcurementModuleView({
    super.key,
    required this.store,
    required this.reqs,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.stageFilter,
    required this.onStageFilterChanged,
    required this.selectedId,
    required this.onSelect,
    required this.hasValidBranch,
    required this.onCreatePr,
    required this.onApprovePr,
    required this.onIssuePo,
    required this.onReceiveDelivery,
    required this.onSettleInvoice,
  });

  final TmgStore store;
  final List<ProcurementRequisition> reqs;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String stageFilter;
  final ValueChanged<String> onStageFilterChanged;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final bool hasValidBranch;
  final VoidCallback onCreatePr;
  final ValueChanged<ProcurementRequisition> onApprovePr;
  final ValueChanged<ProcurementRequisition> onIssuePo;
  final ValueChanged<ProcurementRequisition> onReceiveDelivery;
  final ValueChanged<ProcurementRequisition> onSettleInvoice;

  @override
  Widget build(BuildContext context) {
    final q = searchQuery.trim().toLowerCase();
    final filtered = reqs.where((r) {
      final st = _enumName(r.stage);
      if (stageFilter != 'ALL' && st != stageFilter) return false;
      if (q.isEmpty) return true;
      return r.id.toLowerCase().contains(q) ||
          r.supplierName.toLowerCase().contains(q) ||
          r.items.any((i) => i.name.toLowerCase().contains(q));
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TmgEnterprisePageHeader(
          title: 'Procurement & Purchase Orders',
          subtitle: 'Requisition approvals, supplier POs, stock intake & settlement',
          actions: [
            FilledButton.icon(
              key: const Key('new_purchase_request_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: hasValidBranch ? onCreatePr : null,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New Purchase Request'),
            ),
          ],
        ),
        const SizedBox(height: TmgSpacing.smd),
        TmgSearchFilterToolbar(
          searchHint: 'Search by PR ID, supplier, or item...',
          searchQuery: searchQuery,
          onSearchChanged: onSearchChanged,
          filterChips: [
            for (final f in [
              ('ALL', 'All (${reqs.length})'),
              ('pendingApproval', 'Pending Approval'),
              ('approved', 'Approved'),
              ('poIssued', 'PO Issued'),
              ('delivered', 'Delivered'),
            ])
              FilterChip(
                label: Text(f.$2, style: const TextStyle(fontSize: 12)),
                selected: stageFilter == f.$1,
                onSelected: (_) => onStageFilterChanged(f.$1),
              ),
          ],
        ),
        const SizedBox(height: TmgSpacing.smd),
        if (filtered.isEmpty)
          TmgEmptyState(
            message: reqs.isEmpty
                ? 'No purchase requests yet. Create a Purchase Request to start the procurement lifecycle.'
                : 'No purchase requests match your current filter.',
            actionLabel: reqs.isEmpty && hasValidBranch
                ? 'New Purchase Request'
                : null,
            onAction: reqs.isEmpty && hasValidBranch ? onCreatePr : null,
          )
        else
          ...filtered.map((r) {
            final st = _enumName(r.stage);
            final tone = switch (r.stage) {
              ProcurementStage.delivered =>
                TmgBadgeTone.positive,
              ProcurementStage.pendingApproval => TmgBadgeTone.warning,
              ProcurementStage.rejected => TmgBadgeTone.negative,
              _ => TmgBadgeTone.info,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: TmgSpacing.sm),
              child: TmgRecordCard(
                title: '${r.id} • ${r.supplierName}',
                subtitle:
                    '${r.items.length} item(s)${r.linkedOrderId != null ? " • PO: ${r.linkedOrderId}" : ""}',
                badge: TmgStatusBadge(label: st, tone: tone),
                isSelected: selectedId == r.id,
                onTap: () => onSelect(r.id),
                metadata: [
                  Text(
                    'Total: ${store.formatMoney(r.totalAmount)}',
                    style: TmgType.money,
                  ),
                  if (r.balanceDue > 0)
                    Text(
                      'Balance Due: ${store.formatMoney(r.balanceDue)}',
                      style: TmgType.delta.copyWith(color: TmgColors.warning),
                    ),
                ],
                actions: [
                  if (r.stage == ProcurementStage.pendingApproval)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                      ),
                      onPressed: () => onApprovePr(r),
                      child: const Text('Approve PR'),
                    ),
                  if (r.stage == ProcurementStage.approved)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                      ),
                      onPressed: () => onIssuePo(r),
                      child: const Text('Issue PO'),
                    ),
                  if (r.stage == ProcurementStage.poIssued)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                      ),
                      onPressed: () => onReceiveDelivery(r),
                      child: const Text('Receive & Restock'),
                    ),
                  if (r.stage == ProcurementStage.delivered && r.balanceDue > 0)
                    OutlinedButton(
                      onPressed: () => onSettleInvoice(r),
                      child: const Text('Pay Supplier Invoice'),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

/// TMG-034: Modernized Assets & Maintenance View
class BosAssetsModuleView extends StatelessWidget {
  const BosAssetsModuleView({
    super.key,
    required this.store,
    required this.assets,
    required this.tickets,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.selectedId,
    required this.onSelect,
    required this.prefillAssetId,
    required this.hasValidBranch,
    required this.onRegisterAsset,
    required this.onLogService,
    required this.onCompleteTicket,
  });

  final TmgStore store;
  final List<EnterpriseAsset> assets;
  final List<MaintenanceTicket> tickets;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final String? prefillAssetId;
  final bool hasValidBranch;
  final VoidCallback onRegisterAsset;
  final ValueChanged<EnterpriseAsset> onLogService;
  final ValueChanged<MaintenanceTicket> onCompleteTicket;

  @override
  Widget build(BuildContext context) {
    final q = searchQuery.trim().toLowerCase();
    final filtered = assets.where((a) {
      if (q.isEmpty) return true;
      return a.name.toLowerCase().contains(q) ||
          a.assetCode.toLowerCase().contains(q) ||
          _enumName(a.category).toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TmgEnterprisePageHeader(
          title: 'Operational Assets & Maintenance',
          subtitle: 'Equipment registry, preventive service & work order costs',
          actions: [
            FilledButton.icon(
              key: const Key('register_asset_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: hasValidBranch ? onRegisterAsset : null,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Register Asset'),
            ),
          ],
        ),
        const SizedBox(height: TmgSpacing.smd),
        TmgSearchFilterToolbar(
          searchHint: 'Search assets by name, code, or category...',
          searchQuery: searchQuery,
          onSearchChanged: onSearchChanged,
        ),
        const SizedBox(height: TmgSpacing.smd),
        if (filtered.isEmpty)
          TmgEmptyState(
            message: 'No operational assets match your criteria.',
            actionLabel: assets.isEmpty && hasValidBranch
                ? 'Register Asset'
                : null,
            onAction: assets.isEmpty && hasValidBranch ? onRegisterAsset : null,
          )
        else
          ...filtered.map((a) {
            final statusStr = _enumName(a.status);
            final tone = a.status == AssetOperationalStatus.operational
                ? TmgBadgeTone.positive
                : TmgBadgeTone.warning;
            return Padding(
              padding: const EdgeInsets.only(bottom: TmgSpacing.sm),
              child: TmgRecordCard(
                title: '${a.assetCode} • ${a.name}',
                subtitle: 'Category: ${_enumName(a.category).toUpperCase()}',
                badge: TmgStatusBadge(label: statusStr, tone: tone),
                isSelected: selectedId == a.id,
                isHighlighted: prefillAssetId == a.id,
                onTap: () => onSelect(a.id),
                metadata: [
                  Text(
                    'Purchase: ${store.formatMoney(a.purchaseCost)}',
                    style: TmgType.label,
                  ),
                  Text(
                    'Maint. Spend: ${store.formatMoney(a.totalMaintenanceCost)}',
                    style: TmgType.money,
                  ),
                ],
                actions: [
                  OutlinedButton.icon(
                    onPressed: () => onLogService(a),
                    icon: const Icon(Icons.build_outlined, size: 14),
                    label: const Text('Log Service'),
                  ),
                ],
              ),
            );
          }),
        if (tickets.isNotEmpty) ...[
          const SizedBox(height: TmgSpacing.md),
          const TmgSectionHeader(
            title: 'Maintenance Work Orders',
            subtitle: 'Active and completed service tickets',
          ),
          const SizedBox(height: TmgSpacing.sm),
          ...tickets.map((t) {
            final isDone = t.status == MaintenanceTicketStatus.completed;
            return Padding(
              padding: const EdgeInsets.only(bottom: TmgSpacing.sm),
              child: TmgRecordCard(
                title: '${t.id} • ${t.assetName}',
                subtitle: t.issueDescription,
                badge: TmgStatusBadge(
                  label: _enumName(t.status),
                  tone: isDone ? TmgBadgeTone.positive : TmgBadgeTone.warning,
                ),
                isHighlighted: !isDone,
                actions: [
                  if (!isDone)
                    FilledButton(
                      key: ValueKey('complete_ticket_btn_${t.id}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.primaryNavy,
                      ),
                      onPressed: () => onCompleteTicket(t),
                      child: const Text('Complete'),
                    ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

/// TMG-035: Modernized CRM Pipeline View
class BosCrmModuleView extends StatelessWidget {
  const BosCrmModuleView({
    super.key,
    required this.store,
    required this.leads,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.selectedId,
    required this.onSelect,
    required this.prefillLeadId,
    required this.hasValidBranch,
    required this.onAddLead,
    required this.onMarkQuoteSent,
    required this.onConvertCustomer,
  });

  final TmgStore store;
  final List<CrmOpportunity> leads;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final String? prefillLeadId;
  final bool hasValidBranch;
  final VoidCallback onAddLead;
  final ValueChanged<CrmOpportunity> onMarkQuoteSent;
  final ValueChanged<CrmOpportunity> onConvertCustomer;

  @override
  Widget build(BuildContext context) {
    final conv = CrmPipelineEngine.conversionRatePercent(store.activeBusiness.id);
    final q = searchQuery.trim().toLowerCase();
    final filtered = leads.where((l) {
      if (q.isEmpty) return true;
      return l.contactName.toLowerCase().contains(q) ||
          l.phone.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TmgEnterprisePageHeader(
          title: 'CRM Sales Pipeline',
          subtitle: 'Conversion rate: ${conv.toStringAsFixed(0)}% • Prospect to customer lifecycle',
          actions: [
            FilledButton.icon(
              key: const Key('add_crm_lead_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: hasValidBranch ? onAddLead : null,
              icon: const Icon(Icons.person_add, size: 16),
              label: const Text('Add Lead'),
            ),
          ],
        ),
        const SizedBox(height: TmgSpacing.smd),
        TmgSearchFilterToolbar(
          searchHint: 'Search leads by contact name or phone...',
          searchQuery: searchQuery,
          onSearchChanged: onSearchChanged,
        ),
        const SizedBox(height: TmgSpacing.smd),
        if (filtered.isEmpty)
          TmgEmptyState(
            message: 'No CRM leads found.',
            actionLabel: leads.isEmpty && hasValidBranch ? 'Add Lead' : null,
            onAction: leads.isEmpty && hasValidBranch ? onAddLead : null,
          )
        else
          ...filtered.map((l) {
            final tone = l.isWon
                ? TmgBadgeTone.positive
                : l.stage == CrmLeadStage.lost
                    ? TmgBadgeTone.negative
                    : TmgBadgeTone.info;
            return Padding(
              padding: const EdgeInsets.only(bottom: TmgSpacing.sm),
              child: TmgRecordCard(
                title: l.contactName,
                subtitle: l.phone,
                badge: TmgStatusBadge(label: l.stage.label, tone: tone),
                isSelected: selectedId == l.id,
                isHighlighted: prefillLeadId == l.id,
                onTap: () => onSelect(l.id),
                metadata: [
                  Text(
                    'Est. Value: ${store.formatMoney(l.estimatedValue)}',
                    style: TmgType.money,
                  ),
                ],
                actions: [
                  if (l.stage == CrmLeadStage.lead ||
                      l.stage == CrmLeadStage.prospect)
                    OutlinedButton(
                      key: ValueKey('mark_quote_sent_btn_${l.id}'),
                      onPressed: () => onMarkQuoteSent(l),
                      child: const Text('Mark Quote Sent'),
                    ),
                  if (!l.isWon && l.stage != CrmLeadStage.lost)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                      ),
                      onPressed: () => onConvertCustomer(l),
                      child: const Text('Convert to Customer'),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

/// TMG-036: Modernized Governance Approval Queue View
class BosApprovalsModuleView extends StatelessWidget {
  const BosApprovalsModuleView({
    super.key,
    required this.store,
    required this.approvals,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.selectedId,
    required this.onSelect,
    required this.onApprove,
    required this.onReject,
  });

  final TmgStore store;
  final List<GovernanceApprovalRequest> approvals;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<GovernanceApprovalRequest> onApprove;
  final ValueChanged<GovernanceApprovalRequest> onReject;

  @override
  Widget build(BuildContext context) {
    final q = searchQuery.trim().toLowerCase();
    final filtered = approvals.where((a) {
      if (q.isEmpty) return true;
      return a.id.toLowerCase().contains(q) ||
          a.title.toLowerCase().contains(q) ||
          a.requestedBy.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TmgEnterprisePageHeader(
          title: 'Governance Approval Queue',
          subtitle: 'RBAC-enforced financial & operational sign-off queue',
        ),
        const SizedBox(height: TmgSpacing.smd),
        TmgSearchFilterToolbar(
          searchHint: 'Search approvals by ID, title, or requester...',
          searchQuery: searchQuery,
          onSearchChanged: onSearchChanged,
        ),
        const SizedBox(height: TmgSpacing.smd),
        if (filtered.isEmpty)
          const TmgEmptyState(
            message: 'Zero matching approval requests in the governance queue.',
          )
        else
          ...filtered.map((a) {
            final isPending = a.status == ApprovalDecisionStatus.pending;
            final tone = a.status == ApprovalDecisionStatus.approved
                ? TmgBadgeTone.positive
                : a.status == ApprovalDecisionStatus.rejected
                    ? TmgBadgeTone.negative
                    : TmgBadgeTone.warning;
            return Padding(
              padding: const EdgeInsets.only(bottom: TmgSpacing.sm),
              child: TmgRecordCard(
                title: '${a.id} • ${a.title}',
                subtitle:
                    'Domain: ${_enumName(a.domain).toUpperCase()} • Requested by ${a.requestedBy}',
                badge: TmgStatusBadge(
                  label: _enumName(a.status),
                  tone: tone,
                ),
                isSelected: selectedId == a.id,
                onTap: () => onSelect(a.id),
                metadata: [
                  Text(
                    'Amount: ${store.formatMoney(a.amount)}',
                    style: TmgType.money,
                  ),
                  Text(
                    'Required Role: ${a.requiredRole}',
                    style: TmgType.caption,
                  ),
                ],
                actions: [
                  if (isPending) ...[
                    FilledButton.icon(
                      key: ValueKey('bos_approve_btn_${a.id}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                      ),
                      onPressed: () => onApprove(a),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Approve'),
                    ),
                    OutlinedButton.icon(
                      key: ValueKey('bos_reject_btn_${a.id}'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TmgColors.statusRed,
                      ),
                      onPressed: () => onReject(a),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Reject'),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }
}

