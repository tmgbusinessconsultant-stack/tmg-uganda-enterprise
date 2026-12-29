import '../../models/partners/partner_profile.dart';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_withdrawal_request.dart';
import '../../services/offline/tmg_store.dart';

class PartnerAnalyticsCommandCard extends StatelessWidget {
  final TmgStore store;
  const PartnerAnalyticsCommandCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final currency = store.activeBusiness.currencyCode;
        final verifiedPartners =
            store.allPartners.where((p) => p.isVerified).toList()
              ..sort((a, b) => b.trustScore.compareTo(a.trustScore));
        final activeEscrowTotal = store.allPartnerJobs
            .where(
              (j) =>
                  j.status == PartnerJobStatus.pendingApproval ||
                  j.status == PartnerJobStatus.disputed,
            )
            .fold(0.0, (acc, j) => acc + j.partnerPayoutAmount);
        final completedJobsCount = store.allPartnerJobs
            .where(
              (j) =>
                  j.status == PartnerJobStatus.paid ||
                  j.status == PartnerJobStatus.released ||
                  j.status == PartnerJobStatus.verified,
            )
            .length;
        final pendingWithdrawalTotal = store.allPartnerWithdrawals
            .where(
              (w) =>
                  w.status == PartnerWithdrawalStatus.pending ||
                  w.status == PartnerWithdrawalStatus.approved,
            )
            .fold(0.0, (acc, w) => acc + w.amount);
        final platformRevenue = store.totalPlatformMarketplaceRevenue(
          currencyCode: currency,
        );
        return Card(
          key: const Key('partner_analytics_command_card'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.insights_rounded, color: TmgColors.primaryNavy),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Partner Marketplace Analytics',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _kpiChip(
                      'Verified Workforce',
                      '${verifiedPartners.length}',
                    ),
                    _kpiChip(
                      'Escrow Held',
                      '$currency ${activeEscrowTotal.toStringAsFixed(0)}',
                    ),
                    _kpiChip('Completed Jobs', '$completedJobsCount'),
                    _kpiChip(
                      'Pending Payouts',
                      '$currency ${pendingWithdrawalTotal.toStringAsFixed(0)}',
                    ),
                    _kpiChip(
                      'TMG Revenue',
                      '$currency ${platformRevenue.toStringAsFixed(2)}',
                    ),
                  ],
                ),
                if (verifiedPartners.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Top Ranked Partners',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: TmgColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...verifiedPartners
                      .take(3)
                      .map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${p.fullName} (${p.type.label})',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Text(
                                '\u2605 ${p.averageRating.toStringAsFixed(1)} \u2022 Trust ${p.trustScore.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _kpiChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: TmgColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: TmgColors.primaryNavy,
            ),
          ),
        ],
      ),
    );
  }
}
