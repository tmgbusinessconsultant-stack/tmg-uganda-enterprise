// F9 family: docs/families/F9.md
import '../../../widgets/country_phone_field.dart';
import '../../../core/localization/language_governance_engine.dart';
import '../../../core/utils/country_dial_service.dart';
import '../../../core/utils/product_photo_helper.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/market_config.dart';
import '../../../core/constants/business_types.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_service.dart';
import '../../../firebase_options.dart';
import '../../../models/business_model.dart';
import '../services/marketplace_url_service.dart';
import '../services/marketplace_analytics_engine.dart';
import 'widgets/marketplace_listing_card.dart';
import 'widgets/marketplace_orders_panel.dart';
import '../services/marketplace_ai_assistant_service.dart';
import '../services/marketplace_discovery_service.dart';
import '../services/marketplace_publication_policy.dart';
import '../services/marketplace_rfq_policy.dart';
import '../../../models/catalog_item_model.dart';
import '../../../services/exports/ai_document_pdf_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../../ai_center/domain/document_permissions.dart';

import '../../../widgets/tmg_messenger.dart';
import '../../../services/marketplace_order_service.dart';

enum MarketplaceListingStatus {
  draft,
  pendingReview,
  approved,
  rejected,
  suspended;

  static MarketplaceListingStatus fromName(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'published' || clean == 'live') {
      return MarketplaceListingStatus.approved;
    }
    return MarketplaceListingStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == clean,
      orElse: () => MarketplaceListingStatus.pendingReview,
    );
  }
}

enum MarketplaceLoadStatus {
  loading,
  loaded,
  empty,
  offlineCache,
  error,
  retrying,
}

enum SellerPublicationLifecycleState {
  draft('Draft', 'Not submitted to the public marketplace yet.'),
  awaitingSellerVerification(
    'Awaiting Seller Verification',
    'Complete seller KYC verification before listings become publicly visible.',
  ),
  pendingReview(
    'Submitted for Review',
    'Listing is queued for marketplace moderation approval.',
  ),
  published('Published & Live', 'Visible to buyers on TMG Global Marketplace.'),
  rejected(
    'Rejected',
    'Listing or seller verification was declined. Update details and resubmit.',
  ),
  suspended(
    'Suspended',
    'Seller or listing is suspended by TMG Marketplace Governance.',
  );

  final String label;
  final String sellerGuidance;
  const SellerPublicationLifecycleState(this.label, this.sellerGuidance);
}

class PublicMarketplaceListing {
  final String listingId;
  final String businessId;
  final String productId;
  final String productName;
  final String category;
  final String description;
  final double price;
  final String currency;
  final String imageUrl;
  final bool isAvailable;
  final String businessName;
  final String locationText;
  final String countryCode;
  final String city;
  final String region;
  final String serviceCoverage;
  final String whatsappPhone;
  final String websiteUrl;
  final String sectorType;
  final String sectorLabel;
  final String unitLabel;
  final SellerVerificationStatus verificationStatus;
  final MarketplaceListingStatus moderationStatus;
  final String customStorefrontDomain;
  final String updatedAtUtc;

  bool get isVerifiedSeller =>
      verificationStatus == SellerVerificationStatus.verified;

  bool get isApprovedForPublic =>
      moderationStatus == MarketplaceListingStatus.approved;

  static SellerPublicationLifecycleState evaluatePublicationState({
    required BusinessModel biz,
    required CatalogItemModel item,
    MarketplaceListingStatus? explicitModerationStatus,
  }) {
    return MarketplacePublicationPolicy.evaluate(
      biz: biz,
      item: item,
      explicitModerationStatus: explicitModerationStatus,
    ).lifecycleState;
  }

  const PublicMarketplaceListing({
    required this.listingId,
    required this.businessId,
    required this.productId,
    required this.productName,
    required this.category,
    this.description = '',
    required this.price,
    required this.currency,
    this.imageUrl = '',
    this.isAvailable = true,
    required this.businessName,
    required this.locationText,
    this.countryCode = '',
    this.city = '',
    this.region = '',
    this.serviceCoverage = '',
    required this.whatsappPhone,
    this.websiteUrl = '',
    this.sectorType = 'retail',
    this.sectorLabel = 'Retail & General Shop',
    this.unitLabel = 'unit',
    this.verificationStatus = SellerVerificationStatus.pending,
    this.moderationStatus = MarketplaceListingStatus.pendingReview,
    this.customStorefrontDomain = '',
    this.updatedAtUtc = '',
  });

  String get shareStorefrontUrl =>
      MarketplaceUrlService.storefrontUrlForBusiness(
        businessId,
        customDomain: customStorefrontDomain,
      );

  static String sanitizeWebsiteUrl(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) return '';
    final uri = Uri.tryParse(clean);
    if (uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.contains('.')) {
      return clean;
    }
    if (!clean.contains('://') && clean.contains('.') && !clean.contains(' ')) {
      final withHttps = Uri.tryParse('https://$clean');
      if (withHttps != null && withHttps.host.contains('.')) {
        return 'https://$clean';
      }
    }
    return '';
  }

  static ({String city, String region, String countryCode})
  parseStructuredLocation(
    String rawLocation, {
    String fallbackCountryCode = '',
  }) {
    final parts = rawLocation
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final cc = fallbackCountryCode.trim().toUpperCase();
    if (parts.isEmpty) {
      return (city: '', region: '', countryCode: cc);
    }
    if (parts.length == 1) {
      return (city: parts[0], region: '', countryCode: cc);
    }
    if (parts.length == 2) {
      return (city: parts[0], region: parts[1], countryCode: cc);
    }
    return (
      city: parts[0],
      region: parts[1],
      countryCode: cc.isNotEmpty ? cc : parts.last.toUpperCase(),
    );
  }

  factory PublicMarketplaceListing.fromBusinessAndProduct({
    required BusinessModel biz,
    required dynamic item,
    String? updatedAtUtc,
  }) {
    final lid = '${biz.id}_${item.id}';
    final config =
        BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final loc = (biz.locationText ?? '').trim().isNotEmpty
        ? biz.locationText!.trim()
        : (biz.branches.isNotEmpty ? biz.branches.first.name : '');
    final wa = (biz.whatsappPhone ?? '').trim().isNotEmpty
        ? biz.whatsappPhone!.trim()
        : biz.phone.trim();
    return PublicMarketplaceListing(
      listingId: lid,
      businessId: biz.id,
      productId: item.id as String,
      productName: (item.name as String).trim(),
      category: (item.category as String).trim(),
      description: ((item.description as String?) ?? '').trim(),
      price: (item.sellingPriceUGX as num).toDouble(),
      currency: biz.currencyCode,
      imageUrl: ProductPhotoHelper.sanitizeImageSource(
        item.imageUrl as String?,
      ),
      isAvailable: !(item.isOutOfStock as bool),
      businessName: biz.businessName.trim().isNotEmpty
          ? biz.businessName.trim()
          : biz.bossName.trim(),
      locationText: loc,
      countryCode: biz.countryCode.trim().toUpperCase(),
      city: parseStructuredLocation(
        loc,
        fallbackCountryCode: biz.countryCode,
      ).city,
      region: parseStructuredLocation(
        loc,
        fallbackCountryCode: biz.countryCode,
      ).region,
      serviceCoverage: loc,
      whatsappPhone: wa,
      websiteUrl: sanitizeWebsiteUrl(biz.publicWebsiteUrl),
      sectorType: biz.businessType.name,
      sectorLabel: config.title,
      unitLabel: config.unitLabel,
      verificationStatus: biz.verificationStatus,
      moderationStatus: item is CatalogItemModel
          ? MarketplacePublicationPolicy.resolveExplicitModerationStatus(
              item: item,
            )
          : MarketplaceListingStatus.pendingReview,
      updatedAtUtc: updatedAtUtc ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  Map<String, dynamic> toPublicMap() => {
    'listingId': listingId,
    'businessId': businessId,
    'productId': productId,
    'productName': productName,
    'category': category,
    'description': description,
    'price': price,
    'currency': currency,
    'imageUrl': imageUrl,
    'isAvailable': isAvailable,
    'businessName': businessName,
    'locationText': locationText,
    if (countryCode.isNotEmpty) 'countryCode': countryCode,
    if (city.isNotEmpty) 'city': city,
    if (region.isNotEmpty) 'region': region,
    if (serviceCoverage.isNotEmpty) 'serviceCoverage': serviceCoverage,
    'whatsappPhone': whatsappPhone,
    'websiteUrl': websiteUrl,
    'sectorType': sectorType,
    'sectorLabel': sectorLabel,
    'unitLabel': unitLabel,
    'verificationStatus': verificationStatus.name,
    'moderationStatus': moderationStatus.name,
    'isVerifiedSeller': isVerifiedSeller,
    if (customStorefrontDomain.isNotEmpty)
      'customStorefrontDomain': customStorefrontDomain,
    'updatedAtUtc': updatedAtUtc,
  };

  factory PublicMarketplaceListing.fromMap(String id, Map<String, dynamic> m) {
    final rawSector = (m['sectorType'] ?? 'retail').toString();
    final matchedType = BusinessType.values.firstWhere(
      (t) => t.name == rawSector,
      orElse: () => BusinessType.retail,
    );
    final config = BusinessTypeConfig.configs[matchedType]!;
    final loc = (m['locationText'] ?? '').toString();
    final wa = (m['whatsappPhone'] ?? '').toString();
    return PublicMarketplaceListing(
      listingId: id,
      businessId: (m['businessId'] ?? '').toString(),
      productId: (m['productId'] ?? '').toString(),
      productName: (m['productName'] ?? '').toString(),
      category: (m['category'] ?? 'General').toString(),
      description: (m['description'] ?? '').toString(),
      price: (m['price'] as num?)?.toDouble() ?? 0,
      currency: (m['currency'] ?? 'UGX').toString(),
      imageUrl: ProductPhotoHelper.sanitizeImageSource(
        (m['imageUrl'] ?? '').toString(),
      ),
      isAvailable: m['isAvailable'] != false,
      businessName: (m['businessName'] ?? '').toString(),
      locationText: loc,
      countryCode: (m['countryCode'] ?? '').toString().trim().toUpperCase(),
      city: (m['city'] ?? '').toString().trim().isNotEmpty
          ? m['city'].toString().trim()
          : parseStructuredLocation(loc).city,
      region: (m['region'] ?? '').toString().trim().isNotEmpty
          ? m['region'].toString().trim()
          : parseStructuredLocation(loc).region,
      serviceCoverage: (m['serviceCoverage'] ?? loc).toString().trim(),
      whatsappPhone: wa,
      websiteUrl: sanitizeWebsiteUrl((m['websiteUrl'] ?? '').toString()),
      sectorType: matchedType.name,
      sectorLabel: (m['sectorLabel'] ?? config.title).toString(),
      unitLabel: (m['unitLabel'] ?? config.unitLabel).toString(),
      verificationStatus: m['verificationStatus'] != null
          ? SellerVerificationStatus.fromName(
              m['verificationStatus'].toString(),
            )
          : (m['isVerifiedSeller'] == true
                ? SellerVerificationStatus.verified
                : SellerVerificationStatus.pending),
      moderationStatus:
          m['moderationStatus'] != null &&
              m['moderationStatus'].toString().trim().isNotEmpty
          ? MarketplaceListingStatus.fromName(m['moderationStatus'].toString())
          : ((m['verificationStatus'] != null
                    ? SellerVerificationStatus.fromName(
                            m['verificationStatus'].toString(),
                          ) ==
                          SellerVerificationStatus.verified
                    : m['isVerifiedSeller'] == true)
                ? MarketplaceListingStatus.approved
                : MarketplaceListingStatus.pendingReview),
      customStorefrontDomain: (m['customStorefrontDomain'] ?? '').toString(),
      updatedAtUtc: (m['updatedAtUtc'] ?? m['publishedAt'] ?? '').toString(),
    );
  }
}

class MarketplaceRfqItem {
  final PublicMarketplaceListing listing;
  int quantity;
  MarketplaceRfqItem({required this.listing, this.quantity = 1});
  double get lineTotal => listing.price * quantity;
}

class MarketplaceRfqMessage {
  final String messageId;
  final String senderBusinessId;
  final String senderName;
  final String senderRole;
  final String text;
  final DateTime sentAt;

  const MarketplaceRfqMessage({
    required this.messageId,
    required this.senderBusinessId,
    required this.senderName,
    this.senderRole = 'BUYER',
    required this.text,
    required this.sentAt,
  });

  factory MarketplaceRfqMessage.fromFirestore(
    String id,
    Map<String, dynamic> m,
  ) {
    return MarketplaceRfqMessage(
      messageId: id,
      senderBusinessId: (m['senderBusinessId'] ?? '').toString(),
      senderName: (m['senderName'] ?? 'Participant').toString(),
      senderRole: (m['senderRole'] ?? 'BUYER').toString(),
      text: (m['text'] ?? '').toString(),
      sentAt:
          DateTime.tryParse((m['sentAtUtc'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class MarketplaceRfqRecord {
  final String rfqId;
  final String sellerBusinessId;
  final String buyerBusinessId;
  final String buyerUid;
  final String sellerName;
  final String sellerWhatsappPhone;
  final String buyerName;
  final String buyerPhone;
  final String buyerEmail;
  final String buyerNote;
  final String currency;
  final double totalAmount;
  final int itemCount;
  final String summaryText;
  final List<Map<String, dynamic>> rawItems;
  final String convertedReceiptId;
  String status;
  MarketplaceSubmissionState submissionState;
  final DateTime createdAt;

  MarketplaceRfqRecord({
    required this.rfqId,
    required this.sellerBusinessId,
    this.buyerBusinessId = '',
    this.buyerUid = '',
    required this.sellerName,
    this.sellerWhatsappPhone = '',
    this.buyerName = 'Marketplace Buyer',
    this.buyerPhone = '',
    this.buyerEmail = '',
    this.buyerNote = '',
    required this.currency,
    required this.totalAmount,
    required this.itemCount,
    required this.summaryText,
    this.rawItems = const [],
    this.convertedReceiptId = '',
    this.status = 'PENDING',
    this.submissionState = MarketplaceSubmissionState.submitted,
    required this.createdAt,
  });

  String get buyerDisplayStatus => MarketplaceRfqPolicy.normalizeStatus(status);

  factory MarketplaceRfqRecord.fromFirestore(
    String id,
    Map<String, dynamic> m,
  ) {
    final rawList = (m['items'] is List)
        ? (m['items'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[];
    final cur = (m['currency'] ?? 'USD').toString();
    final linesText = rawList.isNotEmpty
        ? rawList
              .map(
                (it) =>
                    '- ${it['quantity'] ?? 1} x ${it['productName'] ?? 'Item'} (${CurrencyService.format(((it['lineTotal'] as num?) ?? 0).toDouble(), cur)})',
              )
              .join('\n')
        : (m['summaryText'] ?? '').toString();
    return MarketplaceRfqRecord(
      rfqId: (m['rfqId'] ?? id).toString(),
      sellerBusinessId: (m['sellerBusinessId'] ?? '').toString(),
      buyerBusinessId: (m['buyerBusinessId'] ?? '').toString(),
      buyerUid: (m['buyerUid'] ?? '').toString(),
      sellerName: (m['sellerName'] ?? 'Verified Seller').toString(),
      sellerWhatsappPhone: (m['sellerWhatsappPhone'] ?? '').toString(),
      buyerName: (m['buyerName'] ?? 'Marketplace Buyer').toString(),
      buyerPhone: (m['buyerPhone'] ?? '').toString(),
      buyerEmail: (m['buyerEmail'] ?? '').toString(),
      buyerNote: (m['buyerNote'] ?? '').toString(),
      currency: cur,
      totalAmount: ((m['totalAmount'] as num?) ?? 0).toDouble(),
      itemCount: rawList.isNotEmpty
          ? rawList.length
          : ((m['itemCount'] as num?)?.toInt() ?? 1),
      summaryText: linesText,
      rawItems: rawList,
      convertedReceiptId: (m['convertedReceiptId'] ?? m['saleId'] ?? '')
          .toString(),
      status: (m['status'] ?? 'PENDING').toString(),
      createdAt:
          DateTime.tryParse((m['createdAtUtc'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class P3MarketplaceGrowthTab extends StatefulWidget {
  final TmgStore store;
  final TmgUserContext user;
  final MarketConfig market;
  final VoidCallback onDocumentCloned;
  final bool isPublicBuyerMode;
  final VoidCallback? onStartSellingTap;
  final String? initialQuery;
  final String? initialCity;
  final String? initialBusinessId;

  const P3MarketplaceGrowthTab({
    super.key,
    required this.store,
    required this.user,
    required this.market,
    required this.onDocumentCloned,
    this.isPublicBuyerMode = false,
    this.onStartSellingTap,
    this.initialQuery,
    this.initialCity,
    this.initialBusinessId,
  });

  @override
  State<P3MarketplaceGrowthTab> createState() => _P3MarketplaceGrowthTabState();
}

class _P3MarketplaceGrowthTabState extends State<P3MarketplaceGrowthTab> {
  static const int _pageSize = 30;
  static const List<String> _marketHubs = [
    'ALL',
    'Doha',
    'Kampala',
    'Dubai',
    'Nairobi',
    'London',
  ];

  String _query = '';
  String _selectedCat = 'ALL';
  String _selectedSector = 'ALL';
  String _selectedHub = 'ALL';
  String _selectedCountry = 'ALL';
  String _sortMode = 'RECENT';
  bool _nearbyOnly = false;
  bool _savedOnly = false;
  bool _isLoadingMore = false;
  bool _hasMoreRemote = true;
  DocumentSnapshot<Map<String, dynamic>>? _lastRemoteDoc;
  List<PublicMarketplaceListing> _remoteListings = [];
  final Set<String> _savedListingIds = <String>{};
  final Map<String, MarketplaceRfqItem> _rfqCart =
      <String, MarketplaceRfqItem>{};
  final List<MarketplaceRfqRecord> _sentRfqs = <MarketplaceRfqRecord>[];
  final Map<String, List<MarketplaceRfqMessage>> _localRfqChats =
      <String, List<MarketplaceRfqMessage>>{};

  TmgStore get _store => widget.store;
  bool get _cloudReady =>
      DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty;

  String? _detectedHub;
  MarketplaceLoadStatus _loadStatus = MarketplaceLoadStatus.loading;
  String? _remoteLoadError;
  final TextEditingController _searchCtrl = TextEditingController();

  String? _detectVisitorHub() {
    final cCode = CountryDialService.detectDefaultCountry(widget.market)
        .isoCode;
    final cur = widget.market.currencyCode.trim().toUpperCase();
    final tz = DateTime.now().timeZoneName.toLowerCase();
    if (cCode == 'QA' ||
        cur == 'QAR' ||
        tz.contains('qatar') ||
        tz.contains('arabia')) {
      return 'Doha';
    }
    if (cCode == 'UG' ||
        cur == 'UGX' ||
        tz.contains('kampala') ||
        tz.contains('east africa')) {
      return 'Kampala';
    }
    if (cCode == 'AE' ||
        cur == 'AED' ||
        tz.contains('dubai') ||
        tz.contains('gulf')) {
      return 'Dubai';
    }
    if (cCode == 'KE' || cur == 'KES' || tz.contains('nairobi')) {
      return 'Nairobi';
    }
    if (cCode == 'GB' ||
        cur == 'GBP' ||
        tz.contains('london') ||
        tz.contains('gmt') ||
        tz.contains('bst')) {
      return 'London';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _detectedHub = _detectVisitorHub();
    if ((widget.initialQuery ?? '').trim().isNotEmpty) {
      _query = widget.initialQuery!.trim();
      _searchCtrl.text = _query;
    }
    if ((widget.initialCity ?? '').trim().isNotEmpty) {
      final matchedHub = _marketHubs.firstWhere(
        (h) => h.toLowerCase() == widget.initialCity!.trim().toLowerCase(),
        orElse: () => 'ALL',
      );
      _selectedHub = matchedHub;
    }
    _loadCloudListings();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCloudListings({
    bool reset = true,
    bool isRetry = false,
  }) async {
    if (!_cloudReady) {
      if (mounted) {
        setState(() {
          _loadStatus = MarketplaceLoadStatus.offlineCache;
          _remoteLoadError = null;
        });
      }
      return;
    }
    if (reset) {
      _lastRemoteDoc = null;
      _hasMoreRemote = true;
    }
    if (!_hasMoreRemote || _isLoadingMore) return;
    if (mounted) {
      setState(() {
        _isLoadingMore = true;
        _remoteLoadError = null;
        _loadStatus = isRetry
            ? MarketplaceLoadStatus.retrying
            : MarketplaceLoadStatus.loading;
      });
    }
    try {
      Query<Map<String, dynamic>> q = FirebaseFirestore.instance
          .collection('public_marketplace_listings')
          .orderBy('updatedAtUtc', descending: true)
          .limit(_pageSize);
      if (!reset && _lastRemoteDoc != null) {
        q = q.startAfterDocument(_lastRemoteDoc!);
      }
      final snap = await q.get();
      if (!mounted) return;
      final fetched = snap.docs
          .map((d) => PublicMarketplaceListing.fromMap(d.id, d.data()))
          .where((x) => x.productName.isNotEmpty)
          .toList();
      setState(() {
        if (reset) {
          _remoteListings = fetched;
        } else {
          final existingIds = _remoteListings.map((e) => e.listingId).toSet();
          _remoteListings.addAll(
            fetched.where((f) => !existingIds.contains(f.listingId)),
          );
        }
        _lastRemoteDoc = snap.docs.isNotEmpty ? snap.docs.last : _lastRemoteDoc;
        _hasMoreRemote = snap.docs.length >= _pageSize;
        _isLoadingMore = false;
        _loadStatus = _remoteListings.isEmpty
            ? MarketplaceLoadStatus.empty
            : MarketplaceLoadStatus.loaded;
      });
    } catch (e) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('public_marketplace_listings')
            .limit(_pageSize)
            .get();
        if (!mounted) return;
        final fallbackFetched =
            snap.docs
                .map((d) => PublicMarketplaceListing.fromMap(d.id, d.data()))
                .where((x) => x.productName.isNotEmpty)
                .toList()
              ..sort((a, b) => b.updatedAtUtc.compareTo(a.updatedAtUtc));
        setState(() {
          _remoteListings = fallbackFetched;
          _lastRemoteDoc = snap.docs.isNotEmpty ? snap.docs.last : null;
          _hasMoreRemote = snap.docs.length >= _pageSize;
          _isLoadingMore = false;
          _loadStatus = _remoteListings.isEmpty
              ? MarketplaceLoadStatus.empty
              : MarketplaceLoadStatus.loaded;
        });
      } catch (err) {
        if (mounted) {
          setState(() {
            _isLoadingMore = false;
            _loadStatus = MarketplaceLoadStatus.error;
            _remoteLoadError = 'Unable to sync marketplace listings right now. Check connection and retry.';
          });
        }
        debugPrint('Marketplace cloud retrieval error: $err');
      }
    }
  }

  Future<void> _syncBusinessListingsToCloud(BusinessModel biz) async {
    if (!_cloudReady) return;
    try {
      final col = FirebaseFirestore.instance.collection(
        'public_marketplace_listings',
      );
      final bizItems = _store.allCatalogItems
          .where((i) => i.businessId == biz.id)
          .toList();
      final activeListingIds = <String>{};
      final existingSnap = await col
          .where('businessId', isEqualTo: biz.id)
          .get();
      final remoteById = <String, Map<String, dynamic>>{
        for (final doc in existingSnap.docs) doc.id: doc.data(),
      };
      final isAdmin = const {
        'PLATFORM_ADMIN',
        'SUPER_ADMIN',
      }.contains(widget.user.roleCode.trim().toUpperCase());

      for (final item in bizItems) {
        final listingId = '${biz.id}_${item.id}';
        final existingData = remoteById[listingId];
        final remoteMod = existingData != null
            ? MarketplaceListingStatus.fromName(
                existingData['moderationStatus']?.toString(),
              )
            : null;
        final decision = MarketplacePublicationPolicy.evaluate(
          biz: biz,
          item: item,
          explicitModerationStatus: remoteMod,
        );

        final isSellerSubmitted =
            biz.isOnMarketplace &&
            item.isPublishedToMarketplace &&
            item.name.trim().isNotEmpty &&
            item.sellingPriceUGX > 0 &&
            biz.verificationStatus != SellerVerificationStatus.suspended &&
            biz.verificationStatus != SellerVerificationStatus.rejected &&
            decision.effectiveModerationStatus !=
                MarketplaceListingStatus.suspended &&
            decision.effectiveModerationStatus !=
                MarketplaceListingStatus.rejected;

        if (isSellerSubmitted) {
          activeListingIds.add(listingId);
          final listing = PublicMarketplaceListing.fromBusinessAndProduct(
            biz: biz,
            item: item,
          );
          final payload = listing.toPublicMap();
          if (!isAdmin) {
            // Seller clients submit pending review metadata compliant with firestore.rules
            payload['verificationStatus'] = 'pending';
            payload['moderationStatus'] =
                MarketplaceListingStatus.pendingReview.name;
            payload['isVerifiedSeller'] = false;
            payload['verifiedBy'] = existingData?['verifiedBy'];
            payload['verificationReference'] =
                existingData?['verificationReference'];
          } else {
            payload['moderationStatus'] =
                decision.effectiveModerationStatus.name;
          }
          await col.doc(listingId).set(payload, SetOptions(merge: true));
        } else {
          await col.doc(listingId).delete().catchError((Object _) {});
        }
      }

      // Clean up stale cloud listings whose local catalog items were deleted
      for (final staleDoc in existingSnap.docs) {
        if (!activeListingIds.contains(staleDoc.id)) {
          await col.doc(staleDoc.id).delete().catchError((Object _) {});
        }
      }
      await _loadCloudListings();
    } catch (e) {
      debugPrint('Marketplace sync error: $e');
    }
  }

  List<PublicMarketplaceListing> _combinedListings() {
    final map = <String, PublicMarketplaceListing>{};
    for (final r in _remoteListings) {
      if (r.isVerifiedSeller && r.isApprovedForPublic) {
        map[r.listingId] = r;
      }
    }
    for (final b in _store.businesses) {
      final items = _store.allCatalogItems.where((i) => i.businessId == b.id);
      for (final it in items) {
        final lid = '${b.id}_${it.id}';
        final existingRemote = map[lid];
        final decision = MarketplacePublicationPolicy.evaluate(
          biz: b,
          item: it,
          explicitModerationStatus: existingRemote?.moderationStatus,
        );
        if (decision.allowed) {
          map[lid] = PublicMarketplaceListing(
            listingId: lid,
            businessId: b.id,
            productId: it.id,
            productName: it.name.trim(),
            category: it.category.trim(),
            description: (it.description ?? '').trim(),
            price: it.sellingPriceUGX,
            currency: b.currencyCode,
            imageUrl: ProductPhotoHelper.sanitizeImageSource(it.imageUrl),
            isAvailable: !it.isOutOfStock,
            businessName: b.businessName.trim().isNotEmpty
                ? b.businessName.trim()
                : b.bossName.trim(),
            locationText: (b.locationText ?? '').trim(),
            countryCode: b.countryCode.trim().toUpperCase(),
            city: PublicMarketplaceListing.parseStructuredLocation(
              b.locationText ?? '',
              fallbackCountryCode: b.countryCode,
            ).city,
            region: PublicMarketplaceListing.parseStructuredLocation(
              b.locationText ?? '',
              fallbackCountryCode: b.countryCode,
            ).region,
            serviceCoverage: (b.locationText ?? '').trim(),
            whatsappPhone: (b.whatsappPhone ?? '').trim().isNotEmpty
                ? b.whatsappPhone!.trim()
                : b.phone.trim(),
            websiteUrl: PublicMarketplaceListing.sanitizeWebsiteUrl(
              b.publicWebsiteUrl,
            ),
            sectorType: b.businessType.name,
            sectorLabel:
                (BusinessTypeConfig.configs[b.businessType] ??
                        BusinessTypeConfig.configs[BusinessType.retail]!)
                    .title,
            unitLabel:
                (BusinessTypeConfig.configs[b.businessType] ??
                        BusinessTypeConfig.configs[BusinessType.retail]!)
                    .unitLabel,
            verificationStatus: b.verificationStatus,
            moderationStatus: MarketplaceListingStatus.approved,
            updatedAtUtc:
                existingRemote?.updatedAtUtc ??
                DateTime.now().toUtc().toIso8601String(),
          );
        } else {
          // Authoritatively remove any ineligible or stale listing across all known businesses
          map.remove(lid);
        }
      }
    }
    final myParsed = widget.isPublicBuyerMode
        ? (city: '', region: '', countryCode: '')
        : PublicMarketplaceListing.parseStructuredLocation(
            _store.activeBusiness.locationText ?? '',
            fallbackCountryCode: _store.activeBusiness.countryCode,
          );
    final q = _query.trim().toLowerCase();
    return map.values.where((item) {
      if (!item.isVerifiedSeller || !item.isApprovedForPublic) return false;
      final storeId = (widget.initialBusinessId ?? '').trim();
      if (storeId.isNotEmpty && item.businessId != storeId) return false;
      if (_savedOnly && !_savedListingIds.contains(item.listingId)) {
        return false;
      }
      if (_selectedSector != 'ALL' && item.sectorType != _selectedSector) {
        return false;
      }
      if (_selectedCat != 'ALL' &&
          item.category.toLowerCase() != _selectedCat.toLowerCase()) {
        return false;
      }
      final matchesGeo = MarketplaceDiscoveryService.matchesLocationFilters(
        selectedCountry: _selectedCountry,
        selectedHub: _selectedHub,
        nearbyOnly: _nearbyOnly,
        itemCountryCode: item.countryCode,
        itemCity: item.city,
        itemRegion: item.region,
        itemLocationText: item.locationText,
        itemServiceCoverage: item.serviceCoverage,
        viewerCity: myParsed.city,
        viewerRegion: myParsed.region,
        viewerCountryCode: myParsed.countryCode,
        fallbackDetectedHub: _detectedHub,
      );
      if (storeId.isEmpty && !matchesGeo) return false;
      if (q.isNotEmpty) {
        final hay =
            '${item.productName} ${item.businessName} ${item.category} ${item.sectorLabel} ${item.locationText}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()..sort((a, b) {
      if (_sortMode == 'PRICE_ASC') return a.price.compareTo(b.price);
      if (_sortMode == 'PRICE_DESC') return b.price.compareTo(a.price);
      return b.updatedAtUtc.compareTo(a.updatedAtUtc);
    });
  }

  void _openMarketplaceAiSourcingModal(
    List<PublicMarketplaceListing> eligibleListings,
  ) {
    final queryCtrl = TextEditingController();
    MarketplaceAiDiscoveryResult? aiResult;
    bool isSearching = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TmgColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            Future<void> runSearch() async {
              final q = queryCtrl.text.trim();
              if (q.isEmpty) return;
              setModalState(() => isSearching = true);
              final res =
                  await MarketplaceAiAssistantService.searchAndMatchSuppliers(
                    businessId: _store.activeBusinessId,
                    naturalLanguageQuery: q,
                    eligibleListings: eligibleListings,
                    workspaceRole: widget.user.roleCode,
                  );
              if (modalCtx.mounted) {
                setModalState(() {
                  aiResult = res;
                  isSearching = false;
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(modalCtx).viewInsets.bottom + 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(modalCtx).size.height * 0.78,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: TmgColors.accentGold,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'TMG Grounded AI Sourcing & RFQ Assistant',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Text(
                      'Describe what you need. AI searches only verified, moderation-approved TMG sellers and prepares a draft RFQ for your review.',
                      style: TextStyle(
                        fontSize: 12,
                        color: TmgColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: queryCtrl,
                            decoration: const InputDecoration(
                              hintText: 'e.g., Find verified solar pumps in Kampala...',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onSubmitted: (_) => runSearch(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: isSearching ? null : runSearch,
                          icon: isSearching
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: TmgColors.onBrand,
                                  ),
                                )
                              : const Icon(Icons.search_rounded, size: 16),
                          label: const Text('Match'),
                        ),
                      ],
                    ),
                    if (aiResult != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TmgColors.primaryNavy.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          aiResult!.summary,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (aiResult!.matches.isNotEmpty)
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: aiResult!.matches.length,
                            itemBuilder: (_, idx) {
                              final m = aiResult!.matches[idx];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(
                                    '${m.listing.productName} • ${CurrencyService.format(m.listing.price, m.listing.currency)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: Text(
                                    m.matchReasons.join(' • '),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  trailing: OutlinedButton(
                                    onPressed: () {
                                      _addToRfqCart(m.listing);
                                      Navigator.pop(ctx);
                                      _openRfqCartAndInquiriesSheet();
                                    },
                                    child: const Text(
                                      'Draft RFQ',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _toggleSaved(String listingId) {
    setState(() {
      if (_savedListingIds.contains(listingId)) {
        _savedListingIds.remove(listingId);
      } else {
        _savedListingIds.add(listingId);
      }
    });
  }

  bool _isServiceOrBookingSector(String sectorType) {
    const serviceSectors = {
      'salon',
      'clinic',
      'auto_garage',
      'consulting',
      'school',
      'rentals',
      'water_utility',
      'sacco',
      'service',
    };
    return serviceSectors.contains(sectorType.trim().toLowerCase());
  }

  void _addToRfqCart(PublicMarketplaceListing item) {
    setState(() {
      final existing = _rfqCart[item.listingId];
      if (existing != null) {
        existing.quantity += 1;
      } else {
        _rfqCart[item.listingId] = MarketplaceRfqItem(
          listing: item,
          quantity: 1,
        );
      }
    });
    TmgMessenger.info(
      context,
      'Added "${item.productName}" to RFQ Order Cart (${_rfqCart.length} item(s))',
    );
  }

  Future<void> _copyStorefrontLink(
    String url, {
    BuildContext? feedbackCtx,
  }) async {
    await Clipboard.setData(ClipboardData(text: url));
    final target = feedbackCtx ?? context;
    if (!target.mounted) return;
    TmgMessenger.info(target, 'Storefront link copied: $url');
  }

  Future<void> _orderOnWhatsApp(PublicMarketplaceListing item) async {
    final digits = item.whatsappPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      if (!mounted) return;
      TmgMessenger.error(
        context,
        'Seller has not added a WhatsApp number yet.',
      );
      return;
    }
    final priceText = CurrencyService.format(item.price, item.currency);
    final rawText =
        'Hello ${item.businessName}, I found your listing on TMG Marketplace:\n'
        'Item: ${item.productName} (${item.sectorLabel})\n'
        'Price: $priceText / ${item.unitLabel}\n'
        'Please confirm availability.';
    final uri = Uri.https('wa.me', '/$digits', {'text': rawText});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submitRfqForSeller(
    PublicMarketplaceListing seller,
    List<MarketplaceRfqItem> sellerLines,
    String buyerNote, {
    String? guestName,
    String? guestPhone,
    String? guestEmail,
  }) async {
    if (!widget.isPublicBuyerMode &&
        seller.businessId.trim().isNotEmpty &&
        seller.businessId.trim() == _store.activeBusinessId.trim()) {
      if (mounted) {
        TmgMessenger.error(
          context,
          'You cannot submit a buyer RFQ to your own storefront.',
        );
      }
      return;
    }
    String authenticatedUid = '';
    try {
      if (Firebase.apps.isNotEmpty) {
        authenticatedUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      }
    } catch (_) {}
    final resolvedBuyerName = (guestName ?? '').trim().isNotEmpty
        ? guestName!.trim()
        : (widget.isPublicBuyerMode
              ? 'Guest Buyer'
              : _store.activeBusiness.bossName);
    final resolvedBuyerPhone = (guestPhone ?? '').trim();
    final resolvedBuyerEmail = (guestEmail ?? '').trim();
    final total = sellerLines.fold<double>(
      0,
      (acc, line) => acc + line.lineTotal,
    );
    final linesText = sellerLines
        .map(
          (l) =>
              '- ${l.quantity} x ${l.listing.productName} (${CurrencyService.format(l.lineTotal, l.listing.currency)})',
        )
        .join('\n');
    final rfqId = 'RFQ-${DateTime.now().millisecondsSinceEpoch}';
    final resolvedBuyerBusinessId =
        (widget.isPublicBuyerMode || authenticatedUid.isEmpty)
        ? ''
        : _store.activeBusinessId.trim();
    final resolvedBuyerUid = widget.isPublicBuyerMode ? '' : authenticatedUid;
    var submissionState = MarketplaceSubmissionState.pendingSync;

    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance
            .collection('marketplace_rfqs')
            .doc(rfqId)
            .set({
              'rfqId': rfqId,
              'sellerBusinessId': seller.businessId,
              'sellerName': seller.businessName,
              'sellerWhatsappPhone': seller.whatsappPhone,
              'buyerBusinessId': resolvedBuyerBusinessId,
              if (resolvedBuyerUid.isNotEmpty) 'buyerUid': resolvedBuyerUid,
              'buyerName': resolvedBuyerName,
              'buyerPhone': resolvedBuyerPhone,
              'buyerEmail': resolvedBuyerEmail,
              'status': MarketplaceRfqPolicy.statusPending,
              'currency': seller.currency,
              'totalAmount': total,
              'buyerNote': buyerNote.trim(),
              'items': sellerLines
                  .map(
                    (l) => {
                      'productId': l.listing.productId,
                      'productName': l.listing.productName,
                      'quantity': l.quantity,
                      'unitPrice': l.listing.price,
                      'lineTotal': l.lineTotal,
                    },
                  )
                  .toList(),
              'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
            });
        submissionState = MarketplaceSubmissionState.submitted;
      } catch (e) {
        debugPrint('Cloud RFQ submission failed: $e');
        if (mounted) {
          TmgMessenger.error(
            context,
            'RFQ was not submitted to cloud. Please check your connection and retry.',
          );
        }
        return;
      }
    }
    final serializedItems = sellerLines
        .map(
          (l) => <String, dynamic>{
            'productId': l.listing.productId,
            'productName': l.listing.productName,
            'quantity': l.quantity,
            'unitPrice': l.listing.price,
            'lineTotal': l.lineTotal,
          },
        )
        .toList();
    setState(() {
      _sentRfqs.insert(
        0,
        MarketplaceRfqRecord(
          rfqId: rfqId,
          sellerBusinessId: seller.businessId,
          buyerBusinessId: resolvedBuyerBusinessId,
          buyerUid: resolvedBuyerUid,
          sellerName: seller.businessName,
          sellerWhatsappPhone: seller.whatsappPhone,
          buyerName: resolvedBuyerName,
          buyerPhone: resolvedBuyerPhone,
          buyerEmail: resolvedBuyerEmail,
          buyerNote: buyerNote.trim(),
          currency: seller.currency,
          totalAmount: total,
          itemCount: sellerLines.length,
          summaryText: linesText,
          rawItems: serializedItems,
          status: MarketplaceRfqPolicy.statusPending,
          submissionState: submissionState,
          createdAt: DateTime.now(),
        ),
      );
      for (final l in sellerLines) {
        _rfqCart.remove(l.listing.listingId);
      }
    });
    if (mounted) {
      TmgMessenger.success(
        context,
        submissionState == MarketplaceSubmissionState.submitted
            ? 'RFQ $rfqId submitted to ${seller.businessName}.'
            : 'RFQ $rfqId saved offline (Pending Sync).',
      );
    }
    final digits = seller.whatsappPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty) {
      final msg =
          'Hello ${seller.businessName}, new TMG Marketplace Order / Quote ($rfqId):\n'
          'Buyer: $resolvedBuyerName${resolvedBuyerPhone.isNotEmpty ? " ($resolvedBuyerPhone)" : ""}${resolvedBuyerEmail.isNotEmpty ? " | Email: $resolvedBuyerEmail" : ""}\n'
          '$linesText\n'
          'Estimated Total: ${CurrencyService.format(total, seller.currency)}\n'
          '${buyerNote.trim().isNotEmpty ? "Delivery / Note: ${buyerNote.trim()}\n" : ""}'
          'Please confirm stock & delivery.';
      final uri = Uri.https('wa.me', '/$digits', {'text': msg});
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openWebsite(String rawUrl, {String? businessId}) async {
    if ((businessId ?? '').trim().isNotEmpty) {
      await MarketplaceAnalyticsEngine.recordEvent(
        businessId: businessId!,
        websiteClicksDelta: 1,
      );
    }
    final clean = rawUrl.trim();
    if (clean.isEmpty) return;
    final normalized = PublicMarketplaceListing.sanitizeWebsiteUrl(clean);
    if (normalized.isEmpty) return;
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openRfqCartAndInquiriesSheet() {
    final buyerNameCtrl = TextEditingController(
      text: widget.isPublicBuyerMode ? '' : _store.activeBusiness.bossName,
    );
    final buyerPhoneCtrl = TextEditingController(
      text: widget.isPublicBuyerMode ? '' : _store.activeBusiness.phone,
    );
    final buyerEmailCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String buyerDialIso = CountryDialService.detectDefaultCountry(widget.market)
        .isoCode;
    String? cartError;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final bySeller = <String, List<MarketplaceRfqItem>>{};
          for (final entry in _rfqCart.values) {
            bySeller.putIfAbsent(entry.listing.businessId, () => []).add(entry);
          }
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.80,
            maxChildSize: 0.94,
            builder: (sheetCtx2, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.shopping_bag,
                      color: TmgColors.primaryNavy,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'RFQ Order Cart (${_rfqCart.length}) & My Inquiries (${_sentRfqs.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                if (bySeller.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Your RFQ cart is empty. Tap "+ Add to RFQ" on any listing to bundle multiple items from a seller.',
                      style: TextStyle(
                        fontSize: 13,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                  )
                else ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TmgColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOUR CONTACT DETAILS (SO THE SELLER CAN REPLY VIA WHATSAPP OR EMAIL)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: TmgColors.primaryNavy,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: buyerNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Your Full Name or Company *',
                            hintText: 'e.g. Ahmed Hassan or Horizon Trading',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Builder(
                          builder: (pCtx) {
                            final selCountry = CountryDialService.byIso(
                              buyerDialIso,
                            );
                            return TextField(
                              controller: buyerPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: 'WhatsApp / Mobile Number *',
                                hintText: selCountry.sampleLocalNumber,
                                prefixIcon: InkWell(
                                  onTap: () async {
                                    final picked =
                                        await showEnterpriseCountryPicker(
                                          context: pCtx,
                                          selectedCountry: selCountry,
                                        );
                                    if (picked != null) {
                                      setSheet(
                                        () => buyerDialIso = picked.isoCode,
                                      );
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          selCountry.flagEmoji,
                                          style: const TextStyle(fontSize: 16),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          selCountry.dialCode,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: TmgColors.primaryNavy,
                                          ),
                                        ),
                                        const Icon(
                                          Icons.arrow_drop_down,
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: buyerEmailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText:
                                'Email Address (For Quote & Invoice Copy)',
                            hintText: 'you@example.com',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: noteCtrl,
                          decoration: const InputDecoration(
                            labelText:
                                'Delivery City / Address / Note (Optional)',
                            hintText: 'e.g. Deliver to West Bay Doha or Kampala Central',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        if (cartError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            cartError!,
                            style: const TextStyle(
                              color: TmgColors.statusRed,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...bySeller.entries.map((group) {
                    final lines = group.value;
                    final first = lines.first.listing;
                    final groupTotal = lines.fold<double>(
                      0,
                      (acc, l) => acc + l.lineTotal,
                    );
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Seller: ${first.businessName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...lines.map(
                              (line) => Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${line.listing.productName} (${CurrencyService.format(line.listing.price, line.listing.currency)})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        if (line.quantity > 1) {
                                          line.quantity -= 1;
                                        } else {
                                          _rfqCart.remove(
                                            line.listing.listingId,
                                          );
                                        }
                                      });
                                      setSheet(() {});
                                    },
                                  ),
                                  Text(
                                    '${line.quantity}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      setState(() => line.quantity += 1);
                                      setSheet(() {});
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total: ${CurrencyService.format(groupTotal, first.currency)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: TmgColors.onBrand,
                                  ),
                                  onPressed: () async {
                                    final bName = buyerNameCtrl.text.trim();
                                    final rawPhone = buyerPhoneCtrl.text.trim();
                                    if (bName.isEmpty) {
                                      setSheet(
                                        () => cartError = 'Please enter your name or company so the seller can address your quote.',
                                      );
                                      return;
                                    }
                                    if (rawPhone
                                            .replaceAll(RegExp(r'[^0-9]'), '')
                                            .length <
                                        6) {
                                      setSheet(
                                        () => cartError = 'Please enter a valid WhatsApp or phone number so the seller can contact you.',
                                      );
                                      return;
                                    }
                                    final selCountry = CountryDialService.byIso(
                                      buyerDialIso,
                                    );
                                    final fullPhone = rawPhone.startsWith('+')
                                        ? rawPhone
                                        : '${selCountry.dialCode}$rawPhone';
                                    await _submitRfqForSeller(
                                      first,
                                      lines,
                                      noteCtrl.text,
                                      guestName: bName,
                                      guestPhone: fullPhone,
                                      guestEmail: buyerEmailCtrl.text.trim(),
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                  icon: const Icon(Icons.send, size: 16),
                                  label: Text(
                                    _isServiceOrBookingSector(first.sectorType)
                                        ? 'Book Service & Request Quote'
                                        : 'Send Order & Quote',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 10),
                _buildMySentRfqsTracker(),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _messageSellerAboutRfq(MarketplaceRfqRecord rfq) async {
    var rawPhone = rfq.sellerWhatsappPhone.trim();
    if (rawPhone.isEmpty) {
      for (final item in _remoteListings) {
        if (item.businessId == rfq.sellerBusinessId &&
            item.whatsappPhone.trim().isNotEmpty) {
          rawPhone = item.whatsappPhone.trim();
          break;
        }
      }
    }
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      await Clipboard.setData(
        ClipboardData(text: '${rfq.rfqId} (${rfq.buyerDisplayStatus})'),
      );
      if (!mounted) return;
      TmgMessenger.info(
        context,
        'Seller WhatsApp not listed. Copied RFQ ref ${rfq.rfqId} to clipboard.',
      );
      return;
    }
    final statusLabel = rfq.buyerDisplayStatus;
    final msg =
        'Hello ${rfq.sellerName}, following up on my TMG Marketplace RFQ:\n'
        'Ref: ${rfq.rfqId}\n'
        'Status: $statusLabel\n'
        '${rfq.summaryText.isNotEmpty ? "${rfq.summaryText}\n" : ""}'
        'Total: ${CurrencyService.format(rfq.totalAmount, rfq.currency)}\n'
        'Please share an update.';
    final uri = Uri.https('wa.me', '/$digits', {'text': msg});
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _buildRfqStatusBadge(String displayStatus) {
    Color bg;
    Color fg;
    IconData icon;
    switch (displayStatus) {
      case 'CONVERTED':
        bg = TmgColors.statusGreen.withValues(alpha: 0.14);
        fg = TmgColors.statusGreen;
        icon = Icons.verified;
        break;
      case 'ACCEPTED':
        bg = TmgColors.info.withValues(alpha: 0.14);
        fg = TmgColors.primaryNavy;
        icon = Icons.thumb_up_alt_outlined;
        break;
      default:
        bg = TmgColors.warning.withValues(alpha: 0.16);
        fg = TmgColors.warning;
        icon = Icons.hourglass_top;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            displayStatus,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMySentRfqsTracker() {
    Widget renderCards(
      List<MarketplaceRfqRecord> records, {
      required bool isLive,
    }) {
      if (records.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: TmgColors.primaryNavy.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'No sent RFQs yet. Submit an RFQ above to track live seller status (PENDING, ACCEPTED, CONVERTED) and message sellers directly.',
            style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.track_changes,
                size: 16,
                color: TmgColors.primaryNavy,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'MY SENT RFQS (${records.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ),
              if (isLive)
                const Text(
                  'LIVE SYNC',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: TmgColors.statusGreen,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ...records.map((r) {
            final badge = _buildRfqStatusBadge(r.buyerDisplayStatus);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: TmgColors.primaryNavy.withValues(alpha: 0.14),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r.sellerName} (${r.itemCount} item(s))',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ),
                        badge,
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${r.rfqId} \u2022 ${CurrencyService.format(r.totalAmount, r.currency)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: TmgColors.textPrimary,
                      ),
                    ),
                    if (r.summaryText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        r.summaryText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ],
                    if (r.convertedReceiptId.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Receipt / Sale Ref: ${r.convertedReceiptId}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: TmgColors.statusGreen,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        if (r.buyerDisplayStatus == 'ACCEPTED' ||
                            r.buyerDisplayStatus == 'CONVERTED')
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.statusGreen,
                              foregroundColor: TmgColors.onBrand,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _exportRfqContractPdf(r),
                            icon: const Icon(Icons.picture_as_pdf, size: 16),
                            label: const Text(
                              'Contract / Proforma PDF',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _openRfqChatModal(r),
                          icon: const Icon(Icons.forum_outlined, size: 16),
                          label: const Text(
                            'In-App Chat',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: TmgColors.statusGreen,
                            side: const BorderSide(
                              color: TmgColors.statusGreen,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _messageSellerAboutRfq(r),
                          icon: const Icon(Icons.chat, size: 16),
                          label: const Text(
                            'WhatsApp',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      );
    }

    if (!_cloudReady) {
      return renderCards(_sentRfqs, isLive: false);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('marketplace_rfqs')
          .where('buyerBusinessId', isEqualTo: _store.activeBusinessId)
          .snapshots(),
      builder: (context, snap) {
        final merged = <String, MarketplaceRfqRecord>{
          for (final local in _sentRfqs) local.rfqId: local,
        };
        if (snap.hasData) {
          for (final doc in snap.data!.docs) {
            final remote = MarketplaceRfqRecord.fromFirestore(
              doc.id,
              doc.data(),
            );
            merged[remote.rfqId] = remote;
          }
        }
        final list = merged.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return renderCards(list, isLive: snap.hasData);
      },
    );
  }

  Future<void> _sendRfqChatMessage(
    MarketplaceRfqRecord rfq,
    String rawText,
  ) async {
    final text = rawText.trim();
    if (text.isEmpty) {
      return;
    }
    String senderUid = '';
    try {
      if (Firebase.apps.isNotEmpty) {
        senderUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      }
    } catch (_) {}
    final activeBizId = _store.activeBusinessId.trim();
    final isSeller =
        activeBizId.isNotEmpty && activeBizId == rfq.sellerBusinessId.trim();
    final isTenantBuyer =
        activeBizId.isNotEmpty &&
        rfq.buyerBusinessId.trim().isNotEmpty &&
        activeBizId == rfq.buyerBusinessId.trim();
    final isVerifiedUidBuyer =
        senderUid.isNotEmpty &&
        rfq.buyerUid.trim().isNotEmpty &&
        senderUid == rfq.buyerUid.trim();
    if (!isSeller && !isTenantBuyer && !isVerifiedUidBuyer) {
      return;
    }
    final msgId = 'MSG-${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now().toUtc();
    final senderName = _store.activeBusiness.bossName;
    final msgObj = MarketplaceRfqMessage(
      messageId: msgId,
      senderBusinessId: _store.activeBusinessId,
      senderName: senderName,
      senderRole: isSeller ? 'SELLER' : 'BUYER',
      text: text,
      sentAt: now,
    );
    setState(() {
      _localRfqChats
          .putIfAbsent(rfq.rfqId, () => <MarketplaceRfqMessage>[])
          .add(msgObj);
    });
    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance
            .collection('marketplace_rfqs')
            .doc(rfq.rfqId)
            .collection('messages')
            .doc(msgId)
            .set({
              'messageId': msgId,
              'senderBusinessId': activeBizId,
              if (senderUid.isNotEmpty) 'senderUid': senderUid,
              'senderName': senderName,
              'senderRole': isSeller ? 'SELLER' : 'BUYER',
              'text': text,
              'sentAtUtc': now.toIso8601String(),
            });
      } catch (e) {
        debugPrint('Cloud RFQ chat send skipped: $e');
      }
    }
  }

  void _openRfqChatModal(MarketplaceRfqRecord rfq) {
    final msgCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            Widget buildThread(List<MarketplaceRfqMessage> messages) {
              if (messages.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Start negotiating ${rfq.rfqId} directly inside TMG.\nConfirm unit prices, delivery city, or payment terms.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                itemCount: messages.length,
                itemBuilder: (_, idx) {
                  final m = messages[idx];
                  final isMine = m.senderBusinessId == _store.activeBusinessId;
                  return Align(
                    alignment: isMine
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      constraints: const BoxConstraints(maxWidth: 300),
                      decoration: BoxDecoration(
                        color: isMine
                            ? TmgColors.primaryNavy
                            : TmgColors.border,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.senderName} (${m.senderRole})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isMine
                                  ? TmgColors.onBrandMuted
                                  : TmgColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.text,
                            style: TextStyle(
                              fontSize: 13,
                              color: isMine
                                  ? TmgColors.onBrand
                                  : TmgColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }

            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.68,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                    child: Row(
                      children: [
                        const Icon(Icons.forum, color: TmgColors.primaryNavy),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${rfq.sellerName} \u2022 ${rfq.rfqId}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              Text(
                                'Status: ${rfq.buyerDisplayStatus} \u2022 ${CurrencyService.format(rfq.totalAmount, rfq.currency)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: TmgColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: !_cloudReady
                        ? buildThread(
                            _localRfqChats[rfq.rfqId] ??
                                const <MarketplaceRfqMessage>[],
                          )
                        : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                            stream: FirebaseFirestore.instance
                                .collection('marketplace_rfqs')
                                .doc(rfq.rfqId)
                                .collection('messages')
                                .orderBy('sentAtUtc', descending: false)
                                .snapshots(),
                            builder: (_, snap) {
                              final merged = <String, MarketplaceRfqMessage>{
                                for (final local
                                    in (_localRfqChats[rfq.rfqId] ??
                                        const <MarketplaceRfqMessage>[]))
                                  local.messageId: local,
                              };
                              if (snap.hasData) {
                                for (final d in snap.data!.docs) {
                                  final remote =
                                      MarketplaceRfqMessage.fromFirestore(
                                        d.id,
                                        d.data(),
                                      );
                                  merged[remote.messageId] = remote;
                                }
                              }
                              final sorted = merged.values.toList()
                                ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
                              return buildThread(sorted);
                            },
                          ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: msgCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Write message to seller (terms, delivery city, price)...',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: () async {
                            final txt = msgCtrl.text;
                            if (txt.trim().isEmpty) {
                              return;
                            }
                            msgCtrl.clear();
                            await _sendRfqChatMessage(rfq, txt);
                            setSheet(() {});
                          },
                          icon: const Icon(Icons.send, size: 16),
                          label: const Text('Send'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String _buildRfqContractText(MarketplaceRfqRecord rfq) {
    final buyerBoss = _store.activeBusiness.bossName;
    final itemsBlock = rfq.summaryText.trim().isNotEmpty
        ? rfq.summaryText.trim()
        : '- ${rfq.itemCount} approved line item(s)';
    final receiptLine = rfq.convertedReceiptId.trim().isNotEmpty
        ? 'Converted Sale / Receipt Ref: ${rfq.convertedReceiptId}\n'
        : '';
    final noteLine = rfq.buyerNote.trim().isNotEmpty
        ? 'Delivery & Terms Note: ${rfq.buyerNote.trim()}\n'
        : '';
    final status = rfq.buyerDisplayStatus;
    final isBindingDeal =
        status == MarketplaceRfqPolicy.statusAccepted ||
        status == MarketplaceRfqPolicy.statusConverted;
    final isQuotedOffer = status == MarketplaceRfqPolicy.statusQuoted;
    final docHeader = isBindingDeal
        ? 'BINDING BUSINESS SUPPLY AGREEMENT & PROFORMA INVOICE'
        : (isQuotedOffer
              ? 'COMMERCIAL QUOTATION OFFER (PENDING BUYER ACCEPTANCE)'
              : 'PRELIMINARY RFQ ENQUIRY SUMMARY (NON-BINDING)');
    final section2Title = isBindingDeal
        ? '2. AGREED GOODS & PRICING'
        : (isQuotedOffer
              ? '2. QUOTED GOODS & PRICING'
              : '2. REQUESTED ITEMS & ESTIMATE');
    final termsBlock = isBindingDeal
        ? '\n3. COMMERCIAL TERMS\n'
              '- Supplier confirms stock availability, quality specifications, and dispatch timeline.\n'
              '- Buyer confirms acceptance of quoted unit prices and settlement terms.\n'
              '\n4. AUTHORIZED SIGNATURES\n'
              'Seller Authorized Signature: _____________________   Date: ___________\n\n'
              'Buyer Authorized Signature:  _______________________   Date: ___________\n'
        : '\n3. GOVERNANCE NOTICE\n'
              '- This document reflects status [$status] and is not an accepted purchase order until formally accepted by the buyer.\n';

    return '$docHeader\n\n'
        'RFQ Reference: ${rfq.rfqId}\n'
        'Deal Status: $status\n'
        'Issued Date (UTC): ${DateTime.now().toUtc().toIso8601String()}\n'
        '$receiptLine'
        '\n1. PARTIES\n'
        '- Seller (Supplier): ${rfq.sellerName} (ID: ${rfq.sellerBusinessId})\n'
        '- Buyer (Client): ${rfq.buyerName.trim().isNotEmpty ? rfq.buyerName.trim() : buyerBoss} (ID: ${rfq.buyerBusinessId.isNotEmpty ? rfq.buyerBusinessId : "GUEST"})\n'
        '$noteLine'
        '\n$section2Title\n'
        '$itemsBlock\n'
        'Total Document Value: ${CurrencyService.format(rfq.totalAmount, rfq.currency)}\n'
        '$termsBlock';
  }

  Future<void> _exportRfqContractPdf(MarketplaceRfqRecord rfq) async {
    final status = rfq.buyerDisplayStatus;
    final isBinding =
        status == MarketplaceRfqPolicy.statusAccepted ||
        status == MarketplaceRfqPolicy.statusConverted;
    final content = _buildRfqContractText(rfq);
    await AiDocumentPdfService.shareOrDownloadPdf(
      slug: '${isBinding ? "contract" : "rfq_summary"}_${rfq.rfqId}',
      toolTitle:
          '${isBinding ? "Supply Agreement & Proforma" : "RFQ Commercial Summary"} - ${rfq.rfqId}',
      content: content,
      marketConfig: widget.market,
      language: SupportedLanguage.fromCode(_store.preferredLanguageCode),
    );
  }

  void _openStorefrontModal(
    PublicMarketplaceListing seller,
    List<PublicMarketplaceListing> allListings,
  ) {
    final sellerProducts = allListings
        .where((x) => x.businessId == seller.businessId)
        .toList();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.92,
        builder: (sheetCtx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: TmgColors.primaryNavy,
                  child: Text(
                    seller.businessName.isNotEmpty
                        ? seller.businessName[0].toUpperCase()
                        : 'T',
                    style: const TextStyle(
                      color: TmgColors.onBrand,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              seller.businessName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          if (seller.isVerifiedSeller) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.verified,
                              size: 16,
                              color: TmgColors.statusGreen,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        seller.sectorLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TmgColors.accentGold,
                        ),
                      ),
                      if (seller.locationText.isNotEmpty)
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on,
                              size: 14,
                              color: TmgColors.textSecondary,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                seller.locationText,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: TmgColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.statusGreen,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: () => _orderOnWhatsApp(seller),
                  icon: const Icon(Icons.chat, size: 16),
                  label: Text('WhatsApp (${seller.whatsappPhone})'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _copyStorefrontLink(
                    seller.shareStorefrontUrl,
                    feedbackCtx: sheetCtx,
                  ),
                  icon: const Icon(Icons.share, size: 16),
                  label: const Text('Copy Shop Link'),
                ),
                if (seller.websiteUrl.trim().isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _openWebsite(seller.websiteUrl),
                    icon: const Icon(Icons.language, size: 16),
                    label: const Text('Visit Website'),
                  ),
              ],
            ),
            const Divider(height: 24),
            Text(
              'PUBLISHED CATALOG (${sellerProducts.length})',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: TmgColors.primaryNavy,
              ),
            ),
            const SizedBox(height: 8),
            ...sellerProducts.map(
              (p) => Card(
                child: ListTile(
                  leading: _productThumb(p.imageUrl, size: 46),
                  title: Text(
                    p.productName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    '${CurrencyService.format(p.price, p.currency)} / ${p.unitLabel} \u2022 ${p.isAvailable ? "Available" : "Out of Stock"}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.add_shopping_cart,
                          color: TmgColors.primaryNavy,
                        ),
                        tooltip: 'Add to RFQ Cart',
                        onPressed: () => _addToRfqCart(p),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.send,
                          color: TmgColors.statusGreen,
                        ),
                        tooltip: 'Order on WhatsApp',
                        onPressed: () => _orderOnWhatsApp(p),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<List<MarketplaceRfqRecord>> _fetchIncomingSellerRfqs(
    String businessId,
  ) async {
    final merged = <String, MarketplaceRfqRecord>{};
    for (final local in _sentRfqs.where(
      (r) => r.sellerBusinessId == businessId,
    )) {
      merged[local.rfqId] = local;
    }
    if (_cloudReady) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('marketplace_rfqs')
            .where('sellerBusinessId', isEqualTo: businessId)
            .limit(50)
            .get();
        for (final doc in snap.docs) {
          final d = doc.data();
          final rawList = (d['items'] as List<dynamic>? ?? [])
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
          final ccy = (d['currency'] ?? 'UGX').toString();
          final summary = rawList
              .map(
                (it) =>
                    '- ${it['quantity'] ?? 1} x ${it['productName'] ?? 'Item'} (${CurrencyService.format((it['lineTotal'] as num?)?.toDouble() ?? 0, ccy)})',
              )
              .join('\n');
          merged[doc.id] = MarketplaceRfqRecord(
            rfqId: doc.id,
            sellerBusinessId: businessId,
            sellerName: (d['sellerName'] ?? '').toString(),
            buyerName: (d['buyerName'] ?? 'Marketplace Buyer').toString(),
            buyerNote: (d['buyerNote'] ?? '').toString(),
            currency: ccy,
            totalAmount: (d['totalAmount'] as num?)?.toDouble() ?? 0,
            itemCount: rawList.length,
            summaryText: summary,
            rawItems: rawList,
            status: (d['status'] ?? 'NEW').toString(),
            createdAt:
                DateTime.tryParse((d['createdAtUtc'] ?? '').toString()) ??
                DateTime.now(),
          );
        }
      } catch (e) {
        debugPrint('Incoming RFQs fetch skipped: $e');
      }
    }
    final list = merged.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<bool> _updateRfqStatus(
    MarketplaceRfqRecord rfq,
    String newStatus, {
    String convertedReceiptId = '',
    String sellerQuoteNote = '',
  }) async {
    final normalizedNext = MarketplaceRfqPolicy.normalizeStatus(newStatus);
    String currentUid = '';
    try {
      if (Firebase.apps.isNotEmpty) {
        currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      }
    } catch (_) {}
    final actor = MarketplaceRfqPolicy.resolveActor(
      isPlatformAdmin: const {
        'PLATFORM_ADMIN',
        'SUPER_ADMIN',
      }.contains(widget.user.roleCode.trim().toUpperCase()),
      activeBusinessId: _store.activeBusinessId,
      currentUserUid: currentUid,
      sellerBusinessId: rfq.sellerBusinessId,
      buyerBusinessId: rfq.buyerBusinessId,
      buyerUid: rfq.buyerUid,
      isPublicBuyerMode: widget.isPublicBuyerMode,
    );
    final decision = MarketplaceRfqPolicy.validateTransition(
      currentStatus: rfq.status,
      nextStatus: normalizedNext,
      actor: actor,
    );
    if (!decision.allowed) {
      debugPrint('Blocked unauthorized RFQ transition: ${decision.reason}');
      if (mounted) {
        TmgMessenger.error(context, decision.reason);
      }
      return false;
    }
    if (_cloudReady) {
      try {
        final payload = <String, dynamic>{
          'status': normalizedNext,
          'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
        };
        if (convertedReceiptId.trim().isNotEmpty) {
          payload['convertedReceiptId'] = convertedReceiptId.trim();
        }
        if (sellerQuoteNote.trim().isNotEmpty) {
          payload['sellerQuoteNote'] = sellerQuoteNote.trim();
        }
        if (normalizedNext == MarketplaceRfqPolicy.statusAccepted) {
          final orderStatus =
              await MarketplaceOrderService.acceptRfqAndCreateOrder(rfq.rfqId);
          if (mounted && orderStatus == 'STOCK_HOLD') {
            TmgMessenger.error(
              context,
              'Order created but stock is insufficient. Seller must confirm availability.',
            );
          }
        } else {
          await FirebaseFirestore.instance
              .collection('marketplace_rfqs')
              .doc(rfq.rfqId)
              .update(payload);
        }
      } catch (e) {
        debugPrint('RFQ status cloud update failed: $e');
        if (mounted) {
          TmgMessenger.error(
            context,
            'Could not update RFQ status in cloud. Please check permissions and retry.',
          );
        }
        return false;
      }
    }
    rfq.status = normalizedNext;
    return true;
  }

  Future<void> _openMyStorefrontDialog() async {
    final biz = _store.activeBusiness;
    bool isPublic = biz.isOnMarketplace;
    int dialogTab = 0;
    // Seller self-management view excluded from public buyer traffic (MKT-013).
    final incomingRfqs = await _fetchIncomingSellerRfqs(biz.id);
    if (!mounted) return;
    final locCtrl = TextEditingController(text: biz.locationText ?? '');
    final waCtrl = TextEditingController(
      text: (biz.whatsappPhone ?? '').isNotEmpty
          ? biz.whatsappPhone!
          : biz.phone,
    );
    final webCtrl = TextEditingController(text: biz.publicWebsiteUrl ?? '');
    final shareLink = MarketplaceUrlService.storefrontUrlForBusiness(
      biz.id,
      customDomain: biz.publicWebsiteUrl,
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final myItems = _store.allCatalogItems
              .where((i) => i.businessId == biz.id)
              .toList();
          final newCount = incomingRfqs.where((r) => r.status == 'NEW').length;
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            title: const Text(
              'My Storefront & Incoming RFQs',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: TmgColors.primaryNavy,
              ),
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<int>(
                      segments: [
                        const ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.storefront, size: 16),
                          label: Text(
                            'Storefront',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: const Icon(Icons.inbox, size: 16),
                          label: Text(
                            'Incoming RFQs (${incomingRfqs.length}${newCount > 0 ? " \u2022 $newCount NEW" : ""})',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        ButtonSegment(
                          value: 3,
                          icon: const Icon(Icons.receipt_long, size: 16),
                          label: const Text(
                            'Orders',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                      selected: {dialogTab},
                      onSelectionChanged: (s) =>
                          setD(() => dialogTab = s.first),
                    ),
                    const SizedBox(height: 10),
                    if (dialogTab == 2) ...[
                      FutureBuilder<MarketplaceFunnelMetrics>(
                        future: MarketplaceAnalyticsEngine.getMetrics(biz.id),
                        builder: (context, snap) {
                          final m =
                              snap.data ??
                              MarketplaceFunnelMetrics(
                                businessId: biz.id,
                                updatedAtUtc: DateTime.now().toUtc(),
                              );
                          Widget kpiTile(
                            String label,
                            String value,
                            IconData icon,
                            Color color,
                          ) {
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(icon, size: 16, color: color),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          label,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: TmgColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    value,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'MARKETPLACE CONVERSION FUNNEL',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: kpiTile(
                                      'Storefront Views',
                                      '${m.storefrontViews}',
                                      Icons.visibility,
                                      TmgColors.primaryNavy,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: kpiTile(
                                      'Product Views',
                                      '${m.productViews}',
                                      Icons.inventory_2,
                                      TmgColors.info,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: kpiTile(
                                      'WhatsApp Clicks',
                                      '${m.whatsappClicks}',
                                      Icons.chat,
                                      TmgColors.statusGreen,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: kpiTile(
                                      'Website Clicks',
                                      '${m.websiteClicks}',
                                      Icons.language,
                                      TmgColors.positive,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: kpiTile(
                                      'RFQ Quotes',
                                      '${m.quoteRequests}',
                                      Icons.request_quote,
                                      TmgColors.warning,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: kpiTile(
                                      'Conversion Rate',
                                      '${m.conversionRatePercent.toStringAsFixed(1)}%',
                                      Icons.trending_up,
                                      TmgColors.executiveGold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ] else if (dialogTab == 3) ...[
                      MarketplaceOrdersPanel(businessId: biz.id),
                    ] else if (dialogTab == 1) ...[
                      Builder(
                        builder: (_) {
                          Widget renderSellerRfqs(
                            List<MarketplaceRfqRecord> liveList, {
                            required bool isLive,
                          }) {
                            if (liveList.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 20),
                                child: Text(
                                  'No incoming buyer RFQ orders yet. Share your storefront link on WhatsApp or social media to start receiving orders!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: TmgColors.textSecondary,
                                  ),
                                ),
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (isLive)
                                  const Padding(
                                    padding: EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      'LIVE REAL-TIME SELLER INBOX',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: TmgColors.statusGreen,
                                      ),
                                    ),
                                  ),
                                ...liveList.map((rfq) {
                                  final isConverted =
                                      rfq.buyerDisplayStatus == 'CONVERTED';
                                  final isConfirmed =
                                      rfq.buyerDisplayStatus == 'ACCEPTED';
                                  final badgeColor = isConverted
                                      ? TmgColors.statusGreen
                                      : (isConfirmed
                                            ? TmgColors.info
                                            : TmgColors.accentGold);
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${rfq.buyerName} (${rfq.rfqId})',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: badgeColor.withValues(
                                                    alpha: 0.14,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  rfq.buyerDisplayStatus,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: badgeColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            rfq.summaryText,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: TmgColors.textPrimary,
                                            ),
                                          ),
                                          if (rfq.buyerNote.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              'Note: ${rfq.buyerNote}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontStyle: FontStyle.italic,
                                                color: TmgColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                          if (rfq
                                              .convertedReceiptId
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              'Receipt / Sale Ref: ${rfq.convertedReceiptId}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: TmgColors.statusGreen,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Text(
                                            'Total: ${CurrencyService.format(rfq.totalAmount, rfq.currency)}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                              color: TmgColors.primaryNavy,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: [
                                              ElevatedButton.icon(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      TmgColors.primaryNavy,
                                                  foregroundColor:
                                                      TmgColors.onBrand,
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                onPressed: () =>
                                                    _openRfqChatModal(rfq),
                                                icon: const Icon(
                                                  Icons.forum_outlined,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'In-App Chat',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              if (isConfirmed || isConverted)
                                                OutlinedButton.icon(
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        foregroundColor:
                                                            TmgColors
                                                                .primaryNavy,
                                                        side: const BorderSide(
                                                          color: TmgColors
                                                              .primaryNavy,
                                                        ),
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                  onPressed: () =>
                                                      _exportRfqContractPdf(
                                                        rfq,
                                                      ),
                                                  icon: const Icon(
                                                    Icons.picture_as_pdf,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Contract / Proforma PDF',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (rfq.buyerPhone
                                                  .trim()
                                                  .isNotEmpty)
                                                OutlinedButton.icon(
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        foregroundColor:
                                                            TmgColors
                                                                .statusGreen,
                                                        side: const BorderSide(
                                                          color: TmgColors
                                                              .statusGreen,
                                                        ),
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                  onPressed: () async {
                                                    final bDigits = rfq
                                                        .buyerPhone
                                                        .replaceAll(
                                                          RegExp(r'[^0-9]'),
                                                          '',
                                                        );
                                                    if (bDigits.isEmpty) return;
                                                    final reply =
                                                        'Hello ${rfq.buyerName}, regarding your TMG Marketplace request (${rfq.rfqId}) with ${rfq.sellerName}: ';
                                                    await launchUrl(
                                                      Uri.https(
                                                        'wa.me',
                                                        '/$bDigits',
                                                        {'text': reply},
                                                      ),
                                                      mode: LaunchMode
                                                          .externalApplication,
                                                    );
                                                  },
                                                  icon: const Icon(
                                                    Icons.chat_outlined,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Reply WhatsApp',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (rfq.buyerEmail
                                                  .trim()
                                                  .isNotEmpty)
                                                OutlinedButton.icon(
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        foregroundColor:
                                                            TmgColors.info,
                                                        side: const BorderSide(
                                                          color: TmgColors.info,
                                                        ),
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                  onPressed: () async {
                                                    final mailUri = Uri(
                                                      scheme: 'mailto',
                                                      path: rfq.buyerEmail
                                                          .trim(),
                                                      queryParameters: {
                                                        'subject':
                                                            'TMG Marketplace Quote & Confirmation (${rfq.rfqId})',
                                                        'body':
                                                            'Hello ${rfq.buyerName},\n\nThank you for your inquiry (${rfq.rfqId}) with ${rfq.sellerName}.\n\nSummary:\n${rfq.summaryText}\nTotal: ${CurrencyService.format(rfq.totalAmount, rfq.currency)}\n\nBest regards,\n${rfq.sellerName}',
                                                      },
                                                    );
                                                    await launchUrl(
                                                      mailUri,
                                                      mode: LaunchMode
                                                          .externalApplication,
                                                    );
                                                  },
                                                  icon: const Icon(
                                                    Icons.email_outlined,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Reply Email',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (rfq.buyerDisplayStatus ==
                                                  MarketplaceRfqPolicy
                                                      .statusPending) ...[
                                                OutlinedButton.icon(
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                  onPressed: () async {
                                                    final ok =
                                                        await _updateRfqStatus(
                                                          rfq,
                                                          MarketplaceRfqPolicy
                                                              .statusQuoted,
                                                          sellerQuoteNote:
                                                              'Commercial quote issued for ${CurrencyService.format(rfq.totalAmount, rfq.currency)}.',
                                                        );
                                                    if (ok) setD(() {});
                                                  },
                                                  icon: const Icon(
                                                    Icons
                                                        .request_quote_outlined,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Issue Quote',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                                TextButton.icon(
                                                  style: TextButton.styleFrom(
                                                    foregroundColor:
                                                        TmgColors.statusRed,
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                  ),
                                                  onPressed: () async {
                                                    final ok =
                                                        await _updateRfqStatus(
                                                          rfq,
                                                          MarketplaceRfqPolicy
                                                              .statusDeclined,
                                                        );
                                                    if (ok) setD(() {});
                                                  },
                                                  icon: const Icon(
                                                    Icons.close,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Decline',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              if (rfq.buyerDisplayStatus ==
                                                  MarketplaceRfqPolicy
                                                      .statusQuoted)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 6,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: TmgColors.accentGold
                                                        .withValues(
                                                          alpha: 0.12,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: const Text(
                                                    'Quote Sent • Awaiting Buyer Acceptance',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          TmgColors.accentGold,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            );
                          }

                          if (!_cloudReady) {
                            return renderSellerRfqs(
                              incomingRfqs,
                              isLive: false,
                            );
                          }
                          return StreamBuilder<
                            QuerySnapshot<Map<String, dynamic>>
                          >(
                            stream: FirebaseFirestore.instance
                                .collection('marketplace_rfqs')
                                .where('sellerBusinessId', isEqualTo: biz.id)
                                .snapshots(),
                            builder: (_, snap) {
                              final merged = <String, MarketplaceRfqRecord>{
                                for (final item in incomingRfqs)
                                  item.rfqId: item,
                              };
                              if (snap.hasData) {
                                for (final doc in snap.data!.docs) {
                                  final remote =
                                      MarketplaceRfqRecord.fromFirestore(
                                        doc.id,
                                        doc.data(),
                                      );
                                  merged[remote.rfqId] = remote;
                                }
                              }
                              final sorted = merged.values.toList()
                                ..sort(
                                  (a, b) => b.createdAt.compareTo(a.createdAt),
                                );
                              return renderSellerRfqs(
                                sorted,
                                isLive: snap.hasData,
                              );
                            },
                          );
                        },
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: TmgColors.bgLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Privacy Guarantee: Your daily sales, stock quantities, cost prices, staff PINs, and customer ledgers remain 100% PRIVATE. Only selected products and your storefront card become public.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Publish Storefront to Marketplace',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          isPublic
                              ? 'PUBLIC \u2014 Buyers can discover your published items'
                              : 'PRIVATE \u2014 Completely hidden from Marketplace',
                        ),
                        value: isPublic,
                        onChanged: (v) => setD(() => isPublic = v),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _copyStorefrontLink(shareLink, feedbackCtx: ctx),
                        icon: const Icon(Icons.link, size: 16),
                        label: const Text(
                          'Copy Shareable Storefront Link',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: locCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Business Location (City, Country) *',
                          hintText: 'e.g. Kawempe, Kampala or Doha, Qatar',
                          prefixIcon: Icon(Icons.location_on_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: waCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'WhatsApp Order Number *',
                          hintText: 'e.g. +256772123456 or +97455123456',
                          prefixIcon: Icon(Icons.chat_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: webCtrl,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Public Website Link (Optional)',
                          hintText: 'e.g. https://myshop.com',
                          prefixIcon: Icon(Icons.language),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'SELECT PRODUCTS TO PUBLISH (OPT-IN):',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final nameCtrl = TextEditingController();
                              final priceCtrl = TextEditingController();
                              final descCtrl = TextEditingController();
                              final imgCtrl = TextEditingController();
                              String cat = 'General';
                              const catOptions = [
                                'General',
                                'Food',
                                'Fashion',
                                'Electronics',
                                'Pharmacy',
                                'Services',
                                'Hardware',
                                'Rentals',
                              ];
                              await showDialog(
                                context: ctx,
                                builder: (addCtx) => StatefulBuilder(
                                  builder: (addCtx, setAdd) => AlertDialog(
                                    title: const Text(
                                      'Add Quick Marketplace Item',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextField(
                                            controller: nameCtrl,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Item or Service Name *',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          TextField(
                                            controller: priceCtrl,
                                            keyboardType: TextInputType.number,
                                            decoration: InputDecoration(
                                              labelText:
                                                  'Price (${biz.currencyCode}) *',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          DropdownButtonFormField(
                                            initialValue: cat,
                                            decoration: const InputDecoration(
                                              labelText: 'Category *',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                            items: catOptions
                                                .map(
                                                  (c) => DropdownMenuItem(
                                                    value: c,
                                                    child: Text(c),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (v) => setAdd(
                                              () => cat = v ?? 'General',
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          TextField(
                                            controller: descCtrl,
                                            maxLines: 2,
                                            decoration: const InputDecoration(
                                              labelText: 'Description (Specs, condition, delivery)',
                                              border: OutlineInputBorder(),
                                              isDense: true,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              ProductPhotoHelper.buildThumbnail(
                                                imgCtrl.text,
                                                size: 46,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: () async {
                                                    final d =
                                                        await ProductPhotoHelper.pickCompressedPhoto();
                                                    if (d != null) {
                                                      imgCtrl.text = d;
                                                      setAdd(() {});
                                                    }
                                                  },
                                                  icon: const Icon(
                                                    Icons.add_a_photo_outlined,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Upload Photo',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(addCtx),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () {
                                          final p =
                                              double.tryParse(
                                                priceCtrl.text.trim(),
                                              ) ??
                                              0;
                                          if (nameCtrl.text.trim().isEmpty ||
                                              p <= 0) {
                                            return;
                                          }
                                          final newId =
                                              'mp_${DateTime.now().millisecondsSinceEpoch}';
                                          final branchId =
                                              biz.branches.isNotEmpty
                                              ? biz.branches.first.id
                                              : 'br_1';
                                          _store.addCatalogItem(
                                            CatalogItemModel(
                                              id: newId,
                                              businessId: biz.id,
                                              branchId: branchId,
                                              name: nameCtrl.text.trim(),
                                              category: cat,
                                              costPriceUGX: 0,
                                              sellingPriceUGX: p,
                                              currencyCode: biz.currencyCode,
                                              trackStock: false,
                                              stockQty: 1,
                                              description: descCtrl.text.trim(),
                                              imageUrl: imgCtrl.text.trim(),
                                              isPublishedToMarketplace: true,
                                            ),
                                          );
                                          Navigator.pop(addCtx);
                                        },
                                        child: const Text('Add & Publish'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              setD(() {});
                            },
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 16,
                            ),
                            label: const Text(
                              '+ Quick Item',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (myItems.isEmpty)
                        const Text(
                          'No catalog products yet. Add items in Stock/Inventory first.',
                          style: TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        )
                      else
                        ...myItems.map(
                          (it) => CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: it.isPublishedToMarketplace,
                            title: Text(
                              it.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Builder(
                              builder: (_) {
                                final pubState =
                                    PublicMarketplaceListing.evaluatePublicationState(
                                      biz: biz,
                                      item: it,
                                    );
                                return Text(
                                  '${CurrencyService.format(it.sellingPriceUGX, biz.currencyCode)} \u2022 ${it.category} \u2022 ${it.isOutOfStock ? "Out of Stock" : "In Stock"}\nStatus: ${pubState.label} \u2014 ${pubState.sellerGuidance}',
                                  style: const TextStyle(fontSize: 12),
                                );
                              },
                            ),
                            onChanged: (val) {
                              _store.toggleProductMarketplace(
                                itemId: it.id,
                                publish: val == true,
                              );
                              setD(() {});
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  if (isPublic && !biz.isVerifiedSeller) {
                    TmgMessenger.error(
                      ctx,
                      'Seller verification required before public publication.',
                    );
                    return;
                  }
                  if (waCtrl.text.trim().isNotEmpty) {
                    final waErr = CountryDialService.validatePhone(
                      waCtrl.text.trim(),
                      dialCodeHint: biz.dialCode,
                    );
                    if (waErr != null) {
                      TmgMessenger.error(ctx, waErr);
                      return;
                    }
                  }
                  if (isPublic &&
                      (locCtrl.text.trim().isEmpty ||
                          waCtrl.text.trim().isEmpty)) {
                    TmgMessenger.error(
                      ctx,
                      'Enter Location and WhatsApp number before publishing.',
                    );
                    return;
                  }
                  _store.updateMarketplaceStorefront(
                    isOnMarketplace: isPublic,
                    locationText: locCtrl.text,
                    whatsappPhone: waCtrl.text,
                    publicWebsiteUrl: webCtrl.text,
                  );
                  await _syncBusinessListingsToCloud(_store.activeBusiness);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.check_circle, size: 16),
                label: const Text('Save & Sync'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _productThumb(String url, {double size = 64}) =>
      ProductPhotoHelper.buildThumbnail(url, size: size);

  @override
  Widget build(BuildContext context) {
    final listings = _combinedListings();
    final biz = _store.activeBusiness;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final categories = {
      'ALL',
      'Food',
      'Fashion',
      'Electronics',
      'Pharmacy',
      'Services',
      'General',
      ...listings.map((l) => l.category.trim()).where((c) => c.isNotEmpty),
    };
    final dynamicCities = <String>{};
    for (final l in listings) {
      final rawLoc = l.locationText.trim();
      if (rawLoc.isEmpty) continue;
      final parts = rawLoc
          .split(',')
          .map((p) => p.trim())
          .where((p) => p.isNotEmpty)
          .toList();
      dynamicCities.add(parts.isNotEmpty ? parts.last : rawLoc);
    }
    final activeHubs = <String>[
      'ALL',
      if (_detectedHub != null &&
          dynamicCities.any(
            (c) => c.toLowerCase() == _detectedHub!.toLowerCase(),
          ))
        _detectedHub!,
      ...dynamicCities.where(
        (c) =>
            _detectedHub == null ||
            c.toLowerCase() != _detectedHub!.toLowerCase(),
      ),
    ];
    final quickTags = listings
        .map((l) => l.category.trim())
        .where((c) => c.isNotEmpty && c.toUpperCase() != 'ALL')
        .toSet()
        .take(6)
        .toList();
    return Column(
      children: [
        if (_loadStatus == MarketplaceLoadStatus.error ||
            _loadStatus == MarketplaceLoadStatus.retrying)
          Container(
            width: double.infinity,
            color: TmgColors.statusRed.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 20,
                  color: TmgColors.statusRed,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _loadStatus == MarketplaceLoadStatus.retrying
                        ? 'Reconnecting to TMG Global Marketplace...'
                        : (_remoteLoadError ?? 'Cloud listing sync error.'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: TmgColors.textDark,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _loadStatus == MarketplaceLoadStatus.retrying
                      ? null
                      : () => _loadCloudListings(reset: true, isRetry: true),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text(
                    'Retry',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        // FROZEN TOP COMMAND BAR (Search + RFQ Cart pinned at top)
        Container(
          decoration: const BoxDecoration(
            color: TmgColors.onBrand,
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isCompact) ...[
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    hintText:
                        'Search products, services, categories, or cities...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _openMarketplaceAiSourcingModal(listings),
                        icon: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: TmgColors.accentGold,
                        ),
                        label: const Text(
                          'AI Match',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openRfqCartAndInquiriesSheet,
                        icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                        label: Text(
                          'RFQ (${_rfqCart.length})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!widget.isPublicBuyerMode)
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: _openMyStorefrontDialog,
                          icon: Icon(
                            biz.isOnMarketplace
                                ? Icons.public
                                : Icons.lock_outline,
                            size: 16,
                          ),
                          label: const Text(
                            'My Storefront',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Search products, services, categories, or cities...',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _openMarketplaceAiSourcingModal(listings),
                      icon: const Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: TmgColors.accentGold,
                      ),
                      label: const Text(
                        'AI Sourcing',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      onPressed: _openRfqCartAndInquiriesSheet,
                      icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                      label: Text(
                        'RFQ (${_rfqCart.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (widget.isPublicBuyerMode)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: widget.onStartSellingTap,
                        icon: const Icon(Icons.storefront_rounded, size: 16),
                        label: const Text(
                          'Sell on TMG',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: _openMyStorefrontDialog,
                        icon: Icon(
                          biz.isOnMarketplace
                              ? Icons.public
                              : Icons.lock_outline,
                          size: 16,
                        ),
                        label: const Text(
                          'My Storefront',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (_detectedHub != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          avatar: Icon(
                            Icons.my_location_rounded,
                            size: 14,
                            color: _selectedHub == _detectedHub
                                ? TmgColors.onBrand
                                : TmgColors.statusGreen,
                          ),
                          backgroundColor: _selectedHub == _detectedHub
                              ? TmgColors.statusGreen
                              : TmgColors.statusGreen.withValues(alpha: 0.1),
                          label: Text(
                            _selectedHub == _detectedHub
                                ? 'Near You: $_detectedHub (Active)'
                                : 'Near You: $_detectedHub',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _selectedHub == _detectedHub
                                  ? TmgColors.onBrand
                                  : TmgColors.statusGreen,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _selectedHub = _selectedHub == _detectedHub
                                  ? 'ALL'
                                  : _detectedHub!;
                            });
                          },
                        ),
                      ),
                    ...quickTags.map(
                      (tag) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          backgroundColor:
                              _query.toLowerCase() == tag.toLowerCase()
                              ? TmgColors.primaryNavy
                              : const Color(0xFFF1F5F9),
                          label: Text(
                            tag,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _query.toLowerCase() == tag.toLowerCase()
                                  ? TmgColors.onBrand
                                  : TmgColors.primaryNavy,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              if (_query.toLowerCase() == tag.toLowerCase()) {
                                _query = '';
                                _searchCtrl.clear();
                              } else {
                                _query = tag;
                                _searchCtrl.text = tag;
                              }
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // UNIFIED SCROLLABLE BODY (Hero Banner + Filters + Product/Service Cards)
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
            children: [
              if (widget.isPublicBuyerMode)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0A1628), Color(0xFF162B4D)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: TmgColors.executiveGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: TmgColors.executiveGold.withValues(
                                alpha: 0.16,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.public_rounded,
                              color: TmgColors.executiveGold,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GLOBAL B2B & B2C PRODUCTS & SERVICES MARKETPLACE',
                                  style: TextStyle(
                                    color: TmgColors.executiveGold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Order products, book services & request quotes across 12+ industries \u2014 or register free to showcase your business worldwide.',
                                  style: TextStyle(
                                    color: TmgColors.onBrand,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (widget.onStartSellingTap != null) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: TmgColors.executiveGold,
                                foregroundColor: TmgColors.textPrimary,
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: widget.onStartSellingTap,
                              icon: const Icon(
                                Icons.rocket_launch_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'List Your Business Free',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Text(
                              'AI-Powered Storefront \u2022 Instant POS Receipts \u2022 Zero Listing Fees',
                              style: TextStyle(
                                color: TmgColors.onBrandMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              if (isCompact) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.public, size: 16),
                          label: Text('Global', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.near_me, size: 16),
                          label: Text('Nearby', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      selected: {_nearbyOnly},
                      onSelectionChanged: (s) =>
                          setState(() => _nearbyOnly = s.first),
                    ),
                    FilterChip(
                      avatar: Icon(
                        _savedOnly ? Icons.favorite : Icons.favorite_border,
                        size: 14,
                        color: _savedOnly
                            ? TmgColors.statusRed
                            : TmgColors.primaryNavy,
                      ),
                      label: Text(
                        'Saved (${_savedListingIds.length})',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _savedOnly,
                      onSelected: (bool v) => setState(() => _savedOnly = v),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.isPublicBuyerMode
                        ? 'Verified Global Storefronts'
                        : (biz.isOnMarketplace
                              ? 'Storefront: PUBLIC (${biz.locationText ?? "Location set"})'
                              : 'Storefront: PRIVATE'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: biz.isOnMarketplace
                          ? TmgColors.statusGreen
                          : TmgColors.textSecondary,
                    ),
                  ),
                ),
              ] else
                Row(
                  children: [
                    SegmentedButton(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.public, size: 16),
                          label: Text('Global', style: TextStyle(fontSize: 12)),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.near_me, size: 16),
                          label: Text('Nearby', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      selected: {_nearbyOnly},
                      onSelectionChanged: (s) =>
                          setState(() => _nearbyOnly = s.first),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      avatar: Icon(
                        _savedOnly ? Icons.favorite : Icons.favorite_border,
                        size: 14,
                        color: _savedOnly
                            ? TmgColors.statusRed
                            : TmgColors.primaryNavy,
                      ),
                      label: Text(
                        'Saved (${_savedListingIds.length})',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _savedOnly,
                      onSelected: (bool v) => setState(() => _savedOnly = v),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.isPublicBuyerMode
                            ? 'Verified Global Storefronts \u2022 Order via WhatsApp, Email or Quote'
                            : (biz.isOnMarketplace
                                  ? 'Storefront: PUBLIC (${biz.locationText ?? "Location set"})'
                                  : 'Storefront: PRIVATE'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: widget.isPublicBuyerMode || biz.isOnMarketplace
                              ? TmgColors.statusGreen
                              : TmgColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Swipe filters sideways to see more',
                  style: TextStyle(
                    fontSize: 11,
                    color: TmgColors.textSecondary,
                  ),
                ),
              ),
              _MarketArrowFilterRow(
                children: [
                  ChoiceChip(
                    selectedColor: TmgColors.primaryNavy,
                    label: Text(
                      'All Sectors',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _selectedSector == 'ALL'
                            ? TmgColors.onBrand
                            : TmgColors.primaryNavy,
                      ),
                    ),
                    selected: _selectedSector == 'ALL',
                    onSelected: (bool v) =>
                        setState(() => _selectedSector = 'ALL'),
                  ),
                  const SizedBox(width: 6),
                  ...BusinessType.values.map(
                    (bt) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selectedColor: TmgColors.primaryNavy,
                        label: Text(
                          BusinessTypeConfig.configs[bt]!.title,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: _selectedSector == bt.name
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _selectedSector == bt.name
                                ? TmgColors.onBrand
                                : TmgColors.primaryNavy,
                          ),
                        ),
                        selected: _selectedSector == bt.name,
                        onSelected: (bool v) => setState(
                          () => _selectedSector = v ? bt.name : 'ALL',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Builder(
                builder: (context) {
                  final countries = <String>{
                    'ALL',
                    ...listings
                        .map((e) => e.countryCode.trim().toUpperCase())
                        .where((c) => c.isNotEmpty),
                  }.toList();
                  return _MarketArrowFilterRow(
                    children: [
                      ...countries.map(
                        (cc) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            selectedColor: TmgColors.primaryNavy,
                            avatar: cc == 'ALL'
                                ? null
                                : Icon(
                                    Icons.public,
                                    size: 13,
                                    color: _selectedCountry == cc
                                        ? TmgColors.onBrand
                                        : TmgColors.primaryNavy,
                                  ),
                            label: Text(
                              cc == 'ALL' ? 'All Countries' : cc,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: _selectedCountry == cc
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _selectedCountry == cc
                                    ? TmgColors.onBrand
                                    : TmgColors.primaryNavy,
                              ),
                            ),
                            selected: _selectedCountry == cc,
                            onSelected: (bool v) => setState(
                              () => _selectedCountry = v ? cc : 'ALL',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        selectedColor: TmgColors.statusGreen,
                        label: Text(
                          'Price: Low \u2192 High',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _sortMode == 'PRICE_ASC'
                                ? TmgColors.onBrand
                                : TmgColors.primaryNavy,
                          ),
                        ),
                        selected: _sortMode == 'PRICE_ASC',
                        onSelected: (bool v) => setState(
                          () => _sortMode = v ? 'PRICE_ASC' : 'RECENT',
                        ),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        selectedColor: TmgColors.statusGreen,
                        label: Text(
                          'Price: High \u2192 Low',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _sortMode == 'PRICE_DESC'
                                ? TmgColors.onBrand
                                : TmgColors.primaryNavy,
                          ),
                        ),
                        selected: _sortMode == 'PRICE_DESC',
                        onSelected: (bool v) => setState(
                          () => _sortMode = v ? 'PRICE_DESC' : 'RECENT',
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 6),
              _MarketArrowFilterRow(
                children: activeHubs
                    .map(
                      (hub) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selectedColor: TmgColors.primaryNavy,
                          avatar: hub == 'ALL'
                              ? null
                              : Icon(
                                  Icons.location_city,
                                  size: 13,
                                  color: _selectedHub == hub
                                      ? TmgColors.onBrand
                                      : TmgColors.primaryNavy,
                                ),
                          label: Text(
                            hub == 'ALL' ? 'All Cities' : hub,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _selectedHub == hub
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _selectedHub == hub
                                  ? TmgColors.onBrand
                                  : TmgColors.primaryNavy,
                            ),
                          ),
                          selected: _selectedHub == hub,
                          onSelected: (bool v) =>
                              setState(() => _selectedHub = v ? hub : 'ALL'),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),

              _MarketArrowFilterRow(
                children: categories
                    .map(
                      (catItem) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selectedColor: TmgColors.primaryNavy,
                          label: Text(
                            catItem,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _selectedCat == catItem
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _selectedCat == catItem
                                  ? TmgColors.onBrand
                                  : TmgColors.primaryNavy,
                            ),
                          ),
                          selected: _selectedCat == catItem,
                          onSelected: (bool v) =>
                              setState(() => _selectedCat = catItem),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 10),
              if (listings.isEmpty)
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.store_mall_directory_outlined,
                          size: 40,
                          color: TmgColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          (_query.trim().isNotEmpty ||
                                  _selectedSector != 'ALL' ||
                                  _selectedCountry != 'ALL' ||
                                  _selectedHub != 'ALL' ||
                                  _selectedCat != 'ALL' ||
                                  _savedOnly)
                              ? 'No public marketplace listings match your active filters.'
                              : 'No verified public listings are live yet.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (_query.trim().isNotEmpty ||
                                  _selectedSector != 'ALL' ||
                                  _selectedCountry != 'ALL' ||
                                  _selectedHub != 'ALL' ||
                                  _selectedCat != 'ALL' ||
                                  _savedOnly)
                              ? 'Try clearing your search or selecting All Sectors, All Countries, and All Cities.'
                              : (widget.isPublicBuyerMode
                                    ? 'Businesses stay private until verified and approved. Tap "List Your Business Free" to showcase your products.'
                                    : 'Businesses stay private by default. Tap "My Storefront" to publish selected items.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (layoutCtx, constraints) {
                    final maxW = constraints.maxWidth;
                    final cols = maxW >= 1180 ? 3 : (maxW >= 760 ? 2 : 1);
                    const gap = 12.0;
                    final cardWidth = cols == 1
                        ? maxW
                        : (maxW - (gap * (cols - 1))) / cols;
                    return Column(
                      children: [
                        Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: listings.map((item) {
                            final isSaved = _savedListingIds.contains(
                              item.listingId,
                            );
                            return SizedBox(
                              width: cardWidth,
                              child: MarketplaceListingCard(
                                item: item,
                                isSaved: isSaved,
                                thumbnail: _productThumb(
                                  item.imageUrl,
                                  size: cols > 1 ? 84 : 76,
                                ),
                                onOpenStorefront: () =>
                                    _openStorefrontModal(item, listings),
                                onToggleSaved: () =>
                                    _toggleSaved(item.listingId),
                                onAddToRfq: () => _addToRfqCart(item),
                                onOrderWhatsApp: () => _orderOnWhatsApp(item),
                                onShareLink: () => _copyStorefrontLink(
                                  item.shareStorefrontUrl,
                                ),
                                onOpenWebsite: item.websiteUrl.trim().isNotEmpty
                                    ? () => _openWebsite(
                                        item.websiteUrl,
                                        businessId: item.businessId,
                                      )
                                    : null,
                              ),
                            );
                          }).toList(),
                        ),
                        if (_hasMoreRemote && _cloudReady)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Center(
                              child: OutlinedButton.icon(
                                onPressed: _isLoadingMore
                                    ? null
                                    : () => _loadCloudListings(reset: false),
                                icon: _isLoadingMore
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.expand_more_rounded),
                                label: Text(
                                  _isLoadingMore
                                      ? 'Loading more...'
                                      : 'Load More Global Listings',
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MarketArrowFilterRow extends StatefulWidget {
  final List<Widget> children;
  const _MarketArrowFilterRow({required this.children});

  @override
  State<_MarketArrowFilterRow> createState() => _MarketArrowFilterRowState();
}

class _MarketArrowFilterRowState extends State<_MarketArrowFilterRow> {
  final ScrollController _ctrl = ScrollController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_ctrl.hasClients) return;
    final target = (_ctrl.offset + delta).clamp(
      0.0,
      _ctrl.position.maxScrollExtent,
    );
    _ctrl.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        InkWell(
          onTap: () => _scrollBy(-180),
          borderRadius: BorderRadius.circular(12),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(
              Icons.chevron_left_rounded,
              size: 20,
              color: TmgColors.primaryNavy,
            ),
          ),
        ),
        Expanded(
          child: ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                TmgColors.transparent,
                TmgColors.textPrimary,
                TmgColors.textPrimary,
                TmgColors.transparent,
              ],
              stops: [0.0, 0.02, 0.98, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              controller: _ctrl,
              scrollDirection: Axis.horizontal,
              child: Row(children: widget.children),
            ),
          ),
        ),
        InkWell(
          onTap: () => _scrollBy(180),
          borderRadius: BorderRadius.circular(12),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: TmgColors.primaryNavy,
            ),
          ),
        ),
      ],
    );
  }
}
