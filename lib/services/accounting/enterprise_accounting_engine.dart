import 'dart:convert';

import 'package:hive/hive.dart';

import '../security/audit_log_service.dart';
import '../security/enterprise_rbac_engine.dart';

enum AccountCategory {
  asset('ASSET', true),
  liability('LIABILITY', false),
  equity('EQUITY', false),
  revenue('REVENUE', false),
  expense('EXPENSE', true);

  final String code;
  final bool isNormalDebit;
  const AccountCategory(this.code, this.isNormalDebit);
}

class LedgerAccount {
  final String code;
  final String name;
  final AccountCategory category;

  const LedgerAccount({
    required this.code,
    required this.name,
    required this.category,
  });
}

class JournalLine {
  final String accountCode;
  final double debit;
  final double credit;
  final String memo;

  const JournalLine({
    required this.accountCode,
    this.debit = 0.0,
    this.credit = 0.0,
    this.memo = '',
  });

  Map<String, dynamic> toMap() => {
    'accountCode': accountCode,
    'debit': debit,
    'credit': credit,
    'memo': memo,
  };

  factory JournalLine.fromMap(Map<String, dynamic> m) => JournalLine(
    accountCode: (m['accountCode'] ?? '').toString(),
    debit: (m['debit'] as num?)?.toDouble() ?? 0.0,
    credit: (m['credit'] as num?)?.toDouble() ?? 0.0,
    memo: (m['memo'] ?? '').toString(),
  );
}

class JournalEntry {
  final String id;
  final String businessId;
  final String reference;
  final String description;
  final DateTime postedAtUtc;
  final String postedBy;
  final bool isClosingEntry;
  final String? idempotencyKey;
  final List<JournalLine> lines;

  const JournalEntry({
    required this.id,
    required this.businessId,
    required this.reference,
    required this.description,
    required this.postedAtUtc,
    required this.postedBy,
    this.isClosingEntry = false,
    this.idempotencyKey,
    required this.lines,
  });

  double get totalDebits => lines.fold(0.0, (s, l) => s + l.debit);
  double get totalCredits => lines.fold(0.0, (s, l) => s + l.credit);

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'reference': reference,
    'description': description,
    'postedAtUtc': postedAtUtc.toIso8601String(),
    'postedBy': postedBy,
    'isClosingEntry': isClosingEntry,
    if (idempotencyKey != null && idempotencyKey!.trim().isNotEmpty)
      'idempotencyKey': idempotencyKey!.trim(),
    'lines': lines.map((l) => l.toMap()).toList(),
  };

  factory JournalEntry.fromMap(Map<String, dynamic> m) {
    final rawLines = (m['lines'] as List<dynamic>?) ?? const [];
    return JournalEntry(
      id: (m['id'] ?? '').toString(),
      businessId: (m['businessId'] ?? '').toString(),
      reference: (m['reference'] ?? '').toString(),
      description: (m['description'] ?? '').toString(),
      postedAtUtc:
          DateTime.tryParse((m['postedAtUtc'] ?? '').toString())?.toUtc() ??
          DateTime.now().toUtc(),
      postedBy: (m['postedBy'] ?? '').toString(),
      isClosingEntry: m['isClosingEntry'] == true,
      idempotencyKey: (m['idempotencyKey'] as String?)?.trim(),
      lines: List<JournalLine>.unmodifiable(
        rawLines.whereType<Map>().map(
          (l) => JournalLine.fromMap(Map<String, dynamic>.from(l)),
        ),
      ),
    );
  }
}

class TrialBalanceRow {
  final String accountCode;
  final String accountName;
  final AccountCategory category;
  final double debitBalance;
  final double creditBalance;

  const TrialBalanceRow({
    required this.accountCode,
    required this.accountName,
    required this.category,
    required this.debitBalance,
    required this.creditBalance,
  });
}

class TrialBalanceReport {
  final String businessId;
  final List<TrialBalanceRow> rows;
  final double totalDebits;
  final double totalCredits;
  final bool isBalanced;

  const TrialBalanceReport({
    required this.businessId,
    required this.rows,
    required this.totalDebits,
    required this.totalCredits,
    required this.isBalanced,
  });
}

class IncomeStatementReport {
  final String businessId;
  final double totalRevenue;
  final double totalExpenses;
  final double netIncome;
  final double netMarginPercent;

  const IncomeStatementReport({
    required this.businessId,
    required this.totalRevenue,
    required this.totalExpenses,
    required this.netIncome,
    required this.netMarginPercent,
  });
}

class BalanceSheetReport {
  final String businessId;
  final double totalAssets;
  final double totalLiabilities;
  final double totalEquity;
  final bool isBalanced;

  const BalanceSheetReport({
    required this.businessId,
    required this.totalAssets,
    required this.totalLiabilities,
    required this.totalEquity,
    required this.isBalanced,
  });
}

class CashFlowReport {
  final String businessId;
  final double cashInflows;
  final double cashOutflows;
  final double netCashFlow;

  const CashFlowReport({
    required this.businessId,
    required this.cashInflows,
    required this.cashOutflows,
    required this.netCashFlow,
  });
}

class FinancialRatioAnalysis {
  final double grossProfit;
  final double grossMarginPercent;
  final double netMarginPercent;
  final double currentRatio;
  final double debtToEquityRatio;
  final double returnOnAssetsPercent;

  const FinancialRatioAnalysis({
    required this.grossProfit,
    required this.grossMarginPercent,
    required this.netMarginPercent,
    required this.currentRatio,
    required this.debtToEquityRatio,
    required this.returnOnAssetsPercent,
  });
}

class ExecutiveFinancialStatementsPack {
  final String businessId;
  final TrialBalanceReport trialBalance;
  final IncomeStatementReport incomeStatement;
  final BalanceSheetReport balanceSheet;
  final CashFlowReport cashFlow;
  final FinancialRatioAnalysis ratios;

  const ExecutiveFinancialStatementsPack({
    required this.businessId,
    required this.trialBalance,
    required this.incomeStatement,
    required this.balanceSheet,
    required this.cashFlow,
    required this.ratios,
  });

  String toExecutiveSummaryText(String currencyCode) {
    return '''
TMG ENTERPRISE — EXECUTIVE FINANCIAL STATEMENTS ($businessId)
Trial Balance: ${trialBalance.isBalanced ? 'BALANCED' : 'UNBALANCED'} (DR $currencyCode ${trialBalance.totalDebits.toStringAsFixed(2)})
Income Statement: Revenue $currencyCode ${incomeStatement.totalRevenue.toStringAsFixed(2)} | Expenses $currencyCode ${incomeStatement.totalExpenses.toStringAsFixed(2)} | Net Income $currencyCode ${incomeStatement.netIncome.toStringAsFixed(2)} (${incomeStatement.netMarginPercent}%)
Balance Sheet: Assets $currencyCode ${balanceSheet.totalAssets.toStringAsFixed(2)} = Liabilities $currencyCode ${balanceSheet.totalLiabilities.toStringAsFixed(2)} + Equity $currencyCode ${balanceSheet.totalEquity.toStringAsFixed(2)}
Cash Flow: Inflows $currencyCode ${cashFlow.cashInflows.toStringAsFixed(2)} | Outflows $currencyCode ${cashFlow.cashOutflows.toStringAsFixed(2)} | Net Cash $currencyCode ${cashFlow.netCashFlow.toStringAsFixed(2)}
Key Financial Ratios: Gross Margin ${ratios.grossMarginPercent}% | Net Margin ${ratios.netMarginPercent}% | Current Ratio ${ratios.currentRatio}x | Debt/Equity ${ratios.debtToEquityRatio}x | ROA ${ratios.returnOnAssetsPercent}%
'''
        .trim();
  }
}

class AccountingBalanceException implements Exception {
  final String message;
  const AccountingBalanceException(this.message);
  @override
  String toString() => 'AccountingBalanceException: $message';
}

class AccountingPeriodClosedException implements Exception {
  final String message;
  const AccountingPeriodClosedException(this.message);
  @override
  String toString() => 'AccountingPeriodClosedException: $message';
}

/// Phase 10.3 (v3.73.0): Double-Entry General Ledger, Trial Balance, Financial Statements & Fiscal Closing
class EnterpriseAccountingEngine {
  static const String _boxName = 'enterprise_gl_journals_v1';

  static const List<LedgerAccount> standardChartOfAccounts = [
    LedgerAccount(
      code: '1000',
      name: 'Cash & Bank',
      category: AccountCategory.asset,
    ),
    LedgerAccount(
      code: '1100',
      name: 'Accounts Receivable',
      category: AccountCategory.asset,
    ),
    LedgerAccount(
      code: '1200',
      name: 'Merchandise Inventory',
      category: AccountCategory.asset,
    ),
    LedgerAccount(
      code: '1500',
      name: 'Property & Equipment',
      category: AccountCategory.asset,
    ),
    LedgerAccount(
      code: '2000',
      name: 'Accounts Payable',
      category: AccountCategory.liability,
    ),
    LedgerAccount(
      code: '2100',
      name: 'VAT / Tax Payable',
      category: AccountCategory.liability,
    ),
    LedgerAccount(
      code: '3000',
      name: 'Owner Paid-In Capital',
      category: AccountCategory.equity,
    ),
    LedgerAccount(
      code: '3100',
      name: 'Retained Earnings',
      category: AccountCategory.equity,
    ),
    LedgerAccount(
      code: '4000',
      name: 'Sales Revenue',
      category: AccountCategory.revenue,
    ),
    LedgerAccount(
      code: '5000',
      name: 'Cost of Goods Sold',
      category: AccountCategory.expense,
    ),
    LedgerAccount(
      code: '5100',
      name: 'Payroll & Operating Expenses',
      category: AccountCategory.expense,
    ),
  ];

  static final List<JournalEntry> _entries = <JournalEntry>[];

  static List<JournalEntry> entriesForBusiness(String businessId) {
    final clean = businessId.trim();
    return _entries.where((e) => e.businessId == clean).toList()
      ..sort((a, b) => b.postedAtUtc.compareTo(a.postedAtUtc));
  }

  static Future<void> Function(String businessId, List<JournalEntry> entries)?
  persistOverride;

  static Future<void> _persistEntries(
    String businessId,
    List<JournalEntry> entries,
  ) async {
    final cleanBiz = businessId.trim();
    if (persistOverride != null) {
      await persistOverride!(cleanBiz, entries);
      return;
    }
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      final encoded = jsonEncode(entries.map((e) => e.toMap()).toList());
      await box.put(cleanBiz, encoded);
    } catch (e) {
      throw StateError(
        'Authoritative journal storage failed for $cleanBiz; posting aborted: $e',
      );
    }
  }

  static Future<int> hydrateFromDisk({String? businessId}) async {
    final box = Hive.isBoxOpen(_boxName)
        ? Hive.box<String>(_boxName)
        : await Hive.openBox<String>(_boxName);
    final keys = businessId != null && businessId.trim().isNotEmpty
        ? <dynamic>[businessId.trim()]
        : box.keys.toList();
    int restoredCount = 0;
    final seenIds = _entries.map((e) => e.id).toSet();
    for (final key in keys) {
      final raw = box.get(key);
      if (raw == null || raw.trim().isEmpty) continue;
      final decoded = jsonDecode(raw) as List<dynamic>;
      for (final item in decoded.whereType<Map>()) {
        final entry = JournalEntry.fromMap(Map<String, dynamic>.from(item));
        if (entry.id.isEmpty || entry.businessId.isEmpty) continue;
        if (seenIds.contains(entry.id)) continue;
        final debitMinor = entry.lines.fold<int>(
          0,
          (s, l) => s + (l.debit * 100).round(),
        );
        final creditMinor = entry.lines.fold<int>(
          0,
          (s, l) => s + (l.credit * 100).round(),
        );
        if (entry.lines.length < 2 ||
            debitMinor != creditMinor ||
            debitMinor <= 0) {
          continue;
        }
        _entries.add(entry);
        seenIds.add(entry.id);
        restoredCount++;
      }
    }
    return restoredCount;
  }

  static final Set<String> _closedFiscalPeriods = <String>{};

  static void markFiscalPeriodClosed(String businessId, String yyyyMm) {
    final cleanBiz = businessId.trim();
    final cleanPeriod = yyyyMm.trim();
    if (cleanBiz.isNotEmpty && cleanPeriod.isNotEmpty) {
      _closedFiscalPeriods.add('${cleanBiz}_$cleanPeriod');
    }
  }

  static bool isFiscalPeriodClosed(
    String businessId,
    DateTime effectiveDateUtc,
  ) {
    final key =
        '${businessId.trim()}_${effectiveDateUtc.year}-${effectiveDateUtc.month.toString().padLeft(2, '0')}';
    return _closedFiscalPeriods.contains(key);
  }

  static Future<JournalEntry> postJournalEntry({
    required String businessId,
    required String reference,
    required String description,
    required String postedBy,
    String? actorRole,
    DateTime? effectiveDateUtc,
    required List<JournalLine> lines,
    bool isClosingEntry = false,
    String? idempotencyKey,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) {
      throw ArgumentError.value(
        businessId,
        'businessId',
        'Journal entry requires a non-empty tenant businessId.',
      );
    }
    if (actorRole != null && actorRole.trim().isNotEmpty) {
      await EnterpriseRbacEngine.enforceOrThrow(
        businessId: cleanBiz,
        actorName: postedBy,
        role: EnterpriseRole.fromCode(actorRole),
        module: EnterpriseModule.accountingGl,
        action: isClosingEntry
            ? PermissionAction.approve
            : PermissionAction.create,
      );
    }
    final postingDate = (effectiveDateUtc ?? DateTime.now()).toUtc();
    if (!isClosingEntry && isFiscalPeriodClosed(cleanBiz, postingDate)) {
      final yyyyMm =
          '${postingDate.year}-${postingDate.month.toString().padLeft(2, '0')}';
      throw AccountingPeriodClosedException(
        'Fiscal period $yyyyMm is CLOSED; post an adjusting journal in an open period.',
      );
    }
    final cleanIdem = idempotencyKey?.trim() ?? '';
    if (cleanIdem.isNotEmpty) {
      final existing = _entries.where(
        (e) => e.businessId == cleanBiz && e.idempotencyKey == cleanIdem,
      );
      if (existing.isNotEmpty) {
        return existing.first;
      }
    }
    if (lines.length < 2) {
      throw const AccountingBalanceException(
        'Journal entry requires at least 2 lines.',
      );
    }
    final debitMinor = lines.fold<int>(
      0,
      (s, l) => s + (l.debit * 100).round(),
    );
    final creditMinor = lines.fold<int>(
      0,
      (s, l) => s + (l.credit * 100).round(),
    );
    final debits = debitMinor / 100.0;
    final credits = creditMinor / 100.0;
    if (debitMinor != creditMinor || debitMinor <= 0) {
      throw AccountingBalanceException(
        'Unbalanced journal entry: Debits (${debits.toStringAsFixed(2)}) != Credits (${credits.toStringAsFixed(2)}).',
      );
    }

    final now = DateTime.now().toUtc();
    final entry = JournalEntry(
      id: 'JE-${now.microsecondsSinceEpoch}',
      businessId: cleanBiz,
      reference: reference.trim(),
      description: description.trim(),
      postedAtUtc: postingDate,
      postedBy: postedBy.trim(),
      isClosingEntry: isClosingEntry,
      idempotencyKey: cleanIdem.isEmpty ? null : cleanIdem,
      lines: List<JournalLine>.unmodifiable(lines),
    );

    final candidateEntries = <JournalEntry>[
      entry,
      ...entriesForBusiness(cleanBiz),
    ];
    await _persistEntries(cleanBiz, candidateEntries);
    _entries.insert(0, entry);
    if (isClosingEntry) {
      final yyyyMm =
          '${postingDate.year}-${postingDate.month.toString().padLeft(2, '0')}';
      markFiscalPeriodClosed(cleanBiz, yyyyMm);
    }

    await AuditLogService.record(
      businessId: cleanBiz,
      actorName: postedBy,
      actorRole: (actorRole != null && actorRole.trim().isNotEmpty)
          ? EnterpriseRole.fromCode(actorRole).code
          : 'ACCOUNTING_MANAGER',
      action: isClosingEntry ? 'FISCAL_PERIOD_CLOSED' : 'JOURNAL_ENTRY_POSTED',
      details:
          '${entry.reference}: ${entry.description} (DR ${debits.toStringAsFixed(2)})',
    );
    return entry;
  }

  static TrialBalanceReport generateTrialBalance(String businessId) {
    final entries = entriesForBusiness(businessId);
    final netByAcct = <String, double>{};
    for (final e in entries) {
      for (final l in e.lines) {
        netByAcct[l.accountCode] =
            (netByAcct[l.accountCode] ?? 0.0) + (l.debit - l.credit);
      }
    }

    final rows = <TrialBalanceRow>[];
    double totDr = 0.0;
    double totCr = 0.0;

    for (final acct in standardChartOfAccounts) {
      final net = netByAcct[acct.code] ?? 0.0;
      if (net.abs() < 0.005) continue;
      final dr = net > 0 ? double.parse(net.toStringAsFixed(2)) : 0.0;
      final cr = net < 0 ? double.parse((-net).toStringAsFixed(2)) : 0.0;
      totDr += dr;
      totCr += cr;
      rows.add(
        TrialBalanceRow(
          accountCode: acct.code,
          accountName: acct.name,
          category: acct.category,
          debitBalance: dr,
          creditBalance: cr,
        ),
      );
    }

    return TrialBalanceReport(
      businessId: businessId,
      rows: rows,
      totalDebits: double.parse(totDr.toStringAsFixed(2)),
      totalCredits: double.parse(totCr.toStringAsFixed(2)),
      isBalanced: (totDr - totCr).abs() <= 0.01,
    );
  }

  static IncomeStatementReport generateIncomeStatement(String businessId) {
    final tb = generateTrialBalance(businessId);
    double rev = 0.0;
    double exp = 0.0;
    for (final r in tb.rows) {
      if (r.category == AccountCategory.revenue) {
        rev += (r.creditBalance - r.debitBalance);
      } else if (r.category == AccountCategory.expense) {
        exp += (r.debitBalance - r.creditBalance);
      }
    }
    final net = rev - exp;
    final margin = rev <= 0
        ? 0.0
        : double.parse(((net / rev) * 100.0).toStringAsFixed(1));
    return IncomeStatementReport(
      businessId: businessId,
      totalRevenue: double.parse(rev.toStringAsFixed(2)),
      totalExpenses: double.parse(exp.toStringAsFixed(2)),
      netIncome: double.parse(net.toStringAsFixed(2)),
      netMarginPercent: margin,
    );
  }

  static BalanceSheetReport generateBalanceSheet(String businessId) {
    final tb = generateTrialBalance(businessId);
    final pnl = generateIncomeStatement(businessId);
    double assets = 0.0;
    double liabilities = 0.0;
    double equity = 0.0;
    for (final r in tb.rows) {
      switch (r.category) {
        case AccountCategory.asset:
          assets += (r.debitBalance - r.creditBalance);
          break;
        case AccountCategory.liability:
          liabilities += (r.creditBalance - r.debitBalance);
          break;
        case AccountCategory.equity:
          equity += (r.creditBalance - r.debitBalance);
          break;
        case AccountCategory.revenue:
        case AccountCategory.expense:
          break;
      }
    }
    // Include unclosed current-period Net Income in Equity
    final totalEquity = equity + pnl.netIncome;
    return BalanceSheetReport(
      businessId: businessId,
      totalAssets: double.parse(assets.toStringAsFixed(2)),
      totalLiabilities: double.parse(liabilities.toStringAsFixed(2)),
      totalEquity: double.parse(totalEquity.toStringAsFixed(2)),
      isBalanced: (assets - (liabilities + totalEquity)).abs() <= 0.01,
    );
  }

  static CashFlowReport generateCashFlowStatement(String businessId) {
    double inflows = 0.0;
    double outflows = 0.0;
    for (final e in entriesForBusiness(businessId)) {
      for (final l in e.lines) {
        if (l.accountCode == '1000') {
          inflows += l.debit;
          outflows += l.credit;
        }
      }
    }
    return CashFlowReport(
      businessId: businessId,
      cashInflows: double.parse(inflows.toStringAsFixed(2)),
      cashOutflows: double.parse(outflows.toStringAsFixed(2)),
      netCashFlow: double.parse((inflows - outflows).toStringAsFixed(2)),
    );
  }

  /// Closes temporary Revenue (4000) & Expense (5000/5100) balances into Retained Earnings (3100).
  static Future<JournalEntry?> closeFiscalPeriod({
    required String businessId,
    required String fiscalLabel,
    required String closedBy,
  }) async {
    final tb = generateTrialBalance(businessId);
    final closingLines = <JournalLine>[];
    double netIncome = 0.0;
    for (final r in tb.rows) {
      if (r.category == AccountCategory.revenue && r.creditBalance > 0) {
        closingLines.add(
          JournalLine(
            accountCode: r.accountCode,
            debit: r.creditBalance,
            memo: 'Close ${r.accountName}',
          ),
        );
        netIncome += r.creditBalance;
      } else if (r.category == AccountCategory.expense && r.debitBalance > 0) {
        closingLines.add(
          JournalLine(
            accountCode: r.accountCode,
            credit: r.debitBalance,
            memo: 'Close ${r.accountName}',
          ),
        );
        netIncome -= r.debitBalance;
      }
    }
    if (closingLines.isEmpty) return null;
    if (netIncome >= 0) {
      closingLines.add(
        JournalLine(
          accountCode: '3100',
          credit: double.parse(netIncome.toStringAsFixed(2)),
          memo: 'Retained Earnings ($fiscalLabel)',
        ),
      );
    } else {
      closingLines.add(
        JournalLine(
          accountCode: '3100',
          debit: double.parse((-netIncome).toStringAsFixed(2)),
          memo: 'Net Loss ($fiscalLabel)',
        ),
      );
    }
    return postJournalEntry(
      businessId: businessId,
      reference: 'CLOSE-$fiscalLabel',
      description: 'Fiscal Period Closing ($fiscalLabel)',
      postedBy: closedBy,
      lines: closingLines,
      isClosingEntry: true,
    );
  }

  static FinancialRatioAnalysis computeFinancialRatios(String businessId) {
    final tb = generateTrialBalance(businessId);
    final pnl = generateIncomeStatement(businessId);
    final bs = generateBalanceSheet(businessId);

    double cogs = 0.0;
    double currentAssets = 0.0;
    double currentLiabilities = 0.0;

    for (final r in tb.rows) {
      if (r.accountCode == '5000') {
        cogs += (r.debitBalance - r.creditBalance);
      }
      if (r.accountCode == '1000' ||
          r.accountCode == '1100' ||
          r.accountCode == '1200') {
        currentAssets += (r.debitBalance - r.creditBalance);
      }
      if (r.accountCode == '2000' || r.accountCode == '2100') {
        currentLiabilities += (r.creditBalance - r.debitBalance);
      }
    }

    final grossProfit = pnl.totalRevenue - cogs;
    final grossMargin = pnl.totalRevenue <= 0
        ? 0.0
        : double.parse(
            ((grossProfit / pnl.totalRevenue) * 100.0).toStringAsFixed(1),
          );
    final currentRatio = currentLiabilities <= 0
        ? (currentAssets > 0 ? 99.0 : 0.0)
        : double.parse((currentAssets / currentLiabilities).toStringAsFixed(2));
    final debtToEquity = bs.totalEquity <= 0
        ? 0.0
        : double.parse(
            (bs.totalLiabilities / bs.totalEquity).toStringAsFixed(2),
          );
    final roa = bs.totalAssets <= 0
        ? 0.0
        : double.parse(
            ((pnl.netIncome / bs.totalAssets) * 100.0).toStringAsFixed(1),
          );

    return FinancialRatioAnalysis(
      grossProfit: double.parse(grossProfit.toStringAsFixed(2)),
      grossMarginPercent: grossMargin,
      netMarginPercent: pnl.netMarginPercent,
      currentRatio: currentRatio,
      debtToEquityRatio: debtToEquity,
      returnOnAssetsPercent: roa,
    );
  }

  static ExecutiveFinancialStatementsPack buildFinancialStatementsPack(
    String businessId,
  ) {
    return ExecutiveFinancialStatementsPack(
      businessId: businessId,
      trialBalance: generateTrialBalance(businessId),
      incomeStatement: generateIncomeStatement(businessId),
      balanceSheet: generateBalanceSheet(businessId),
      cashFlow: generateCashFlowStatement(businessId),
      ratios: computeFinancialRatios(businessId),
    );
  }

  static void resetForTesting() {
    _entries.clear();
    persistOverride = null;
  }
}
