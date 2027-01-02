import 'business_types.dart';

/// The 8 universal Business Operating System (BOS) pillars across every sector.
enum BosModule {
  operations,
  customers,
  finance,
  staff,
  marketplace,
  documents,
  inspectorAi,
  settings,
}

class BosModuleMeta {
  final BosModule module;
  final String key;
  final String defaultTitle;
  const BosModuleMeta({
    required this.module,
    required this.key,
    required this.defaultTitle,
  });

  static const List<BosModuleMeta> shell = [
    BosModuleMeta(
      module: BosModule.operations,
      key: 'operations',
      defaultTitle: 'Operations',
    ),
    BosModuleMeta(
      module: BosModule.customers,
      key: 'customers',
      defaultTitle: 'Customers',
    ),
    BosModuleMeta(
      module: BosModule.finance,
      key: 'finance',
      defaultTitle: 'Finance',
    ),
    BosModuleMeta(module: BosModule.staff, key: 'staff', defaultTitle: 'Staff'),
    BosModuleMeta(
      module: BosModule.marketplace,
      key: 'marketplace',
      defaultTitle: 'Marketplace',
    ),
    BosModuleMeta(
      module: BosModule.documents,
      key: 'documents',
      defaultTitle: 'Documents',
    ),
    BosModuleMeta(
      module: BosModule.inspectorAi,
      key: 'inspector_ai',
      defaultTitle: 'Inspector AI',
    ),
    BosModuleMeta(
      module: BosModule.settings,
      key: 'settings',
      defaultTitle: 'Settings',
    ),
  ];
}

/// International rollout phases: East Africa -> GCC -> India -> Global.
enum TmgExpansionPhase {
  phase1EastAfrica,
  phase2Gcc,
  phase3India,
  phase4Global,
}

class RegionalExpansionSpec {
  final TmgExpansionPhase phase;
  final String label;
  final List<String> countryCodes;
  final String defaultCurrency;
  final String primaryPaymentRails;
  final String taxComplianceLabel;
  final List<String> communicationChannels;

  const RegionalExpansionSpec({
    required this.phase,
    required this.label,
    required this.countryCodes,
    required this.defaultCurrency,
    required this.primaryPaymentRails,
    required this.taxComplianceLabel,
    required this.communicationChannels,
  });

  static const List<RegionalExpansionSpec> phases = [
    RegionalExpansionSpec(
      phase: TmgExpansionPhase.phase1EastAfrica,
      label: 'Phase 1: East Africa',
      countryCodes: ['UG', 'KE', 'TZ', 'RW'],
      defaultCurrency: 'UGX',
      primaryPaymentRails: 'MTN MoMo • Airtel Money • M-Pesa • Bank • Cash',
      taxComplianceLabel: 'TIN / EFRIS / eTIMS Ready',
      communicationChannels: ['WhatsApp Business', 'SMS', 'Phone'],
    ),
    RegionalExpansionSpec(
      phase: TmgExpansionPhase.phase2Gcc,
      label: 'Phase 2: GCC & Middle East',
      countryCodes: ['QA', 'AE', 'SA'],
      defaultCurrency: 'QAR',
      primaryPaymentRails: 'Card POS • Bank Transfer • Payment Link • Cash',
      taxComplianceLabel: 'CR Number & GCC VAT Ready',
      communicationChannels: [
        'WhatsApp Business',
        'SMS',
        'Bilingual EN/AR Receipt',
      ],
    ),
    RegionalExpansionSpec(
      phase: TmgExpansionPhase.phase3India,
      label: 'Phase 3: India',
      countryCodes: ['IN'],
      defaultCurrency: 'INR',
      primaryPaymentRails: 'UPI QR / Link • NEFT/IMPS • Card • Cash',
      taxComplianceLabel: 'GSTIN & HSN/SAC Tax Invoice',
      communicationChannels: ['WhatsApp Business', 'DLT SMS', 'Voice Call'],
    ),
    RegionalExpansionSpec(
      phase: TmgExpansionPhase.phase4Global,
      label: 'Phase 4: Global Worldwide',
      countryCodes: ['US', 'GB', 'EU', 'GLOBAL'],
      defaultCurrency: 'USD',
      primaryPaymentRails: 'Stripe • PayPal • Visa/Mastercard • Bank Wire',
      taxComplianceLabel: 'Standard Tax / VAT Invoice',
      communicationChannels: ['WhatsApp Business', 'Email', 'SMS'],
    ),
  ];

  static RegionalExpansionSpec forCountryOrCurrency({
    String? countryCode,
    String? currencyCode,
  }) {
    final cc = (countryCode ?? '').trim().toUpperCase();
    final curr = (currencyCode ?? '').trim().toUpperCase();
    if (cc == 'IN' || curr == 'INR') return phases[2];
    if (['QA', 'AE', 'SA'].contains(cc) ||
        ['QAR', 'AED', 'SAR'].contains(curr)) {
      return phases[1];
    }
    if (['UG', 'KE', 'TZ', 'RW', 'BI', 'SS'].contains(cc) ||
        ['UGX', 'KES', 'TZS', 'RWF'].contains(curr)) {
      return phases[0];
    }
    return phases[3];
  }
}

/// Priority 2: Sub-Sector Profile ensuring 100% strict sector isolation (zero cross-sector clutter).
class SubSectorProfile {
  final String id;
  final BusinessType sector;
  final String title;
  final String subtitle;
  final String operationsTabLabel;
  final List<String> enabledCapabilities;
  final List<String> blockedSectorModules;

  const SubSectorProfile({
    required this.id,
    required this.sector,
    required this.title,
    required this.subtitle,
    required this.operationsTabLabel,
    required this.enabledCapabilities,
    required this.blockedSectorModules,
  });

  bool isModuleBlocked(String moduleKey) =>
      blockedSectorModules.contains(moduleKey);

  static const List<SubSectorProfile> allProfiles = [
    // Hardware Sub-Sectors
    SubSectorProfile(
      id: 'hardware_retail',
      sector: BusinessType.hardware,
      title: 'Retail Hardware Shop',
      subtitle:
          'Counter POS, box-to-piece unit conversion & fast reorder alerts',
      operationsTabLabel: 'Counter & Unit POS',
      enabledCapabilities: ['pos', 'unit_conversion', 'low_stock_alerts'],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'hardware_depot',
      sector: BusinessType.hardware,
      title: 'Building Materials Yard Depot',
      subtitle: 'Heavy yard stock (cement, steel, timber), delivery gate passes & breakage log',
      operationsTabLabel: 'Yard & Gate Pass',
      enabledCapabilities: [
        'pos',
        'delivery_notes',
        'breakage_log',
        'bulk_stock',
      ],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'hardware_contractor',
      sector: BusinessType.hardware,
      title: 'Wholesale & Contractor Supply',
      subtitle: 'Tiered pricing (Retail/Fundi/Wholesale), proforma LPOs & 30-day contractor credit',
      operationsTabLabel: 'Contractor & LPO Desk',
      enabledCapabilities: [
        'pos',
        'tiered_pricing',
        'contractor_credit',
        'proforma_lpo',
      ],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),

    // Restaurant Sub-Sectors
    SubSectorProfile(
      id: 'restaurant_fastfood',
      sector: BusinessType.restaurant,
      title: 'Fast Food, Cafe & Takeaway',
      subtitle:
          '1-tap counter queue, takeaway/delivery tickets & sold-out toggle',
      operationsTabLabel: 'Quick Counter & Queue',
      enabledCapabilities: [
        'pos',
        'kitchen_tickets',
        'void_pin_guard',
        'wastage_log',
      ],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'hardware_yard',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'restaurant_sitdown',
      sector: BusinessType.restaurant,
      title: 'Sit-Down Restaurant & Bar',
      subtitle: 'Table numbers, open bar tabs, kitchen/bar routing & waiter PIN audit',
      operationsTabLabel: 'Tables & Kitchen/Bar',
      enabledCapabilities: [
        'pos',
        'table_service',
        'kitchen_tickets',
        'void_pin_guard',
        'wastage_log',
      ],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'hardware_yard',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'restaurant_catering',
      sector: BusinessType.restaurant,
      title: 'Catering, Bakery & Cloud Kitchen',
      subtitle: 'Event pre-orders, client deposits, batch prep sheets & rider dispatch',
      operationsTabLabel: 'Orders & Batch Prep',
      enabledCapabilities: [
        'pos',
        'event_deposits',
        'batch_production',
        'wastage_log',
      ],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'hardware_yard',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    // Agriculture Sub-Sectors
    SubSectorProfile(
      id: 'agri_crop',
      sector: BusinessType.agriculture,
      title: 'Crop & Horticulture Farm',
      subtitle: 'Plot/acreage tracking, seed & fertilizer inputs, harvest yield & buyer sales',
      operationsTabLabel: 'Plots & Harvest Log',
      enabledCapabilities: ['plot_tracking', 'input_cost_log', 'harvest_sales'],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'agri_livestock',
      sector: BusinessType.agriculture,
      title: 'Livestock, Poultry & Dairy Farm',
      subtitle: 'Flock/herd counts, daily eggs/milk logs, feed conversion & mortality guard',
      operationsTabLabel: 'Herd, Milk & Eggs',
      enabledCapabilities: [
        'herd_tracking',
        'daily_yield_log',
        'feed_conversion',
        'mortality_log',
      ],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'agri_trader',
      sector: BusinessType.agriculture,
      title: 'Agro-Input Shop & Produce Trader',
      subtitle: 'Agro-dealer counter POS, grain weighing & farmer input-advance recovery',
      operationsTabLabel: 'Agro POS & Weighbridge',
      enabledCapabilities: ['pos', 'produce_weighing', 'farmer_advances'],
      blockedSectorModules: [
        'water',
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    // Water Sub-Sectors
    SubSectorProfile(
      id: 'water_utility',
      sector: BusinessType.water,
      title: 'Piped Water Supply Utility',
      subtitle: 'Meter QR scanning, cubic-meter tariffs, zone collection & leak repair tickets',
      operationsTabLabel: 'Meters & Water Billing',
      enabledCapabilities: [
        'water',
        'meter_qr',
        'leak_tickets',
        'non_revenue_water',
      ],
      blockedSectorModules: [
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'water_borehole',
      sector: BusinessType.water,
      title: 'Borehole & Bulk Water Station',
      subtitle: 'Daily pump volume, jerrycan/tanker sales & station attendant cash sheet',
      operationsTabLabel: 'Pump & Bulk Water',
      enabledCapabilities: [
        'water',
        'bulk_water_dispense',
        'attendant_cash_sheet',
      ],
      blockedSectorModules: [
        'sacco',
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
    SubSectorProfile(
      id: 'water_utility_credit',
      sector: BusinessType.water,
      title: 'Water Utility + Connection Loans (Opt-In)',
      subtitle: 'Full water meter billing plus installment repayment plans for new pipe connections',
      operationsTabLabel: 'Water & Connection Loans',
      enabledCapabilities: [
        'water',
        'meter_qr',
        'connection_installment_loans',
      ],
      blockedSectorModules: [
        'pharmacy',
        'restaurant',
        'school',
        'rentals',
        'fuel',
      ],
    ),
  ];
  static List<SubSectorProfile> profilesForSector(BusinessType sector) {
    final matches = allProfiles.where((p) => p.sector == sector).toList();
    if (matches.isNotEmpty) return matches;
    final cfg =
        BusinessTypeConfig.configs[sector] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final allOtherSectorKeys = BusinessType.values
        .where((t) => t != sector && t != BusinessType.custom)
        .map((t) => t.name)
        .toList();
    return [
      SubSectorProfile(
        id: '${sector.name}_standard',
        sector: sector,
        title: cfg.title,
        subtitle: cfg.subtitle,
        operationsTabLabel: cfg.primaryActionLabel,
        enabledCapabilities: [cfg.primaryModuleKey],
        blockedSectorModules: allOtherSectorKeys,
      ),
    ];
  }
}

/// Phase A & B Governance Lock: Maps every route to 1 of the 8 BOS Pillars
/// and enforces strict cross-sector isolation across all 12 sectors.
class BosGovernanceGuard {
  static const Map<String, BosModule> routePillarRegistry = {
    'worker_pos': BosModule.operations,
    'business_operations': BosModule.operations,
    'asset_registry': BosModule.operations,
    'maintenance_tickets': BosModule.operations,
    'water_utility': BosModule.operations,
    'sacco_ledger': BosModule.operations,
    'rental_management': BosModule.operations,
    'pharmacy_rx': BosModule.operations,
    'school_fees': BosModule.operations,
    'restaurant_kitchen': BosModule.operations,
    'customer_service_hub': BosModule.customers,
    'crm_pipeline': BosModule.customers,
    'receipts_and_clients': BosModule.customers,
    'power_bi_finance': BosModule.finance,
    'staff_and_branches': BosModule.staff,
    'multi_branch_command': BosModule.staff,
    'tmg_marketplace': BosModule.marketplace,
    'procurement_engine': BosModule.marketplace,
    'consulting_exports': BosModule.documents,
    'document_vault': BosModule.documents,
    'performance_inspector': BosModule.inspectorAi,
    'admin_settings': BosModule.settings,
    'approval_workflow': BosModule.settings,
    'executive_governance': BosModule.settings,
    'audit_compliance': BosModule.settings,
    'enterprise_reporting_hub': BosModule.documents,
    'ai_executive_copilot': BosModule.inspectorAi,
    'scheduled_executive_digests': BosModule.documents,
    'external_api_webhooks': BosModule.settings,
    'advanced_role_delegation': BosModule.staff,
    'enterprise_forecasting': BosModule.finance,
    'release_packaging': BosModule.settings,
    'enterprise_sso': BosModule.settings,
  };

  static final List<String> unregisteredRouteDiagnostics = [];

  static bool isRouteRegistered(String routeKey) =>
      routePillarRegistry.containsKey(routeKey.trim());

  static BosModule? tryPillarForRoute(String routeKey) {
    final clean = routeKey.trim();
    final pillar = routePillarRegistry[clean];
    if (pillar == null && clean.isNotEmpty) {
      unregisteredRouteDiagnostics.add(clean);
    }
    return pillar;
  }

  static BosModule pillarForRoute(String routeKey) =>
      tryPillarForRoute(routeKey) ?? BosModule.operations;

  static Set<String> allowedModulesForSector(
    BusinessType sector, {
    bool enableConnectionLoans = false,
    Set<String>? configuredCustomModules,
  }) {
    switch (sector) {
      case BusinessType.water:
        return {'water', if (enableConnectionLoans) 'sacco'};
      case BusinessType.sacco:
        return {'sacco'};
      case BusinessType.rentals:
        return {'rentals'};
      case BusinessType.pharmacy:
        return {'pharmacy', 'pos'};
      case BusinessType.school:
        return {'school', 'pos'};
      case BusinessType.restaurant:
        return {'restaurant', 'pos'};
      case BusinessType.hardware:
        return {'hardware', 'pos'};
      case BusinessType.agriculture:
        return {'agriculture', 'pos'};
      case BusinessType.fuel:
        return {'fuel', 'pos'};
      case BusinessType.logistics:
        return {'logistics', 'pos'};
      case BusinessType.retail:
        return {'retail', 'pos'};
      case BusinessType.service:
        return {'service', 'pos'};
      case BusinessType.custom:
        const allSectorModules = {
          'retail',
          'pos',
          'water',
          'sacco',
          'rentals',
          'pharmacy',
          'school',
          'restaurant',
          'hardware',
          'agriculture',
          'fuel',
          'logistics',
          'service',
        };
        if (configuredCustomModules != null) {
          return configuredCustomModules
              .map((m) => m.trim().toLowerCase())
              .where(allSectorModules.contains)
              .toSet();
        }
        return allSectorModules;
    }
  }

  static bool isModuleAllowed(
    BusinessType sector,
    String moduleKey, {
    bool enableConnectionLoans = false,
    Set<String>? configuredCustomModules,
  }) {
    return allowedModulesForSector(
      sector,
      enableConnectionLoans: enableConnectionLoans,
      configuredCustomModules: configuredCustomModules,
    ).contains(moduleKey);
  }
}
