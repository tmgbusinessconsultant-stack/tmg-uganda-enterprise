import 'partner_analytics_command_card.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_profile.dart';
import '../../models/partners/partner_withdrawal_request.dart';
import '../../services/offline/tmg_store.dart';

class PartnerAdminOversightCard extends StatelessWidget {
  final TmgStore store;
  const PartnerAdminOversightCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final partners = store.allPartners;
        final pendingCount = partners
            .where((p) => p.verificationStatus == PartnerVerificationStatus.pendingVerification)
            .length;
        final verifiedCount = partners.where((p) => p.isVerified).length;
        final escrowPendingJobs = store.allPartnerJobs
            .where((j) => j.status == PartnerJobStatus.pendingApproval)
            .toList();
        final disputedJobs = store.allPartnerJobs
            .where((j) => j.status == PartnerJobStatus.disputed)
            .toList();
        final openWithdrawals = store.allPartnerWithdrawals
            .where((w) =>
                w.status == PartnerWithdrawalStatus.pending ||
                w.status == PartnerWithdrawalStatus.approved)
            .toList();
        final currency = store.activeBusiness.currencyCode;
        final platformRev = store.totalPlatformMarketplaceRevenue(currencyCode: currency);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PartnerAnalyticsCommandCard(store: store),
            const SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.handshake_rounded, color: TmgColors.primaryNavy),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'TMG Partner Network & KYC Oversight',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        Chip(
                          label: Text('$pendingCount Pending Ã¢â‚¬Â¢ $verifiedCount Verified'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Platform Commission Revenue: $currency ${platformRev.toStringAsFixed(2)} Ã¢â‚¬Â¢ Escrow Queue: ${escrowPendingJobs.length} Ã¢â‚¬Â¢ Disputes: ${disputedJobs.length} Ã¢â‚¬Â¢ Withdrawals: ${openWithdrawals.length}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: TmgColors.primaryNavy),
                    ),
                  ],
                ),
              ),
            ),
            if (escrowPendingJobs.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Escrow Jobs Awaiting Approval', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
              const SizedBox(height: 6),
              ...escrowPendingJobs.map(
                (job) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(job.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(
                          'Net Payout: ${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(2)} Ã¢â‚¬Â¢ Platform Fee: ${job.currencyCode} ${job.platformFeeAmount.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.statusGreen,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => store.approveAndReleasePartnerJobEscrow(jobId: job.jobId),
                                icon: const Icon(Icons.lock_open_rounded, size: 16),
                                label: const Text('Release Escrow'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: TmgColors.statusRed),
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
              const Text('Disputed Escrow Cases', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: TmgColors.statusRed)),
              const SizedBox(height: 6),
              ...disputedJobs.map(
                (job) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(job.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                          'Reason: ${job.disputeReason ?? 'Under investigation'} Ã¢â‚¬Â¢ Held: ${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.statusGreen,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => store.resolveDisputedPartnerJobEscrow(
                                  jobId: job.jobId,
                                  releaseToPartner: true,
                                  resolutionNotes: 'Delivery proof verified by admin.',
                                ),
                                child: const Text('Release to Partner'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(foregroundColor: TmgColors.statusRed),
                                onPressed: () => store.resolveDisputedPartnerJobEscrow(
                                  jobId: job.jobId,
                                  releaseToPartner: false,
                                  resolutionNotes: 'Escrow refunded to business.',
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
              const Text('Partner Withdrawal Queue', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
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
                          '${w.partnerName} Ã¢â‚¬Â¢ ${w.currencyCode} ${w.amount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${w.payoutMethod} (${w.payoutAccount}) Ã¢â‚¬Â¢ Status: ${w.status.name.toUpperCase()}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (w.status == PartnerWithdrawalStatus.pending)
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => store.approvePartnerWithdrawal(requestId: w.requestId),
                                  child: const Text('Approve'),
                                ),
                              ),
                            if (w.status == PartnerWithdrawalStatus.pending) const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.primaryNavy,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => store.markPartnerWithdrawalPaid(
                                  requestId: w.requestId,
                                  referenceCode: 'PAY-${DateTime.now().millisecondsSinceEpoch}',
                                ),
                                child: const Text('Mark Paid'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(foregroundColor: TmgColors.statusRed),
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
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: p.isVerified
                                    ? TmgColors.statusGreen.withValues(alpha: 0.14)
                                    : Colors.amber.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                p.verificationStatus.name.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.isVerified ? TmgColors.statusGreen : Colors.orange.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('Phone: ${p.phone} Ã¢â‚¬Â¢ Country: ${p.countryCode}', style: const TextStyle(fontSize: 12)),
                        Text(
                          'KYC ID: ${p.nationalIdRef ?? 'N/A'}${p.vehicleType != null ? ' Ã¢â‚¬Â¢ Vehicle: ${p.vehicleType}' : ''}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        if (p.verificationReference != null && p.verificationReference!.isNotEmpty)
                          Text(
                            'KYC Ref: ${p.verificationReference} Ã¢â‚¬Â¢ By: ${p.verifiedBy ?? 'Admin'}',
                            style: const TextStyle(fontSize: 11.5, color: TmgColors.statusGreen, fontWeight: FontWeight.w600),
                          ),
                        if (p.rejectionReason != null && p.rejectionReason!.isNotEmpty)
                          Text(
                            'Rejection Reason: ${p.rejectionReason}',
                            style: const TextStyle(fontSize: 11.5, color: TmgColors.statusRed),
                          ),
                        if (p.suspensionReason != null && p.suspensionReason!.isNotEmpty)
                          Text(
                            'Suspension Reason: ${p.suspensionReason}',
                            style: const TextStyle(fontSize: 11.5, color: TmgColors.statusRed),
                          ),
                        Text(
                          'Payout: ${p.payoutMethod} (${p.payoutAccount}) Ã¢â‚¬Â¢ Ã¢Ëœâ€¦ ${p.averageRating.toStringAsFixed(1)} Ã¢â‚¬Â¢ Trust: ${p.trustScore.toStringAsFixed(0)}/100',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (p.verificationStatus == PartnerVerificationStatus.suspended && !p.isBlacklisted)
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.primaryNavy,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => store.reinstatePartnerProfile(
                                    partnerId: p.partnerId,
                                    reinstatedBy: 'TMG Admin',
                                  ),
                                  icon: const Icon(Icons.restore_rounded, size: 17),
                                  label: const Text('Reinstate'),
                                ),
                              )
                            else if (!p.isVerified)
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => store.verifyPartnerProfile(p.partnerId, approved: true),
                                  icon: const Icon(Icons.verified_user_outlined, size: 17),
                                  label: const Text('Approve KYC'),
                                ),
                              ),
                            if (!p.isVerified) const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(foregroundColor: TmgColors.statusRed),
                                onPressed: () {
                                  if (p.isVerified) {
                                    store.suspendPartnerProfile(
                                      p.partnerId,
                                      suspensionReason: 'Suspended pending compliance audit',
                                    );
                                  } else {
                                    store.verifyPartnerProfile(
                                      p.partnerId,
                                      approved: false,
                                      rejectionReason: 'Document verification failed',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.block_outlined, size: 17),
                                label: Text(p.isVerified ? 'Suspend' : 'Reject / Suspend'),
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
}