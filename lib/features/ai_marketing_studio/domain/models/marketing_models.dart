import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../../models/catalog_item_model.dart';

enum MarketingCampaignStatus {
  draft,
  generated,
  needsReview,
  approved,
  archived,
  failed;

  static MarketingCampaignStatus fromName(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    return MarketingCampaignStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == clean,
      orElse: () => MarketingCampaignStatus.draft,
    );
  }
}

enum MarketingSyncStatus {
  localSaved,
  pendingSync,
  synced,
  syncFailed;

  static MarketingSyncStatus fromName(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    return MarketingSyncStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == clean,
      orElse: () => MarketingSyncStatus.localSaved,
    );
  }
}

class MarketingProductSnapshot {
  final String productId;
  final String productName;
  final String description;
  final double? sellingPrice;
  final String currency;
  final String availability;
  final String businessId;
  final String branchId;
  final DateTime capturedAtUtc;
  final String dataSource;
  final bool isExpiredOffer;

  const MarketingProductSnapshot({
    required this.productId,
    required this.productName,
    required this.description,
    required this.sellingPrice,
    required this.currency,
    required this.availability,
    required this.businessId,
    required this.branchId,
    required this.capturedAtUtc,
    required this.dataSource,
    this.isExpiredOffer = false,
  });

  factory MarketingProductSnapshot.fromCatalogItem(
    CatalogItemModel item, {
    required String businessId,
    bool isOffline = false,
  }) {
    if (item.businessId.trim().isNotEmpty &&
        item.businessId.trim() != businessId.trim()) {
      throw StateError('Cross-tenant product snapshot denied for ${item.id}.');
    }
    final price = item.sellingPriceUGX > 0 ? item.sellingPriceUGX : null;
    return MarketingProductSnapshot(
      productId: item.id,
      productName: item.name.trim(),
      description: (item.description ?? '').trim(),
      sellingPrice: price,
      currency: item.currencyCode.trim().isEmpty
          ? 'USD'
          : item.currencyCode.trim().toUpperCase(),
      availability: item.inventoryStatus,
      businessId: businessId.trim(),
      branchId: item.branchId.trim(),
      capturedAtUtc: DateTime.now().toUtc(),
      dataSource: isOffline ? 'offline_cache' : 'verified_catalog',
      isExpiredOffer: item.expiryStatus == ExpiryStatus.expired,
    );
  }

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'productName': productName,
    'description': description,
    'sellingPrice': sellingPrice,
    'currency': currency,
    'availability': availability,
    'businessId': businessId,
    'branchId': branchId,
    'capturedAtUtc': capturedAtUtc.toIso8601String(),
    'dataSource': dataSource,
    'isExpiredOffer': isExpiredOffer,
  };

  factory MarketingProductSnapshot.fromMap(Map<String, dynamic> m) =>
      MarketingProductSnapshot(
        productId: m['productId']?.toString() ?? '',
        productName: m['productName']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        sellingPrice: (m['sellingPrice'] as num?)?.toDouble(),
        currency: m['currency']?.toString() ?? 'USD',
        availability: m['availability']?.toString() ?? 'UNKNOWN',
        businessId: m['businessId']?.toString() ?? '',
        branchId: m['branchId']?.toString() ?? '',
        capturedAtUtc:
            DateTime.tryParse(m['capturedAtUtc']?.toString() ?? '') ??
            DateTime.now().toUtc(),
        dataSource: m['dataSource']?.toString() ?? 'verified_catalog',
        isExpiredOffer: m['isExpiredOffer'] == true,
      );
}

class MarketingBrandProfile {
  final String businessId;
  final String businessName;
  final String tagline;
  final String tone;
  final String targetAudience;
  final String preferredLanguage;
  final String primaryHex;
  final String accentHex;
  final String contactPhone;
  final String storefrontUrl;
  final String defaultCta;
  final DateTime updatedAtUtc;

  const MarketingBrandProfile({
    required this.businessId,
    required this.businessName,
    this.tagline = '',
    this.tone = 'Professional & Welcoming',
    this.targetAudience = 'Local & Regional Customers',
    this.preferredLanguage = 'en',
    this.primaryHex = '#0A192F',
    this.accentHex = '#D4AF37',
    this.contactPhone = '',
    this.storefrontUrl = '',
    this.defaultCta = 'Order Now on WhatsApp',
    required this.updatedAtUtc,
  });

  MarketingBrandProfile copyWith({
    String? businessName,
    String? tagline,
    String? tone,
    String? targetAudience,
    String? preferredLanguage,
    String? primaryHex,
    String? accentHex,
    String? contactPhone,
    String? storefrontUrl,
    String? defaultCta,
  }) => MarketingBrandProfile(
    businessId: businessId,
    businessName: businessName ?? this.businessName,
    tagline: tagline ?? this.tagline,
    tone: tone ?? this.tone,
    targetAudience: targetAudience ?? this.targetAudience,
    preferredLanguage: preferredLanguage ?? this.preferredLanguage,
    primaryHex: primaryHex ?? this.primaryHex,
    accentHex: accentHex ?? this.accentHex,
    contactPhone: contactPhone ?? this.contactPhone,
    storefrontUrl: storefrontUrl ?? this.storefrontUrl,
    defaultCta: defaultCta ?? this.defaultCta,
    updatedAtUtc: DateTime.now().toUtc(),
  );

  Map<String, dynamic> toMap() => {
    'businessId': businessId,
    'businessName': businessName,
    'tagline': tagline,
    'tone': tone,
    'targetAudience': targetAudience,
    'preferredLanguage': preferredLanguage,
    'primaryHex': primaryHex,
    'accentHex': accentHex,
    'contactPhone': contactPhone,
    'storefrontUrl': storefrontUrl,
    'defaultCta': defaultCta,
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
  };

  factory MarketingBrandProfile.fromMap(Map<String, dynamic> m) =>
      MarketingBrandProfile(
        businessId: m['businessId']?.toString() ?? '',
        businessName: m['businessName']?.toString() ?? '',
        tagline: m['tagline']?.toString() ?? '',
        tone: m['tone']?.toString() ?? 'Professional & Welcoming',
        targetAudience:
            m['targetAudience']?.toString() ?? 'Local & Regional Customers',
        preferredLanguage: m['preferredLanguage']?.toString() ?? 'en',
        primaryHex: m['primaryHex']?.toString() ?? '#0A192F',
        accentHex: m['accentHex']?.toString() ?? '#D4AF37',
        contactPhone: m['contactPhone']?.toString() ?? '',
        storefrontUrl: m['storefrontUrl']?.toString() ?? '',
        defaultCta: m['defaultCta']?.toString() ?? 'Order Now on WhatsApp',
        updatedAtUtc:
            DateTime.tryParse(m['updatedAtUtc']?.toString() ?? '') ??
            DateTime.now().toUtc(),
      );
}

class CampaignScene {
  final int startSeconds;
  final int endSeconds;
  final String visualDirection;
  final String voiceover;
  final String onScreenText;
  final String imagePrompt;

  const CampaignScene({
    required this.startSeconds,
    required this.endSeconds,
    required this.visualDirection,
    required this.voiceover,
    required this.onScreenText,
    this.imagePrompt = '',
  });

  Map<String, dynamic> toMap() => {
    'startSeconds': startSeconds,
    'endSeconds': endSeconds,
    'visualDirection': visualDirection,
    'voiceover': voiceover,
    'onScreenText': onScreenText,
    'imagePrompt': imagePrompt,
  };

  factory CampaignScene.fromMap(Map<String, dynamic> m) => CampaignScene(
    startSeconds: (m['startSeconds'] as num?)?.toInt() ?? 0,
    endSeconds: (m['endSeconds'] as num?)?.toInt() ?? 5,
    visualDirection: m['visualDirection']?.toString() ?? '',
    voiceover: m['voiceover']?.toString() ?? '',
    onScreenText: m['onScreenText']?.toString() ?? '',
    imagePrompt: m['imagePrompt']?.toString() ?? '',
  );
}

class CampaignQualityReport {
  final bool passedDeterministicChecks;
  final List<String> blockingErrors;
  final List<String> editorialWarnings;
  final int qualityScore;

  const CampaignQualityReport({
    required this.passedDeterministicChecks,
    required this.blockingErrors,
    required this.editorialWarnings,
    required this.qualityScore,
  });

  Map<String, dynamic> toMap() => {
    'passedDeterministicChecks': passedDeterministicChecks,
    'blockingErrors': blockingErrors,
    'editorialWarnings': editorialWarnings,
    'qualityScore': qualityScore,
  };

  factory CampaignQualityReport.fromMap(Map<String, dynamic> m) =>
      CampaignQualityReport(
        passedDeterministicChecks: m['passedDeterministicChecks'] == true,
        blockingErrors:
            (m['blockingErrors'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        editorialWarnings:
            (m['editorialWarnings'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        qualityScore: (m['qualityScore'] as num?)?.toInt() ?? 0,
      );
}

class MarketingCampaign {
  final String campaignId;
  final String businessId;
  final int revision;
  final MarketingCampaignStatus status;
  final MarketingSyncStatus syncStatus;
  final String? lastSyncError;
  final String title;
  final String platform;
  final String language;
  final String objective;
  final int durationSeconds;
  final String headline;
  final String caption;
  final String whatsappMessage;
  final String callToAction;
  final List<CampaignScene> scenes;
  final MarketingProductSnapshot? productSnapshot;
  final CampaignQualityReport? qualityReport;
  final String generationSource;
  final String? approvedByUid;
  final DateTime? approvedAtUtc;
  final String? approvedContentHash;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  const MarketingCampaign({
    required this.campaignId,
    required this.businessId,
    this.revision = 1,
    this.status = MarketingCampaignStatus.draft,
    this.syncStatus = MarketingSyncStatus.localSaved,
    this.lastSyncError,
    required this.title,
    required this.platform,
    required this.language,
    this.objective = 'Product Promotion',
    this.durationSeconds = 30,
    this.headline = '',
    this.caption = '',
    this.whatsappMessage = '',
    this.callToAction = '',
    this.scenes = const [],
    this.productSnapshot,
    this.qualityReport,
    this.generationSource = 'deterministic_fallback',
    this.approvedByUid,
    this.approvedAtUtc,
    this.approvedContentHash,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  bool get isFallbackDraft => generationSource != 'tmg_ai_gateway';

  String computeContentHash() {
    final canonical = jsonEncode({
      'businessId': businessId.trim(),
      'campaignId': campaignId.trim(),
      'revision': revision,
      'title': title.trim(),
      'platform': platform.trim(),
      'language': language.trim(),
      'objective': objective.trim(),
      'durationSeconds': durationSeconds,
      'headline': headline.trim(),
      'caption': caption.trim(),
      'whatsappMessage': whatsappMessage.trim(),
      'callToAction': callToAction.trim(),
      'scenes': scenes.map((s) => s.toMap()).toList(),
      'productSnapshot': productSnapshot?.toMap(),
    });
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  bool get hasValidApproval =>
      status == MarketingCampaignStatus.approved &&
      approvedByUid != null &&
      approvedByUid!.trim().isNotEmpty &&
      approvedAtUtc != null &&
      approvedContentHash != null &&
      approvedContentHash == computeContentHash();

  MarketingCampaign copyWith({
    int? revision,
    MarketingCampaignStatus? status,
    MarketingSyncStatus? syncStatus,
    String? lastSyncError,
    bool clearSyncError = false,
    String? title,
    String? platform,
    String? language,
    String? objective,
    int? durationSeconds,
    String? headline,
    String? caption,
    String? whatsappMessage,
    String? callToAction,
    List<CampaignScene>? scenes,
    MarketingProductSnapshot? productSnapshot,
    CampaignQualityReport? qualityReport,
    String? generationSource,
    String? approvedByUid,
    DateTime? approvedAtUtc,
    String? approvedContentHash,
    bool clearApproval = false,
  }) => MarketingCampaign(
    campaignId: campaignId,
    businessId: businessId,
    revision: revision ?? this.revision,
    status: status ?? this.status,
    syncStatus: syncStatus ?? this.syncStatus,
    lastSyncError: clearSyncError
        ? null
        : (lastSyncError ?? this.lastSyncError),
    title: title ?? this.title,
    platform: platform ?? this.platform,
    language: language ?? this.language,
    objective: objective ?? this.objective,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    headline: headline ?? this.headline,
    caption: caption ?? this.caption,
    whatsappMessage: whatsappMessage ?? this.whatsappMessage,
    callToAction: callToAction ?? this.callToAction,
    scenes: scenes ?? this.scenes,
    productSnapshot: productSnapshot ?? this.productSnapshot,
    qualityReport: qualityReport ?? this.qualityReport,
    generationSource: generationSource ?? this.generationSource,
    approvedByUid: clearApproval ? null : (approvedByUid ?? this.approvedByUid),
    approvedAtUtc: clearApproval ? null : (approvedAtUtc ?? this.approvedAtUtc),
    approvedContentHash: clearApproval
        ? null
        : (approvedContentHash ?? this.approvedContentHash),
    createdAtUtc: createdAtUtc,
    updatedAtUtc: DateTime.now().toUtc(),
  );

  /// Materially edits campaign content and automatically invalidates any prior human approval.
  MarketingCampaign withContentEdit({
    String? title,
    String? headline,
    String? caption,
    String? whatsappMessage,
    String? callToAction,
    List<CampaignScene>? scenes,
  }) {
    final nextStatus = status == MarketingCampaignStatus.approved
        ? MarketingCampaignStatus.needsReview
        : status;
    return copyWith(
      status: nextStatus,
      syncStatus: MarketingSyncStatus.localSaved,
      title: title,
      headline: headline,
      caption: caption,
      whatsappMessage: whatsappMessage,
      callToAction: callToAction,
      scenes: scenes,
      clearApproval: true,
    );
  }

  Map<String, dynamic> toMap() => {
    'campaignId': campaignId,
    'businessId': businessId,
    'revision': revision,
    'status': status.name,
    'syncStatus': syncStatus.name,
    if (lastSyncError != null) 'lastSyncError': lastSyncError,
    'title': title,
    'platform': platform,
    'language': language,
    'objective': objective,
    'durationSeconds': durationSeconds,
    'headline': headline,
    'caption': caption,
    'whatsappMessage': whatsappMessage,
    'callToAction': callToAction,
    'scenes': scenes.map((s) => s.toMap()).toList(),
    if (productSnapshot != null) 'productSnapshot': productSnapshot!.toMap(),
    if (qualityReport != null) 'qualityReport': qualityReport!.toMap(),
    'generationSource': generationSource,
    if (approvedByUid != null) 'approvedByUid': approvedByUid,
    if (approvedAtUtc != null)
      'approvedAtUtc': approvedAtUtc!.toIso8601String(),
    if (approvedContentHash != null) 'approvedContentHash': approvedContentHash,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
  };

  factory MarketingCampaign.fromMap(Map<String, dynamic> m) =>
      MarketingCampaign(
        campaignId: m['campaignId']?.toString() ?? '',
        businessId: m['businessId']?.toString() ?? '',
        revision: (m['revision'] as num?)?.toInt() ?? 1,
        status: MarketingCampaignStatus.fromName(m['status']?.toString()),
        syncStatus: MarketingSyncStatus.fromName(m['syncStatus']?.toString()),
        lastSyncError: m['lastSyncError']?.toString(),
        title: m['title']?.toString() ?? '',
        platform: m['platform']?.toString() ?? 'instagram_reels',
        language: m['language']?.toString() ?? 'en',
        objective: m['objective']?.toString() ?? 'Product Promotion',
        durationSeconds: (m['durationSeconds'] as num?)?.toInt() ?? 30,
        headline: m['headline']?.toString() ?? '',
        caption: m['caption']?.toString() ?? '',
        whatsappMessage: m['whatsappMessage']?.toString() ?? '',
        callToAction: m['callToAction']?.toString() ?? '',
        scenes:
            (m['scenes'] as List?)
                ?.whereType<Map>()
                .map((e) => CampaignScene.fromMap(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
        productSnapshot: m['productSnapshot'] is Map
            ? MarketingProductSnapshot.fromMap(
                Map<String, dynamic>.from(m['productSnapshot'] as Map),
              )
            : null,
        qualityReport: m['qualityReport'] is Map
            ? CampaignQualityReport.fromMap(
                Map<String, dynamic>.from(m['qualityReport'] as Map),
              )
            : null,
        generationSource:
            m['generationSource']?.toString() ?? 'deterministic_fallback',
        approvedByUid: m['approvedByUid']?.toString(),
        approvedAtUtc: DateTime.tryParse(m['approvedAtUtc']?.toString() ?? ''),
        approvedContentHash: m['approvedContentHash']?.toString(),
        createdAtUtc:
            DateTime.tryParse(m['createdAtUtc']?.toString() ?? '') ??
            DateTime.now().toUtc(),
        updatedAtUtc:
            DateTime.tryParse(m['updatedAtUtc']?.toString() ?? '') ??
            DateTime.now().toUtc(),
      );
}
