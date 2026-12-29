import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/developer/developer_identity_model.dart';
import '../../services/enterprise/enterprise_p2_engine.dart';

class MarketplacePersistenceRepository {
  static FirebaseFirestore? get _firestoreOrNull {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveDeveloperIdentity(DeveloperIdentity identity) async {
    final db = _firestoreOrNull;
    if (db == null) return;
    await db
        .collection('developers')
        .doc(identity.developerId)
        .set(identity.toMap(), SetOptions(merge: true));
  }

  static Future<void> saveMarketplaceApp(MarketplaceAppListing app) async {
    final db = _firestoreOrNull;
    if (db == null) return;
    await db.collection('marketplaceApps').doc(app.appId).set({
      'appId': app.appId,
      'developerId': app.developerId,
      'developerName': app.developerName,
      'name': app.name,
      'description': app.description,
      'category': app.category,
      'monthlyPriceUsd': app.monthlyPriceUsd,
      'requestedPermissions': app.requestedPermissions,
      'reviewStatus': app.reviewStatus,
      'certificationTier': app.certificationTier.name,
      'installCount': app.installCount,
      'rating': app.rating,
      'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
    }, SetOptions(merge: true));
  }

  static Future<void> saveAppCertification(
    AppSecurityCertification cert,
  ) async {
    final db = _firestoreOrNull;
    if (db == null) return;
    await db
        .collection('marketplaceApps')
        .doc(cert.appId)
        .collection('certifications')
        .doc('latest')
        .set({
          'appId': cert.appId,
          'tier': cert.tier.name,
          'owaspValidated': cert.owaspValidated,
          'vulnerabilityScanPassed': cert.vulnerabilityScanPassed,
          'dpaSigned': cert.dpaSigned,
          'penTestReportRef': cert.penTestReportRef,
          'reviewedBy': cert.reviewedBy,
          'certifiedAtUtc': cert.certifiedAtUtc.toIso8601String(),
        }, SetOptions(merge: true));
  }

  static Future<void> recordDeveloperAudit({
    required String developerId,
    required String action,
    required String details,
  }) async {
    final db = _firestoreOrNull;
    if (db == null) return;
    await db.collection('developerAuditLogs').add({
      'developerId': developerId,
      'action': action,
      'details': details,
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
    });
  }

  static Future loadDeveloperIdentities() async {
    final db = _firestoreOrNull;
    if (db == null) return const [];
    final snap = await db.collection('developers').get();
    return snap.docs.map((d) => DeveloperIdentity.fromMap(d.data())).toList();
  }

  static Future<List<MarketplaceAppListing>> loadMarketplaceApps() async {
    final db = _firestoreOrNull;
    if (db == null) return const [];
    final snap = await db.collection('marketplaceApps').get();
    return snap.docs.map((doc) {
      final m = doc.data();
      final tierName = (m['certificationTier'] ?? 'uncertified').toString();
      final tier = AppCertificationTier.values.firstWhere(
        (t) => t.name == tierName,
        orElse: () => AppCertificationTier.uncertified,
      );
      return MarketplaceAppListing(
        appId: (m['appId'] ?? doc.id).toString(),
        developerId: (m['developerId'] ?? '').toString(),
        developerName: (m['developerName'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        description: (m['description'] ?? '').toString(),
        category: (m['category'] ?? 'General').toString(),
        monthlyPriceUsd: (m['monthlyPriceUsd'] is num)
            ? (m['monthlyPriceUsd'] as num).toDouble()
            : 0.0,
        requestedPermissions: List<String>.from(
          m['requestedPermissions'] ?? const [],
        ),
        reviewStatus: (m['reviewStatus'] ?? 'PENDING_REVIEW').toString(),
        certificationTier: tier,
        installCount: (m['installCount'] is num)
            ? (m['installCount'] as num).toInt()
            : 0,
        rating: (m['rating'] is num) ? (m['rating'] as num).toDouble() : 5.0,
      );
    }).toList();
  }
}
