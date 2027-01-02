import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/performance_inspector_engine.dart';
import 'package:tmg_app/services/analytics/closed_loop_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('TMG Business Operating System (BOS) Master Architecture', () {
    test('1. All 13 Business Sectors have complete BusinessTypeConfig & 8-Module BOS Shell', () {
      expect(BusinessType.values.length, equals(13));
      expect(BosModuleMeta.shell.length, equals(8));
      for (final sector in BusinessType.values) {
        final cfg = BusinessTypeConfig.configs[sector];
        expect(
          cfg,
          isNotNull,
          reason: 'Missing BusinessTypeConfig for ${sector.name}',
        );
        expect(cfg!.consultingKPIs.isNotEmpty, isTrue);
      }
    });
    test('2. Priority 1 & 2: SubSectorProfiles enforce strict 100% cross-sector isolation', () {
      final hwProfiles = SubSectorProfile.profilesForSector(
        BusinessType.hardware,
      );
      expect(hwProfiles.length, equals(3));
      expect(hwProfiles.first.isModuleBlocked('water'), isTrue);
      expect(hwProfiles.first.isModuleBlocked('sacco'), isTrue);
      expect(hwProfiles.first.isModuleBlocked('pharmacy'), isTrue);
      final restProfiles = SubSectorProfile.profilesForSector(
        BusinessType.restaurant,
      );
      expect(restProfiles.length, equals(3));
      expect(restProfiles.first.isModuleBlocked('hardware_yard'), isTrue);
      final agriProfiles = SubSectorProfile.profilesForSector(
        BusinessType.agriculture,
      );
      expect(agriProfiles.length, equals(3));
      final waterProfiles = SubSectorProfile.profilesForSector(
        BusinessType.water,
      );
      expect(waterProfiles.length, equals(3));
      expect(waterProfiles.first.isModuleBlocked('sacco'), isTrue);
      expect(
        waterProfiles.last.enabledCapabilities.contains(
          'connection_installment_loans',
        ),
        isTrue,
      );
    });
    test('3. International 4-Phase Rollout supports East Africa, GCC, India (INR) & Global', () {
      expect(RegionalExpansionSpec.phases.length, equals(4));
      final ea = RegionalExpansionSpec.forCountryOrCurrency(countryCode: 'UG');
      expect(ea.phase, equals(TmgExpansionPhase.phase1EastAfrica));
      expect(ea.defaultCurrency, equals('UGX'));
      final gcc = RegionalExpansionSpec.forCountryOrCurrency(countryCode: 'QA');
      expect(gcc.phase, equals(TmgExpansionPhase.phase2Gcc));
      expect(gcc.defaultCurrency, equals('QAR'));
      final india = RegionalExpansionSpec.forCountryOrCurrency(
        countryCode: 'IN',
      );
      expect(india.phase, equals(TmgExpansionPhase.phase3India));
      expect(india.defaultCurrency, equals('INR'));
      expect(MarketConfig.globalConfig.formatPrice(750), contains('750'));
      final global = RegionalExpansionSpec.forCountryOrCurrency(
        countryCode: 'US',
      );
      expect(global.phase, equals(TmgExpansionPhase.phase4Global));
    });
    test('4. Priority 4 & 5: PerformanceInspectorEngine connects Stock/Debt/Sector insights to Marketplace & Documents', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.isNotEmpty
          ? biz.branches.first.id
          : 'br_001';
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
      final stockVerdict = verdicts.firstWhere(
        (v) => v.marketplaceIntent == 'find_supplier',
      );
      expect(
        verdicts.any((v) => v.headline.contains('Roofing Sheets Gauge 28')),
        isTrue,
      );
      expect(stockVerdict.marketplaceActionLabel, equals('Find Supplier'));
      expect(
        stockVerdict.documentActionLabel,
        equals('Generate Purchase Order'),
      );
      final debtVerdict = verdicts.firstWhere(
        (v) => v.documentIntent == 'debt_statement',
      );
      expect(debtVerdict.headline, contains('owe'));
    });
    test('5. Phase A & B: BosGovernanceGuard enforces 8-Pillar Registry & Strict Sector Isolation', () {
      expect(
        BosGovernanceGuard.pillarForRoute('worker_pos'),
        equals(BosModule.operations),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('customer_service_hub'),
        equals(BosModule.customers),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('power_bi_finance'),
        equals(BosModule.finance),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('staff_and_branches'),
        equals(BosModule.staff),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('tmg_marketplace'),
        equals(BosModule.marketplace),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('consulting_exports'),
        equals(BosModule.documents),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('performance_inspector'),
        equals(BosModule.inspectorAi),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('admin_settings'),
        equals(BosModule.settings),
      );

      // Water utility must hide SACCO loans unless enableConnectionLoans == true
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.water, 'water'),
        isTrue,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.water, 'sacco'),
        isFalse,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(
          BusinessType.water,
          'sacco',
          enableConnectionLoans: true,
        ),
        isTrue,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.water, 'pharmacy'),
        isFalse,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.water, 'restaurant'),
        isFalse,
      );

      // SACCO must never expose Water, Restaurant, or Fuel modules
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.sacco, 'sacco'),
        isTrue,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.sacco, 'water'),
        isFalse,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.sacco, 'restaurant'),
        isFalse,
      );
      expect(
        BosGovernanceGuard.isModuleAllowed(BusinessType.sacco, 'fuel'),
        isFalse,
      );
    });

    test('6. Phase C: ClosedLoopWorkflowEngine executes Purchase Order & Collection Campaign end-to-end', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.isNotEmpty
          ? biz.branches.first.id
          : 'br_001';

      store.addCatalogItem(
        CatalogItemModel(
          id: 'item_cement_01',
          businessId: biz.id,
          branchId: branchId,
          name: 'Hima Cement 50kg',
          category: 'Building Materials',
          costPriceUGX: 30000,
          sellingPriceUGX: 34000,
          stockQty: 2,
          reorderLevel: 20,
          trackStock: true,
        ),
      );
      store.allCustomers.add(
        CustomerModel(
          id: 'cust_arrears_01',
          businessId: biz.id,
          name: 'Nansana Hardware Depot',
          phone: '0772555888',
          creditBalanceUGX: 950000,
          lastVisitAt: DateTime.now(),
        ),
      );

      final beforeOutbox = store.notificationOutbox.length;
      final verdicts = PerformanceInspectorEngine.inspect(store);

      // 1. Execute Low-Stock Purchase Order closed loop
      final stockVerdict = verdicts.firstWhere(
        (v) => v.documentIntent == 'purchase_order',
      );
      final poResult = ClosedLoopWorkflowEngine.executeVerdict(
        store,
        stockVerdict,
      );
      expect(poResult.targetPillar, equals(BosModule.marketplace));
      expect(poResult.documentBody, contains('PURCHASE ORDER: PO-'));
      expect(poResult.documentBody, contains('Hima Cement 50kg'));
      expect(poResult.notificationsQueued, equals(1));

      // 2. Execute Overdue Credit Collection Campaign closed loop
      final debtVerdict = verdicts.firstWhere(
        (v) => v.documentIntent == 'debt_statement',
      );
      final debtResult = ClosedLoopWorkflowEngine.executeVerdict(
        store,
        debtVerdict,
      );
      expect(debtResult.targetPillar, equals(BosModule.customers));
      expect(
        debtResult.documentBody,
        contains('COLLECTION CAMPAIGN & ARREARS STATEMENT'),
      );
      expect(debtResult.documentBody, contains('Nansana Hardware Depot'));
      expect(debtResult.notificationsQueued, greaterThanOrEqualTo(1));

      expect(store.notificationOutbox.length, greaterThan(beforeOutbox + 1));
    });
    test('7. Phase D: RegionalMarketPack resolves East Africa, GCC, India & Global Packs', () {
      expect(RegionalMarketPack.allPacks.length, equals(4));

      final ea = RegionalMarketPack.resolve(countryCode: 'UG');
      expect(ea.id, equals(TmgMarketPackId.eastAfrica));
      expect(ea.supportedCurrencies, containsAll(['UGX', 'KES', 'TZS', 'RWF']));
      expect(ea.paymentRails, contains('M-Pesa'));
      expect(ea.taxComplianceLabel, contains('EFRIS'));

      final gcc = RegionalMarketPack.resolve(currencyCode: 'QAR');
      expect(gcc.id, equals(TmgMarketPackId.gcc));
      expect(gcc.supportedCurrencies, containsAll(['QAR', 'SAR', 'AED']));
      expect(gcc.supportsArabicRtl, isTrue);

      final india = RegionalMarketPack.resolve(countryCode: 'IN');
      expect(india.id, equals(TmgMarketPackId.india));
      expect(india.paymentRails, contains('UPI'));
      expect(india.taxComplianceLabel, contains('GST'));
      expect(india.messagingChannels, contains('DLT SMS'));

      final global = RegionalMarketPack.resolve(countryCode: 'US');
      expect(global.id, equals(TmgMarketPackId.global));
      expect(global.supportedCurrencies, containsAll(['USD', 'EUR', 'GBP']));
    });
  });
}
