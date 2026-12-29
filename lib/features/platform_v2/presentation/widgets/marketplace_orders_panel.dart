import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../services/marketplace_order_service.dart';
import '../../../../widgets/tmg_messenger.dart';

/// Seller orders for a business (marketplace_orders, server-written).
class MarketplaceOrdersPanel extends StatelessWidget {
  final String businessId;
  const MarketplaceOrdersPanel({super.key, required this.businessId});

  static const _next = <String, List<String>>{
    'RESERVED': ['CONFIRMED', 'CANCELLED'],
    'STOCK_HOLD': ['CONFIRMED', 'CANCELLED'],
    'CONFIRMED': ['SHIPPED', 'DELIVERED', 'CANCELLED'],
    'SHIPPED': ['DELIVERED'],
  };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('marketplace_orders')
          .where('sellerBusinessId', isEqualTo: businessId)
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('Could not load orders. Check permissions.'),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = [...snap.data!.docs]
          ..sort(
            (a, b) => (b.data()['createdAtUtc']?.toString() ?? '').compareTo(
              a.data()['createdAtUtc']?.toString() ?? '',
            ),
          );
        if (docs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'No orders yet. Orders appear here when a buyer accepts your quotation.',
            ),
          );
        }
        return Column(
          children: [
            for (final doc in docs) _tile(context, doc.id, doc.data()),
          ],
        );
      },
    );
  }

  Widget _tile(BuildContext context, String id, Map<String, dynamic> o) {
    final status = o['status']?.toString() ?? '';
    final items = (o['items'] as List?) ?? const [];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    o['buyerName']?.toString().isNotEmpty == true
                        ? o['buyerName'].toString()
                        : 'Buyer',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(
                  label: Text(status, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text(
              '${o['currency'] ?? 'UGX'} ${o['totalAmount'] ?? 0} \u2022 ${o['paymentStatus'] ?? 'UNPAID'}',
              style: const TextStyle(fontSize: 12),
            ),
            for (final it in items)
              if (it is Map)
                Text(
                  '\u2022 ${it['name'] ?? it['productId']} x ${it['qty'] ?? it['quantity'] ?? 1}',
                  style: const TextStyle(fontSize: 12),
                ),
            if ((_next[status] ?? const []).isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final next in _next[status]!)
                    FilledButton.tonal(
                      onPressed: () async {
                        try {
                          await MarketplaceOrderService.transitionOrder(
                            id,
                            next,
                          );
                        } catch (e) {
                          if (context.mounted) {
                            TmgMessenger.error(context, e.toString());
                          }
                        }
                      },
                      child: Text(next, style: const TextStyle(fontSize: 12)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
