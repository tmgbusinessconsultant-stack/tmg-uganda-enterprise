import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';

class MarketplaceFunnelMetrics {
  final String businessId;
  final int storefrontViews;
  final int productViews;
  final int whatsappClicks;
  final int websiteClicks;
  final int quoteRequests;
  final DateTime updatedAtUtc;

  const MarketplaceFunnelMetrics({
    required this.businessId,
    this.storefrontViews = 0,
    this.productViews = 0,
    this.whatsappClicks = 0,
    this.websiteClicks = 0,
    this.quoteRequests = 0,
    required this.updatedAtUtc,
  });

  int get totalLeads => whatsappClicks + websiteClicks + quoteRequests;

  double get conversionRatePercent {
    final base = storefrontViews > 0 ? storefrontViews : productViews;
    if (base <= 0) return 0.0;
    return (totalLeads / base) * 100.0;
  }

  Map<String, dynamic> toMap() => {
    'businessId': businessId,
    'storefrontViews': storefrontViews,
    'productViews': productViews,
    'whatsappClicks': whatsappClicks,
    'websiteClicks': websiteClicks,
    'quoteRequests': quoteRequests,
    'totalLeads': totalLeads,
    'conversionRatePercent': double.parse(
      conversionRatePercent.toStringAsFixed(2),
    ),
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
  };

  factory MarketplaceFunnelMetrics.fromMap(
    String businessId,
    Map<dynamic, dynamic> map,
  ) {
    int asInt(dynamic v) =>
        v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;
    return MarketplaceFunnelMetrics(
      businessId: businessId,
      storefrontViews: asInt(map['storefrontViews']),
      productViews: asInt(map['productViews']),
      whatsappClicks: asInt(map['whatsappClicks']),
      websiteClicks: asInt(map['websiteClicks']),
      quoteRequests: asInt(map['quoteRequests']),
      updatedAtUtc:
          DateTime.tryParse((map['updatedAtUtc'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }
}

class MarketplaceAnalyticsEngine {
  static const String _boxName = 'marketplace_analytics_v1';
  static final Map<String, MarketplaceFunnelMetrics> _memoryFallback = {};

  static Future<Box<dynamic>?> _openBox() async {
    try {
      if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
      return await Hive.openBox<dynamic>(_boxName);
    } catch (_) {
      return null;
    }
  }

  static Future<MarketplaceFunnelMetrics> getMetrics(String businessId) async {
    final cleanId = businessId.trim();
    if (cleanId.isEmpty) {
      return MarketplaceFunnelMetrics(
        businessId: 'unknown',
        updatedAtUtc: DateTime.now().toUtc(),
      );
    }
    final box = await _openBox();
    if (box != null) {
      final raw = box.get(cleanId);
      if (raw is Map) {
        return MarketplaceFunnelMetrics.fromMap(cleanId, raw);
      }
    }
    return _memoryFallback[cleanId] ??
        MarketplaceFunnelMetrics(
          businessId: cleanId,
          updatedAtUtc: DateTime.now().toUtc(),
        );
  }

  static Future<MarketplaceFunnelMetrics> recordEvent({
    required String businessId,
    int storefrontViewsDelta = 0,
    int productViewsDelta = 0,
    int whatsappClicksDelta = 0,
    int websiteClicksDelta = 0,
    int quoteRequestsDelta = 0,
  }) async {
    final cleanId = businessId.trim();
    if (cleanId.isEmpty) {
      return MarketplaceFunnelMetrics(
        businessId: 'unknown',
        updatedAtUtc: DateTime.now().toUtc(),
      );
    }
    final current = await getMetrics(cleanId);
    final updated = MarketplaceFunnelMetrics(
      businessId: cleanId,
      storefrontViews: current.storefrontViews + storefrontViewsDelta,
      productViews: current.productViews + productViewsDelta,
      whatsappClicks: current.whatsappClicks + whatsappClicksDelta,
      websiteClicks: current.websiteClicks + websiteClicksDelta,
      quoteRequests: current.quoteRequests + quoteRequestsDelta,
      updatedAtUtc: DateTime.now().toUtc(),
    );
    _memoryFallback[cleanId] = updated;
    final box = await _openBox();
    if (box != null) {
      await box.put(cleanId, updated.toMap());
    }
    try {
      FirebaseFirestore.instance
          .collection('marketplace_analytics')
          .doc(cleanId)
          .set(updated.toMap(), SetOptions(merge: true))
          .catchError((Object _) {});
    } catch (_) {}
    return updated;
  }
}
