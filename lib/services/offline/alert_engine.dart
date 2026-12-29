import 'package:intl/intl.dart';

import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';

class TmgAlert {
  final String title;
  final String message;
  final String severity; // 'RED', 'YELLOW', 'INFO'
  final String? businessId;

  const TmgAlert({
    required this.title,
    required this.message,
    required this.severity,
    this.businessId,
  });
}

class AlertEngine {
  static List<TmgAlert> evaluateAlerts({
    required BusinessModel business,
    required List<DailyRecordModel> records,
    List<CatalogItemModel> items = const [],
  }) {
    final alerts = <TmgAlert>[];
    final fmt = NumberFormat('#,##0', 'en_US');

    if (business.isBlocked) {
      alerts.add(
        TmgAlert(
          title: 'ACCOUNT SUSPENDED \u2022 ACTION REQUIRED',
          message:
              'Shop POS is locked due to unpaid TMG balance (${fmt.format(business.balanceRemainingUGX)} UGX). Submit MTN MoMo receipt to restore access.',
          severity: 'RED',
          businessId: business.id,
        ),
      );
    } else if (business.balanceRemainingUGX > 0) {
      alerts.add(
        TmgAlert(
          title:
              'SUBSCRIPTION BALANCE DUE (${business.graceDaysRemaining}d grace)',
          message:
              'Remaining fee: ${fmt.format(business.balanceRemainingUGX)} UGX on ${business.planName}. Pay via MTN MoMo to avoid interruption.',
          severity: 'YELLOW',
          businessId: business.id,
        ),
      );
    }

    final pendingMoMo = business.momoPayments
        .where((p) => !p.isVerified)
        .length;
    if (pendingMoMo > 0) {
      alerts.add(
        TmgAlert(
          title: '$pendingMoMo MOMO RECEIPT(S) PENDING VERIFICATION',
          message: 'Mobile Money payment submitted and awaiting TMG Admin confirmation.',
          severity: 'INFO',
          businessId: business.id,
        ),
      );
    }

    final redCount = records
        .where((r) => r.computedStatus == DayStatus.redMissingOrCheated)
        .length;
    if (redCount > 0) {
      alerts.add(
        TmgAlert(
          title: 'AUDIT ALERT: $redCount RED SHIFT(S) DETECTED',
          message: 'Missing sales or closed shift >24h without reason. Owner review required!',
          severity: 'RED',
          businessId: business.id,
        ),
      );
    }

    for (final item in items) {
      if (item.isOutOfStock) {
        alerts.add(
          TmgAlert(
            title: 'OUT OF STOCK \u2022 ${item.name.toUpperCase()}',
            message:
                '0 units left (${item.unitsSold} sold). Restock immediately to prevent lost POS sales.',
            severity: 'RED',
            businessId: business.id,
          ),
        );
      } else if (item.isLowStock) {
        alerts.add(
          TmgAlert(
            title: 'LOW STOCK WARNING \u2022 ${item.name}',
            message:
                'Only ${item.stockQty} left (Reorder level: ${item.reorderLevel}) \u2022 ${item.unitsSold} sold.',
            severity: 'YELLOW',
            businessId: business.id,
          ),
        );
      }

      final level = item.expiryAlertLevel;
      if (level == 'RED_1DAY' ||
          level == 'YELLOW_7DAY' ||
          level == 'INFO_30DAY') {
        final days = item.daysUntilExpiry ?? 0;
        alerts.add(
          TmgAlert(
            title:
                'EXPIRY ALERT (${days <= 0 ? "TODAY/EXPIRED" : "$days DAYS LEFT"})',
            message:
                '${item.stockQty}x ${item.name} expiring soon \u2014 sell first or run promo!',
            severity: level == 'RED_1DAY' ? 'RED' : 'YELLOW',
            businessId: business.id,
          ),
        );
      }
    }

    for (final branch in business.branches) {
      alerts.add(
        TmgAlert(
          title:
              '${branch.name} \u2022 Shift Schedule (${branch.openTime} - ${branch.closeTime})',
          message:
              'Auto-Reminder 30 mins before ${branch.closeTime}: "Close POS shift & verify cash/MoMo totals."',
          severity: 'INFO',
          businessId: business.id,
        ),
      );
    }

    return alerts;
  }

  static List<TmgAlert> evaluatePlatformAdminAlerts(
    List<BusinessModel> businesses,
  ) {
    final adminAlerts = <TmgAlert>[];
    final fmt = NumberFormat('#,##0', 'en_US');

    for (final b in businesses) {
      final unverified = b.momoPayments.where((p) => !p.isVerified).toList();
      for (final p in unverified) {
        adminAlerts.add(
          TmgAlert(
            title: 'VERIFY MOMO \u2022 ${b.bossName.toUpperCase()}',
            message:
                '${fmt.format(p.amountUGX)} UGX (Ref: ${p.transactionRef}) from ${p.payerPhone} awaiting approval.',
            severity: 'YELLOW',
            businessId: b.id,
          ),
        );
      }
      if (b.isBlocked) {
        adminAlerts.add(
          TmgAlert(
            title: 'SUSPENDED CLIENT \u2022 ${b.bossName}',
            message:
                'Account blocked with ${fmt.format(b.balanceRemainingUGX)} UGX balance due (${b.phone}).',
            severity: 'RED',
            businessId: b.id,
          ),
        );
      } else if (b.balanceRemainingUGX > 0 && b.graceDaysRemaining <= 3) {
        adminAlerts.add(
          TmgAlert(
            title: 'COLLECTION DUE \u2022 ${b.bossName}',
            message:
                'Balance ${fmt.format(b.balanceRemainingUGX)} UGX due in ${b.graceDaysRemaining} day(s).',
            severity: 'INFO',
            businessId: b.id,
          ),
        );
      }
    }

    return adminAlerts;
  }
}
