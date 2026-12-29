import '../../models/business_model.dart';

class MigrationResult {
  final int schemaVersion;
  final int migratedCount;
  final List<String> notes;
  const MigrationResult({
    required this.schemaVersion,
    required this.migratedCount,
    required this.notes,
  });
}

class MigrationService {
  static const int currentSchemaVersion = 2;

  static MigrationResult runMigrations({
    required List<BusinessModel> businesses,
  }) {
    var migrated = 0;
    final notes = <String>[];
    for (int i = 0; i < businesses.length; i++) {
      final b = businesses[i];
      final needsCur = b.currencyCode.trim().isEmpty;
      final needsDial = b.dialCode.trim().isEmpty;
      final needsCountry = b.countryCode.trim().isEmpty;
      if (needsCur || needsDial || needsCountry) {
        final cur = needsCur ? 'UGX' : b.currencyCode;
        final dial = needsDial
            ? (cur.toUpperCase() == 'UGX' ? '+256' : '+1')
            : b.dialCode;
        final country = needsCountry
            ? (cur.toUpperCase() == 'UGX' ? 'UG' : 'US')
            : b.countryCode;
        businesses[i] = BusinessModel(
          id: b.id,
          bossName: b.bossName,
          phone: b.phone,
          bossPinHash: b.bossPinHash,
          bossPinSalt: b.bossPinSalt,
          bossPinIterations: b.bossPinIterations,
          bossPinAlgorithm: b.bossPinAlgorithm,
          businessType: b.businessType,
          planName: b.planName,
          ownerUid: b.ownerUid,
          currencyCode: cur,
          countryCode: country,
          dialCode: dial,
          monthlyFeeUGX: b.monthlyFeeUGX,
          amountPaidUGX: b.amountPaidUGX,
          isBlocked: b.isBlocked,
          graceDaysRemaining: b.graceDaysRemaining,
          pendingPriceNotice: b.pendingPriceNotice,
          priceNoticeExpiresAt: b.priceNoticeExpiresAt,
          createdAt: b.createdAt,
          trialEndsAt: b.trialEndsAt,
          branches: b.branches,
          momoPayments: b.momoPayments,
        );
        migrated++;
        notes.add('Migrated locale/currency metadata on ${b.id}');
      }
    }
    return MigrationResult(
      schemaVersion: currentSchemaVersion,
      migratedCount: migrated,
      notes: List.unmodifiable(notes),
    );
  }
}
