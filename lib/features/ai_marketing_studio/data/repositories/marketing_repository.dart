import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../../../services/security/enterprise_rbac_engine.dart';
import '../../domain/models/marketing_models.dart';
import '../../domain/services/campaign_validation_service.dart';

class VerifiedMarketingActor {
  final String uid;
  final String businessId;
  final EnterpriseRole role;
  final bool isActiveMember;

  const VerifiedMarketingActor({
    required this.uid,
    required this.businessId,
    required this.role,
    this.isActiveMember = true,
  });
}

typedef VerifiedActorResolver = Future<VerifiedMarketingActor?> Function(
  String businessId,
);

class MarketingRepository {
  static const String _boxName = 'tmg_marketing_studio_v1';

  final FirebaseFirestore? _firestoreOverride;
  final VerifiedActorResolver? _actorResolverOverride;
  final Future<void> Function(
    String businessId,
    String campaignId,
    Map<String, dynamic> payload,
  )?
  _cloudWriterOverride;
  final bool enableCloudSync;

  MarketingRepository({
    FirebaseFirestore? firestore,
    VerifiedActorResolver? actorResolver,
    this._cloudWriterOverride,
    this.enableCloudSync = true,
  }) : _firestoreOverride = firestore,
       _actorResolverOverride = actorResolver;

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

  Future<VerifiedMarketingActor?> _resolveVerifiedActor(
    String businessId,
  ) async {
    if (_actorResolverOverride != null) {
      return _actorResolverOverride(businessId);
    }
    if (Firebase.apps.isEmpty) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || user.uid.trim().isEmpty) {
      return null;
    }
    final tokenResult = await user.getIdTokenResult();
    final claims = tokenResult.claims ?? const <String, dynamic>{};
    final claimBiz = (claims['businessId'] ?? claims['tenantId'] ?? '')
        .toString()
        .trim();
    final claimRole = (claims['role'] ?? 'WORKER').toString().trim();
    final actorSession = claims['actorSession'] == true;
    if (!actorSession || claimBiz.isEmpty || claimBiz != businessId.trim()) {
      return null;
    }
    return VerifiedMarketingActor(
      uid: user.uid.trim(),
      businessId: claimBiz,
      role: EnterpriseRole.fromCode(claimRole),
      isActiveMember: true,
    );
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
    if (campaign.status == MarketingCampaignStatus.approved) {
      if (campaign.approvedByUid == null ||
          campaign.approvedByUid!.trim().isEmpty ||
          campaign.approvedAtUtc == null) {
        throw StateError(
          'Approved campaigns require a verified human reviewer UID and timestamp.',
        );
      }
      if (campaign.approvedContentHash != null &&
          campaign.approvedContentHash!.trim().isNotEmpty &&
          campaign.approvedContentHash != campaign.computeContentHash()) {
        throw StateError(
          'Approved campaign content hash mismatch: edit detected after approval.',
        );
      }
    }

    final box = await _openBox();
    final storageKey = 'campaign_${cleanBiz}_$cleanId';
    final queueKey = 'sync_queue_${cleanBiz}_$cleanId';
    final existingRaw = box.get(storageKey);
    if (existingRaw != null && existingRaw.isNotEmpty) {
      final existing = MarketingCampaign.fromMap(
        Map<String, dynamic>.from(jsonDecode(existingRaw) as Map),
      );
      _assertTenantScope(cleanBiz, existing.businessId);

      // Sprint 4D: Revision conflict & approved-revision immutability protection
      if (campaign.revision < existing.revision) {
        throw StateError(
          'Revision conflict: incoming revision ${campaign.revision} is older than stored revision ${existing.revision}.',
        );
      }
      if (existing.status == MarketingCampaignStatus.approved &&
          campaign.status == MarketingCampaignStatus.approved &&
          campaign.revision == existing.revision &&
          (campaign.headline != existing.headline ||
              campaign.caption != existing.caption ||
              campaign.whatsappMessage != existing.whatsappMessage ||
              campaign.callToAction != existing.callToAction)) {
        throw StateError(
          'Approved campaign revision ${existing.revision} is immutable; create a new revision or edit to invalidate approval.',
        );
      }
    }

    final hasCloudTarget = _cloudWriterOverride != null || _firestore != null;
    if (!hasCloudTarget) {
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
    await box.put(queueKey, cleanId);

    try {
      final synced = pending.copyWith(
        syncStatus: MarketingSyncStatus.synced,
        clearSyncError: true,
      );
      if (_cloudWriterOverride != null) {
        await _cloudWriterOverride(cleanBiz, cleanId, synced.toMap());
      } else {
        final firestorePayload = Map<String, dynamic>.from(synced.toMap());
        if (synced.approvedByUid == null) {
          firestorePayload['approvedByUid'] = FieldValue.delete();
        }
        if (synced.approvedAtUtc == null) {
          firestorePayload['approvedAtUtc'] = FieldValue.delete();
        }
        if (synced.approvedContentHash == null) {
          firestorePayload['approvedContentHash'] = FieldValue.delete();
        }
        await _firestore!
            .collection('businesses')
            .doc(cleanBiz)
            .collection('marketing_campaigns')
            .doc(cleanId)
            .set(firestorePayload, SetOptions(merge: true));
      }
      await box.put(storageKey, jsonEncode(synced.toMap()));
      await box.delete(queueKey);
      return synced;
    } catch (e) {
      final failed = pending.copyWith(
        syncStatus: MarketingSyncStatus.syncFailed,
        lastSyncError: e.toString(),
      );
      await box.put(storageKey, jsonEncode(failed.toMap()));
      await box.put(queueKey, cleanId);
      return failed;
    }
  }

  Future<MarketingCampaign> approveCampaign({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
  }) async {
    _assertTenantScope(campaign.businessId, brand.businessId);
    final actor = await _resolveVerifiedActor(campaign.businessId);
    if (actor == null || actor.uid.trim().isEmpty) {
      throw StateError(
        'Authenticated cloud session with active business membership is required to approve a campaign.',
      );
    }
    if (!actor.isActiveMember ||
        actor.businessId.trim() != campaign.businessId.trim()) {
      throw StateError(
        'Reviewer does not hold active membership for business ${campaign.businessId}.',
      );
    }

    if (actor.role == EnterpriseRole.externalPartner) {
      throw const RbacAccessDeniedException(
        'External partners cannot approve internal marketing campaigns.',
      );
    }
    final canApprove = EnterpriseRbacEngine.canPerform(
      businessId: campaign.businessId,
      role: actor.role,
      module: EnterpriseModule.documentCenter,
      action: PermissionAction.approve,
    );
    if (!canApprove) {
      throw RbacAccessDeniedException(
        'Role ${actor.role.code} is not authorized to approve marketing campaigns.',
      );
    }

    if (campaign.status == MarketingCampaignStatus.archived ||
        campaign.status == MarketingCampaignStatus.failed) {
      throw StateError(
        'Campaign in status "${campaign.status.name}" cannot be approved directly.',
      );
    }

    final report = CampaignValidationService.evaluate(
      campaign: campaign,
      brand: brand,
      strictApprovalGate: true,
    );
    if (!report.passedDeterministicChecks) {
      throw StateError(
        'Cannot approve campaign with validation errors: ${report.blockingErrors.join(' | ')}',
      );
    }

    final approved = campaign.copyWith(
      status: MarketingCampaignStatus.approved,
      qualityReport: report,
      approvedByUid: actor.uid.trim(),
      approvedAtUtc: DateTime.now().toUtc(),
      approvedContentHash: campaign.computeContentHash(),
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

  /// Retries all durably queued campaign writes for the specified tenant.
  Future<int> flushPendingSyncQueue({required String businessId}) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return 0;
    final box = await _openBox();
    final queuePrefix = 'sync_queue_${cleanBiz}_';
    final queuedIds = <String>[];
    for (final k in box.keys) {
      if (k is String && k.startsWith(queuePrefix)) {
        final id = box.get(k);
        if (id != null && id.trim().isNotEmpty) {
          queuedIds.add(id.trim());
        }
      }
    }

    int syncedCount = 0;
    for (final id in queuedIds) {
      final raw = box.get('campaign_${cleanBiz}_$id');
      if (raw == null || raw.isEmpty) {
        await box.delete('$queuePrefix$id');
        continue;
      }
      final cmp = MarketingCampaign.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      final updated = await saveCampaign(cmp);
      if (updated.syncStatus == MarketingSyncStatus.synced) {
        syncedCount++;
      }
    }
    return syncedCount;
  }

  /// Clears cached campaigns, brand profile, and sync queue for a single business on workspace switch.
  Future<void> purgeTenantCache({required String businessId}) async {
    final cleanBiz = businessId.trim();
    if (cleanBiz.isEmpty) return;
    final box = await _openBox();
    final toDelete = box.keys
        .whereType<String>()
        .where(
          (k) =>
              k == 'brand_$cleanBiz' ||
              k.startsWith('campaign_${cleanBiz}_') ||
              k.startsWith('sync_queue_${cleanBiz}_'),
        )
        .toList();
    await box.deleteAll(toDelete);
  }

  /// Clears all local marketing cache entries on user sign-out.
  Future<void> purgeAllLocalCaches() async {
    final box = await _openBox();
    await box.clear();
  }
}
