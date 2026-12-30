// F9 family: docs/families/F9.md
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_profile.dart';
import '../../models/partners/partner_wallet.dart';
import '../../models/partners/partner_withdrawal_request.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class PartnerHubScreen extends StatefulWidget {
  final TmgStore store;
  final PartnerProfile partner;
  final VoidCallback onSignOut;

  const PartnerHubScreen({
    super.key,
    required this.store,
    required this.partner,
    required this.onSignOut,
  });

  @override
  State<PartnerHubScreen> createState() => _PartnerHubScreenState();
}

class _PartnerHubScreenState extends State<PartnerHubScreen> {
  int _tabIndex = 0;

  PartnerProfile get _currentPartner => widget.store.allPartners.firstWhere(
    (p) => p.partnerId == widget.partner.partnerId,
    orElse: () => widget.partner,
  );

  PartnerWallet get _wallet =>
      widget.store.allPartnerWallets[_currentPartner.partnerId] ??
      PartnerWallet(
        partnerId: _currentPartner.partnerId,
        currencyCode: _currentPartner.currencyCode,
      );

  void _openWithdrawalDialog(PartnerProfile p, PartnerWallet w) {
    final amountCtrl = TextEditingController(
      text: w.availableBalance > 0 ? w.availableBalance.toStringAsFixed(2) : '',
    );
    final accountCtrl = TextEditingController(text: p.payoutAccount);
    String method = p.payoutMethod;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          scrollable: true,
          title: const Text('Request Earnings Withdrawal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Available Balance: ${w.currencyCode} ${w.availableBalance.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount (${w.currencyCode})',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'Payout Method',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Mobile Money',
                    child: Text('Mobile Money'),
                  ),
                  DropdownMenuItem(
                    value: 'Bank Transfer',
                    child: Text('Bank Transfer'),
                  ),
                  DropdownMenuItem(value: 'PayPal', child: Text('PayPal')),
                ],
                onChanged: (v) {
                  if (v != null) setDlgState(() => method = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: accountCtrl,
                decoration: const InputDecoration(
                  labelText: 'Payout Phone / Account / IBAN',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () {
                final amt = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
                final err = widget.store.requestPartnerWithdrawal(
                  partnerId: p.partnerId,
                  amount: amt,
                  payoutMethod: method,
                  payoutAccount: accountCtrl.text.trim(),
                );
                if (err != null) {
                  TmgMessenger.info(context, err);
                  return;
                }
                Navigator.of(ctx).pop();
                TmgMessenger.info(
                  context,
                  'Withdrawal request for ${w.currencyCode} ${amt.toStringAsFixed(2)} submitted.',
                );
              },
              child: const Text('Submit Withdrawal'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final p = _currentPartner;
        final w = _wallet;
        final openJobs = widget.store.allPartnerJobs
            .where((j) => j.status == PartnerJobStatus.open)
            .toList();
        final myJobs = widget.store.allPartnerJobs
            .where((j) => j.assignedPartnerId == p.partnerId)
            .toList();
        final myWithdrawals = widget.store.allPartnerWithdrawals
            .where((req) => req.partnerId == p.partnerId)
            .toList();
        return Scaffold(
          backgroundColor: const Color(0xFFF5F7FB),
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.fullName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${p.type.label} | ${p.countryCode}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: TmgColors.onBrandMuted,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Sign Out',
                onPressed: widget.onSignOut,
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [TmgColors.primaryNavy, Color(0xFF1D3B6E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.isVerified
                                ? TmgColors.statusGreen.withValues(alpha: 0.22)
                                : TmgColors.executiveGold.withValues(
                                    alpha: 0.25,
                                  ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                p.isVerified
                                    ? Icons.verified_rounded
                                    : Icons.hourglass_top_rounded,
                                size: 14,
                                color: p.isVerified
                                    ? const Color(0xFF6EE7B7)
                                    : TmgColors.executiveGold,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                p.isVerified
                                    ? 'VERIFIED PARTNER'
                                    : 'PENDING VERIFICATION',
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: TmgColors.onBrand.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              overflow: TextOverflow.ellipsis,
                              '\u2B50 ${p.averageRating.toStringAsFixed(1)} \u2022 Trust ${p.trustScore.toStringAsFixed(0)}/100',
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          p.availability.isOnline
                              ? Icons.circle
                              : Icons.pause_circle_outline,
                          size: 12,
                          color: p.availability.isOnline
                              ? const Color(0xFF6EE7B7)
                              : TmgColors.executiveGold,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            p.availability.isOnline
                                ? 'Online & Accepting Dispatch'
                                : 'Offline (Paused)',
                            style: const TextStyle(
                              color: TmgColors.onBrand,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Switch(
                          value: p.availability.isOnline,
                          activeThumbColor: const Color(0xFF6EE7B7),
                          onChanged: (val) =>
                              widget.store.updatePartnerAvailability(
                                partnerId: p.partnerId,
                                isOnline: val,
                                isAcceptingJobs: val,
                              ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          widget.store.partnerLocationTracker.isTracking
                              ? Icons.gps_fixed_rounded
                              : Icons.gps_not_fixed_rounded,
                          size: 14,
                          color: widget.store.partnerLocationTracker.isTracking
                              ? const Color(0xFF6EE7B7)
                              : TmgColors.onBrandMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.store.partnerLocationTracker.isTracking
                                ? 'Live GPS Telemetry: Broadcasting'
                                : 'Live GPS Telemetry: Paused',
                            style: const TextStyle(
                              color: TmgColors.onBrand,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Switch(
                          value: widget.store.partnerLocationTracker.isTracking,
                          activeThumbColor: const Color(0xFF6EE7B7),
                          onChanged: (enable) async {
                            if (enable) {
                              final messenger = ScaffoldMessenger.of(context);
                              final ok = await widget.store.startLivePartnerGps(
                                p.partnerId,
                              );
                              if (!mounted) return;
                              setState(() {});
                              if (!ok) {
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Enable device location permissions to broadcast live GPS.',
                                    ),
                                  ),
                                );
                              }
                            } else {
                              await widget.store.stopLivePartnerGps();
                              if (!mounted) return;
                              setState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                    if (p.complianceStatusAt(DateTime.now()) !=
                        PartnerComplianceStatus.valid) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color:
                              p.complianceStatusAt(DateTime.now()) ==
                                  PartnerComplianceStatus.expired
                              ? TmgColors.negative.withValues(alpha: 0.25)
                              : TmgColors.executiveGold.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                p.complianceStatusAt(DateTime.now()) ==
                                    PartnerComplianceStatus.expired
                                ? TmgColors.negative
                                : TmgColors.executiveGold,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color:
                                  p.complianceStatusAt(DateTime.now()) ==
                                      PartnerComplianceStatus.expired
                                  ? TmgColors.negative
                                  : TmgColors.executiveGold,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.complianceStatusAt(DateTime.now()) ==
                                        PartnerComplianceStatus.expired
                                    ? 'Compliance document expired. Renew KYC/license to accept jobs.'
                                    : 'Compliance document expiring within 30 days. Renew soon to avoid auto-suspension.',
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Text(
                      'Available Earnings Balance',
                      style: TextStyle(
                        color: TmgColors.onBrandMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${w.currencyCode} ${w.availableBalance.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: TmgColors.onBrand,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _metricPill(
                          'Escrow Hold',
                          '${w.currencyCode} ${w.pendingPayouts.toStringAsFixed(0)}',
                        ),
                        const SizedBox(width: 10),
                        _metricPill('Completed', '${p.completedJobs} jobs'),
                        const SizedBox(width: 10),
                        _metricPill(
                          'Lifetime',
                          '${w.currencyCode} ${w.lifetimeEarnings.toStringAsFixed(0)}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (p.trustScore / 100.0).clamp(0.05, 1.0),
                        minHeight: 5,
                        backgroundColor: TmgColors.onBrand54,
                        color: const Color(0xFF6EE7B7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    label: Text('Open Jobs (${openJobs.length})'),
                    icon: const Icon(Icons.work_outline),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text('My Tasks (${myJobs.length})'),
                    icon: const Icon(Icons.local_shipping_outlined),
                  ),
                  const ButtonSegment(
                    value: 2,
                    label: Text('Wallet'),
                    icon: Icon(Icons.account_balance_wallet_outlined),
                  ),
                ],
                selected: {_tabIndex},
                onSelectionChanged: (s) => setState(() => _tabIndex = s.first),
              ),
              const SizedBox(height: 14),
              if (_tabIndex == 0) ...[
                if (!p.isVerified)
                  Card(
                    color: const Color(0xFFFFFBEB),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: TmgColors.executiveGold,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your KYC ID is under review. Once approved by TMG Admin, you can accept open branch & client jobs.',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (openJobs.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'No open jobs in your area right now. Check back soon!',
                        ),
                      ),
                    ),
                  )
                else
                  ...openJobs.map(
                    (job) => Card(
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
                                    job.title,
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
                                    color: TmgColors.statusGreen.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${job.currencyCode} ${job.partnerPayoutAmount.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      color: TmgColors.statusGreen,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Pickup: ${job.pickupLocation}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.textSecondary,
                              ),
                            ),
                            Text(
                              'Dropoff: ${job.dropoffLocation}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: TmgColors.textSecondary,
                              ),
                            ),
                            if (job.platformFeePercent > 0)
                              Text(
                                'Gross ${job.currencyCode} ${job.rewardAmount.toStringAsFixed(0)} | Net Payout after ${job.platformFeePercent.toStringAsFixed(0)}% fee',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TmgColors.textSecondary,
                                ),
                              ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TmgColors.primaryNavy,
                                  foregroundColor: TmgColors.onBrand,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: p.isVerified
                                    ? () {
                                        final err = widget.store
                                            .acceptPartnerJob(
                                              jobId: job.jobId,
                                              partnerId: p.partnerId,
                                            );
                                        if (err != null) {
                                          TmgMessenger.info(context, err);
                                        } else {
                                          setState(() => _tabIndex = 1);
                                        }
                                      }
                                    : null,
                                child: const Text('Accept Job'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ] else if (_tabIndex == 1) ...[
                if (myJobs.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'You have no active tasks yet. Accept a job from Open Jobs!',
                        ),
                      ),
                    ),
                  )
                else
                  ...myJobs.map((job) {
                    final usesEscrow = job.platformFeePercent > 0;
                    Widget trailing;
                    if (job.status == PartnerJobStatus.paid) {
                      trailing = const Icon(
                        Icons.check_circle,
                        color: TmgColors.statusGreen,
                      );
                    } else if (job.status == PartnerJobStatus.pendingApproval) {
                      trailing = Chip(
                        backgroundColor: TmgColors.warningSurface,
                        label: const Text(
                          'Awaiting Escrow',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    } else if (job.status == PartnerJobStatus.disputed) {
                      trailing = Chip(
                        backgroundColor: TmgColors.negativeSurface,
                        label: const Text(
                          'Disputed',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    } else {
                      trailing = ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.statusGreen,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () async {
                          final picked = await FilePicker.pickFiles(
                            type: FileType.image,
                          );
                          if (picked.isEmpty ||
                              (picked.first.path ?? '').isEmpty) {
                            return;
                          }
                          final bytes = await File(picked.first.path!)
                              .readAsBytes();
                          final ext = (picked.first.extension ?? 'png')
                              .toLowerCase();
                          final mime = ext == 'jpg' || ext == 'jpeg'
                              ? 'image/jpeg'
                              : 'image/png';
                          final proof =
                              'data:$mime;base64,${base64Encode(Uint8List.fromList(bytes))}';
                          if (usesEscrow) {
                            widget.store.submitPartnerJobForApproval(
                              jobId: job.jobId,
                              proofPhotoUrl: proof,
                            );
                          } else {
                            widget.store.completeAndVerifyPartnerJob(
                              jobId: job.jobId,
                              proofPhotoUrl: proof,
                            );
                          }
                        },
                        child: Text(
                          usesEscrow
                              ? 'Submit Delivery Proof'
                              : 'Complete & Get Paid',
                        ),
                      );
                    }
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        title: Text(
                          job.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Status: ${job.status.name.toUpperCase()} | ${job.dropoffLocation}',
                        ),
                        trailing: trailing,
                      ),
                    );
                  }),
              ] else ...[
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Withdrawable Balance',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: TmgColors.textSecondary,
                                ),
                              ),
                              Text(
                                '${w.currencyCode} ${w.availableBalance.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              if (w.pendingPayouts > 0)
                                Text(
                                  'Escrow Pending: ${w.currencyCode} ${w.pendingPayouts.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: TmgColors.warning,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: w.availableBalance > 0
                              ? () => _openWithdrawalDialog(p, w)
                              : null,
                          icon: const Icon(Icons.outbox_rounded, size: 16),
                          label: const Text('Request Withdrawal'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (myWithdrawals.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Withdrawal Requests',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  ...myWithdrawals.map(
                    (req) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              req.status == PartnerWithdrawalStatus.paid
                              ? const Color(0xFFE6F4EA)
                              : TmgColors.warningSurface,
                          child: Icon(
                            req.status == PartnerWithdrawalStatus.paid
                                ? Icons.check_circle_outline
                                : Icons.schedule_rounded,
                            color: req.status == PartnerWithdrawalStatus.paid
                                ? TmgColors.statusGreen
                                : TmgColors.warning,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          '${req.currencyCode} ${req.amount.toStringAsFixed(2)} via ${req.payoutMethod}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${req.status.name.toUpperCase()}${req.referenceCode != null ? ' | Ref: ${req.referenceCode}' : ''}',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (w.transactions.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'No earnings transactions yet. Complete your first job to earn!',
                        ),
                      ),
                    ),
                  )
                else
                  ...w.transactions.map((tx) {
                    final isDebit = tx.amount < 0;
                    final absAmt = tx.amount.abs().toStringAsFixed(2);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isDebit
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFE6F4EA),
                          child: Icon(
                            isDebit ? Icons.arrow_upward : Icons.arrow_downward,
                            color: isDebit
                                ? TmgColors.statusRed
                                : TmgColors.statusGreen,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          isDebit
                              ? tx.sourceCategory
                              : '${tx.sourceCategory} Payout',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${tx.jobId != null ? 'Job ${tx.jobId}' : 'Ref ${tx.withdrawalRequestId ?? '-'}'} | ${tx.status}',
                        ),
                        trailing: Text(
                          '${isDebit ? '-' : '+'}${tx.currencyCode} $absAmt',
                          style: TextStyle(
                            color: isDebit
                                ? TmgColors.statusRed
                                : TmgColors.statusGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _metricPill(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: TmgColors.onBrand.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: TmgColors.onBrandMuted,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: TmgColors.onBrand,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
