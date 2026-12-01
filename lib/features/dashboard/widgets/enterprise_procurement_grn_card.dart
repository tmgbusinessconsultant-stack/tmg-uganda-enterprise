import 'package:flutter/material.dart';
import '../../../models/supplier_order.dart';
import '../../../services/procurement/enterprise_procurement_intelligence_service.dart';
import '../../../services/procurement/procurement_engine.dart';

class EnterpriseProcurementGrnCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;

  const EnterpriseProcurementGrnCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currencyCode = 'QAR',
  });

  @override
  State<EnterpriseProcurementGrnCard> createState() =>
      _EnterpriseProcurementGrnCardState();
}

class _EnterpriseProcurementGrnCardState
    extends State<EnterpriseProcurementGrnCard> {
  String? _statusBanner;

  @override
  Widget build(BuildContext context) {
    final reqs = ProcurementEngine.requisitionsForBusiness(widget.businessId);
    final grns = EnterpriseProcurementIntelligenceService.grnsForBusiness(widget.businessId);
    final scorecards = EnterpriseProcurementIntelligenceService.evaluateSuppliers(widget.businessId);

    return Container(
      key: const Key('enterprise_procurement_grn_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0F294A).withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_shipping_outlined, size: 18, color: Color(0xFF0F294A)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Procurement, Goods Received Notes (GRN) & Supplier Scorecards',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${reqs.length} POs • ${grns.length} GRNs',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.teal),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.shade700),
            ),
            child: const Text(
              'DEMO DATA ONLY: The quick action below creates a fixed sample supplier order and GRN in local state; no supplier delivery occurred.',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('create_po_and_grn_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final po = EnterpriseProcurementIntelligenceService.createDirectRequisition(
                    businessId: widget.businessId,
                    requestedBy: widget.bossName,
                    supplierId: 'SUP-GULF-01',
                    supplierName: 'Gulf Wholesale Supply Co.',
                    currencyCode: widget.currencyCode,
                    items: const [
                      OrderItem(name: 'Bulk Carton Stock', qty: 20, unit: 'box', expectedPrice: 125),
                    ],
                  );
                  final grn = await EnterpriseProcurementIntelligenceService.recordGoodsReceivedNote(
                    requisition: po,
                    receivedQuantity: 20,
                    damagedQuantity: 0,
                    deliveredOnTime: true,
                    receivedBy: widget.bossName,
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusBanner = 'DEMO ONLY: Created sample GRN ${grn.grnId} (${grn.matchStatus.label}) and a local journal entry from fixed sample data; no physical supplier delivery occurred.';
                  });
                },
                icon: const Icon(Icons.inventory_2_outlined, size: 15),
                label: const Text('Create Demo PO & GRN', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          if (scorecards.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'SUPPLIER PERFORMANCE SCORECARDS',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 4),
            ...scorecards.take(4).map((sc) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '• ${sc.supplierName}: ${sc.overallScore}/100 (${sc.tierLabel}) — On-Time ${sc.onTimePercent}% • Fill ${sc.fillAccuracyPercent}%',
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF1E293B)),
                ),
              );
            }),
          ],
          if (_statusBanner != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('procurement_grn_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusBanner!,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F294A)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}