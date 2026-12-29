import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../../firebase_options.dart';
import '../../ai_center/domain/document_permissions.dart';
import '../../ai_center/domain/enterprise_document.dart';
import '../../ai_center/services/document_repository.dart';
import '../domain/p3_ecosystem_models.dart';
import '../domain/platform_v2_models.dart';
import 'tmg_platform_v2_service.dart';

class TmgP3EcosystemService extends ChangeNotifier {
  static final TmgP3EcosystemService instance =
      TmgP3EcosystemService.internal();
  TmgP3EcosystemService.internal() {
    _seedGlobalMarketplace();
  }

  static const String _boxName = 'tmg_platform_p3_ecosystem_v1';
  final List<MarketplaceTemplateListing> _listings =
      <MarketplaceTemplateListing>[];
  final Map<String, ReferralAffiliateAccount> _referrals =
      <String, ReferralAffiliateAccount>{};
  final Map<String, EnterpriseWhiteLabelConfig> _whiteLabels =
      <String, EnterpriseWhiteLabelConfig>{};
  bool _hydrated = false;

  bool get _cloudReady =>
      DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty;

  List<MarketplaceTemplateListing> searchListings({
    String query = '',
    String category = 'ALL',
  }) {
    final q = query.trim().toLowerCase();
    return _listings.where((item) {
      if (!item.isPublished) return false;
      if (category != 'ALL' &&
          item.category.toLowerCase() != category.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.description.toLowerCase().contains(q) ||
          item.authorName.toLowerCase().contains(q) ||
          item.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  void _seedGlobalMarketplace() {
    if (_listings.isNotEmpty) return;
    _listings.addAll([
      MarketplaceTemplateListing(
        listingId: 'mkt_tpl_intl_msa',
        title: 'International Master Services Agreement (MSA)',
        category: 'Legal',
        description: 'Cross-border B2B consulting & services agreement with IP assignment, SLA milestones, and currency-neutral fee schedule.',
        authorName: 'TMG Global Legal Practice',
        priceUsd: 0.0,
        plainText: 'MASTER SERVICES AGREEMENT\n\n1. Scope of Services & Deliverables\n2. Fees, Invoicing & Active Currency Settlement\n3. Intellectual Property & Confidentiality\n4. Governing Law & Dispute Resolution',
        deltaJson: DocumentMigrationEngine.plainTextToDeltaJson(
          'MASTER SERVICES AGREEMENT\n\n1. Scope of Services & Deliverables\n2. Fees, Invoicing & Active Currency Settlement\n3. Intellectual Property & Confidentiality\n4. Governing Law & Dispute Resolution',
        ),
        downloadsCount: 1420,
        rating: 4.95,
        tags: ['MSA', 'Cross-Border', 'Consulting', 'Contract'],
      ),
      MarketplaceTemplateListing(
        listingId: 'mkt_tpl_exec_cv',
        title: 'Executive & Technical Resume / CV Pack',
        category: 'HR',
        description: 'ATS-optimized global executive CV & cover letter template for international job seekers and consultants.',
        authorName: 'TMG Career Studio',
        priceUsd: 0.0,
        plainText: 'CURRICULUM VITAE\n\nEXECUTIVE SUMMARY\nCORE COMPETENCIES\nPROFESSIONAL EXPERIENCE & MEASURABLE IMPACT\nEDUCATION & CERTIFICATIONS',
        deltaJson: DocumentMigrationEngine.plainTextToDeltaJson(
          'CURRICULUM VITAE\n\nEXECUTIVE SUMMARY\nCORE COMPETENCIES\nPROFESSIONAL EXPERIENCE & MEASURABLE IMPACT\nEDUCATION & CERTIFICATIONS',
        ),
        downloadsCount: 2310,
        rating: 4.92,
        tags: ['CV', 'Resume', 'Career', 'Personal'],
      ),
      MarketplaceTemplateListing(
        listingId: 'mkt_tpl_ifrs_budget',
        title: 'Multi-Branch Annual Financial Model & Cashflow Pack',
        category: 'Finance',
        description: 'Currency-neutral 12-month operating budget, CAPEX approval schedule, and variance commentary template.',
        authorName: 'TMG Advisory Partners',
        priceUsd: 9.0,
        plainText: 'ANNUAL OPERATING BUDGET & CASHFLOW MODEL\n\n1. Revenue Projections by Branch / Channel\n2. Direct Cost & Gross Margin Targets\n3. Operating Expenses & Payroll Allocation\n4. Net Cashflow & Reserve Policy',
        deltaJson: DocumentMigrationEngine.plainTextToDeltaJson(
          'ANNUAL OPERATING BUDGET & CASHFLOW MODEL\n\n1. Revenue Projections by Branch / Channel\n2. Direct Cost & Gross Margin Targets\n3. Operating Expenses & Payroll Allocation\n4. Net Cashflow & Reserve Policy',
        ),
        downloadsCount: 685,
        rating: 4.98,
        tags: ['Finance', 'Budget', 'CFO', 'Multi-Branch'],
      ),
      MarketplaceTemplateListing(
        listingId: 'mkt_tpl_iso_sop',
        title: 'ISO-9001 Quality & Branch Operations SOP Manual',
        category: 'Operations',
        description: 'Complete standard operating procedures for retail, logistics, healthcare, and hospitality branch audits.',
        authorName: 'TMG Operations Guild',
        priceUsd: 5.0,
        plainText: 'STANDARD OPERATING PROCEDURE MANUAL\n\n1. Opening & Shift Handover Controls\n2. Inventory Custody & Cycle Count Verification\n3. Customer Escalation & SLA Standards\n4. Monthly Internal Audit Checklist',
        deltaJson: DocumentMigrationEngine.plainTextToDeltaJson(
          'STANDARD OPERATING PROCEDURE MANUAL\n\n1. Opening & Shift Handover Controls\n2. Inventory Custody & Cycle Count Verification\n3. Customer Escalation & SLA Standards\n4. Monthly Internal Audit Checklist',
        ),
        downloadsCount: 940,
        rating: 4.90,
        tags: ['SOP', 'ISO', 'Operations', 'Audit'],
      ),
    ]);
  }

  Future<void> ensureHydrated() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final rawListings = box.get('customListings');
      if (rawListings is String && rawListings.isNotEmpty) {
        final decoded = jsonDecode(rawListings) as List<dynamic>;
        for (final m in decoded.whereType<Map>()) {
          final parsed = MarketplaceTemplateListing.fromJson(
            Map<String, dynamic>.from(m),
          );
          if (!_listings.any((x) => x.listingId == parsed.listingId)) {
            _listings.insert(0, parsed);
          }
        }
      }
      final rawRefs = box.get('referrals');
      if (rawRefs is String && rawRefs.isNotEmpty) {
        final decoded = jsonDecode(rawRefs) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is Map) {
            _referrals[k] = ReferralAffiliateAccount.fromJson(
              Map<String, dynamic>.from(v),
            );
          }
        });
      }
      final rawWl = box.get('whiteLabels');
      if (rawWl is String && rawWl.isNotEmpty) {
        final decoded = jsonDecode(rawWl) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is Map) {
            _whiteLabels[k] = EnterpriseWhiteLabelConfig.fromJson(
              Map<String, dynamic>.from(v),
            );
          }
        });
      }
    } on Exception catch (e) {
      debugPrint('P3 ecosystem hydration fallback: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final customOnly = _listings
          .where((l) => !l.listingId.startsWith('mkt_tpl_'))
          .map((e) => e.toJson())
          .toList();
      await box.put('customListings', jsonEncode(customOnly));
      await box.put(
        'referrals',
        jsonEncode(_referrals.map((k, v) => MapEntry(k, v.toJson()))),
      );
      await box.put(
        'whiteLabels',
        jsonEncode(_whiteLabels.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } on Exception catch (e) {
      debugPrint('P3 ecosystem persist warning: $e');
    }
    notifyListeners();
  }

  /// Publish a template into the Global Public Template Store
  Future<MarketplaceTemplateListing> publishMarketplaceTemplate({
    required TmgUserContext author,
    required String title,
    required String category,
    required String description,
    required String plainText,
    double priceUsd = 0.0,
    List<String> tags = const <String>[],
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final listing = MarketplaceTemplateListing(
      listingId: 'pub_tpl_${nowUtc.microsecondsSinceEpoch}',
      title: title.trim(),
      category: category.trim(),
      description: description.trim(),
      authorName: author.userName,
      authorWorkspaceId: author.businessId,
      priceUsd: priceUsd < 0 ? 0.0 : priceUsd,
      deltaJson: DocumentMigrationEngine.plainTextToDeltaJson(plainText),
      plainText: plainText,
      tags: tags.isEmpty ? [category, 'Community'] : tags,
      createdAtUtc: nowUtc,
    );
    _listings.insert(0, listing);
    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance
            .collection('public_templates')
            .doc(listing.listingId)
            .set(listing.toJson());
      } on Exception catch (e) {
        debugPrint('Public template cloud sync queued: $e');
      }
    }
    await _persist();
    return listing;
  }

  /// Clone a Marketplace Template into the user's Document Workspace (100% currency-neutral)
  ({String? error, EnterpriseDocument? document})
  cloneMarketplaceTemplateToWorkspace({
    required TmgUserContext user,
    required MarketplaceTemplateListing listing,
    required String activeCurrencyCode,
  }) {
    final v2 = TmgPlatformV2Service.instance;
    if (!listing.isFree && v2.activePlan.tier == TmgPlanTier.free) {
      return (
        error:
            'Premium Marketplace Template (\$${listing.priceUsd.toStringAsFixed(0)} USD). Upgrade to Personal, Business, or Enterprise to unlock all paid templates.',
        document: null,
      );
    }
    listing.downloadsCount += 1;
    final localizedHeader =
        'Active Currency: ${activeCurrencyCode.toUpperCase()}\n\n';
    final res = DocumentRepository.instance.createDocument(
      user: user,
      title: '${listing.title} (${user.userName})',
      category: listing.category,
      documentType: listing.title,
      templateId: listing.listingId,
      description: 'Cloned from TMG Global Marketplace (${listing.authorName})',
      contentDeltaJson: DocumentMigrationEngine.plainTextToDeltaJson(
        localizedHeader + listing.plainText,
      ),
      contentPlainText: localizedHeader + listing.plainText,
      tags: [...listing.tags, 'Marketplace'],
      autoApprove: user.hasPermission(DocumentPermission.approveDocuments),
    );
    _persist();
    return res;
  }

  /// Global Referral & Affiliate Account (Canonical USD earnings -> displayed in any currency)
  ReferralAffiliateAccount referralAccountFor({
    required String uid,
    required String payoutCurrencyCode,
  }) {
    final cleanUid = uid.isEmpty ? 'guest_partner' : uid;
    return _referrals.putIfAbsent(cleanUid, () {
      final suffix = cleanUid
          .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
          .toUpperCase();
      final code =
          'TMG-${suffix.length >= 6 ? suffix.substring(suffix.length - 6) : suffix.padRight(6, 'X')}';
      return ReferralAffiliateAccount(uid: cleanUid, referralCode: code);
    });
  }

  Future<void> recordReferralConversion({
    required String referralCode,
    required double paidPlanUsd,
  }) async {
    final clean = referralCode.trim().toUpperCase();
    for (final acc in _referrals.values) {
      if (acc.referralCode == clean) {
        acc.referredSignups += 1;
        if (paidPlanUsd > 0) {
          acc.paidConversions += 1;
          acc.earningsUsd += (paidPlanUsd * (acc.commissionPercent / 100.0));
        }
        if (_cloudReady) {
          try {
            await FirebaseFirestore.instance
                .collection('referrals')
                .doc(acc.referralCode)
                .set(acc.toJson(), SetOptions(merge: true));
          } on Exception catch (e) {
            debugPrint('Referral cloud sync queued: $e');
          }
        }
        await _persist();
        break;
      }
    }
  }

  /// Enterprise White-Label Configuration
  EnterpriseWhiteLabelConfig whiteLabelFor(String workspaceId) {
    return _whiteLabels.putIfAbsent(
      workspaceId,
      () => EnterpriseWhiteLabelConfig(workspaceId: workspaceId),
    );
  }

  Future<String?> saveWhiteLabelConfig({
    required String workspaceId,
    required EnterpriseWhiteLabelConfig config,
  }) async {
    final v2 = TmgPlatformV2Service.instance;
    if (v2.activePlan.tier != TmgPlanTier.enterprise) {
      return 'White-Label Branding is an Enterprise Plan feature. Upgrade to Enterprise to customize brand name, domain & PDF watermark.';
    }
    _whiteLabels[workspaceId] = config;
    final entPlan = v2.planById('enterprise');
    await v2.upsertPlan(
      TmgSubscriptionPlan(
        planId: entPlan.planId,
        tier: entPlan.tier,
        name: entPlan.name,
        targetAccountType: entPlan.targetAccountType,
        monthlyUsd: entPlan.monthlyUsd,
        yearlyUsd: entPlan.yearlyUsd,
        maxDocumentsPerMonth: entPlan.maxDocumentsPerMonth,
        maxAiGenerationsPerMonth: entPlan.maxAiGenerationsPerMonth,
        maxStorageBytes: entPlan.maxStorageBytes,
        maxBranches: entPlan.maxBranches,
        maxStaff: entPlan.maxStaff,
        allowPos: entPlan.allowPos,
        allowInventory: entPlan.allowInventory,
        allowPayroll: entPlan.allowPayroll,
        allowPdf: entPlan.allowPdf,
        allowDocx: entPlan.allowDocx,
        allowAuditLogs: entPlan.allowAuditLogs,
        allowRetentionPolicies: entPlan.allowRetentionPolicies,
        watermarkMode: WatermarkPolicyMode.custom,
        defaultWatermarkText: config.customPdfWatermark,
        isEnabled: entPlan.isEnabled,
        isArchived: entPlan.isArchived,
        trialDays: entPlan.trialDays,
      ),
    );
    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance
            .collection('white_label_configs')
            .doc(workspaceId)
            .set(config.toJson());
      } on Exception catch (e) {
        debugPrint('White-label cloud sync queued: $e');
      }
    }
    await _persist();
    return null;
  }
}
