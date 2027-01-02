import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tmg_components.dart';
import '../../../services/assets/asset_maintenance_engine.dart';
import '../../../services/customers/crm_pipeline_engine.dart';
import '../../../services/governance/approval_workflow_engine.dart';
import '../../../services/offline/tmg_store.dart';
import '../../../services/procurement/procurement_engine.dart';

/// TMG-032: Operations Overview Dashboard for BOS Workspace
class BosOperationsOverviewView extends StatelessWidget {
  const BosOperationsOverviewView({
    super.key,
    required this.store,
    required this.reqs,
    required this.assets,
    required this.tickets,
    required this.leads,
    required this.approvals,
    required this.onNavigateSection,
    required this.onNewPr,
    required this.onRegisterAsset,
    required this.onAddLead,
  });

  final TmgStore store;
  final List<ProcurementRequisition> reqs;
  final List<EnterpriseAsset> assets;
  final List<MaintenanceTicket> tickets;
  final List<CrmOpportunity> leads;
  final List<GovernanceApprovalRequest> approvals;
  final ValueChanged<int> onNavigateSection;
  final VoidCallback onNewPr;
  final VoidCallback onRegisterAsset;
  final VoidCallback onAddLead;

  @override
  Widget build(BuildContext context) {
    final openPrs = reqs
        .where((r) => r.balanceDue > 0 || r.stage != ProcurementStage.delivered)
        .length;
    final outstandingPayables = reqs.fold<double>(
      0,
      (sum, r) => sum + r.balanceDue,
    );
    final openTickets = tickets
        .where((t) => t.status != MaintenanceTicketStatus.completed)
        .length;
    final pendingApprovals = approvals
        .where((a) => a.status == ApprovalDecisionStatus.pending)
        .length;
    final pipelineValue = leads
        .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
        .fold<double>(0, (sum, l) => sum + l.estimatedValue);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TmgEnterprisePageHeader(
          title: 'Operations Command Overview',
          subtitle:
              '${store.activeBusiness.businessName} • Live cross-module status and exceptions',
          actions: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: onNewPr,
              icon: const Icon(Icons.add_shopping_cart, size: 16),
              label: const Text('New PR'),
            ),
            OutlinedButton.icon(
              onPressed: onRegisterAsset,
              icon: const Icon(
                Icons.precision_manufacturing_outlined,
                size: 16,
              ),
              label: const Text('Add Asset'),
            ),
            OutlinedButton.icon(
              onPressed: onAddLead,
              icon: const Icon(Icons.person_add_outlined, size: 16),
              label: const Text('Add Lead'),
            ),
          ],
        ),
        const SizedBox(height: TmgSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 520
                ? 2
                : 1;
            const gap = TmgSpacing.smd;
            final cardW = (constraints.maxWidth - (cols - 1) * gap) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: cardW,
                  child: TmgKpiCard(
                    label: 'OPEN PROCUREMENT',
                    value: '$openPrs',
                    deltaLabel:
                        'Payables: ${store.formatMoney(outstandingPayables)}',
                    deltaGood: outstandingPayables == 0,
                    onTap: () => onNavigateSection(1),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: TmgKpiCard(
                    label: 'ACTIVE ASSETS',
                    value: '${assets.length}',
                    deltaLabel: '$openTickets open work order(s)',
                    deltaGood: openTickets == 0,
                    onTap: () => onNavigateSection(2),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: TmgKpiCard(
                    label: 'CRM PIPELINE',
                    value: store.formatMoney(pipelineValue),
                    deltaLabel: '${leads.length} active opportunity(s)',
                    deltaGood: leads.isNotEmpty,
                    onTap: () => onNavigateSection(3),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: TmgKpiCard(
                    label: 'PENDING APPROVALS',
                    value: '$pendingApprovals',
                    deltaLabel: pendingApprovals > 0
                        ? 'Action required'
                        : 'Queue clear',
                    deltaGood: pendingApprovals == 0,
                    onTap: () => onNavigateSection(4),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: TmgSpacing.lg),
        const TmgSectionHeader(
          title: 'Attention & Exceptions',
          subtitle: 'Prioritized operational items requiring review',
        ),
        const SizedBox(height: TmgSpacing.sm),
        Material(
          color: TmgColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: TmgRadius.card,
            side: const BorderSide(color: TmgColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              TmgExceptionRow(
                title: 'Executive Approval Queue',
                subtitle:
                    'High-value POs, expenses, and overrides awaiting sign-off',
                value: '$pendingApprovals Pending',
                severity: pendingApprovals > 0
                    ? TmgColors.warning
                    : TmgColors.positive,
                onTap: () => onNavigateSection(4),
              ),
              const Divider(height: 1, color: TmgColors.border),
              TmgExceptionRow(
                title: 'Maintenance & Service Work Orders',
                subtitle: 'Open preventive or breakdown tickets across registered assets',
                value: '$openTickets Open',
                severity: openTickets > 0
                    ? TmgColors.negative
                    : TmgColors.positive,
                onTap: () => onNavigateSection(2),
              ),
              const Divider(height: 1, color: TmgColors.border),
              TmgExceptionRow(
                title: 'Unsettled Supplier Balances',
                subtitle:
                    'Delivered purchase orders pending invoice settlement',
                value: store.formatMoney(outstandingPayables),
                severity: outstandingPayables > 0
                    ? TmgColors.warning
                    : TmgColors.positive,
                onTap: () => onNavigateSection(1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// TMG-031: Desktop Contextual Detail Inspector Panel (>=1200dp)
class BosContextualInspectorPanel extends StatelessWidget {
  const BosContextualInspectorPanel({
    super.key,
    required this.title,
    required this.category,
    required this.statusLabel,
    required this.statusTone,
    required this.details,
    this.actions = const [],
  });

  final String title;
  final String category;
  final String statusLabel;
  final TmgBadgeTone statusTone;
  final Map<String, String> details;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(TmgSpacing.md),
      children: [
        Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: TmgColors.primaryNavy,
            ),
            const SizedBox(width: TmgSpacing.sm),
            Text(
              'RECORD INSPECTOR',
              style: TmgType.kpiLabel.copyWith(color: TmgColors.primaryNavy),
            ),
          ],
        ),
        const SizedBox(height: TmgSpacing.sm),
        Text(title, style: TmgType.titleLg),
        const SizedBox(height: TmgSpacing.xs),
        Text(category, style: TmgType.caption),
        const SizedBox(height: TmgSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: TmgStatusBadge(label: statusLabel, tone: statusTone),
        ),
        const Divider(height: TmgSpacing.lg, color: TmgColors.border),
        ...details.entries.map(
          (e) => Padding(
            padding: const EdgeInsets.only(bottom: TmgSpacing.smd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.key, style: TmgType.caption),
                const SizedBox(height: 2),
                Text(e.value, style: TmgType.label),
              ],
            ),
          ),
        ),
        if (actions.isNotEmpty) ...[
          const Divider(height: TmgSpacing.lg, color: TmgColors.border),
          Wrap(
            spacing: TmgSpacing.sm,
            runSpacing: TmgSpacing.sm,
            children: actions,
          ),
        ],
      ],
    );
  }
}
