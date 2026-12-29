import '../../models/personal_finance_models.dart';

class SubscriptionLeakItem {
  final String merchantKey;
  final String displayName;
  final double monthlyCost;
  final double annualizedCost;
  final int occurrenceCount;
  final String currencyCode;
  final String leakReason;

  const SubscriptionLeakItem({
    required this.merchantKey,
    required this.displayName,
    required this.monthlyCost,
    required this.annualizedCost,
    required this.occurrenceCount,
    required this.currencyCode,
    required this.leakReason,
  });
}

class DebtPayoffPlanResult {
  final String strategy; // 'avalanche' or 'snowball'
  final int monthsToPayoff;
  final double totalInterestPaid;
  final double totalPaid;
  final List<String> payoffOrder;

  const DebtPayoffPlanResult({
    required this.strategy,
    required this.monthsToPayoff,
    required this.totalInterestPaid,
    required this.totalPaid,
    required this.payoffOrder,
  });
}

class DebtComparisonReport {
  final DebtPayoffPlanResult avalanche;
  final DebtPayoffPlanResult snowball;
  final double interestSavedWithAvalanche;
  final int monthsSavedWithAvalanche;

  const DebtComparisonReport({
    required this.avalanche,
    required this.snowball,
    required this.interestSavedWithAvalanche,
    required this.monthsSavedWithAvalanche,
  });
}

class FinanceAiInsight {
  final String id;
  final String severity; // 'info', 'warning', 'critical'
  final String title;
  final String recommendation;

  const FinanceAiInsight({
    required this.id,
    required this.severity,
    required this.title,
    required this.recommendation,
  });
}

class PersonalFinanceIntelligenceService {
  static final List<String> _knownSubscriptionKeywords = [
    'netflix',
    'spotify',
    'icloud',
    'google one',
    'youtube',
    'prime',
    'adobe',
    'canva',
    'chatgpt',
    'openai',
    'dropbox',
    'gym',
    'subscription',
    'membership',
  ];

  /// Detects recurring charges and subscription leaks from personal expense transactions.
  static List<SubscriptionLeakItem> detectSubscriptionLeaks(
    List<PersonalTransaction> transactions,
  ) {
    final expenses = transactions.where((t) => t.type == 'expense').toList();
    final grouped = <String, List<PersonalTransaction>>{};

    for (final tx in expenses) {
      final rawLabel = tx.note.trim().isNotEmpty ? tx.note.trim() : tx.category;
      final normalized = rawLabel
          .toLowerCase()
          .replaceAll(RegExp(r'ocr scan\s*\([^)]*\)\s*:\s*'), '')
          .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
          .trim();
      final key = normalized.isEmpty ? tx.category.toLowerCase() : normalized;
      grouped.putIfAbsent(key, () => []).add(tx);
    }

    final leaks = <SubscriptionLeakItem>[];
    grouped.forEach((key, list) {
      final isSubCategory = list.any(
        (t) => t.category.toLowerCase() == 'subscriptions',
      );
      final matchesKnownBrand = _knownSubscriptionKeywords.any(
        (kw) => key.contains(kw),
      );
      final isRepeated = list.length >= 2;

      if (isSubCategory || matchesKnownBrand || isRepeated) {
        final avgAmount =
            list.fold<double>(0.0, (s, t) => s + t.amount) / list.length;
        final cur = list.first.currencyCode;
        final reason = list.length >= 2
            ? 'Recurring charge (${list.length}x billed)'
            : 'Active subscription detected';
        leaks.add(
          SubscriptionLeakItem(
            merchantKey: key,
            displayName: list.first.note.trim().isNotEmpty
                ? list.first.note.trim()
                : list.first.category,
            monthlyCost: avgAmount,
            annualizedCost: avgAmount * 12,
            occurrenceCount: list.length,
            currencyCode: cur,
            leakReason: reason,
          ),
        );
      }
    });

    leaks.sort((a, b) => b.annualizedCost.compareTo(a.annualizedCost));
    return leaks;
  }

  /// Simulates Avalanche (highest APR first) vs Snowball (lowest balance first) debt payoff.
  static DebtComparisonReport compareDebtPayoffStrategies({
    required List<PersonalDebt> debts,
    required double monthlyBudget,
    Map<String, double> annualAprByDebtId = const {},
    Map<String, double> minPaymentByDebtId = const {},
  }) {
    final owedByMe = debts
        .where((d) => d.direction == 'owed_by_me' && d.remainingAmount > 0)
        .toList();
    final avalanche = _simulateStrategy(
      debts: owedByMe,
      monthlyBudget: monthlyBudget,
      strategy: 'avalanche',
      annualAprByDebtId: annualAprByDebtId,
      minPaymentByDebtId: minPaymentByDebtId,
    );
    final snowball = _simulateStrategy(
      debts: owedByMe,
      monthlyBudget: monthlyBudget,
      strategy: 'snowball',
      annualAprByDebtId: annualAprByDebtId,
      minPaymentByDebtId: minPaymentByDebtId,
    );
    return DebtComparisonReport(
      avalanche: avalanche,
      snowball: snowball,
      interestSavedWithAvalanche:
          (snowball.totalInterestPaid - avalanche.totalInterestPaid).clamp(
            0.0,
            double.infinity,
          ),
      monthsSavedWithAvalanche:
          (snowball.monthsToPayoff - avalanche.monthsToPayoff).clamp(0, 600),
    );
  }

  static DebtPayoffPlanResult _simulateStrategy({
    required List<PersonalDebt> debts,
    required double monthlyBudget,
    required String strategy,
    required Map<String, double> annualAprByDebtId,
    required Map<String, double> minPaymentByDebtId,
  }) {
    if (debts.isEmpty || monthlyBudget <= 0) {
      return DebtPayoffPlanResult(
        strategy: strategy,
        monthsToPayoff: 0,
        totalInterestPaid: 0.0,
        totalPaid: 0.0,
        payoffOrder: const [],
      );
    }
    final balances = <String, double>{
      for (final d in debts) d.id: d.remainingAmount,
    };
    final aprs = <String, double>{
      for (final d in debts) d.id: (annualAprByDebtId[d.id] ?? 12.0),
    };
    final mins = <String, double>{
      for (final d in debts)
        d.id:
            (minPaymentByDebtId[d.id] ??
            (d.remainingAmount * 0.03).clamp(15.0, d.remainingAmount)),
    };
    final names = <String, String>{for (final d in debts) d.id: d.counterparty};
    final orderedIds = balances.keys.toList()
      ..sort((a, b) {
        if (strategy == 'avalanche') {
          return aprs[b]!.compareTo(aprs[a]!);
        }
        return balances[a]!.compareTo(balances[b]!);
      });
    int months = 0;
    double totalInterest = 0.0;
    double totalPaid = 0.0;
    final completedOrder = <String>[];
    while (balances.values.any((b) => b > 0.009) && months < 360) {
      months++;
      double available = monthlyBudget;
      // 1. Accrue monthly interest
      for (final id in orderedIds) {
        final bal = balances[id]!;
        if (bal <= 0) continue;
        final monthlyInterest = bal * (aprs[id]! / 100.0 / 12.0);
        balances[id] = bal + monthlyInterest;
        totalInterest += monthlyInterest;
      }
      // 2. Pay minimum payments first
      for (final id in orderedIds) {
        final bal = balances[id]!;
        if (bal <= 0 || available <= 0) continue;
        final minPay = mins[id]!.clamp(0.0, bal);
        final pay = minPay.clamp(0.0, available);
        balances[id] = bal - pay;
        available -= pay;
        totalPaid += pay;
        if (balances[id]! <= 0.009 && !completedOrder.contains(names[id]!)) {
          balances[id] = 0.0;
          completedOrder.add(names[id]!);
        }
      }
      // 3. Direct remaining extra budget to priority target (avalanche or snowball)
      for (final id in orderedIds) {
        final bal = balances[id]!;
        if (bal <= 0 || available <= 0) continue;
        final extra = bal.clamp(0.0, available);
        balances[id] = bal - extra;
        available -= extra;
        totalPaid += extra;
        if (balances[id]! <= 0.009 && !completedOrder.contains(names[id]!)) {
          balances[id] = 0.0;
          completedOrder.add(names[id]!);
        }
      }
    }
    return DebtPayoffPlanResult(
      strategy: strategy,
      monthsToPayoff: months,
      totalInterestPaid: double.parse(totalInterest.toStringAsFixed(2)),
      totalPaid: double.parse(totalPaid.toStringAsFixed(2)),
      payoffOrder: completedOrder,
    );
  }

  /// Generates prioritized AI financial insights for the user's personal ledger.
  static List<FinanceAiInsight> generateInsights({
    required List<PersonalTransaction> transactions,
    required List<PersonalDebt> debts,
    required List<PersonalGoal> goals,
    String currencyCode = 'USD',
  }) {
    final insights = <FinanceAiInsight>[];
    final income = transactions
        .where((t) => t.type == 'income')
        .fold(0.0, (s, t) => s + t.amount);
    final expense = transactions
        .where((t) => t.type == 'expense')
        .fold(0.0, (s, t) => s + t.amount);
    if (income > 0) {
      final savingsRate = ((income - expense) / income) * 100.0;
      if (savingsRate < 10.0) {
        insights.add(
          FinanceAiInsight(
            id: 'low_savings_rate',
            severity: 'critical',
            title: 'Low Savings Rate (${savingsRate.toStringAsFixed(1)}%)',
            recommendation:
                'Expenses consume ${(100 - savingsRate).clamp(0, 100).toStringAsFixed(0)}% of income. Trim top discretionary categories to reach a 20% buffer.',
          ),
        );
      } else {
        insights.add(
          FinanceAiInsight(
            id: 'healthy_savings_rate',
            severity: 'info',
            title: 'Strong Savings Rate (${savingsRate.toStringAsFixed(1)}%)',
            recommendation:
                'You are retaining $currencyCode ${(income - expense).toStringAsFixed(2)} net cash flow. Allocate surplus toward your highest-APR debt or primary goal.',
          ),
        );
      }
    }
    final leaks = detectSubscriptionLeaks(transactions);
    if (leaks.isNotEmpty) {
      final totalAnnual = leaks.fold(0.0, (s, l) => s + l.annualizedCost);
      insights.add(
        FinanceAiInsight(
          id: 'subscription_leaks',
          severity: 'warning',
          title: '${leaks.length} Recurring Subscription(s) Detected',
          recommendation:
              'Estimated annualized burn: $currencyCode ${totalAnnual.toStringAsFixed(2)}. Top item: ${leaks.first.displayName}.',
        ),
      );
    }
    final activeDebts = debts
        .where((d) => d.direction == 'owed_by_me' && d.remainingAmount > 0)
        .toList();
    if (activeDebts.isNotEmpty) {
      final totalDebt = activeDebts.fold(0.0, (s, d) => s + d.remainingAmount);
      insights.add(
        FinanceAiInsight(
          id: 'debt_payoff_opportunity',
          severity: 'warning',
          title:
              'Active Debt Balance: $currencyCode ${totalDebt.toStringAsFixed(2)}',
          recommendation: 'Use the Avalanche planner to target highest-APR balances first and minimize total interest.',
        ),
      );
    }
    return insights;
  }
}
