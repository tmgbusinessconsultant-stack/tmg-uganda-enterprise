// F2 family: docs/families/F2.md
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/bos_architecture.dart';
import '../../widgets/country_phone_field.dart';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/sacco_model.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class SaccoManagementScreen extends StatefulWidget {
  final TmgStore store;
  const SaccoManagementScreen({super.key, required this.store});

  @override
  State<SaccoManagementScreen> createState() => _SaccoManagementScreenState();
}

class _SaccoManagementScreenState extends State<SaccoManagementScreen> {
  int _tab = 0;
  String _q = '';

  Future<void> _notifyMemberWhatsApp(dynamic m) async {
    final digits = m.phone.toString().replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'TMG SACCO & Microfinance Statement\n'
        'Member: ${m.fullName} (${m.memberNumber})\n'
        'Share Capital: ${widget.store.formatMoney(m.shareCapitalUGX)}\n'
        'Savings Balance: ${widget.store.formatMoney(m.savingsBalanceUGX)}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      TmgMessenger.info(
        context,
        'Prepared member statement for ${m.fullName} (${m.memberNumber})',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!BosGovernanceGuard.isModuleAllowed(
      widget.store.activeBusiness.businessType,
      'sacco',
    )) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text('Sector Module Restricted'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'SACCO Savings & Loans is only active for registered SACCO & Microfinance organizations.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ),
      );
    }
    final members = widget.store.saccoMembers
        .where(
          (m) =>
              _q.isEmpty ||
              '${m.fullName} ${m.memberNumber} ${m.phone}'
                  .toLowerCase()
                  .contains(_q),
        )
        .toList();
    final loans = widget.store.saccoLoans
        .where((l) => _q.isEmpty || l.memberName.toLowerCase().contains(_q))
        .toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'SACCO Savings & Loans Module',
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
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.groups, size: 16),
                    label: Text('Members & Savings (${members.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.account_balance, size: 16),
                    label: Text('Loans (${loans.length})'),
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
                TextField(
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search name, member no, phone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                if (_tab == 0) ...[
                  Card(
                    color: TmgColors.infoSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TOTAL POOL (SAVINGS + SHARES)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.store.formatMoney(
                                    widget.store.totalSaccoSavingsUGX,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: TmgColors.statusGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: TmgColors.onBrand,
                            ),
                            onPressed: () => _showAddMemberDialog(context),
                            icon: const Icon(Icons.person_add, size: 20),
                            label: const Text('New Member'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (members.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _q.isNotEmpty ? 'No members match your search.' : 'No SACCO members registered yet. Tap "+ New Member" to onboard members and track daily/weekly/monthly savings.',
                        ),
                      ),
                    )
                  else
                    ...members.map(
                      (m) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: TmgColors.primaryNavy,
                                    child: Text(
                                      m.memberNumber.replaceAll('SAC-', ''),
                                      style: const TextStyle(
                                        color: TmgColors.accentGold,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${m.fullName} (${m.memberNumber})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Phone: ${m.phone.isEmpty ? "N/A" : m.phone} \u2022 ID: ${m.nin.isEmpty ? "N/A" : m.nin}\n'
                                'Shares: ${widget.store.formatMoney(m.shareCapitalUGX)} \u2022 Savings: ${widget.store.formatMoney(m.savingsBalanceUGX)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TmgColors.statusGreen,
                                      foregroundColor: TmgColors.onBrand,
                                    ),
                                    onPressed: () =>
                                        _showSavingsTxDialog(context, m),
                                    icon: const Icon(Icons.savings, size: 16),
                                    label: const Text(
                                      'Deposit / Withdraw',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _notifyMemberWhatsApp(m),
                                    icon: const Icon(
                                      Icons.chat,
                                      size: 16,
                                      color: TmgColors.statusGreen,
                                    ),
                                    label: const Text(
                                      'Send Statement',
                                      style: TextStyle(fontSize: 12),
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
                if (_tab == 1) ...[
                  Card(
                    color: TmgColors.warningSurface,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'OUTSTANDING LOAN PORTFOLIO',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.store.formatMoney(
                                    widget.store.totalSaccoLoanDueUGX,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.statusGreen,
                              foregroundColor: TmgColors.onBrand,
                            ),
                            onPressed: () => _showIssueLoanDialog(context),
                            icon: const Icon(Icons.add_card, size: 20),
                            label: const Text('Issue Loan'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (loans.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No SACCO loans issued yet. Tap "Issue Loan" to calculate interest automatically and track member repayments.',
                        ),
                      ),
                    )
                  else
                    ...loans.map(
                      (l) => Card(
                        child: ListTile(
                          leading: Icon(
                            l.isFullyPaid
                                ? Icons.check_circle
                                : (l.isOverdue
                                      ? Icons.warning
                                      : Icons.pending_actions),
                            color: l.isFullyPaid
                                ? TmgColors.statusGreen
                                : (l.isOverdue
                                      ? TmgColors.statusRed
                                      : TmgColors.warning),
                          ),
                          title: Text(
                            '${l.memberName} \u2022 Principal: ${widget.store.formatMoney(l.principalUGX)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            'Rate: ${l.interestRatePercent.toStringAsFixed(1)}% (${l.durationMonths}m) \u2022 Total Due: ${widget.store.formatMoney(l.totalPayableUGX)}\n'
                            'Repaid: ${widget.store.formatMoney(l.amountRepaidUGX)} \u2022 Balance: ${widget.store.formatMoney(l.balanceRemainingUGX)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: l.isFullyPaid
                                  ? FontWeight.w400
                                  : FontWeight.w700,
                              color: l.isFullyPaid
                                  ? TmgColors.statusGreen
                                  : TmgColors.textPrimary,
                            ),
                          ),
                          isThreeLine: true,
                          trailing: l.isFullyPaid
                              ? const Chip(
                                  label: Text(
                                    'PAID',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                )
                              : IconButton(
                                  tooltip: 'Record Loan Repayment',
                                  icon: const Icon(
                                    Icons.payments,
                                    color: TmgColors.primaryNavy,
                                  ),
                                  onPressed: () =>
                                      _showRepayLoanDialog(context, l),
                                ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddMemberDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ninCtrl = TextEditingController();
    final sharesCtrl = TextEditingController(text: '0');
    final savingsCtrl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('+ Register SACCO Member'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Member Full Name *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            CountryPhoneField(
              controller: phoneCtrl,
              marketConfig: widget.store.marketConfig,
              initialDialCode: widget.store.activeBusiness.dialCode,
              labelText: 'Member Phone (Optional)',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ninCtrl,
              decoration: const InputDecoration(
                labelText: 'National ID / NIN',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: sharesCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Initial Share Capital ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: savingsCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Opening Savings Deposit ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) {
                TmgMessenger.error(context, 'Enter member full name.');
                return;
              }
              widget.store.addSaccoMember(
                fullName: nameCtrl.text,
                phone: phoneCtrl.text,
                nin: ninCtrl.text,
                initialSharesUGX: double.tryParse(sharesCtrl.text) ?? 0,
                initialSavingsUGX: double.tryParse(savingsCtrl.text) ?? 0,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Register Member'),
          ),
        ],
      ),
    );
  }

  void _showSavingsTxDialog(BuildContext context, SaccoMemberModel member) {
    final amtCtrl = TextEditingController();
    bool isDeposit = true;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          scrollable: true,
          title: Text('Savings: ${member.fullName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isDeposit ? 'Savings Deposit (+)' : 'Savings Withdrawal (-)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                value: isDeposit,
                onChanged: (v) => setDlgState(() => isDeposit = v),
              ),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount (${widget.store.currencyCode}) *',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.statusGreen,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () {
                final err = widget.store.recordSaccoSavings(
                  memberId: member.id,
                  amountUGX: double.tryParse(amtCtrl.text) ?? 0,
                  isDeposit: isDeposit,
                );
                if (err != null) {
                  TmgMessenger.error(context, err);
                  return;
                }
                setState(() {});
                Navigator.pop(ctx);
              },
              child: const Text('Save Transaction'),
            ),
          ],
        ),
      ),
    );
  }

  void _showIssueLoanDialog(BuildContext context) {
    final members = widget.store.saccoMembers;
    if (members.isEmpty) {
      TmgMessenger.info(context, 'Register at least one SACCO member first.');
      return;
    }
    var selectedMember = members.first;
    final principalCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '10');
    final monthsCtrl = TextEditingController(text: '3');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('Issue SACCO Loan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField(
              isExpanded: true,
              initialValue: selectedMember,
              decoration: const InputDecoration(
                labelText: 'Borrower Member',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: members
                  .map(
                    (m) => DropdownMenuItem(
                      value: m,
                      child: Text('${m.fullName} (${m.memberNumber})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) selectedMember = v;
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: principalCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Loan Principal () *',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: rateCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Interest Rate (%)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: monthsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Duration (Months)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () {
              final err = widget.store.issueSaccoLoan(
                memberId: selectedMember.id,
                principalUGX: double.tryParse(principalCtrl.text) ?? 0,
                interestRatePercent: double.tryParse(rateCtrl.text) ?? 10,
                durationMonths: int.tryParse(monthsCtrl.text) ?? 3,
              );
              if (err != null) {
                TmgMessenger.error(context, err);
                return;
              }
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Approve & Disburse'),
          ),
        ],
      ),
    );
  }

  void _showRepayLoanDialog(BuildContext context, SaccoLoanModel loan) {
    final payCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: Text('Loan Repayment: ${loan.memberName}'),
        content: TextField(
          controller: payCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Repayment Amount (${widget.store.currencyCode}) *',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.statusGreen,
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () {
              final err = widget.store.recordSaccoLoanRepayment(
                loanId: loan.id,
                paymentUGX: double.tryParse(payCtrl.text) ?? 0,
              );
              if (err != null) {
                TmgMessenger.error(context, err);
                return;
              }
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Record Payment'),
          ),
        ],
      ),
    );
  }
}
