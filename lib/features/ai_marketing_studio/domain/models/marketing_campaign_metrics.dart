class MarketingCampaignMetrics {
  final String businessId;
  final String campaignId;
  final String? publicationId;
  final String? providerReceiptId;
  final String? verifiedDataSource;
  final bool serverVerified;
  final int? impressions;
  final int? reach;
  final int? clicks;
  final int? engagement;
  final int? leads;
  final int? conversions;
  final double? adSpend;
  final double? attributedRevenue;
  final String currency;
  final DateTime? syncedAtUtc;

  const MarketingCampaignMetrics({
    required this.businessId,
    required this.campaignId,
    this.publicationId,
    this.providerReceiptId,
    this.verifiedDataSource,
    this.serverVerified = false,
    this.impressions,
    this.reach,
    this.clicks,
    this.engagement,
    this.leads,
    this.conversions,
    this.adSpend,
    this.attributedRevenue,
    this.currency = 'USD',
    this.syncedAtUtc,
  });

  factory MarketingCampaignMetrics.unverified({
    required String businessId,
    required String campaignId,
  }) => MarketingCampaignMetrics(
    businessId: businessId,
    campaignId: campaignId,
    serverVerified: false,
  );

  bool get hasVerifiedData =>
      serverVerified &&
      providerReceiptId != null &&
      providerReceiptId!.trim().isNotEmpty &&
      verifiedDataSource != null &&
      verifiedDataSource!.trim().isNotEmpty &&
      syncedAtUtc != null;

  String get availabilityBanner => hasVerifiedData
      ? 'Verified telemetry from $verifiedDataSource (Receipt: $providerReceiptId)'
      : 'No verified data available';

  double? get costPerLead =>
      (hasVerifiedData && adSpend != null && leads != null && leads! > 0)
      ? (adSpend! / leads!)
      : null;

  double? get roas =>
      (hasVerifiedData &&
          adSpend != null &&
          attributedRevenue != null &&
          adSpend! > 0)
      ? (attributedRevenue! / adSpend!)
      : null;

  Map<String, dynamic> toMap() => {
    'businessId': businessId,
    'campaignId': campaignId,
    if (publicationId != null) 'publicationId': publicationId,
    if (providerReceiptId != null) 'providerReceiptId': providerReceiptId,
    if (verifiedDataSource != null) 'verifiedDataSource': verifiedDataSource,
    'serverVerified': serverVerified,
    if (impressions != null) 'impressions': impressions,
    if (reach != null) 'reach': reach,
    if (clicks != null) 'clicks': clicks,
    if (engagement != null) 'engagement': engagement,
    if (leads != null) 'leads': leads,
    if (conversions != null) 'conversions': conversions,
    if (adSpend != null) 'adSpend': adSpend,
    if (attributedRevenue != null) 'attributedRevenue': attributedRevenue,
    'currency': currency,
    if (syncedAtUtc != null) 'syncedAtUtc': syncedAtUtc!.toIso8601String(),
  };

  factory MarketingCampaignMetrics.fromMap(Map<String, dynamic> m) =>
      MarketingCampaignMetrics(
        businessId: m['businessId']?.toString() ?? '',
        campaignId: m['campaignId']?.toString() ?? '',
        publicationId: m['publicationId']?.toString(),
        providerReceiptId: m['providerReceiptId']?.toString(),
        verifiedDataSource: m['verifiedDataSource']?.toString(),
        serverVerified: m['serverVerified'] == true,
        impressions: (m['impressions'] as num?)?.toInt(),
        reach: (m['reach'] as num?)?.toInt(),
        clicks: (m['clicks'] as num?)?.toInt(),
        engagement: (m['engagement'] as num?)?.toInt(),
        leads: (m['leads'] as num?)?.toInt(),
        conversions: (m['conversions'] as num?)?.toInt(),
        adSpend: (m['adSpend'] as num?)?.toDouble(),
        attributedRevenue: (m['attributedRevenue'] as num?)?.toDouble(),
        currency: m['currency']?.toString() ?? 'USD',
        syncedAtUtc: DateTime.tryParse(m['syncedAtUtc']?.toString() ?? ''),
      );
}
