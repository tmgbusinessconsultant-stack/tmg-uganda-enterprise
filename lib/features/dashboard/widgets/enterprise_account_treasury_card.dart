import 'package:flutter/material.dart';

import '../../../core/config/country_pack_registry.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/accounts/enterprise_account_ledger_service.dart';

class EnterpriseAccountTreasuryCard extends StatelessWidget {
  final String tenantId;
  final String accountId;
  final String currencyCode;

  const EnterpriseAccountTreasuryCard({
    super.key,
    required this.tenantId,
    required this.accountId,
    this.currencyCode = 'QAR',
  });

  @override
  Widget build(BuildContext context) {
    final account = EnterpriseAccountLedgerService.accountById(accountId);
    final isTenantAuthorized =
        account != null && account.tenantId == tenantId.trim();

    if (!isTenantAuthorized) {
      return Semantics(
        label: 'Enterprise Account Not Provisioned or Access Restricted',
        child: Card(
          key: const ValueKey('enterprise_account_unprovisioned_card'),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: TmgColors.warning.withValues(alpha: 0.45)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_outlined,
                  color: TmgColors.warning,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enterprise Treasury & Settlement Account',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'No verified Enterprise Account is provisioned for this tenant ($currencyCode). Complete KYB & Country Pack verification to enable live settlement.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final proj = EnterpriseAccountLedgerService.projectBalance(
      tenantId: tenantId,
      accountId: accountId,
    );
    final currency = CountryPackRegistry.currencyFor(account.currencyCode);
    final movements = EnterpriseAccountLedgerService.movementsForAccount(
      tenantId: tenantId,
      accountId: accountId,
    );

    final tiles = [
      (
        'Available',
        currency.formatMinor(proj.availableMinor),
        TmgColors.positive,
      ),
      (
        'Withdrawable',
        currency.formatMinor(proj.withdrawableMinor),
        TmgColors.brand,
      ),
      (
        'Pending Settlement',
        currency.formatMinor(proj.pendingMinor),
        TmgColors.info,
      ),
      (
        'Reserved / Held',
        currency.formatMinor(proj.reservedMinor),
        TmgColors.warning,
      ),
      (
        'Cash / COD Collected',
        currency.formatMinor(proj.cashCollectedMinor),
        TmgColors.textPrimary,
      ),
      (
        'Platform Payable',
        currency.formatMinor(proj.platformPayableMinor),
        TmgColors.textSecondary,
      ),
      (
        'Disputed',
        currency.formatMinor(proj.disputedMinor),
        proj.disputedMinor > 0 ? TmgColors.negative : TmgColors.textSecondary,
      ),
      (
        'Recon Exceptions',
        currency.formatMinor(proj.reconciliationExceptionMinor),
        proj.reconciliationExceptionMinor > 0
            ? TmgColors.negative
            : TmgColors.positive,
      ),
    ];

    return Semantics(
      label:
          'Enterprise Account ${account.accountId} in ${account.currencyCode}',
      child: Card(
        key: const ValueKey('enterprise_account_treasury_card'),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: TmgColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_balance,
                    color: TmgColors.primaryNavy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Enterprise Account · ${account.legalOwnerName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          'ID: ${account.accountId} · ${account.countryCode} (${account.currencyCode}) · ${account.custodyModel.name}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: TmgColors.positive.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      account.status.name.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.positive,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final t in tiles)
                    Container(
                      width: 165,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: TmgColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.$1,
                            style: const TextStyle(
                              fontSize: 11,
                              color: TmgColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t.$2,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: t.$3,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Immutable Ledger Entries: ${movements.length} · Payout Destination: ${account.hasVerifiedPayoutDestination ? "Verified" : "Unverified"}',
                style: const TextStyle(
                  fontSize: 11,
                  color: TmgColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
