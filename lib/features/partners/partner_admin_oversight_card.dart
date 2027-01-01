import 'partner_analytics_command_card.dart';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_profile.dart';
import '../../models/partners/partner_withdrawal_request.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/partners/partner_live_production_bridge.dart';
import '../../services/partners/partner_payment_gateway_service.dart';
import 'partner_realtime_alert_overlay.dart';

import '../../widgets/tmg_messenger.dart';

class PartnerAdminOversightCard extends StatelessWidget {
  final TmgStore store;
  const PartnerAdminOversightCard({super.key, required this.store});

  Widget _oversightKpiTile(String label, String val, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final partners = store.allPartners;
        final pendingCount = partners
            .where(
              (p) =>
                  p.verificationStatus ==
                  PartnerVerificationStatus.pendingVerification,
            )
            .length;
        final verifiedCount = partners.where((p) => p.isVerified).length;
        final escrowPendingJobs = store.allPartnerJobs
            .where((j) => j.status == PartnerJobStatus.pendingApproval)
            .toList();
        final disputedJobs = store.allPartnerJobs
            .where((j) => j.status == PartnerJobStatus.disputed)
            .toList();
        final openWithdrawals = store.allPartnerWithdrawals
            .where(
              (w) =>
                  w.status == PartnerWithdrawalStatus.pending ||
                  w.status == PartnerWithdrawalStatus.approved,
            )
            .toList();
        final currency = store.activeBusiness.currencyCode;
        final platformRev = store.totalPlatformMarketplaceRevenue(
          currencyCode: currency,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PartnerAnalyticsCommandCard(store: store),
            const SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.handshake_rounded,
                          color: TmgColors.primaryNavy,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'TMG Partner Network & KYC Oversight',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Chip(
                            label: Text(
                              '$pendingCount Pending | $verifiedCount Verified',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _oversightKpiTile(
                          'Platform Commission Revenue',
                          '$currency ${platformRev.toStringAsFixed(2)}',
                          TmgColors.statusGreen,
                        ),
                        _oversightKpiTile(
                          'Escrow Queue',
                          '${escrowPendingJobs.length}',
                          TmgColors.primaryNavy,
                        ),
                        _oversightKpiTile(
                          'Disputes',
                          '${disputedJobs.length}',
                          disputedJobs.isNotEmpty
                              ? TmgColors.statusRed
                              : TmgColors.textSecondary,
                        ),
                        _oversightKpiTile(
                          'Withdrawals',
                          '${openWithdrawals.length}',
                          TmgColors.positive,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () =>
                            _showTopUpEscrowDialog(context, currency),
                        icon: const Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 16,
                        ),
                        label: const Text('Top-Up Escrow'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (escrowPendingJobs.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Escrow Jobs Awaiting Approval',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 6),
              ...escrowPendingJobs.map(
                (job) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Net Payout: ${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(2)} | Platform Fee: ${job.currencyCode} ${job.platformFeeAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.statusGreen,
                                  foregroundColor: TmgColors.onBrand,
                                ),
                                onPressed: () =>
                                    store.approveAndReleasePartnerJobEscrow(
                                      jobId: job.jobId,
                                    ),
                                icon: const Icon(
                                  Icons.lock_open_rounded,
                                  size: 16,
                                ),
                                label: const Text('Release Escrow'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Chat with Partner',
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: TmgColors.primaryNavy,
                              ),
                              onPressed: () => showPartnerJobChatSheet(
                                context: context,
                                store: store,
                                job: job,
                                senderRole: 'BUSINESS',
                                senderName: store.loggedInUserName.isEmpty
                                    ? 'TMG Admin'
                                    : store.loggedInUserName,
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TmgColors.statusRed,
                              ),
                              onPressed: () => store.disputePartnerJobEscrow(
                                jobId: job.jobId,
                                reason: 'Flagged during admin inspection',
                              ),
                              icon: const Icon(Icons.gavel_rounded, size: 16),
                              label: const Text('Dispute'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (disputedJobs.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Disputed Escrow Cases',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: TmgColors.statusRed,
                ),
              ),
              const SizedBox(height: 6),
              ...disputedJobs.map(
                (job) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Reason: ${job.disputeReason ?? 'Under investigation'} | Held: ${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.statusGreen,
                                  foregroundColor: TmgColors.onBrand,
                                ),
                                onPressed: () =>
                                    store.resolveDisputedPartnerJobEscrow(
                                      jobId: job.jobId,
                                      releaseToPartner: true,
                                      resolutionNotes:
                                          'Delivery proof verified by admin.',
                                    ),
                                child: const Text('Release to Partner'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: TmgColors.statusRed,
                                ),
                                onPressed: () =>
                                    store.resolveDisputedPartnerJobEscrow(
                                      jobId: job.jobId,
                                      releaseToPartner: false,
                                      resolutionNotes:
                                          'Escrow refunded to business.',
                                    ),
                                child: const Text('Refund Business'),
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
            if (openWithdrawals.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Partner Withdrawal Queue',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 6),
              ...openWithdrawals.map(
                (w) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${w.partnerName} | ${w.currencyCode} ${w.amount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${w.payoutMethod} (${w.payoutAccount}) | Status: ${w.status.name.toUpperCase()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (w.status == PartnerWithdrawalStatus.pending)
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    final approver = store
                                        .activeBusiness
                                        .bossName
                                        .trim();
                                    final err = store.approvePartnerWithdrawal(
                                      requestId: w.requestId,
                                      approvedBy: approver.isEmpty
                                          ? 'Executive Approver'
                                          : approver,
                                      approverUserId:
                                          'usr_${store.activeBusiness.id}_approver',
                                    );
                                    if (err != null && context.mounted) {
                                      TmgMessenger.info(context, err);
                                    }
                                  },
                                  child: const Text('Approve'),
                                ),
                              ),
                            if (w.status == PartnerWithdrawalStatus.approved)
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  icon: const Icon(
                                    Icons.bolt_rounded,
                                    size: 16,
                                  ),
                                  onPressed: () async {
                                    final approver = store
                                        .activeBusiness
                                        .bossName
                                        .trim();
                                    final rail =
                                        PartnerPaymentGatewayService.resolveRail(
                                          payoutMethod: w.payoutMethod,
                                          currencyCode: w.currencyCode,
                                        );
                                    final err = await store
                                        .executeAutomatedPartnerPayout(
                                          requestId: w.requestId,
                                          overrideRail: rail,
                                          processedBy: approver.isEmpty
                                              ? 'Executive Approver'
                                              : approver,
                                        );
                                    if (!context.mounted) return;
                                    TmgMessenger.info(
                                      context,
                                      err == null
                                          ? 'Disbursed ${w.currencyCode} ${w.amount.toStringAsFixed(2)} via ${rail.code}'
                                          : 'Gateway error: $err',
                                    );
                                  },
                                  label: const Text('Auto-Disburse'),
                                ),
                              ),
                            if (w.status ==
                                PartnerWithdrawalStatus.approved) ...[
                              const SizedBox(width: 6),
                              OutlinedButton(
                                onPressed: () => store.markPartnerWithdrawalPaid(
                                  requestId: w.requestId,
                                  referenceCode:
                                      'BANK-SETTLE-${DateTime.now().millisecondsSinceEpoch}',
                                  paidBy:
                                      store.activeBusiness.bossName
                                          .trim()
                                          .isEmpty
                                      ? 'Executive Approver'
                                      : store.activeBusiness.bossName.trim(),
                                  providerSettlementConfirmed: true,
                                ),
                                child: const Text('Manual Paid'),
                              ),
                            ],
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TmgColors.statusRed,
                              ),
                              onPressed: () => store.rejectPartnerWithdrawal(
                                requestId: w.requestId,
                                reason: 'Invalid payout account details',
                              ),
                              child: const Text('Reject'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (partners.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text('No partner applications submitted yet.'),
                  ),
                ),
              )
            else
              ...partners.map(
                (p) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${p.fullName} (${p.type.label})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: p.isVerified
                                    ? TmgColors.statusGreen.withValues(
                                        alpha: 0.14,
                                      )
                                    : TmgColors.executiveGold.withValues(
                                        alpha: 0.2,
                                      ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                p.verificationStatus.name.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: p.isVerified
                                      ? TmgColors.statusGreen
                                      : TmgColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Phone: ${p.phone} | Country: ${p.countryCode}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          'KYC ID: ${p.nationalIdRef ?? 'N/A'}${p.vehicleType != null ? ' | Vehicle: ${p.vehicleType}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        if (p.verificationReference != null &&
                            p.verificationReference!.isNotEmpty)
                          Text(
                            'KYC Ref: ${p.verificationReference} | By: ${p.verifiedBy ?? 'Admin'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: TmgColors.statusGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (p.rejectionReason != null &&
                            p.rejectionReason!.isNotEmpty)
                          Text(
                            'Rejection Reason: ${p.rejectionReason}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: TmgColors.statusRed,
                            ),
                          ),
                        if (p.suspensionReason != null &&
                            p.suspensionReason!.isNotEmpty)
                          Text(
                            'Suspension Reason: ${p.suspensionReason}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: TmgColors.statusRed,
                            ),
                          ),
                        Text(
                          'Payout: ${p.payoutMethod} (${p.payoutAccount}) |  |  ${p.averageRating.toStringAsFixed(1)} | Trust: ${p.trustScore.toStringAsFixed(0)}/100',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (p.verificationStatus ==
                                    PartnerVerificationStatus.suspended &&
                                !p.isBlacklisted)
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.primaryNavy,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () =>
                                      store.reinstatePartnerProfile(
                                        partnerId: p.partnerId,
                                        reinstatedBy: 'TMG Admin',
                                      ),
                                  icon: const Icon(
                                    Icons.restore_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Reinstate'),
                                ),
                              )
                            else if (!p.isVerified)
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () => store.verifyPartnerProfile(
                                    p.partnerId,
                                    approved: true,
                                  ),
                                  icon: const Icon(
                                    Icons.verified_user_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Approve KYC'),
                                ),
                              ),
                            if (!p.isVerified) const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: TmgColors.statusRed,
                                ),
                                onPressed: () {
                                  if (p.isVerified) {
                                    store.suspendPartnerProfile(
                                      p.partnerId,
                                      suspensionReason:
                                          'Suspended pending compliance audit',
                                    );
                                  } else {
                                    store.verifyPartnerProfile(
                                      p.partnerId,
                                      approved: false,
                                      rejectionReason:
                                          'Document verification failed',
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.block_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  p.isVerified ? 'Suspend' : 'Reject / Suspend',
                                ),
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
      },
    );
  }

  Future<void> _showTopUpEscrowDialog(
    BuildContext context,
    String defaultCurrency,
  ) async {
    final amountController = TextEditingController(text: '1000');
    final jobIdController = TextEditingController();
    var selectedGateway = EscrowDepositGateway.tap;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Top-Up Partner Escrow'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Deposit Amount ($defaultCurrency)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<EscrowDepositGateway>(
                      initialValue: selectedGateway,
                      decoration: const InputDecoration(
                        labelText: 'Payment Gateway',
                        border: OutlineInputBorder(),
                      ),
                      items: EscrowDepositGateway.values
                          .map(
                            (g) => DropdownMenuItem<EscrowDepositGateway>(
                              value: g,
                              child: Text(
                                g.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedGateway = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: jobIdController,
                      decoration: const InputDecoration(
                        labelText: 'Target Job ID (Optional)',
                        hintText: 'Leave blank for general escrow reserve',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.statusGreen,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  icon: const Icon(Icons.lock_open_rounded, size: 16),
                  label: const Text('Proceed to Checkout'),
                  onPressed: () async {
                    final amount =
                        double.tryParse(amountController.text.trim()) ?? 0;
                    if (amount <= 0) return;
                    final jobId = jobIdController.text.trim();
                    final res = await store.createPartnerEscrowDepositSession(
                      amount: amount,
                      currencyCode: defaultCurrency,
                      jobId: jobId.isEmpty ? null : jobId,
                      gateway: selectedGateway,
                      launchExternalCheckout: true,
                    );
                    if (!ctx.mounted) return;
                    Navigator.of(dialogContext).pop();
                    if (!context.mounted) return;
                    TmgMessenger.info(
                      context,
                      res.ok
                          ? 'Escrow checkout ready (${res.gateway}): ${res.sessionId}'
                          : 'Escrow checkout failed: ${res.error ?? 'Unknown error'}',
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
    amountController.dispose();
    jobIdController.dispose();
  }
}
