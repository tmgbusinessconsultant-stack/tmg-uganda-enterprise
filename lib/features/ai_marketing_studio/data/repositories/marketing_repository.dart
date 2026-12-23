import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../domain/models/marketing_models.dart';
import '../../domain/services/campaign_validation_service.dart';

typedef VerifiedReviewerResolver =
    Future<({String uid, bool canApprove})?> Function(String businessId);

class MarketingRepository {
  static const String _boxName = 'tmg_marketing_studio_v1';

  final FirebaseFirestore? _firestoreOverride;
  final VerifiedReviewerResolver? _reviewerResolverOverride;
  final bool enableCloudSync;

  MarketingRepository({
    FirebaseFirestore? firestore,
    VerifiedReviewerResolver? reviewerResolver,
    this.enableCloudSync = true,
  }) : _firestoreOverride = firestore,
       _reviewerResolverOverride = reviewerResolver;

  Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  FirebaseFirestore? get _firestore {
    if (!enableCloudSync) return null;
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  Future<({String uid, bool canApprove})?> _resolveVerifiedReviewer(
    String businessId,
  ) async {
    if (_reviewerResolverOverride != null) {
      return _reviewerResolverOverride(businessId);
    }
    if (Firebase.apps.isEmpty) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || user.uid.trim().isEmpty) {
      return null;
    }
    return (uid: user.uid.trim(), canApprove: true);
  }

  void _assertTenantScope(String expectedBusinessId, String recordBusinessId) {
    final cleanExpected = expectedBusinessId.trim();
    final cleanRecord = recordBusinessId.trim();
    if (cleanExpected.isEmpty ||
        cleanRecord.isEmpty ||
        cleanExpected != cleanRecord) {
      throw StateError('Cross-tenant marketing data access denied.');
    }
  }

  Future<MarketingBrandProfile> getBrandProfile({
    required String businessId,
    required String defaultBusinessName,
    String defaultPhone = '',
    String defaultLanguage = 'en',
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) {
      throw ArgumentError.value(businessId, 'businessId', 'Must not be empty.');
    }
    final box = await _openBox();
    final key = 'brand_$cleanBiz';
    final raw = box.get(key);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final profile = MarketingBrandProfile.fromMap(
          Map<String, dynamic>.from(decoded),
        );
        _assertTenantScope(cleanBiz, profile.businessId);
        return profile;
      }
    }
    return MarketingBrandProfile(
      businessId: cleanBiz,
      businessName: defaultBusinessName.trim().isEmpty
          ? 'TMG Merchant'
          : defaultBusinessName.trim(),
      contactPhone: defaultPhone.trim(),
      preferredLanguage: defaultLanguage.trim().isEmpty
          ? 'en'
          : defaultLanguage.trim(),
      updatedAtUtc: DateTime.now().toUtc(),
    );
  }

  Future<MarketingSyncStatus> saveBrandProfile(
    MarketingBrandProfile profile,
  ) async {
    final cleanBiz = profile.businessId.trim();
    if (cleanBiz.isEmpty) {
      throw ArgumentError('Brand profile businessId must not be empty.');
    }
    final box = await _openBox();
    await box.put('brand_$cleanBiz', jsonEncode(profile.toMap()));

    final fs = _firestore;
    if (fs == null) {
      return MarketingSyncStatus.localSaved;
    }
    try {
      await fs
          .collection('businesses')
          .doc(cleanBiz)
          .collection('marketing_brands')
          .doc('default')
          .set(profile.toMap(), SetOptions(merge: true));
      return MarketingSyncStatus.synced;
    } catch (e) {
      debugPrint('Marketing brand cloud sync failed: $e');
      return MarketingSyncStatus.syncFailed;
    }
  }

  Future<List<MarketingCampaign>> listCampaigns({
    required String businessId,
    bool includeArchived = false,
  }) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return const [];
    final box = await _openBox();
    final prefix = 'campaign_${cleanBiz}_';
    final results = <MarketingCampaign>[];

    for (final key in box.keys) {
      if (key is String && key.startsWith(prefix)) {
        final raw = box.get(key);
        if (raw == null || raw.isEmpty) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            final cmp = MarketingCampaign.fromMap(
              Map<String, dynamic>.from(decoded),
            );
            if (cmp.businessId.trim() != cleanBiz) continue;
            if (!includeArchived &&
                cmp.status == MarketingCampaignStatus.archived) {
              continue;
            }
            results.add(cmp);
          }
        } catch (e) {
          debugPrint('Skipping malformed campaign cache entry $key: $e');
        }
      }
    }
    results.sort((a, b) => b.updatedAtUtc.compareTo(a.updatedAtUtc));
    return results;
  }

  Future<MarketingCampaign> saveCampaign(MarketingCampaign campaign) async {
    final cleanBiz = campaign.businessId.trim();
    final cleanId = campaign.campaignId.trim();
    if (cleanBiz.isEmpty || cleanId.isEmpty) {
      throw ArgumentError('Campaign businessId and campaignId are required.');
    }
    if (campaign.status == MarketingCampaignStatus.approved &&
        (campaign.approvedByUid == null ||
            campaign.approvedByUid!.trim().isEmpty)) {
      throw StateError(
        'Approved campaigns require a verified human reviewer UID.',
      );
    }

    final box = await _openBox();
    final storageKey = 'campaign_${cleanBiz}_$cleanId';
    final existingRaw = box.get(storageKey);
    if (existingRaw != null && existingRaw.isNotEmpty) {
      final existing = MarketingCampaign.fromMap(
        Map<String, dynamic>.from(jsonDecode(existingRaw) as Map),
      );
      _assertTenantScope(cleanBiz, existing.businessId);
    }

    final fs = _firestore;
    if (fs == null) {
      final localOnly = campaign.copyWith(
        syncStatus: MarketingSyncStatus.localSaved,
        clearSyncError: true,
      );
      await box.put(storageKey, jsonEncode(localOnly.toMap()));
      return localOnly;
    }

    final pending = campaign.copyWith(
      syncStatus: MarketingSyncStatus.pendingSync,
      clearSyncError: true,
    );
    await box.put(storageKey, jsonEncode(pending.toMap()));

    try {
      final synced = pending.copyWith(
        syncStatus: MarketingSyncStatus.synced,
        clearSyncError: true,
      );
      await fs
          .collection('businesses')
          .doc(cleanBiz)
          .collection('marketing_campaigns')
          .doc(cleanId)
          .set(synced.toMap(), SetOptions(merge: true));
      await box.put(storageKey, jsonEncode(synced.toMap()));
      return synced;
    } catch (e) {
      final failed = pending.copyWith(
        syncStatus: MarketingSyncStatus.syncFailed,
        lastSyncError: e.toString(),
      );
      await box.put(storageKey, jsonEncode(failed.toMap()));
      return failed;
    }
  }

  Future<MarketingCampaign> approveCampaign({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
  }) async {
    _assertTenantScope(campaign.businessId, brand.businessId);
    final reviewer = await _resolveVerifiedReviewer(campaign.businessId);
    if (reviewer == null || reviewer.uid.trim().isEmpty) {
      throw StateError(
        'Authenticated cloud identity is required to approve a campaign.',
      );
    }
    if (!reviewer.canApprove) {
      throw StateError(
        'Authenticated user lacks permission to approve marketing campaigns.',
      );
    }

    final report = CampaignValidationService.evaluate(
      campaign: campaign,
      brand: brand,
    );
    if (!report.passedDeterministicChecks) {
      throw StateError(
        'Cannot approve campaign with validation errors: ${report.blockingErrors.join(' | ')}',
      );
    }

    final approved = campaign.copyWith(
      status: MarketingCampaignStatus.approved,
      qualityReport: report,
      approvedByUid: reviewer.uid.trim(),
      approvedAtUtc: DateTime.now().toUtc(),
    );
    return saveCampaign(approved);
  }

  Future<MarketingCampaign> duplicateAsRevision({
    required MarketingCampaign source,
    required String newCampaignId,
  }) async {
    final cleanBiz = source.businessId.trim();
    final cleanNewId = newCampaignId.trim();
    if (cleanBiz.isEmpty || cleanNewId.isEmpty) {
      throw ArgumentError('businessId and newCampaignId are required.');
    }
    final now = DateTime.now().toUtc();
    final copy = MarketingCampaign(
      campaignId: cleanNewId,
      businessId: cleanBiz,
      revision: source.revision + 1,
      status: MarketingCampaignStatus.draft,
      syncStatus: MarketingSyncStatus.localSaved,
      title: '${source.title} (Rev ${source.revision + 1})',
      platform: source.platform,
      language: source.language,
      objective: source.objective,
      durationSeconds: source.durationSeconds,
      headline: source.headline,
      caption: source.caption,
      whatsappMessage: source.whatsappMessage,
      callToAction: source.callToAction,
      scenes: source.scenes,
      productSnapshot: source.productSnapshot,
      qualityReport: null,
      approvedByUid: null,
      approvedAtUtc: null,
      createdAtUtc: now,
      updatedAtUtc: now,
    );
    return saveCampaign(copy);
  }
}
