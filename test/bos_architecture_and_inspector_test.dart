import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/performance_inspector_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
void main() {
  group('TMG Business Operating System (BOS) Master Architecture', () {
    test('1. All 13 Business Sectors have complete BusinessTypeConfig & 8-Module BOS Shell', () {
      expect(BusinessType.values.length, equals(13));
      expect(BosModuleMeta.shell.length, equals(8));
      for (final sector in BusinessType.values) {
        final cfg = BusinessTypeConfig.configs[sector];
        expect(cfg, isNotNull, reason: 'Missing BusinessTypeConfig for ${sector.name}');
        expect(cfg!.consultingKPIs.isNotEmpty, isTrue);
      }
    });
    test('2. Priority 1 & 2: SubSectorProfiles enforce strict 100% cross-sector isolation', () {
      final hwProfiles = SubSectorProfile.profilesForSector(BusinessType.hardware);
      expect(hwProfiles.length, equals(3));
      expect(hwProfiles.first.isModuleBlocked('water'), isTrue);
      expect(hwProfiles.first.isModuleBlocked('sacco'), isTrue);
      expect(hwProfiles.first.isModuleBlocked('pharmacy'), isTrue);
      final restProfiles = SubSectorProfile.profilesForSector(BusinessType.restaurant);
      expect(restProfiles.length, equals(3));
      expect(restProfiles.first.isModuleBlocked('hardware_yard'), isTrue);
      final agriProfiles = SubSectorProfile.profilesForSector(BusinessType.agriculture);
      expect(agriProfiles.length, equals(3));
      final waterProfiles = SubSectorProfile.profilesForSector(BusinessType.water);
      expect(waterProfiles.length, equals(3));
      expect(waterProfiles.first.isModuleBlocked('sacco'), isTrue);
      expect(waterProfiles.last.enabledCapabilities.contains('connection_installment_loans'), isTrue);
    });
    test('3. International 4-Phase Rollout supports East Africa, GCC, India (INR) & Global', () {
      expect(RegionalExpansionSpec.phases.length, equals(4));
      final ea = RegionalExpansionSpec.forCountryOrCurrency(countryCode: 'UG');
      expect(ea.phase, equals(TmgExpansionPhase.phase1EastAfrica));
      expect(ea.defaultCurrency, equals('UGX'));
      final gcc = RegionalExpansionSpec.forCountryOrCurrency(countryCode: 'QA');
      expect(gcc.phase, equals(TmgExpansionPhase.phase2Gcc));
      expect(gcc.defaultCurrency, equals('QAR'));
      final india = RegionalExpansionSpec.forCountryOrCurrency(countryCode: 'IN');
      expect(india.phase, equals(TmgExpansionPhase.phase3India));
      expect(india.defaultCurrency, equals('INR'));
      expect(MarketConfig.globalConfig.formatPrice(750), contains('750'));
      final global = RegionalExpansionSpec.forCountryOrCurrency(countryCode: 'US');
      expect(global.phase, equals(TmgExpansionPhase.phase4Global));
    });
    test('4. Priority 4 & 5: PerformanceInspectorEngine connects Stock/Debt/Sector insights to Marketplace & Documents', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.isNotEmpty ? biz.branches.first.id : 'br_001';
      store.addCatalogItem(
        CatalogItemModel(
          id: 'item_roof_01',
          businessId: biz.id,
          branchId: branchId,
          name: 'Roofing Sheets Gauge 28',
          category: 'Paint & Timber',
          costPriceUGX: 32000,
          sellingPriceUGX: 38000,
          stockQty: 1,
          reorderLevel: 25,
          trackStock: true,
        ),
      );
      store.allCustomers.add(
        CustomerModel(
          id: 'cust_contractor_01',
          businessId: biz.id,
          name: 'Kampala Builders Ltd',
          phone: '+256772111222',
          creditBalanceUGX: 1450000,
          lastVisitAt: DateTime.now(),
        ),
      );
      final verdicts = PerformanceInspectorEngine.inspect(store);
      expect(verdicts.length, greaterThanOrEqualTo(3));
      final stockVerdict = verdicts.firstWhere((v) => v.marketplaceIntent == 'find_supplier');
      expect(verdicts.any((v) => v.headline.contains('Roofing Sheets Gauge 28')), isTrue);
      expect(stockVerdict.marketplaceActionLabel, equals('Find Supplier'));
      expect(stockVerdict.documentActionLabel, equals('Generate Purchase Order'));
      final debtVerdict = verdicts.firstWhere((v) => v.documentIntent == 'debt_statement');
      expect(debtVerdict.headline, contains('owe'));
    });
  });
}





