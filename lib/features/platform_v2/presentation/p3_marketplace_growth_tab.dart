import '../../../widgets/country_phone_field.dart';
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
import '../../../models/catalog_item_model.dart';
import '../../../services/exports/ai_document_pdf_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../../ai_center/domain/document_permissions.dart';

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
  published(
    'Published & Live',
    'Visible to buyers on TMG Global Marketplace.',
  ),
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
    if (biz.verificationStatus == SellerVerificationStatus.suspended ||
        explicitModerationStatus == MarketplaceListingStatus.suspended) {
      return SellerPublicationLifecycleState.suspended;
    }
    if (biz.verificationStatus == SellerVerificationStatus.rejected ||
        explicitModerationStatus == MarketplaceListingStatus.rejected) {
      return SellerPublicationLifecycleState.rejected;
    }
    if (!item.isPublishedToMarketplace) {
      return SellerPublicationLifecycleState.draft;
    }
    if (!biz.isVerifiedSeller) {
      return SellerPublicationLifecycleState.awaitingSellerVerification;
    }
    final effectiveMod = explicitModerationStatus ??
        (biz.isVerifiedSeller
            ? MarketplaceListingStatus.approved
            : MarketplaceListingStatus.pendingReview);
    if (effectiveMod == MarketplaceListingStatus.pendingReview ||
        effectiveMod == MarketplaceListingStatus.draft) {
      return SellerPublicationLifecycleState.pendingReview;
    }
    if (!biz.isOnMarketplace) {
      return SellerPublicationLifecycleState.draft;
    }
    return SellerPublicationLifecycleState.published;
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

  static ({String city, String region, String countryCode}) parseStructuredLocation(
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
    return (city: parts[0], region: parts[1], countryCode: cc.isNotEmpty ? cc : parts.last.toUpperCase());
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
      city: parseStructuredLocation(loc, fallbackCountryCode: biz.countryCode).city,
      region: parseStructuredLocation(loc, fallbackCountryCode: biz.countryCode).region,
      serviceCoverage: loc,
      whatsappPhone: wa,
      websiteUrl: sanitizeWebsiteUrl(biz.publicWebsiteUrl),
      sectorType: biz.businessType.name,
      sectorLabel: config.title,
      unitLabel: config.unitLabel,
      verificationStatus: biz.verificationStatus,
      moderationStatus: biz.isVerifiedSeller
          ? MarketplaceListingStatus.approved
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
      moderationStatus: m['moderationStatus'] != null &&
              m['moderationStatus'].toString().trim().isNotEmpty
          ? MarketplaceListingStatus.fromName(m['moderationStatus'].toString())
          : ((m['verificationStatus'] != null
                      ? SellerVerificationStatus.fromName(
                          m['verificationStatus'].toString(),
                        ) == SellerVerificationStatus.verified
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
    required this.createdAt,
  });

  String get buyerDisplayStatus {
    final s = status.trim().toUpperCase();
    if (s == 'CONVERTED' || s == 'CONVERTED TO SALE') return 'CONVERTED';
    if (s == 'ACCEPTED' || s == 'CONFIRMED') return 'ACCEPTED';
    return 'PENDING';
  }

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

  Future<void> _loadCloudListings({bool reset = true}) async {
    if (!_cloudReady) return;
    if (reset) {
      _lastRemoteDoc = null;
      _hasMoreRemote = true;
    }
    if (!_hasMoreRemote || _isLoadingMore) return;
    if (mounted) setState(() => _isLoadingMore = true);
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
      });
    } catch (e) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('public_marketplace_listings')
            .limit(_pageSize)
            .get();
        if (!mounted) return;
        setState(() {
          _remoteListings = snap.docs
              .map((d) => PublicMarketplaceListing.fromMap(d.id, d.data()))
              .where((x) => x.productName.isNotEmpty)
              .toList();
          _hasMoreRemote = false;
          _isLoadingMore = false;
        });
      } catch (err) {
        if (mounted) setState(() => _isLoadingMore = false);
        debugPrint('Marketplace fallback fetch skipped: $err');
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
      for (final item in bizItems) {
        final listingId = '${biz.id}_${item.id}';
        if (biz.isVerifiedSeller &&
            biz.isOnMarketplace &&
            item.isPublishedToMarketplace &&
            item.name.trim().isNotEmpty &&
            item.sellingPriceUGX > 0) {
          final listing = PublicMarketplaceListing.fromBusinessAndProduct(
            biz: biz,
            item: item,
          );
          await col.doc(listingId).set(listing.toPublicMap());
        } else {
          await col.doc(listingId).delete().catchError((Object _) {});
        }
      }
      await _loadCloudListings();
    } catch (e) {
      debugPrint('Marketplace sync skipped: $e');
    }
  }

  List<PublicMarketplaceListing> _combinedListings() {
    final map = <String, PublicMarketplaceListing>{};
    for (final r in _remoteListings) {
      map[r.listingId] = r;
    }
    for (final b in _store.businesses) {
      final items = _store.allCatalogItems.where((i) => i.businessId == b.id);
      for (final it in items) {
        final lid = '${b.id}_${it.id}';
        if (b.isVerifiedSeller &&
            b.isOnMarketplace &&
            it.isPublishedToMarketplace) {
          map[lid] = PublicMarketplaceListing.fromBusinessAndProduct(
            biz: b,
            item: it,
          );
        } else if (b.id == _store.activeBusiness.id) {
          map.remove(lid);
        }
      }
    }
    final myLoc = (_store.activeBusiness.locationText ?? '')
        .trim()
        .toLowerCase();
    final myTokens = myLoc
        .split(RegExp(r'[,\s]+'))
        .where((t) => t.length >= 3)
        .toSet();
    final q = _query.trim().toLowerCase();
    return map.values.where((item) {
      if (!item.isVerifiedSeller || !item.isApprovedForPublic) return false;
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
      if (_selectedCountry != 'ALL' &&
          item.countryCode.trim().toUpperCase() != _selectedCountry.toUpperCase()) {
        return false;
      }
      if (_selectedHub != 'ALL' &&
          !item.locationText.toLowerCase().contains(
            _selectedHub.toLowerCase(),
          ) &&
          item.city.toLowerCase() != _selectedHub.toLowerCase()) {
        return false;
      }
      if (_nearbyOnly && myTokens.isNotEmpty) {
        final myParsed = PublicMarketplaceListing.parseStructuredLocation(
          _store.activeBusiness.locationText ?? '',
          fallbackCountryCode: _store.activeBusiness.countryCode,
        );
        final myCity = myParsed.city.toLowerCase();
        final myRegion = myParsed.region.toLowerCase();
        final itemCity = item.city.trim().toLowerCase();
        final itemRegion = item.region.trim().toLowerCase();
        final itemLocalityHay =
            '${item.locationText} ${item.city} ${item.region} ${item.serviceCoverage}'
                .toLowerCase();
        final cityMatch = myCity.isNotEmpty &&
            (itemCity == myCity || itemLocalityHay.contains(myCity));
        final regionMatch = myRegion.isNotEmpty &&
            (itemRegion == myRegion || itemLocalityHay.contains(myRegion));
        final tokenMatch = myTokens.any((tok) => itemLocalityHay.contains(tok));
        if (!cityMatch && !regionMatch && !tokenMatch) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${item.productName} ${item.businessName} ${item.category} ${item.sectorLabel} ${item.locationText}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        if (_sortMode == 'PRICE_ASC') return a.price.compareTo(b.price);
        if (_sortMode == 'PRICE_DESC') return b.price.compareTo(a.price);
        return b.updatedAtUtc.compareTo(a.updatedAtUtc);
      });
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: TmgColors.primaryNavy,
        content: Text(
          'Added "${item.productName}" to RFQ Order Cart (${_rfqCart.length} item(s))',
        ),
      ),
    );
  }

  Future<void> _copyStorefrontLink(
    String url, {
    BuildContext? feedbackCtx,
  }) async {
    await Clipboard.setData(ClipboardData(text: url));
    final target = feedbackCtx ?? context;
    if (!target.mounted) return;
    ScaffoldMessenger.of(target).showSnackBar(
      SnackBar(
        backgroundColor: TmgColors.primaryNavy,
        content: Text('Storefront link copied: $url'),
      ),
    );
  }

  Future<void> _orderOnWhatsApp(PublicMarketplaceListing item) async {
    final digits = item.whatsappPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: TmgColors.statusRed,
          content: Text('Seller has not added a WhatsApp number yet.'),
        ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: TmgColors.statusRed,
            content: Text('You cannot submit a buyer RFQ to your own storefront.'),
          ),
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
              'buyerBusinessId': _store.activeBusinessId,
              if (authenticatedUid.isNotEmpty) 'buyerUid': authenticatedUid,
              'buyerName': resolvedBuyerName,
              'buyerPhone': resolvedBuyerPhone,
              'buyerEmail': resolvedBuyerEmail,
              'status': 'PENDING',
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
      } catch (e) {
        debugPrint('Cloud RFQ log skipped: $e');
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
          buyerBusinessId: _store.activeBusinessId,
          buyerUid: authenticatedUid,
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
          status: 'PENDING',
          createdAt: DateTime.now(),
        ),
      );
      for (final l in sellerLines) {
        _rfqCart.remove(l.listing.listingId);
      }
    });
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
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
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
                      style: TextStyle(fontSize: 12.5, color: Colors.black54),
                    ),
                  )
                else ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOUR CONTACT DETAILS (SO THE SELLER CAN REPLY VIA WHATSAPP OR EMAIL)',
                          style: TextStyle(
                            fontSize: 10.5,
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
                                          style: const TextStyle(fontSize: 15),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          selCountry.dialCode,
                                          style: const TextStyle(
                                            fontSize: 11.5,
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
                              fontSize: 11.5,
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
                                fontWeight: FontWeight.w900,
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
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      size: 18,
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
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                      size: 18,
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
                                    fontWeight: FontWeight.w900,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: TmgColors.statusGreen,
                                    foregroundColor: Colors.white,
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
                                  icon: const Icon(Icons.send, size: 15),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TmgColors.primaryNavy,
          content: Text(
            'Seller WhatsApp not listed. Copied RFQ ref ${rfq.rfqId} to clipboard.',
          ),
        ),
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
        bg = Colors.blue.withValues(alpha: 0.14);
        fg = Colors.blue.shade800;
        icon = Icons.thumb_up_alt_outlined;
        break;
      default:
        bg = Colors.orange.withValues(alpha: 0.16);
        fg = Colors.orange.shade900;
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
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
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
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Text(
            'No sent RFQs yet. Submit an RFQ above to track live seller status (PENDING, ACCEPTED, CONVERTED) and message sellers directly.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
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
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ),
              if (isLive)
                const Text(
                  'LIVE SYNC',
                  style: TextStyle(
                    fontSize: 10,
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
                borderRadius: BorderRadius.circular(10),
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
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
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
                        color: Colors.black87,
                      ),
                    ),
                    if (r.summaryText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        r.summaryText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                    if (r.convertedReceiptId.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Receipt / Sale Ref: ${r.convertedReceiptId}',
                        style: const TextStyle(
                          fontSize: 11.5,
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
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _exportRfqContractPdf(r),
                            icon: const Icon(Icons.picture_as_pdf, size: 15),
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
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _openRfqChatModal(r),
                          icon: const Icon(Icons.forum_outlined, size: 15),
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
                          icon: const Icon(Icons.chat, size: 15),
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
                        fontSize: 12.5,
                        color: Colors.black54,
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
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m.senderName} (${m.senderRole})',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isMine ? Colors.white70 : Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.text,
                            style: TextStyle(
                              fontSize: 13,
                              color: isMine ? Colors.white : Colors.black87,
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
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: TmgColors.primaryNavy,
                                ),
                              ),
                              Text(
                                'Status: ${rfq.buyerDisplayStatus} \u2022 ${CurrencyService.format(rfq.totalAmount, rfq.currency)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.black54,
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
                            foregroundColor: Colors.white,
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
    return 'BUSINESS SUPPLY AGREEMENT & PROFORMA INVOICE\n\n'
        'RFQ Reference: ${rfq.rfqId}\n'
        'Deal Status: ${rfq.buyerDisplayStatus}\n'
        'Issued Date (UTC): ${DateTime.now().toUtc().toIso8601String()}\n'
        '$receiptLine'
        '\n1. PARTIES\n'
        '- Seller (Supplier): ${rfq.sellerName} (ID: ${rfq.sellerBusinessId})\n'
        '- Buyer (Client): ${rfq.buyerName.trim().isNotEmpty ? rfq.buyerName.trim() : buyerBoss} (ID: ${_store.activeBusinessId})\n'
        '$noteLine'
        '\n2. AGREED GOODS & PRICING\n'
        '$itemsBlock\n'
        'Total Contract Value: ${CurrencyService.format(rfq.totalAmount, rfq.currency)}\n'
        '\n3. COMMERCIAL TERMS\n'
        '- Supplier confirms stock availability, quality specifications, and dispatch timeline.\n'
        '- Buyer confirms acceptance of quoted unit prices and settlement terms.\n'
        '\n4. AUTHORIZED SIGNATURES\n'
        'Seller Authorized Signature: _____________________   Date: ___________\n\n'
        'Buyer Authorized Signature:  _______________________   Date: ___________\n';
  }

  Future<void> _exportRfqContractPdf(MarketplaceRfqRecord rfq) async {
    final content = _buildRfqContractText(rfq);
    await AiDocumentPdfService.shareOrDownloadPdf(
      slug: 'contract_${rfq.rfqId}',
      toolTitle: 'Supply Agreement & Proforma - ${rfq.rfqId}',
      content: content,
      marketConfig: widget.market,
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
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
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
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          if (seller.isVerifiedSeller) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.verified,
                              size: 17,
                              color: TmgColors.statusGreen,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        seller.sectorLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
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
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                seller.locationText,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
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
                    foregroundColor: Colors.white,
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
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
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
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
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

  Future<void> _updateRfqStatus(
    MarketplaceRfqRecord rfq,
    String newStatus, {
    String convertedReceiptId = '',
  }) async {
    rfq.status = newStatus;
    if (_cloudReady) {
      try {
        final payload = <String, dynamic>{'status': newStatus};
        if (convertedReceiptId.trim().isNotEmpty) {
          payload['convertedReceiptId'] = convertedReceiptId.trim();
        }
        await FirebaseFirestore.instance
            .collection('marketplace_rfqs')
            .doc(rfq.rfqId)
            .set(payload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('RFQ status cloud update skipped: $e');
      }
    }
  }

  Future<void> _openMyStorefrontDialog() async {
    final biz = _store.activeBusiness;
    bool isPublic = biz.isOnMarketplace;
    int dialogTab = 0;
    await MarketplaceAnalyticsEngine.recordEvent(
      businessId: biz.id,
      storefrontViewsDelta: 1,
    );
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
                fontWeight: FontWeight.w900,
                fontSize: 15,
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
                          icon: Icon(Icons.storefront, size: 15),
                          label: Text(
                            'Storefront',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: const Icon(Icons.inbox, size: 15),
                          label: Text(
                            'Incoming RFQs (${incomingRfqs.length}${newCount > 0 ? " \u2022 $newCount NEW" : ""})',
                            style: const TextStyle(fontSize: 11.5),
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
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(icon, size: 15, color: color),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          label,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black54,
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
                                      fontWeight: FontWeight.w900,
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
                                  fontWeight: FontWeight.w900,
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
                                      Colors.indigo,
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
                                      Colors.teal,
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
                                      Colors.deepOrange,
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
                                    fontSize: 12.5,
                                    color: Colors.black54,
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
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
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
                                            ? Colors.blue.shade700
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
                                                    fontWeight: FontWeight.w900,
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
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  rfq.buyerDisplayStatus,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w900,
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
                                              fontSize: 11.5,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          if (rfq.buyerNote.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              'Note: ${rfq.buyerNote}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontStyle: FontStyle.italic,
                                                color: Colors.black54,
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
                                              fontWeight: FontWeight.w900,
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
                                                  foregroundColor: Colors.white,
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                onPressed: () =>
                                                    _openRfqChatModal(rfq),
                                                icon: const Icon(
                                                  Icons.forum_outlined,
                                                  size: 15,
                                                ),
                                                label: const Text(
                                                  'In-App Chat',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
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
                                                    size: 15,
                                                  ),
                                                  label: const Text(
                                                    'Contract / Proforma PDF',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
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
                                                    size: 15,
                                                  ),
                                                  label: const Text(
                                                    'Reply WhatsApp',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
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
                                                            Colors.indigo,
                                                        side: const BorderSide(
                                                          color: Colors.indigo,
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
                                                    size: 15,
                                                  ),
                                                  label: const Text(
                                                    'Reply Email',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (!isConverted && !isConfirmed)
                                                OutlinedButton.icon(
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                  onPressed: () async {
                                                    await _updateRfqStatus(
                                                      rfq,
                                                      'CONFIRMED',
                                                    );
                                                    setD(() {});
                                                  },
                                                  icon: const Icon(
                                                    Icons.check,
                                                    size: 15,
                                                  ),
                                                  label: const Text(
                                                    'Confirm Quote',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                    ),
                                                  ),
                                                ),
                                              if (!isConverted)
                                                ElevatedButton.icon(
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            TmgColors
                                                                .statusGreen,
                                                        foregroundColor:
                                                            Colors.white,
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                  onPressed: () async {
                                                    final receipt = _store
                                                        .convertMarketplaceRfqToSale(
                                                          rfqId: rfq.rfqId,
                                                          buyerName:
                                                              rfq.buyerName,
                                                          rawItems:
                                                              rfq.rawItems,
                                                          fallbackTotal:
                                                              rfq.totalAmount,
                                                          currencyCodeOverride:
                                                              rfq.currency,
                                                        );
                                                    final recNo =
                                                        receipt
                                                            ?.receiptNumber ??
                                                        '';
                                                    await _updateRfqStatus(
                                                      rfq,
                                                      'CONVERTED TO SALE',
                                                      convertedReceiptId: recNo,
                                                    );
                                                    setD(() {});
                                                    if (ctx.mounted &&
                                                        receipt != null) {
                                                      ScaffoldMessenger.of(
                                                        ctx,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          backgroundColor:
                                                              TmgColors
                                                                  .statusGreen,
                                                          content: Text(
                                                            'Converted to Sale! Receipt ${receipt.receiptNumber} recorded & stock updated.',
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
                                                  icon: const Icon(
                                                    Icons.point_of_sale,
                                                    size: 15,
                                                  ),
                                                  label: const Text(
                                                    'Convert to Sale & Receipt',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.bold,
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
                          color: Colors.blueGrey.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Privacy Guarantee: Your daily sales, stock quantities, cost prices, staff PINs, and customer ledgers remain 100% PRIVATE. Only selected products and your storefront card become public.',
                          style: TextStyle(
                            fontSize: 11.5,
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
                            fontWeight: FontWeight.bold,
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
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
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
                                        fontWeight: FontWeight.w900,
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
                              size: 15,
                            ),
                            label: const Text(
                              '+ Quick Item',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (myItems.isEmpty)
                        const Text(
                          'No catalog products yet. Add items in Stock/Inventory first.',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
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
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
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
                                  style: const TextStyle(fontSize: 11.5),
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
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (isPublic && !biz.isVerifiedSeller) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        backgroundColor: TmgColors.statusRed,
                        content: Text(
                          'Seller verification required before public publication.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (waCtrl.text.trim().isNotEmpty) {
                    final waErr = CountryDialService.validatePhone(
                      waCtrl.text.trim(),
                      dialCodeHint: biz.dialCode,
                    );
                    if (waErr != null) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          backgroundColor: TmgColors.statusRed,
                          content: Text(waErr),
                        ),
                      );
                      return;
                    }
                  }
                  if (isPublic &&
                      (locCtrl.text.trim().isEmpty ||
                          waCtrl.text.trim().isEmpty)) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        backgroundColor: TmgColors.statusRed,
                        content: Text(
                          'Enter Location and WhatsApp number before publishing.',
                        ),
                      ),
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
      final parts = rawLoc.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
      dynamicCities.add(parts.isNotEmpty ? parts.last : rawLoc);
    }
    final activeHubs = <String>[
      'ALL',
      if (_detectedHub != null &&
          dynamicCities.any((c) => c.toLowerCase() == _detectedHub!.toLowerCase()))
        _detectedHub!,
      ...dynamicCities.where(
        (c) => _detectedHub == null || c.toLowerCase() != _detectedHub!.toLowerCase(),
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
        // FROZEN TOP COMMAND BAR (Search + RFQ Cart pinned at top)
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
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
                    hintText: 'Search products, services, categories, or cities...',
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
                        onPressed: _openRfqCartAndInquiriesSheet,
                        icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                        label: Text(
                          'RFQ (${_rfqCart.length})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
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
                            foregroundColor: Colors.white,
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
                              fontWeight: FontWeight.bold,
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
                      onPressed: _openRfqCartAndInquiriesSheet,
                      icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                      label: Text(
                        'RFQ (${_rfqCart.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (widget.isPublicBuyerMode)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: widget.onStartSellingTap,
                        icon: const Icon(Icons.storefront_rounded, size: 16),
                        label: const Text(
                          'Sell on TMG',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: Colors.white,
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
                            fontWeight: FontWeight.bold,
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
                                ? Colors.white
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
                                  ? Colors.white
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
                                  ? Colors.white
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
                    borderRadius: BorderRadius.circular(14),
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
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.public_rounded,
                              color: Colors.amberAccent,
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
                                    color: Colors.amberAccent,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Order products, book services & request quotes across 12+ industries \u2014 or register free to showcase your business worldwide.',
                                  style: TextStyle(
                                    color: Colors.white,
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
                                foregroundColor: Colors.black,
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: widget.onStartSellingTap,
                              icon: const Icon(
                                Icons.rocket_launch_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'List Your Business Free',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const Text(
                              'AI-Powered Storefront \u2022 Instant POS Receipts \u2022 Zero Listing Fees',
                              style: TextStyle(
                                color: Colors.white70,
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
                          icon: Icon(Icons.public, size: 15),
                          label: Text(
                            'Global',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.near_me, size: 15),
                          label: Text(
                            'Nearby',
                            style: TextStyle(fontSize: 11.5),
                          ),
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
                      fontWeight: FontWeight.bold,
                      color: biz.isOnMarketplace
                          ? TmgColors.statusGreen
                          : Colors.black54,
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
                          icon: Icon(Icons.public, size: 15),
                          label: Text(
                            'Global',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.near_me, size: 15),
                          label: Text(
                            'Nearby',
                            style: TextStyle(fontSize: 11.5),
                          ),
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
                          fontWeight: FontWeight.bold,
                          color: widget.isPublicBuyerMode || biz.isOnMarketplace
                              ? TmgColors.statusGreen
                              : Colors.black54,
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
                  style: TextStyle(fontSize: 10, color: Colors.black54),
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
                        fontWeight: FontWeight.bold,
                        color: _selectedSector == 'ALL'
                            ? Colors.white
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
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: _selectedSector == bt.name
                                ? Colors.white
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
                                        ? Colors.white
                                        : TmgColors.primaryNavy,
                                  ),
                            label: Text(
                              cc == 'ALL' ? 'All Countries' : cc,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: _selectedCountry == cc
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: _selectedCountry == cc
                                    ? Colors.white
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
                            fontWeight: FontWeight.bold,
                            color: _sortMode == 'PRICE_ASC'
                                ? Colors.white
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
                            fontWeight: FontWeight.bold,
                            color: _sortMode == 'PRICE_DESC'
                                ? Colors.white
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
                                      ? Colors.white
                                      : TmgColors.primaryNavy,
                                ),
                          label: Text(
                            hub == 'ALL' ? 'All Cities' : hub,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _selectedHub == hub
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: _selectedHub == hub
                                  ? Colors.white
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
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: _selectedCat == catItem
                                  ? Colors.white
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
                          color: Colors.black38,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No public marketplace listings match your filter.',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.isPublicBuyerMode
                              ? 'Try selecting All Sectors, All Cities, or ALL categories to explore available products & services.'
                              : 'Businesses stay private by default. Tap "My Storefront" to publish selected items.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount:
                      listings.length + (_hasMoreRemote && _cloudReady ? 1 : 0),
                  itemBuilder: (listCtx, idx) {
                    if (idx == listings.length) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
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
                                : const Icon(Icons.expand_more),
                            label: Text(
                              _isLoadingMore
                                  ? 'Loading more...'
                                  : 'Load More Global Listings',
                            ),
                          ),
                        ),
                      );
                    }
                    final item = listings[idx];
                    final isSaved = _savedListingIds.contains(item.listingId);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        onTap: () => _openStorefrontModal(item, listings),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _productThumb(item.imageUrl, size: 74),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.productName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: Icon(
                                            isSaved
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            size: 19,
                                            color: isSaved
                                                ? TmgColors.statusRed
                                                : Colors.black45,
                                          ),
                                          tooltip: isSaved
                                              ? 'Remove from Saved'
                                              : 'Save Item',
                                          onPressed: () =>
                                              _toggleSaved(item.listingId),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: item.isAvailable
                                                ? Colors.green.shade50
                                                : Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            item.isAvailable
                                                ? 'Available'
                                                : 'Out of Stock',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: item.isAvailable
                                                  ? TmgColors.statusGreen
                                                  : TmgColors.statusRed,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${CurrencyService.format(item.price, item.currency)} / ${item.unitLabel}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                        color: TmgColors.primaryNavy,
                                      ),
                                    ),
                                    if (item.description.trim().isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        item.description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            '${item.businessName}${item.locationText.isNotEmpty ? " \u2022 ${item.locationText}" : ""}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.black54,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (item.isVerifiedSeller) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.verified,
                                            size: 14,
                                            color: TmgColors.statusGreen,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: TmgColors.primaryNavy.withValues(
                                          alpha: 0.08,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.sectorLabel,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: TmgColors.primaryNavy,
                                        ),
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
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed: () => _addToRfqCart(item),
                                          icon: const Icon(
                                            Icons.add_shopping_cart,
                                            size: 14,
                                          ),
                                          label: const Text(
                                            '+ Add to RFQ',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                TmgColors.statusGreen,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed: () =>
                                              _orderOnWhatsApp(item),
                                          icon: const Icon(
                                            Icons.chat,
                                            size: 14,
                                          ),
                                          label: const Text(
                                            'WhatsApp',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed: () => _copyStorefrontLink(
                                            item.shareStorefrontUrl,
                                          ),
                                          icon: const Icon(
                                            Icons.share,
                                            size: 14,
                                          ),
                                          label: const Text(
                                            'Share Link',
                                            style: TextStyle(fontSize: 11.5),
                                          ),
                                        ),
                                        if (item.websiteUrl.trim().isNotEmpty)
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            onPressed: () =>
                                                _openWebsite(item.websiteUrl),
                                            icon: const Icon(
                                              Icons.language,
                                              size: 14,
                                            ),
                                            label: const Text(
                                              'Website',
                                              style: TextStyle(fontSize: 11.5),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
          borderRadius: BorderRadius.circular(14),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(
              Icons.chevron_left_rounded,
              size: 18,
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
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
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
          borderRadius: BorderRadius.circular(14),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: TmgColors.primaryNavy,
            ),
          ),
        ),
      ],
    );
  }
}
