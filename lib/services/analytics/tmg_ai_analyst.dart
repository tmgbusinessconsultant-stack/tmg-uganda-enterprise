import '../../core/utils/currency_service.dart';
import '../../core/constants/business_types.dart';
import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';
import '../../models/pos_receipt_model.dart';

class AiInsightCard {
  final String category;
  final String title;
  final String explanation;
  final String recommendedAction;
  final String impactLevel;

  const AiInsightCard({
    required this.category,
    required this.title,
    required this.explanation,
    required this.recommendedAction,
    required this.impactLevel,
  });
}

class CategoryMetric {
  final String category;
  final double revenueUGX;
  final double profitUGX;
  final int unitsSold;
  final double sharePercent;

  const CategoryMetric({
    required this.category,
    required this.revenueUGX,
    required this.profitUGX,
    required this.unitsSold,
    required this.sharePercent,
  });
}

class CashierMetric {
  final String cashierName;
  final int receiptCount;
  final double totalSalesUGX;
  final double totalDiscountsUGX;
  final double avgBasketUGX;
  final double discountRatePercent;

  const CashierMetric({
    required this.cashierName,
    required this.receiptCount,
    required this.totalSalesUGX,
    required this.totalDiscountsUGX,
    required this.avgBasketUGX,
    required this.discountRatePercent,
  });
}

class AiBusinessReport {
  final int healthScore;
  final String healthLabel;
  final String executiveSummary;
  final double grossSalesUGX;
  final double cogsUGX;
  final double grossProfitUGX;
  final double grossMarginPercent;
  final double operatingExpensesUGX;
  final double trueNetProfitUGX;
  final double netMarginPercent;
  final double projectedMonthlySalesUGX;
  final String peakHourLabel;
  final String busiestDayLabel;
  final List<CategoryMetric> categoryBreakdown;
  final List<CashierMetric> cashierRanking;
  final List<AiInsightCard> insights;

  const AiBusinessReport({
    required this.healthScore,
    required this.healthLabel,
    required this.executiveSummary,
    required this.grossSalesUGX,
    required this.cogsUGX,
    required this.grossProfitUGX,
    required this.grossMarginPercent,
    required this.operatingExpensesUGX,
    required this.trueNetProfitUGX,
    required this.netMarginPercent,
    required this.projectedMonthlySalesUGX,
    required this.peakHourLabel,
    required this.busiestDayLabel,
    required this.categoryBreakdown,
    required this.cashierRanking,
    required this.insights,
  });
}

class TmgAiAnalyst {
  static AiBusinessReport analyzeBusiness({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    required List<CatalogItemModel> items,
    required List<PosReceiptModel> receipts,
    required List<CustomerModel> customers,
  }) {
    final config = BusinessTypeConfig.configs[business.businessType]!;
    final insights = <AiInsightCard>[];

    // 1. Accounting-Grade Gross Sales, COGS, Gross Profit, Operating Expenses & True Net Profit
    final activeSalesRecords = records
        .where((r) => !r.isClosedDay && r.totalSalesUGX > 0)
        .toList();
    final totalSales = activeSalesRecords.fold<double>(
      0.0,
      (s, r) => s + r.totalSalesUGX,
    );
    final totalExpenses = records.fold<double>(
      0.0,
      (s, r) => s + r.totalExpensesUGX,
    );

    final itemById = {for (final i in items) i.id: i};
    double cogs = 0.0;
    if (receipts.isNotEmpty) {
      for (final rec in receipts) {
        for (final line in rec.items) {
          final catItem = itemById[line.itemId];
          if (catItem != null && catItem.costPriceUGX > 0) {
            cogs += catItem.costPriceUGX * line.quantity;
          }
        }
      }
    }
    if (cogs <= 0 && items.isNotEmpty) {
      cogs = items.fold<double>(
        0.0,
        (s, i) => s + (i.costPriceUGX * i.unitsSold),
      );
    }
    if (cogs > totalSales) cogs = totalSales * 0.65;

    final grossProfit = totalSales - cogs;
    final grossMarginPct = totalSales > 0
        ? (grossProfit / totalSales) * 100.0
        : 0.0;
    final trueNetProfit = grossProfit - totalExpenses;
    final netMarginPct = totalSales > 0
        ? (trueNetProfit / totalSales) * 100.0
        : 0.0;

    final avgDailySales = activeSalesRecords.isNotEmpty
        ? totalSales / activeSalesRecords.length
        : 0.0;
    final projectedMonthlySales = avgDailySales * 30.0;

    // 2. Category Performance Breakdown (All Business Sectors & Categories)
    final catRev = <String, double>{};
    final catProfit = <String, double>{};
    final catUnits = <String, int>{};

    if (receipts.isNotEmpty) {
      for (final rec in receipts) {
        for (final line in rec.items) {
          final cat = line.category.trim().isEmpty
              ? 'General'
              : line.category.trim();
          final lineRev = line.lineTotalUGX;
          final costUnit = itemById[line.itemId]?.costPriceUGX ?? 0.0;
          final lineProfit = lineRev - (costUnit * line.quantity);
          catRev[cat] = (catRev[cat] ?? 0.0) + lineRev;
          catProfit[cat] = (catProfit[cat] ?? 0.0) + lineProfit;
          catUnits[cat] = (catUnits[cat] ?? 0) + line.quantity;
        }
      }
    } else {
      for (final item in items.where((i) => i.unitsSold > 0)) {
        final cat = item.category.trim().isEmpty
            ? 'General'
            : item.category.trim();
        final rev = item.unitsSold * item.sellingPriceUGX;
        final prof = item.unitsSold * item.unitProfitUGX;
        catRev[cat] = (catRev[cat] ?? 0.0) + rev;
        catProfit[cat] = (catProfit[cat] ?? 0.0) + prof;
        catUnits[cat] = (catUnits[cat] ?? 0) + item.unitsSold;
      }
    }

    final totalCatRev = catRev.values.fold<double>(0.0, (s, v) => s + v);
    final categoryBreakdown = catRev.entries.map((e) {
      final share = totalCatRev > 0 ? (e.value / totalCatRev) * 100.0 : 0.0;
      return CategoryMetric(
        category: e.key,
        revenueUGX: e.value,
        profitUGX: catProfit[e.key] ?? 0.0,
        unitsSold: catUnits[e.key] ?? 0,
        sharePercent: share,
      );
    }).toList()..sort((a, b) => b.revenueUGX.compareTo(a.revenueUGX));

    // 3. Peak Shopping / Meal Hour & Busiest Day Detector
    String peakHourLabel = activeSalesRecords.isNotEmpty ? 'Shift Summary Recorded' : 'Awaiting POS Checkouts';
    String busiestDayLabel = activeSalesRecords.isNotEmpty ? 'Active Trading Days' : 'Awaiting POS Checkouts';
    if (receipts.isNotEmpty) {
      final hourBuckets = <int, double>{};
      final dayBuckets = <int, double>{};
      for (final r in receipts) {
        final slot = (r.createdAt.hour ~/ 3) * 3;
        hourBuckets[slot] = (hourBuckets[slot] ?? 0.0) + r.finalTotalUGX;
        dayBuckets[r.createdAt.weekday] =
            (dayBuckets[r.createdAt.weekday] ?? 0.0) + r.finalTotalUGX;
      }
      final topSlot = hourBuckets.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      final endHour = (topSlot + 2).toString().padLeft(2, '0');
      final startHour = topSlot.toString().padLeft(2, '0');
      peakHourLabel = '$startHour:00 \u2013 $endHour:59';

      const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final topDay = dayBuckets.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      busiestDayLabel = dayNames[(topDay - 1).clamp(0, 6)];
    }

    // 4. Cashier Performance & Discount Leakage Audit
    final cashierSales = <String, double>{};
    final cashierDiscounts = <String, double>{};
    final cashierCount = <String, int>{};
    for (final r in receipts) {
      final name = r.cashierName.trim().isEmpty
          ? 'Staff'
          : r.cashierName.trim();
      cashierSales[name] = (cashierSales[name] ?? 0.0) + r.finalTotalUGX;
      cashierDiscounts[name] = (cashierDiscounts[name] ?? 0.0) + r.discountUGX;
      cashierCount[name] = (cashierCount[name] ?? 0) + 1;
    }
    final cashierRanking = cashierSales.entries.map((e) {
      final count = cashierCount[e.key] ?? 1;
      final disc = cashierDiscounts[e.key] ?? 0.0;
      final grossBeforeDisc = e.value + disc;
      final discRate = grossBeforeDisc > 0
          ? (disc / grossBeforeDisc) * 100.0
          : 0.0;
      return CashierMetric(
        cashierName: e.key,
        receiptCount: count,
        totalSalesUGX: e.value,
        totalDiscountsUGX: disc,
        avgBasketUGX: e.value / count,
        discountRatePercent: discRate,
      );
    }).toList()..sort((a, b) => b.totalSalesUGX.compareTo(a.totalSalesUGX));

    // 5. Executive AI Insights
    if (totalSales <= 0) {
      insights.add(
        AiInsightCard(
          category: 'GROWTH',
          title:
              'Start Recording ${config.itemLabel} Sales to Unlock AI Forecasting',
          explanation: 'No completed POS shifts found for this selection yet.',
          recommendedAction: 'Have your cashier unlock Worker POS and record today\'s sales to generate 30-day revenue & category forecasts.',
          impactLevel: 'OPPORTUNITY',
        ),
      );
    } else if (netMarginPct < 15) {
      insights.add(
        AiInsightCard(
          category: 'PROFIT',
          title:
              'Thin True Net Margin Alert (${netMarginPct.toStringAsFixed(1)}%)',
          explanation:
              'After ${CurrencyService.format(cogs, business.currencyCode)} COGS and ${CurrencyService.format(totalExpenses, business.currencyCode)} operating expenses, true net profit is ${CurrencyService.format(trueNetProfit, business.currencyCode)}.',
          recommendedAction:
              'Audit shift expenses and prioritize high-margin ${config.itemLabel.toLowerCase()}s to push true net margin above 20%.',
          impactLevel: 'HIGH',
        ),
      );
    } else {
      insights.add(
        AiInsightCard(
          category: 'PROFIT',
          title:
              'Strong True Net Profit Margin (${netMarginPct.toStringAsFixed(1)}%)',
          explanation:
              'Retaining ${CurrencyService.format(trueNetProfit, business.currencyCode)} true net profit (${grossMarginPct.toStringAsFixed(1)}% gross margin before expenses).',
          recommendedAction:
              'Reinvest 20% of net profit into your fastest-growing ${categoryBreakdown.isNotEmpty ? categoryBreakdown.first.category : config.defaultCategories.first} category.',
          impactLevel: 'OPPORTUNITY',
        ),
      );
    }
    if (categoryBreakdown.isNotEmpty) {
      final topCat = categoryBreakdown.first;
      insights.add(
        AiInsightCard(
          category: 'CATEGORY',
          title:
              'Top Revenue Category: ${topCat.category} (${topCat.sharePercent.toStringAsFixed(1)}% share)',
          explanation:
              'Generated ${CurrencyService.format(topCat.revenueUGX, business.currencyCode)} revenue and ${CurrencyService.format(topCat.profitUGX, business.currencyCode)} gross profit across ${topCat.unitsSold} ${config.unitLabel}.',
          recommendedAction:
              'Keep ${topCat.category} stocked at 100% availability during peak hours ($peakHourLabel).',
          impactLevel: 'OPPORTUNITY',
        ),
      );
    }
    final heavyDiscounters = cashierRanking
        .where((c) => c.discountRatePercent > 10.0 && c.totalDiscountsUGX > 0)
        .toList();
    if (heavyDiscounters.isNotEmpty) {
      final worst = heavyDiscounters.first;
      insights.add(
        AiInsightCard(
          category: 'AUDIT',
          title:
              'Discount Leakage Alert: ${worst.cashierName} (${worst.discountRatePercent.toStringAsFixed(1)}% discounted)',
          explanation:
              'Issued ${CurrencyService.format(worst.totalDiscountsUGX, business.currencyCode)} in POS discounts across ${worst.receiptCount} receipts.',
          recommendedAction: 'Review discount reasons in Receipts & Customers and cap unauthorized cashier discounts.',
          impactLevel: 'HIGH',
        ),
      );
    }
    if (items.isNotEmpty) {
      final sortedBySales = [...items]
        ..sort((a, b) => b.unitsSold.compareTo(a.unitsSold));
      final topItem = sortedBySales.first;
      if (topItem.unitsSold > 0) {
        insights.add(
          AiInsightCard(
            category: 'INVENTORY',
            title:
                'Star Performer: ${topItem.name} (${topItem.unitsSold} ${config.unitLabel} sold)',
            explanation:
                'Generating ${CurrencyService.format(topItem.unitsSold * topItem.sellingPriceUGX, business.currencyCode)} revenue with ${CurrencyService.format(topItem.unitProfitUGX, business.currencyCode)} profit per unit.',
            recommendedAction: topItem.isLowStock
                ? 'URGENT: Stock is low (${topItem.stockQty} left). Restock immediately so you do not lose daily momentum.'
                : 'Keep ${topItem.name} prominently displayed and bundle it with slower-moving items.',
            impactLevel: topItem.isLowStock ? 'HIGH' : 'OPPORTUNITY',
          ),
        );
      }
      final zeroSalesTracked = items
          .where((i) => i.trackStock && i.unitsSold == 0 && i.stockQty > 0)
          .toList();
      if (zeroSalesTracked.isNotEmpty) {
        final tiedCapital = zeroSalesTracked.fold(
          0.0,
          (s, i) => s + i.inventoryValueUGX,
        );
        insights.add(
          AiInsightCard(
            category: 'INVENTORY',
            title:
                '${zeroSalesTracked.length} Slow / Dead-Stock ${config.itemLabel}(s) Detected',
            explanation:
                'Capital tied up: ${CurrencyService.format(tiedCapital, business.currencyCode)} in items with 0 units sold so far (e.g., ${zeroSalesTracked.first.name}).',
            recommendedAction: 'Apply a 10%\u201315% POS discount promo at checkout to convert slow stock back into cash.',
            impactLevel: 'MEDIUM',
          ),
        );
      }
    }
    switch (business.businessType) {
      case BusinessType.rentals:
      case BusinessType.sacco:
      case BusinessType.school:
      case BusinessType.fuel:
      case BusinessType.agriculture:
      case BusinessType.logistics:
        final cfg = BusinessTypeConfig.configs[business.businessType]!;
        insights.add(
          AiInsightCard(
            category: 'SECTOR_KPI',
            title: '${cfg.title}: ${cfg.consultingKPIs.first}',
            explanation:
                'Sector-specific analytics active for ${cfg.branchLabel} & ${cfg.staffLabel} operations.',
            recommendedAction:
                'Track ${cfg.consultingKPIs.join(", ")} in ${cfg.primaryActionLabel}.',
            impactLevel: 'OPPORTUNITY',
          ),
        );
        break;
      case BusinessType.pharmacy:
        final expiringSoon = items
            .where((i) => (i.daysUntilExpiry ?? 999) <= 30)
            .toList();
        insights.add(
          AiInsightCard(
            category: 'SECTOR_KPI',
            title: expiringSoon.isNotEmpty
                ? 'Pharmacy Expiry Prevention: ${expiringSoon.length} Batch(es) Within 30 Days'
                : 'Pharmacy Compliance & Batch Rotation Optimal',
            explanation: expiringSoon.isNotEmpty
                ? 'First-Expire-First-Out (FEFO) needed on ${expiringSoon.first.name} (${expiringSoon.first.daysUntilExpiry}d left).'
                : 'All tracked medicine batches have safe shelf life >30 days.',
            recommendedAction: expiringSoon.isNotEmpty
                ? 'Place near-expiry strips at the dispensing counter and offer clinician/walk-in promos before expiry.'
                : 'Continue logging batch numbers on every new drug delivery.',
            impactLevel: expiringSoon.isNotEmpty ? 'HIGH' : 'OPPORTUNITY',
          ),
        );
        break;
      case BusinessType.restaurant:
        final foodCostRatio = totalSales > 0
            ? ((cogs + totalExpenses) / totalSales) * 100.0
            : 0.0;
        insights.add(
          AiInsightCard(
            category: 'SECTOR_KPI',
            title:
                'Restaurant & Bar Cost Ratio: ${foodCostRatio.toStringAsFixed(1)}%',
            explanation: 'Hospitality benchmark is under 35% ingredient/operating expense ratio.',
            recommendedAction: foodCostRatio > 35
                ? 'Review kitchen portioning and bar wastage; promote high-margin drinks during peak rush ($peakHourLabel).'
                : 'Your kitchen & bar margin beats industry standards\u2014launch a weekend combo deal on $busiestDayLabel.',
            impactLevel: foodCostRatio > 35 ? 'HIGH' : 'OPPORTUNITY',
          ),
        );
        break;
      case BusinessType.hardware:
        final creditDue = customers.fold(0.0, (s, c) => s + c.creditBalanceUGX);
        insights.add(
          AiInsightCard(
            category: 'SECTOR_KPI',
            title:
                'Hardware & Wholesale Credit Exposure: ${CurrencyService.format(creditDue, business.currencyCode)}',
            explanation: 'Tracks contractor and bulk buyer balances issued under Credit / Pay Later.',
            recommendedAction: creditDue > 0
                ? 'Follow up with credit customers in Receipts & Customers before issuing new bulk material on credit.'
                : 'Zero unpaid contractor credit\u2014offer volume discounts on cement/steel for cash buyers.',
            impactLevel: creditDue > 0 ? 'MEDIUM' : 'OPPORTUNITY',
          ),
        );
        break;
      case BusinessType.service:
        final repeatClients = customers.where((c) => c.visitCount > 1).length;
        insights.add(
          AiInsightCard(
            category: 'SECTOR_KPI',
            title: 'Service Client Retention: $repeatClients Repeat Client(s)',
            explanation: 'Service businesses (Salons, Garages, Clinics) grow fastest through repeat bookings and staff upsells.',
            recommendedAction:
                'Schedule top staff on $busiestDayLabel ($peakHourLabel) and capture client phones for WhatsApp receipts.',
            impactLevel: 'OPPORTUNITY',
          ),
        );
        break;
      case BusinessType.water:
        insights.add(
          AiInsightCard(
            category: 'SECTOR_KPI',
            title: 'Water Utility: Track Active Connections',
            explanation: 'Register customers with meter numbers and zones to track coverage. Monitor suspended and overdue connections for non-revenue water.',
            recommendedAction: 'Register water customers from the Water Customers screen and follow up on suspended connections.',
            impactLevel: 'MEDIUM',
          ),
        );
        break;
      case BusinessType.retail:
      case BusinessType.custom:
        final digitalSales = receipts
            .where(
              (r) =>
                  r.paymentMethod == PaymentMethod.mtnMomo ||
                  r.paymentMethod == PaymentMethod.airtelMoney ||
                  r.paymentMethod == PaymentMethod.bankCard,
            )
            .fold(0.0, (s, r) => s + r.finalTotalUGX);
        final digitalShare = totalSales > 0
            ? (digitalSales / totalSales) * 100.0
            : 0.0;
        insights.add(
          AiInsightCard(
            category: 'CASHFLOW',
            title:
                'Digital & Mobile Money Share: ${digitalShare.toStringAsFixed(1)}%',
            explanation: 'Tracks MTN MoMo, Airtel Money & Card receipts vs. physical cash drawer risk.',
            recommendedAction: 'Encourage MTN MoMo & Airtel Money at checkout to reduce cash-handling shrinkage across branches.',
            impactLevel: 'MEDIUM',
          ),
        );
        break;
    }
    if (business.branches.length > 1) {
      String bestBranchName = business.branches.first.name;
      double bestBranchSales = -1;
      for (final b in business.branches) {
        final bSales = records
            .where((r) => r.branchId == b.id && !r.isClosedDay)
            .fold(0.0, (s, r) => s + r.totalSalesUGX);
        if (bSales > bestBranchSales) {
          bestBranchSales = bSales;
          bestBranchName = b.name;
        }
      }
      insights.add(
        AiInsightCard(
          category: 'GROWTH',
          title:
              'Top Branch Leader: $bestBranchName (${CurrencyService.format(bestBranchSales, business.currencyCode)})',
          explanation:
              'Outperforming across your ${business.branches.length} active branches.',
          recommendedAction:
              'Replicate $bestBranchName\'s top-selling ${config.itemLabel.toLowerCase()} mix and shift hours in slower branches.',
          impactLevel: 'OPPORTUNITY',
        ),
      );
    }
    int score = 60;
    final belowCostItems = items
        .where(
          (i) =>
              i.trackStock &&
              i.costPriceUGX > 0 &&
              i.sellingPriceUGX < i.costPriceUGX,
        )
        .toList();
    if (belowCostItems.isNotEmpty) {
      insights.insert(
        0,
        AiInsightCard(
          category: 'AI AUDITOR',
          title: 'Below-Cost Pricing Alert (${belowCostItems.length} item(s))',
          explanation:
              'Items priced below purchase cost: ${belowCostItems.take(3).map((e) => e.name).join(", ")}.',
          recommendedAction: 'Review unit cost vs. selling price immediately to stop negative gross margin leakage.',
          impactLevel: 'HIGH',
        ),
      );
      score -= 8;
    }
    final extremeDiscounts = receipts
        .where(
          (r) => r.subtotalUGX > 0 && (r.discountUGX / r.subtotalUGX) > 0.25,
        )
        .toList();
    if (extremeDiscounts.isNotEmpty) {
      insights.insert(
        0,
        AiInsightCard(
          category: 'AI AUDITOR',
          title:
              'Unusual Discount Pattern (${extremeDiscounts.length} receipt(s) > 25%)',
          explanation:
              'Detected ${extremeDiscounts.length} POS receipt(s) with discounts exceeding 25% of subtotal.',
          recommendedAction: 'Audit cashier discount overrides and require Supervisor PIN approval for discounts above 15%.',
          impactLevel: 'HIGH',
        ),
      );
      score -= 6;
    }
    if (totalSales > 0) score += 10;
    if (netMarginPct >= 20) {
      score += 15;
    } else if (netMarginPct >= 10) {
      score += 8;
    } else if (totalSales > 0) {
      score -= 10;
    }
    final redDays = records
        .where((r) => r.computedStatus == DayStatus.redMissingOrCheated)
        .length;
    score -= (redDays * 8);
    final outOfStockCount = items.where((i) => i.isOutOfStock).length;
    score -= (outOfStockCount * 4);
    if (heavyDiscounters.isNotEmpty) score -= 5;
    if (business.isBlocked) score -= 20;
    score = score.clamp(15, 99);
    final healthLabel = score >= 80
        ? 'EXCELLENT \u2022 SCALING'
        : score >= 60
        ? 'GOOD \u2022 STABLE'
        : 'NEEDS ATTENTION';
    final summary =
        'AI Analysis for ${business.bossName} (${config.title}): True Net Margin is ${netMarginPct.toStringAsFixed(1)}% (${CurrencyService.format(trueNetProfit, business.currencyCode)} after COGS & expenses) with a 30-day run-rate of ${CurrencyService.format(projectedMonthlySales, business.currencyCode)}.';
    return AiBusinessReport(
      healthScore: score,
      healthLabel: healthLabel,
      executiveSummary: summary,
      grossSalesUGX: totalSales,
      cogsUGX: cogs,
      grossProfitUGX: grossProfit,
      grossMarginPercent: grossMarginPct,
      operatingExpensesUGX: totalExpenses,
      trueNetProfitUGX: trueNetProfit,
      netMarginPercent: netMarginPct,
      projectedMonthlySalesUGX: projectedMonthlySales,
      peakHourLabel: peakHourLabel,
      busiestDayLabel: busiestDayLabel,
      categoryBreakdown: categoryBreakdown,
      cashierRanking: cashierRanking,
      insights: insights,
    );
  }

  static List analyzePlatformFleet(List businesses) {
    final cards = [];
    final totalMrr = businesses.fold(0.0, (s, b) => s + b.monthlyFeeUGX);
    final totalCollected = businesses.fold(0.0, (s, b) => s + b.amountPaidUGX);
    final collectionRate = totalMrr > 0
        ? (totalCollected / totalMrr) * 100.0
        : 0.0;
    cards.add(
      AiInsightCard(
        category: 'CASHFLOW',
        title:
            'SaaS Collection Efficiency: ${collectionRate.toStringAsFixed(1)}%',
        explanation:
            'Collected ${CurrencyService.format(totalCollected, businesses.isNotEmpty ? businesses.first.currencyCode : 'USD')} out of ${CurrencyService.format(totalMrr, businesses.isNotEmpty ? businesses.first.currencyCode : 'USD')} total monthly subscriptions across ${businesses.length} client(s).',
        recommendedAction: collectionRate < 80
            ? 'Send automated MoMo payment reminders to clients with balances due within 3 days.'
            : 'Strong subscription collection\u2014onboard 5 more SME clients this week to expand MRR.',
        impactLevel: collectionRate < 80 ? 'HIGH' : 'OPPORTUNITY',
      ),
    );
    final blocked = businesses.where((b) => b.isBlocked).toList();
    if (blocked.isNotEmpty) {
      cards.add(
        AiInsightCard(
          category: 'PROFIT',
          title: '${blocked.length} Suspended Client(s) at Churn Risk',
          explanation:
              'Blocked accounts: ${blocked.map((b) => b.bossName).join(", ")}.',
          recommendedAction: 'Call or message suspended owners via TMG Admin Chat to offer a 50% partial MoMo unlock plan.',
          impactLevel: 'HIGH',
        ),
      );
    }
    return cards;
  }
}
