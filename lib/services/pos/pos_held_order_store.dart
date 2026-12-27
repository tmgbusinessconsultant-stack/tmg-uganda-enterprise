import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

class PosHeldOrderStore {
  static const boxName = 'tmg_pos_held_orders';
  static String keyFor(String businessId, String branchId) =>
      '${businessId}_$branchId';
  static String encode(List<Map<String, dynamic>> orders) => jsonEncode(orders);
  static List<Map<String, dynamic>> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> load(
    String businessId,
    String branchId,
  ) async {
    final box = Hive.isBoxOpen(boxName)
        ? Hive.box(boxName)
        : await Hive.openBox(boxName);
    return decode(box.get(keyFor(businessId, branchId)) as String?);
  }

  static Future<void> save(
    String businessId,
    String branchId,
    List<Map<String, dynamic>> orders,
  ) async {
    final box = Hive.isBoxOpen(boxName)
        ? Hive.box(boxName)
        : await Hive.openBox(boxName);
    await box.put(keyFor(businessId, branchId), encode(orders));
  }
}
