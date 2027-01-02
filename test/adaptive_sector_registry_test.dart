import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';

void main() {
  test('Declarative 12-Sector Registry: preserves legacy enum indices & provides adaptive labels for all 12 industries', () {
    // Legacy indices 0..6 must stay identical for saved Hive businesses
    expect(BusinessType.retail.index, 0);
    expect(BusinessType.pharmacy.index, 1);
    expect(BusinessType.restaurant.index, 2);
    expect(BusinessType.hardware.index, 3);
    expect(BusinessType.service.index, 4);
    expect(BusinessType.water.index, 5);
    expect(BusinessType.custom.index, 6);
    // Every BusinessType has a complete BusinessTypeConfig entry
    for (final bt in BusinessType.values) {
      final cfg = BusinessTypeConfig.configs[bt];
      expect(cfg, isNotNull, reason: 'Missing config for $bt');
      expect(cfg!.title.isNotEmpty, isTrue);
      expect(cfg.branchLabel.isNotEmpty, isTrue);
      expect(cfg.staffLabel.isNotEmpty, isTrue);
      expect(cfg.primaryActionLabel.isNotEmpty, isTrue);
      expect(cfg.defaultCategories.isNotEmpty, isTrue);
    }
    expect(
      BusinessTypeConfig.configs[BusinessType.rentals]!.primaryModuleKey,
      'rentals',
    );
    expect(
      BusinessTypeConfig.configs[BusinessType.sacco]!.primaryModuleKey,
      'sacco',
    );
    expect(
      BusinessTypeConfig.configs[BusinessType.school]!.primaryModuleKey,
      'school',
    );
    expect(
      BusinessTypeConfig.configs[BusinessType.pharmacy]!.primaryModuleKey,
      'pharmacy',
    );
    expect(
      BusinessTypeConfig.configs[BusinessType.restaurant]!.primaryModuleKey,
      'restaurant',
    );
    expect(
      BusinessTypeConfig.configs[BusinessType.water]!.primaryModuleKey,
      'water',
    );
  });
}
