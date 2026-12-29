class MarketplaceTemplateListing {
  final String listingId;
  final String title;
  final String category;
  final String description;
  final String authorName;
  final String authorWorkspaceId;
  final double priceUsd; // 0.0 = Free Community Template; >0 = Canonical USD converted dynamically
  final String deltaJson;
  final String plainText;
  int downloadsCount;
  double rating;
  final List<String> tags;
  final bool isPublished;
  final DateTime createdAtUtc;

  MarketplaceTemplateListing({
    required this.listingId,
    required this.title,
    required this.category,
    required this.description,
    required this.authorName,
    this.authorWorkspaceId = 'tmg_global_verified',
    this.priceUsd = 0.0,
    required this.deltaJson,
    required this.plainText,
    this.downloadsCount = 1,
    this.rating = 4.9,
    List<String>? tags,
    this.isPublished = true,
    DateTime? createdAtUtc,
  }) : tags = tags ?? <String>[],
       createdAtUtc = (createdAtUtc ?? DateTime.now()).toUtc();

  bool get isFree => priceUsd <= 0.0;

  Map<String, dynamic> toJson() => {
    'listingId': listingId,
    'title': title,
    'category': category,
    'description': description,
    'authorName': authorName,
    'authorWorkspaceId': authorWorkspaceId,
    'priceUsd': priceUsd,
    'deltaJson': deltaJson,
    'plainText': plainText,
    'downloadsCount': downloadsCount,
    'rating': rating,
    'tags': tags,
    'isPublished': isPublished,
    'createdAtUtc': createdAtUtc.toIso8601String(),
  };

  factory MarketplaceTemplateListing.fromJson(Map<String, dynamic> map) =>
      MarketplaceTemplateListing(
        listingId: (map['listingId'] ?? '').toString(),
        title: (map['title'] ?? '').toString(),
        category: (map['category'] ?? 'Operations').toString(),
        description: (map['description'] ?? '').toString(),
        authorName: (map['authorName'] ?? 'TMG Global Creator').toString(),
        authorWorkspaceId: (map['authorWorkspaceId'] ?? '').toString(),
        priceUsd: double.tryParse((map['priceUsd'] ?? '0').toString()) ?? 0.0,
        deltaJson: (map['deltaJson'] ?? '[{"insert":"\\n"}]').toString(),
        plainText: (map['plainText'] ?? '').toString(),
        downloadsCount:
            int.tryParse((map['downloadsCount'] ?? '1').toString()) ?? 1,
        rating: double.tryParse((map['rating'] ?? '4.9').toString()) ?? 4.9,
        tags: (map['tags'] as List? ?? []).map((e) => e.toString()).toList(),
        isPublished: map['isPublished'] != false,
        createdAtUtc:
            (DateTime.tryParse((map['createdAtUtc'] ?? '').toString()) ??
                    DateTime.now())
                .toUtc(),
      );
}

class ReferralAffiliateAccount {
  final String uid;
  final String referralCode;
  int referredSignups;
  int paidConversions;
  double commissionPercent;
  double earningsUsd; // Canonical USD base, converted dynamically to user's active currency

  ReferralAffiliateAccount({
    required this.uid,
    required this.referralCode,
    this.referredSignups = 0,
    this.paidConversions = 0,
    this.commissionPercent = 20.0,
    this.earningsUsd = 0.0,
  });

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'referralCode': referralCode,
    'referredSignups': referredSignups,
    'paidConversions': paidConversions,
    'commissionPercent': commissionPercent,
    'earningsUsd': earningsUsd,
  };

  factory ReferralAffiliateAccount.fromJson(Map<String, dynamic> map) =>
      ReferralAffiliateAccount(
        uid: (map['uid'] ?? '').toString(),
        referralCode: (map['referralCode'] ?? '').toString(),
        referredSignups:
            int.tryParse((map['referredSignups'] ?? '0').toString()) ?? 0,
        paidConversions:
            int.tryParse((map['paidConversions'] ?? '0').toString()) ?? 0,
        commissionPercent:
            double.tryParse((map['commissionPercent'] ?? '20.0').toString()) ??
            20.0,
        earningsUsd:
            double.tryParse((map['earningsUsd'] ?? '0.0').toString()) ?? 0.0,
      );
}

class EnterpriseWhiteLabelConfig {
  final String workspaceId;
  String brandName;
  String customDomain;
  String logoUrl;
  String primaryColorHex;
  String customPdfWatermark;
  bool hideTmgBranding;

  EnterpriseWhiteLabelConfig({
    required this.workspaceId,
    this.brandName = 'TMG Global Enterprise',
    this.customDomain = '',
    this.logoUrl = '',
    this.primaryColorHex = '#0F294A',
    this.customPdfWatermark = 'CONFIDENTIAL - Internal Use Only',
    this.hideTmgBranding = false,
  });

  Map<String, dynamic> toJson() => {
    'workspaceId': workspaceId,
    'brandName': brandName,
    'customDomain': customDomain,
    'logoUrl': logoUrl,
    'primaryColorHex': primaryColorHex,
    'customPdfWatermark': customPdfWatermark,
    'hideTmgBranding': hideTmgBranding,
  };

  factory EnterpriseWhiteLabelConfig.fromJson(Map<String, dynamic> map) =>
      EnterpriseWhiteLabelConfig(
        workspaceId: (map['workspaceId'] ?? '').toString(),
        brandName: (map['brandName'] ?? 'TMG Global Enterprise').toString(),
        customDomain: (map['customDomain'] ?? '').toString(),
        logoUrl: (map['logoUrl'] ?? '').toString(),
        primaryColorHex: (map['primaryColorHex'] ?? '#0F294A').toString(),
        customPdfWatermark:
            (map['customPdfWatermark'] ?? 'CONFIDENTIAL - Internal Use Only')
                .toString(),
        hideTmgBranding: map['hideTmgBranding'] == true,
      );
}
