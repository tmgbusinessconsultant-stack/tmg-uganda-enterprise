import '../platform_v2/services/subscription_payment_service.dart';
import '../platform_v2/services/tmg_platform_v2_service.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/personal_finance_models.dart';
import '../../services/automation/personal_automation_service.dart';
import '../../services/intelligence/personal_finance_intelligence_service.dart';
import '../../services/governance/tmg_dynamic_quota_service.dart';
import '../../services/offline/tmg_store.dart';
import '../ai_center/presentation/tmg_ai_center_screen.dart';
import '../unified_agenda/presentation/unified_agenda_sheet.dart';
import '../unified_agenda/services/unified_agenda_engine.dart';

import '../../widgets/tmg_messenger.dart';

class PersonalWorkspaceShell extends StatefulWidget {
  final TmgStore store;
  final String userId;
  final VoidCallback? onUpgradePressed;

  const PersonalWorkspaceShell({
    super.key,
    required this.store,
    required this.userId,
    this.onUpgradePressed,
  });

  @override
  State<PersonalWorkspaceShell> createState() => _PersonalWorkspaceShellState();
}

class _PersonalWorkspaceShellState extends State<PersonalWorkspaceShell> {
  int _tabIndex = 0;
  String _docSearch = '';
  String _docFolder = 'All';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.store.personalWalletsForUser(widget.userId).isEmpty) {
        widget.store.addPersonalWallet(
          name: 'Primary Wallet',
          type: 'Cash',
          currencyCode: widget.store.currencyCode,
          initialBalance: 0,
          userId: widget.userId,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [TmgColors.primaryNavy, Color(0xFF1A3A5C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 16,
                          backgroundColor: TmgColors.executiveGold,
                          child: Icon(
                            Icons.person,
                            size: 20,
                            color: TmgColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome back, ${widget.store.loggedInUserName.trim().isNotEmpty ? widget.store.loggedInUserName.trim() : "Personal Member"}',
                                style: const TextStyle(
                                  color: TmgColors.onBrand,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const Text(
                                'Private Personal Space \u2022 Wallets, Vault & AI Studio',
                                style: TextStyle(
                                  color: TmgColors.onBrandMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Unified Agenda & Calendar',
                          onPressed: () => showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) =>
                                UnifiedAgendaSheet(store: widget.store),
                          ),
                          icon: Badge.count(
                            count: UnifiedAgendaEngine.urgentCount(
                              widget.store,
                            ),
                            isLabelVisible:
                                UnifiedAgendaEngine.urgentCount(widget.store) >
                                0,
                            child: const Icon(
                              Icons.calendar_month_rounded,
                              color: TmgColors.onBrand,
                              size: 20,
                            ),
                          ),
                        ),
                        if (widget.onUpgradePressed != null)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              backgroundColor: TmgColors.surface.withValues(
                                alpha: 0.14,
                              ),
                              foregroundColor: TmgColors.executiveGold,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            onPressed: widget.onUpgradePressed,
                            icon: const Icon(Icons.rocket_launch, size: 14),
                            label: Text(
                              MediaQuery.sizeOf(context).width < 380
                                  ? 'Business'
                                  : 'Start Business',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                color: TmgColors.onBrand,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _navChip(0, Icons.account_balance_wallet, 'Finance Hub'),
                      const SizedBox(width: 8),
                      _navChip(1, Icons.folder_special, 'Document Vault'),
                      const SizedBox(width: 8),
                      _navChip(2, Icons.auto_awesome, 'AI Studio'),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildFinanceTab(context),
                    _buildVaultTab(context),
                    if (_tabIndex == 2)
                      TmgAiCenterScreen(store: widget.store)
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _navChip(int index, IconData icon, String label) {
    final selected = _tabIndex == index;
    return ChoiceChip(
      selected: selected,
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? TmgColors.onBrand : TmgColors.primaryNavy,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: selected ? TmgColors.onBrand : TmgColors.primaryNavy,
        ),
      ),
      selectedColor: TmgColors.primaryNavy,
      backgroundColor: TmgColors.bgLight,
      onSelected: (_) => setState(() => _tabIndex = index),
    );
  }

  Widget _buildFinanceTab(BuildContext context) {
    final wallets = widget.store.personalWalletsForUser(widget.userId);
    final txs = widget.store
        .personalTransactionsForUser(widget.userId)
        .reversed
        .toList();
    final goals = widget.store.personalGoalsForUser(widget.userId);
    final debts = widget.store.personalDebtsForUser(widget.userId);
    final netWorth = widget.store.personalNetWorth(widget.userId);
    final cur = wallets.isNotEmpty
        ? wallets.first.currencyCode
        : widget.store.currencyCode;

    final totalIncome = txs
        .where((t) => t.type == 'income')
        .fold<double>(0.0, (acc, t) => acc + t.amount);
    final totalExpense = txs
        .where((t) => t.type == 'expense')
        .fold<double>(0.0, (acc, t) => acc + t.amount);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: TmgColors.primaryNavy,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PERSONAL NET WORTH',
                  style: TextStyle(
                    color: TmgColors.onBrandMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$cur ${netWorth.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: TmgColors.onBrand,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Income: $cur ${totalIncome.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: TmgColors.positive,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Expenses: $cur ${totalExpense.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: TmgColors.executiveGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              onPressed: () => _showAddTransactionDialog(context, wallets),
              icon: const Icon(Icons.add_circle_outline, size: 20),
              label: const Text('Log Transaction'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showConnectExternalAccountDialog(context, cur),
              icon: const Icon(Icons.link_rounded, size: 20),
              label: const Text('Connect PayPal / Bank / Card'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showAddWalletDialog(context),
              icon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
              label: const Text('Add Wallet'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showAddGoalDialog(context, cur),
              icon: const Icon(Icons.flag_outlined, size: 20),
              label: const Text('Add Goal'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showAddDebtDialog(context, cur),
              icon: const Icon(Icons.handshake_outlined, size: 20),
              label: const Text('Add Debt'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Wallets',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        ...wallets.map(
          (w) => Card(
            child: ListTile(
              onTap: () => _showEditWalletDialog(context, w),
              leading: CircleAvatar(
                backgroundColor: w.provider == 'paypal'
                    ? const Color(0xFF003087)
                    : (w.provider == 'card'
                          ? const Color(0xFF1E293B)
                          : TmgColors.activeSurface),
                child: Icon(
                  w.provider == 'paypal'
                      ? Icons.account_balance_wallet_rounded
                      : (w.provider == 'bank'
                            ? Icons.account_balance_rounded
                            : (w.provider == 'card'
                                  ? Icons.credit_card_rounded
                                  : Icons.wallet)),
                  color: (w.provider == 'paypal' || w.provider == 'card')
                      ? TmgColors.onBrand
                      : TmgColors.primaryNavy,
                  size: 19,
                ),
              ),
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      w.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (w.isLinkedExternal) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: w.isVerified
                            ? TmgColors.positive.withValues(alpha: 0.14)
                            : TmgColors.executiveGold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        w.provider.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: w.isVerified
                              ? TmgColors.statusGreen
                              : TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              subtitle: Text(
                w.subtitleLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(
                '${w.currencyCode} ${w.balance.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Savings Goals',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (goals.isEmpty)
          const Text(
            'No savings goals yet. Tap "Add Goal" to start tracking.',
            style: TextStyle(color: TmgColors.textMuted, fontSize: 12),
          ),
        const SizedBox(height: 12),
        Builder(
          builder: (context) {
            final aiInsights =
                PersonalFinanceIntelligenceService.generateInsights(
                  transactions: txs,
                  debts: debts,
                  goals: goals,
                  currencyCode: cur,
                );
            final leaks =
                PersonalFinanceIntelligenceService.detectSubscriptionLeaks(txs);
            if (aiInsights.isEmpty && leaks.isEmpty) {
              return const SizedBox.shrink();
            }
            return Card(
              color: TmgColors.bgLight,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.psychology,
                          color: TmgColors.primaryNavy,
                          size: 20,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'AI Finance Insights & Leak Detector',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...aiInsights
                        .take(2)
                        .map(
                          (ins) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '- ${ins.title}: ${ins.recommendation}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
        ...goals.map(
          (g) => Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _showContributeGoalDialog(context, g, wallets),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${g.currencyCode} ${g.savedAmount.toStringAsFixed(0)} / ${g.targetAmount.toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 6),
                        TextButton.icon(
                          onPressed: () =>
                              _showContributeGoalDialog(context, g, wallets),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Contribute'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: g.progressRatio.clamp(0.0, 1.0),
                      minHeight: 8,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Debts & Loans',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (debts.isEmpty)
          const Text(
            'No personal debts or loans tracked.',
            style: TextStyle(color: TmgColors.textMuted, fontSize: 12),
          ),
        ...debts.map(
          (d) => Card(
            child: ListTile(
              onTap: d.remainingAmount > 0
                  ? () => _showSettleDebtDialog(context, d, wallets)
                  : null,
              leading: Icon(
                d.direction == 'owed_to_me'
                    ? Icons.arrow_downward
                    : Icons.arrow_upward,
                color: d.direction == 'owed_to_me'
                    ? TmgColors.positive
                    : TmgColors.negative,
              ),
              title: Text(
                d.counterparty,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                d.direction == 'owed_to_me' ? 'Owed to me' : 'Owed by me',
              ),
              trailing: Text(
                '${d.currencyCode} ${d.remainingAmount.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Recent Personal Transactions',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (txs.isEmpty)
          const Text(
            'No transactions recorded yet.',
            style: TextStyle(color: TmgColors.textMuted, fontSize: 12),
          ),
        ...txs
            .take(15)
            .map(
              (t) => Card(
                child: ListTile(
                  leading: Icon(
                    t.type == 'income' ? Icons.south_west : Icons.north_east,
                    color: t.type == 'income'
                        ? TmgColors.positive
                        : TmgColors.warning,
                  ),
                  title: Text(
                    '${t.category}${t.note.isNotEmpty ? " ? ${t.note}" : ""}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  trailing: Text(
                    '${t.type == 'income' ? '+' : '-'}${t.currencyCode} ${t.amount.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: t.type == 'income'
                          ? TmgColors.positive
                          : TmgColors.negative,
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildVaultTab(BuildContext context) {
    final docs = widget.store.vaultDocumentsForScope(
      scope: 'personal',
      ownerId: widget.userId,
    );
    final spec = TmgDynamicQuotaService.resolveTier(
      widget.store.activePersonalTier,
    );
    final now = DateTime.now();
    final scansThisMonth = docs
        .where(
          (d) =>
              d.isScannedOcr &&
              d.createdAt.year == now.year &&
              d.createdAt.month == now.month,
        )
        .length;
    final filtered = docs.where((d) {
      if (_docFolder != 'All' && d.folder != _docFolder) return false;
      if (_docSearch.trim().isNotEmpty) {
        final q = _docSearch.trim().toLowerCase();
        if (!d.title.toLowerCase().contains(q) &&
            !d.extractedText.toLowerCase().contains(q) &&
            !d.tags.any((t) => t.toLowerCase().contains(q))) {
          return false;
        }
      }
      return true;
    }).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Plan: ${spec.displayName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    if (!spec.isUnlimitedDocuments)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: widget.onUpgradePressed,
                        child: const Text(
                          'Upgrade to Premium (\$9/mo)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  spec.isUnlimitedDocuments
                      ? 'Documents: ${docs.length} (Unlimited) \u2022 Monthly OCR Scans: $scansThisMonth (Unlimited)'
                      : 'Documents: ${docs.length} / ${spec.maxDocuments} \u2022 Monthly OCR Scans: $scansThisMonth / ${spec.maxScansPerMonth}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: TmgColors.textMuted,
                  ),
                ),
                if (!spec.isUnlimitedDocuments) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (docs.length / spec.maxDocuments).clamp(0.0, 1.0),
                    minHeight: 7,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              onPressed: () => _showOcrScanDialog(context),
              icon: const Icon(Icons.document_scanner_outlined, size: 20),
              label: const Text('Scan Receipt (OCR + Auto-Expense)'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showAddDocumentDialog(context),
              icon: const Icon(Icons.upload_file, size: 20),
              label: const Text('Add Document'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Full-content search across titles, tags & OCR text...',
          ),
          onChanged: (v) => setState(() => _docSearch = v),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children:
                ['All', 'General', 'Receipts', 'IDs & Legal', 'Tax & Finance']
                    .map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(f),
                          selected: _docFolder == f,
                          onSelected: (_) => setState(() => _docFolder = f),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No documents match your filter.',
                style: TextStyle(color: TmgColors.textMuted),
              ),
            ),
          ),
        ...filtered.reversed.map(
          (doc) => Card(
            child: ListTile(
              onTap: () => _showVaultDocumentDetailDialog(context, doc),
              leading: Icon(
                doc.isScannedOcr ? Icons.receipt_long : Icons.description,
                color: TmgColors.primaryNavy,
              ),
              title: Text(
                doc.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${doc.folder}${doc.extractedText.isNotEmpty ? " ? ${doc.extractedText}" : ""}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: doc.isScannedOcr
                  ? const Chip(
                      label: Text('OCR', style: TextStyle(fontSize: 11)),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  String _detectCardBrand(String digits) {
    if (digits.startsWith('4')) return 'Visa';
    if (RegExp(r'^(5[1-5]|222[1-9]|22[3-9]|2[3-6]|27[01]|2720)')
        .hasMatch(digits)) {
      return 'Mastercard';
    }
    if (RegExp(r'^3[47]').hasMatch(digits)) return 'American Express';
    if (digits.startsWith('62')) return 'UnionPay';
    if (RegExp(r'^(6011|65|64[4-9])').hasMatch(digits)) return 'Discover';
    return 'Card';
  }

  Future<void> _showConnectExternalAccountDialog(
    BuildContext context,
    String defaultCurrency,
  ) async {
    String selectedKind = 'paypal';
    String currency = defaultCurrency;
    final paypalEmailCtrl = TextEditingController();
    final paypalPayerIdCtrl = TextEditingController();
    final bankNameCtrl = TextEditingController();
    final bankIbanCtrl = TextEditingController();
    final cardHolderCtrl = TextEditingController();
    final cardNumberCtrl = TextEditingController();
    final cardExpiryCtrl = TextEditingController();
    final openingBalCtrl = TextEditingController(text: '0');
    bool verifyPayPalLive = false;
    bool busy = false;
    String? errorMsg;

    const currencies = [
      'USD',
      'QAR',
      'AED',
      'SAR',
      'EUR',
      'GBP',
      'UGX',
      'KES',
      'INR',
    ];

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setD) {
            final rawDigits = cardNumberCtrl.text.replaceAll(RegExp(r'\D'), '');
            final detectedBrand = _detectCardBrand(rawDigits);

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 18,
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.link_rounded,
                    color: TmgColors.primaryNavy,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Connect PayPal, Bank or Card',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'paypal',
                          icon: Icon(Icons.account_balance_wallet, size: 16),
                          label: Text('PayPal', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment(
                          value: 'bank',
                          icon: Icon(Icons.account_balance, size: 16),
                          label: Text('Bank', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment(
                          value: 'card',
                          icon: Icon(Icons.credit_card, size: 16),
                          label: Text('Card', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      selected: {selectedKind},
                      onSelectionChanged: (s) => setD(() {
                        selectedKind = s.first;
                        errorMsg = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    if (selectedKind == 'paypal') ...[
                      TextField(
                        controller: paypalEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'PayPal Account Email *',
                          hintText: 'you@example.com',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: paypalPayerIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'PayPal Merchant / Payer ID (Optional)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: verifyPayPalLive,
                        onChanged: (v) =>
                            setD(() => verifyPayPalLive = v ?? false),
                        title: const Text(
                          'Verify live via PayPal Checkout (USD 1.00 authorization)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (selectedKind == 'bank') ...[
                      TextField(
                        controller: bankNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Bank Name *',
                          hintText: 'e.g., QNB, CBQ, Stanbic, Equity, HSBC',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: bankIbanCtrl,
                        decoration: const InputDecoration(
                          labelText: 'IBAN or Account Number *',
                          hintText: 'Only last 4 digits are stored',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                    if (selectedKind == 'card') ...[
                      TextField(
                        controller: cardNumberCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setD(() {}),
                        decoration: InputDecoration(
                          labelText: 'Card Number (Visa / MC / Amex / Mada) *',
                          hintText: '4XXX XXXX XXXX XXXX',
                          suffixText: rawDigits.isNotEmpty
                              ? detectedBrand
                              : null,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: cardExpiryCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Expiry (MM/YY) *',
                                hintText: '08/28',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: cardHolderCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Name on Card',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'PCI-DSS Safe: Full card digits are never stored\u2014only card brand & last 4 digits are saved.',
                        style: TextStyle(
                          fontSize: 11,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String>(
                            initialValue: currencies.contains(currency)
                                ? currency
                                : 'USD',
                            decoration: const InputDecoration(
                              labelText: 'Currency',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: currencies
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setD(() => currency = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: openingBalCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Current Balance',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: TmgColors.statusRed,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: busy
                      ? null
                      : () async {
                          final bal =
                              double.tryParse(openingBalCtrl.text.trim()) ??
                              0.0;
                          try {
                            if (selectedKind == 'paypal') {
                              final email = paypalEmailCtrl.text.trim();
                              if (email.isEmpty || !email.contains('@')) {
                                setD(
                                  () => errorMsg =
                                      'Enter a valid PayPal email address.',
                                );
                                return;
                              }
                              setD(() => busy = true);
                              String? approvalUrl;
                              if (verifyPayPalLive) {
                                final v2 = TmgPlatformV2Service.instance;
                                final user = v2.activeUser;
                                if (user != null) {
                                  final res = await SubscriptionPaymentService
                                      .instance
                                      .createPayPalCheckoutOrder(
                                        user: user,
                                        targetPlan: v2.activePlan,
                                        billingCycle: 'monthly',
                                        usdAmount: 1.0,
                                        displayAmount: 1.0,
                                        displayCurrency: 'USD',
                                      );
                                  if (res.error != null &&
                                      res.error!.isNotEmpty) {
                                    if (ctx.mounted) {
                                      setD(() {
                                        busy = false;
                                        errorMsg = res.error;
                                      });
                                    }
                                    return;
                                  }
                                  approvalUrl = res.approvalUrl;
                                }
                              }
                              widget.store.addPersonalWallet(
                                name: 'PayPal ($email)',
                                type: 'PayPal',
                                currencyCode: currency,
                                initialBalance: bal,
                                provider: 'paypal',
                                institutionName: 'PayPal',
                                accountHandle: email,
                                accountMask: paypalPayerIdCtrl.text.trim(),
                                isVerified: !verifyPayPalLive,
                                userId: widget.userId,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (approvalUrl != null &&
                                  approvalUrl.isNotEmpty) {
                                final uri = Uri.tryParse(approvalUrl);
                                if (uri != null) {
                                  await launchUrl(
                                    uri,
                                    mode: kIsWeb
                                        ? LaunchMode.platformDefault
                                        : LaunchMode.externalApplication,
                                  );
                                }
                              }
                              return;
                            }
                            if (selectedKind == 'bank') {
                              final bankName = bankNameCtrl.text.trim();
                              final cleanAcct = bankIbanCtrl.text.replaceAll(
                                RegExp(r'\s+'),
                                '',
                              );
                              if (bankName.isEmpty || cleanAcct.length < 4) {
                                setD(
                                  () => errorMsg = 'Enter bank name and at least 4 account/IBAN characters.',
                                );
                                return;
                              }
                              final last4 = cleanAcct.substring(
                                cleanAcct.length - 4,
                              );
                              widget.store.addPersonalWallet(
                                name:
                                    '$bankName (\u2022\u2022\u2022\u2022 $last4)',
                                type: 'Bank',
                                currencyCode: currency,
                                initialBalance: bal,
                                provider: 'bank',
                                institutionName: bankName,
                                accountMask: last4,
                                isVerified: true,
                                userId: widget.userId,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              return;
                            }
                            final digitsOnly = cardNumberCtrl.text.replaceAll(
                              RegExp(r'\D'),
                              '',
                            );
                            if (digitsOnly.length < 13 ||
                                digitsOnly.length > 19) {
                              setD(
                                () => errorMsg =
                                    'Enter a valid 13-19 digit card number.',
                              );
                              return;
                            }
                            final exp = cardExpiryCtrl.text.trim();
                            if (!RegExp(r'^(0[1-9]|1[0-2])/\d{2}$')
                                .hasMatch(exp)) {
                              setD(
                                () => errorMsg = 'Enter valid expiry date as MM/YY (e.g. 08/28).',
                              );
                              return;
                            }
                            final last4 = digitsOnly.substring(
                              digitsOnly.length - 4,
                            );
                            final brand = _detectCardBrand(digitsOnly);
                            cardNumberCtrl.clear();
                            widget.store.addPersonalWallet(
                              name: '$brand \u2022\u2022\u2022\u2022 $last4',
                              type: 'Card',
                              currencyCode: currency,
                              initialBalance: bal,
                              provider: 'card',
                              institutionName: brand,
                              accountMask: last4,
                              cardBrand: brand,
                              expiryLabel: exp,
                              isVerified: true,
                              userId: widget.userId,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            if (ctx.mounted) {
                              setD(() {
                                busy = false;
                                errorMsg = 'Connection failed: $e';
                              });
                            }
                          }
                        },
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: Text(busy ? 'Connecting...' : 'Connect Account'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      paypalEmailCtrl.dispose();
      paypalPayerIdCtrl.dispose();
      bankNameCtrl.dispose();
      bankIbanCtrl.dispose();
      cardHolderCtrl.dispose();
      cardNumberCtrl.dispose();
      cardExpiryCtrl.dispose();
      openingBalCtrl.dispose();
    }
  }

  Future<void> _showAddWalletDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    String type = 'Bank';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Personal Wallet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Wallet Name'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField(
              value: type,
              items: [
                'Cash',
                'Bank',
                'MobileMoney',
                'Savings',
                'Card',
              ].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => type = v ?? 'Bank',
              decoration: const InputDecoration(labelText: 'Account Type'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: balCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Opening Balance'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.store.addPersonalWallet(
                name: nameCtrl.text,
                type: type,
                currencyCode: widget.store.currencyCode,
                initialBalance: double.tryParse(balCtrl.text) ?? 0,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddTransactionDialog(
    BuildContext context,
    List<PersonalWallet> wallets,
  ) async {
    if (wallets.isEmpty) return;
    String selectedWalletId = wallets.first.id;
    String type = 'expense';
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Personal Transaction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField(
              value: selectedWalletId,
              items: wallets
                  .map(
                    (w) => DropdownMenuItem(value: w.id, child: Text(w.name)),
                  )
                  .toList(),
              onChanged: (v) => selectedWalletId = v ?? selectedWalletId,
              decoration: const InputDecoration(labelText: 'Wallet'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField(
              value: type,
              items: const [
                DropdownMenuItem(value: 'expense', child: Text('Expense')),
                DropdownMenuItem(value: 'income', child: Text('Income')),
              ],
              onChanged: (v) => type = v ?? 'expense',
              decoration: const InputDecoration(labelText: 'Type'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Merchant / Note (Auto-categorized)',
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
            onPressed: () {
              final amt = double.tryParse(amountCtrl.text) ?? 0;
              final cat = PersonalAutomationService.suggestCategory(
                noteCtrl.text,
                type: type,
              );
              widget.store.recordPersonalTransaction(
                walletId: selectedWalletId,
                type: type,
                amount: amt,
                category: cat,
                note: noteCtrl.text.trim(),
                userId: widget.userId,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Record'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddGoalDialog(
    BuildContext context,
    String currencyCode,
  ) async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final savedCtrl = TextEditingController(text: '0');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Savings Goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Goal Title'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Target Amount'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: savedCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Already Saved'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.store.addPersonalGoal(
                title: titleCtrl.text,
                targetAmount: double.tryParse(targetCtrl.text) ?? 0,
                savedAmount: double.tryParse(savedCtrl.text) ?? 0,
                currencyCode: currencyCode,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddDebtDialog(
    BuildContext context,
    String currencyCode,
  ) async {
    final partyCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    String direction = 'owed_by_me';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Track Personal Debt / Loan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: partyCtrl,
              decoration: const InputDecoration(
                labelText: 'Person / Institution',
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField(
              value: direction,
              items: const [
                DropdownMenuItem(
                  value: 'owed_by_me',
                  child: Text('Owed by me'),
                ),
                DropdownMenuItem(
                  value: 'owed_to_me',
                  child: Text('Owed to me'),
                ),
              ],
              onChanged: (v) => direction = v ?? 'owed_by_me',
              decoration: const InputDecoration(labelText: 'Direction'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.store.addPersonalDebt(
                counterparty: partyCtrl.text,
                direction: direction,
                principalAmount: double.tryParse(amtCtrl.text) ?? 0,
                currencyCode: currencyCode,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddDocumentDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final textCtrl = TextEditingController();
    String folder = 'General';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Document to Vault'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Document Title'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField(
              value: folder,
              items: [
                'General',
                'Receipts',
                'IDs & Legal',
                'Tax & Finance',
              ].map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
              onChanged: (v) => folder = v ?? 'General',
              decoration: const InputDecoration(labelText: 'Folder'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: textCtrl,
              decoration: const InputDecoration(
                labelText: 'Summary / Searchable Notes',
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
            onPressed: () {
              final res = widget.store.addVaultDocument(
                title: titleCtrl.text,
                scope: 'personal',
                ownerId: widget.userId,
                folder: folder,
                extractedText: textCtrl.text,
              );
              Navigator.pop(ctx);
              if (!res.allowed && mounted) {
                _showQuotaBlockedSnackBar(
                  context,
                  res.blockReason ?? 'Quota reached',
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showOcrScanDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final ocrCtrl = TextEditingController();
    bool autoLogExpense = true;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('OCR Receipt & Document Scan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Receipt / Scan Title',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ocrCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText:
                      'Captured OCR Text (e.g. Carrefour Total: USD 45.50)',
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: autoLogExpense,
                title: const Text(
                  'Auto-log detected amount as expense',
                  style: TextStyle(fontSize: 12),
                ),
                onChanged: (v) =>
                    setDialogState(() => autoLogExpense = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final wallets = widget.store.personalWalletsForUser(
                  widget.userId,
                );
                final res = PersonalAutomationService.ingestScannedReceipt(
                  store: widget.store,
                  userId: widget.userId,
                  title: titleCtrl.text.trim().isEmpty
                      ? 'Scanned Receipt'
                      : titleCtrl.text.trim(),
                  ocrText: ocrCtrl.text,
                  autoExpenseWalletId: autoLogExpense && wallets.isNotEmpty
                      ? wallets.first.id
                      : null,
                );
                Navigator.pop(ctx);
                if (!res.quotaResult.allowed && mounted) {
                  _showQuotaBlockedSnackBar(
                    context,
                    res.quotaResult.blockReason ??
                        'Monthly OCR scan quota reached',
                  );
                }
              },
              child: const Text('Process Scan'),
            ),
          ],
        ),
      ),
    );
  }

  void _showQuotaBlockedSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: 'Upgrade',
          onPressed: () => widget.onUpgradePressed?.call(),
        ),
      ),
    );
  }

  Future<void> _showEditWalletDialog(
    BuildContext context,
    PersonalWallet wallet,
  ) async {
    final nameCtrl = TextEditingController(text: wallet.name);
    final balCtrl = TextEditingController(
      text: wallet.balance.toStringAsFixed(2),
    );
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manage Personal Wallet'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Wallet Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: balCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Adjusted Balance (${wallet.currencyCode})',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              final err = widget.store.deletePersonalWallet(
                walletId: wallet.id,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
              if (!mounted) return;
              TmgMessenger.error(
                context,
                err ?? 'Wallet "${wallet.name}" removed.',
              );
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: TmgColors.statusRed),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final parsedBal = double.tryParse(balCtrl.text);
              widget.store.editPersonalWallet(
                walletId: wallet.id,
                name: nameCtrl.text,
                balance: parsedBal,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
              if (!mounted) return;
              TmgMessenger.success(context, 'Wallet updated.');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showContributeGoalDialog(
    BuildContext context,
    PersonalGoal goal,
    List<PersonalWallet> wallets,
  ) async {
    final amtCtrl = TextEditingController();
    String sourceWalletId = wallets.isNotEmpty ? wallets.first.id : '';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Contribute to ${goal.title}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Contribution Amount (${goal.currencyCode})',
              ),
            ),
            if (wallets.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: sourceWalletId,
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Track progress only (no wallet deduction)'),
                  ),
                  ...wallets.map(
                    (w) => DropdownMenuItem(
                      value: w.id,
                      child: Text(
                        'Deduct from ${w.name} (${w.currencyCode} ${w.balance.toStringAsFixed(0)})',
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => sourceWalletId = v ?? '',
                decoration: const InputDecoration(labelText: 'Funding Source'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              final err = widget.store.contributeToPersonalGoal(
                goalId: goal.id,
                amount: amt,
                sourceWalletId: sourceWalletId.isEmpty ? null : sourceWalletId,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
              if (!mounted) return;
              TmgMessenger.error(
                context,
                err ??
                    'Added ${goal.currencyCode} ${amt.toStringAsFixed(2)} to ${goal.title}',
              );
            },
            child: const Text('Add Funds'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSettleDebtDialog(
    BuildContext context,
    PersonalDebt debt,
    List<PersonalWallet> wallets,
  ) async {
    final amtCtrl = TextEditingController(
      text: debt.remainingAmount.toStringAsFixed(2),
    );
    String walletId = wallets.isNotEmpty ? wallets.first.id : '';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          debt.direction == 'owed_to_me'
              ? 'Record Payment from ${debt.counterparty}'
              : 'Pay Debt to ${debt.counterparty}',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Settlement Amount (${debt.currencyCode})',
              ),
            ),
            if (wallets.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: walletId,
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Record balance change only'),
                  ),
                  ...wallets.map(
                    (w) => DropdownMenuItem(value: w.id, child: Text(w.name)),
                  ),
                ],
                onChanged: (v) => walletId = v ?? '',
                decoration: const InputDecoration(labelText: 'Wallet'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              final err = widget.store.recordPersonalDebtPayment(
                debtId: debt.id,
                amount: amt,
                walletId: walletId.isEmpty ? null : walletId,
                userId: widget.userId,
              );
              Navigator.pop(ctx);
              if (!mounted) return;
              TmgMessenger.error(
                context,
                err ??
                    'Recorded ${debt.currencyCode} ${amt.toStringAsFixed(2)} settlement.',
              );
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _showVaultDocumentDetailDialog(
    BuildContext context,
    TmgVaultDocument doc,
  ) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(doc.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Folder: ${doc.folder} \u2022 ${doc.isScannedOcr ? "OCR Scanned" : "Uploaded Document"}',
                style: const TextStyle(
                  fontSize: 12,
                  color: TmgColors.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                doc.extractedText.trim().isNotEmpty
                    ? doc.extractedText
                    : 'No extracted text content recorded for this file.',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              widget.store.deleteVaultDocument(doc.id);
              Navigator.pop(ctx);
              if (!mounted) return;
              TmgMessenger.error(context, 'Deleted "${doc.title}" from Vault.');
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: TmgColors.statusRed),
            ),
          ),
          TextButton(
            onPressed: () {
              widget.store.toggleVaultDocumentFavorite(doc.id);
              Navigator.pop(ctx);
            },
            child: Text(doc.isFavorite ? 'Unfavorite' : 'Favorite'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
