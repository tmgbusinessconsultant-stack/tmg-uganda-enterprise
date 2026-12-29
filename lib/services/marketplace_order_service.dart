import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class MarketplaceOrderService {
  static const _baseUrl = String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: 'https://tmg-render-backend.onrender.com',
  );

  /// Buyer accepts quote: Render creates order + reserves stock atomically.
  /// Returns order status (RESERVED / STOCK_HOLD).
  static Future<String> acceptRfqAndCreateOrder(String rfqId) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw Exception('Sign in to accept this quotation.');
    }
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/marketplace/rfqs/$rfqId/accept-order'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: '{}',
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(data['error']?.toString() ?? 'Order failed');
    }
    return data['status']?.toString() ?? 'RESERVED';
  }

  static Future<String> transitionOrder(String orderId, String status) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken(true);
    if (token == null || token.isEmpty) throw Exception('Sign in first.');
    final res = await http
        .post(
          Uri.parse('$_baseUrl/api/marketplace/orders/$orderId/transition'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'status': status}),
        )
        .timeout(const Duration(seconds: 60));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(data['error']?.toString() ?? 'Update failed');
    }
    return data['status']?.toString() ?? status;
  }
}
