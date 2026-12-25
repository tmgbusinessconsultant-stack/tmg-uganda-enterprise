class MarketingCampaignMetrics {
  final String businessId;
  final String campaignId;
  final String? providerReceiptId;
  final String? verifiedDataSource;
  final int impressions;
  final int reach;
  final int clicks;
  final int engagement;
  final int leads;
  final int conversions;
  final double adSpend;
  final double attributedRevenue;
  final String currency;
  final DateTime? syncedAtUtc;

  const MarketingCampaignMetrics({
    required this.businessId,
    required this.campaignId,
    this.providerReceiptId,
    this.verifiedDataSource,
    this.impressions = 0,
    this.reach = 0,
    this.clicks = 0,
    this.engagement = 0,
    this.leads = 0,
    this.conversions = 0,
    this.adSpend = 0,
    this.attributedRevenue = 0,
    this.currency = 'USD',
    this.syncedAtUtc,
  });

  factory MarketingCampaignMetrics.unverified({
    required String businessId,
    required String campaignId,
  }) =>
      MarketingCampaignMetrics(businessId: businessId, campaignId: campaignId);

  bool get hasVerifiedData =>
      providerReceiptId != null &&
      providerReceiptId!.trim().isNotEmpty &&
      verifiedDataSource != null &&
      verifiedDataSource!.trim().isNotEmpty &&
      syncedAtUtc != null;

  String get availabilityBanner => hasVerifiedData
      ? 'Verified telemetry from $verifiedDataSource (Receipt: $providerReceiptId)'
      : 'No verified data available';

  double? get costPerLead =>
      (hasVerifiedData && leads > 0) ? (adSpend / leads) : null;

  double? get roas =>
      (hasVerifiedData && adSpend > 0) ? (attributedRevenue / adSpend) : null;
}
