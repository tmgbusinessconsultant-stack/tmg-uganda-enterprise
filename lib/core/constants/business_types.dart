enum BusinessType { retail, pharmacy, restaurant, hardware, service, water, custom }
class BusinessTypeConfig {
  final BusinessType type;
  final String title;
  final String subtitle;
  final String itemLabel;
  final String unitLabel;
  final bool trackExpiry;
  final bool trackBatchNumber;
  final bool trackWorkerCommission;
  final bool defaultTrackStock;
  final List<String> defaultCategories;
  final List<String> consultingKPIs;
  const BusinessTypeConfig({required this.type, required this.title, required this.subtitle, required this.itemLabel, required this.unitLabel, required this.trackExpiry, required this.trackBatchNumber, required this.trackWorkerCommission, required this.defaultTrackStock, required this.defaultCategories, required this.consultingKPIs});
  static const Map<BusinessType, BusinessTypeConfig> configs = {
    BusinessType.retail: BusinessTypeConfig(type: BusinessType.retail, title: 'Retail / Supermarket / Kiosk', subtitle: 'Track stock, barcodes, expiry dates & peak shopping hours', itemLabel: 'Product', unitLabel: 'Pieces / Packs', trackExpiry: true, trackBatchNumber: false, trackWorkerCommission: false, defaultTrackStock: true, defaultCategories: ['General', 'Groceries', 'Beverages', 'Dairy & Fresh', 'Household', 'Cosmetics'], consultingKPIs: ['Fast vs. Slow Moving Stock', '30/7/1-Day Expiry Loss Prevention', 'Peak Shopping Hour Optimization']),
    BusinessType.pharmacy: BusinessTypeConfig(type: BusinessType.pharmacy, title: 'Pharmacy / Drug Shop / Clinic', subtitle: 'Strict batch tracking, medicine expiry alerts & daily sales', itemLabel: 'Medicine / Item', unitLabel: 'Tablets / Strips / Bottles', trackExpiry: true, trackBatchNumber: true, trackWorkerCommission: false, defaultTrackStock: true, defaultCategories: ['Tablets & Capsules', 'Syrups & Liquids', 'Injections', 'First Aid', 'Personal Care'], consultingKPIs: ['Zero-Expiry Medicine Rotation', 'High-Demand Drug Stockout Alerts', 'Daily Net Margin Analysis']),
    BusinessType.restaurant: BusinessTypeConfig(type: BusinessType.restaurant, title: 'Restaurant / Cafe / Bar', subtitle: 'Menu sales, drinks, wastage & meal-time rushes', itemLabel: 'Menu Item / Drink', unitLabel: 'Plates / Bottles / Portions', trackExpiry: true, trackBatchNumber: false, trackWorkerCommission: false, defaultTrackStock: false, defaultCategories: ['Main Meals', 'Snacks & Bites', 'Soft Drinks', 'Bar & Beverages', 'Takeaway'], consultingKPIs: ['Food Cost vs. Sales Margin', 'Peak Meal & Bar Hours', 'Weekend vs. Weekday Revenue Spike']),
    BusinessType.hardware: BusinessTypeConfig(type: BusinessType.hardware, title: 'Hardware / Wholesale / Agro', subtitle: 'Bulk units (bags, meters), supplier restocks & credit sales', itemLabel: 'Material / Bulk Item', unitLabel: 'Bags / Pieces / Meters', trackExpiry: false, trackBatchNumber: false, trackWorkerCommission: false, defaultTrackStock: true, defaultCategories: ['Cement & Building', 'Plumbing', 'Electrical', 'Paint & Timber', 'Tools & Fasteners'], consultingKPIs: ['Bulk Profit Margin per Category', 'Credit Recovery & Debtor Tracking', 'Seasonal Construction Demand']),
    BusinessType.service: BusinessTypeConfig(type: BusinessType.service, title: 'Service (Salon, Garage, Studio)', subtitle: 'Services rendered, staff commissions & repeat clients', itemLabel: 'Service', unitLabel: 'Sessions / Jobs', trackExpiry: false, trackBatchNumber: false, trackWorkerCommission: true, defaultTrackStock: false, defaultCategories: ['Standard Service', 'VIP / Express', 'Repairs & Maintenance', 'Consultation', 'Add-Ons'], consultingKPIs: ['Staff Performance & Commission Ranking', 'Busiest Days for Staffing Shifts', 'Service Profit Margin']),
    BusinessType.water: BusinessTypeConfig(type: BusinessType.water, title: 'Water Utility / Piped Water Supply', subtitle: 'Manage piped water customers, meter numbers, service zones & GPS locations', itemLabel: 'Water Connection', unitLabel: 'Cubic Meters (m3)', trackExpiry: false, trackBatchNumber: false, trackWorkerCommission: false, defaultTrackStock: false, defaultCategories: ['Domestic Connection', 'Commercial Connection', 'Institutional', 'Public Standpipe'], consultingKPIs: ['Active Metered Connections', 'Zone Coverage Growth', 'Non-Revenue Water Control']),
    BusinessType.custom: BusinessTypeConfig(type: BusinessType.custom, title: 'Custom / Hybrid Business', subtitle: 'Combine physical products & services with flexible categories', itemLabel: 'Item / Service', unitLabel: 'Units / Sessions', trackExpiry: true, trackBatchNumber: false, trackWorkerCommission: false, defaultTrackStock: false, defaultCategories: ['General', 'Products', 'Services', 'Wholesale', 'Special Orders'], consultingKPIs: ['Revenue Mix (Products vs Services)', 'Net Margin Optimization', 'Branch Growth Comparison']),
  };
}

