import 'package:flutter/material.dart';

import '../../../services/assets/enterprise_asset_lifecycle_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseAssetLifecycleCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final String currencyCode;

  const EnterpriseAssetLifecycleCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.currencyCode = 'QAR',
  });

  @override
  State<EnterpriseAssetLifecycleCard> createState() =>
      _EnterpriseAssetLifecycleCardState();
}

class _EnterpriseAssetLifecycleCardState
    extends State<EnterpriseAssetLifecycleCard> {
  String? _bannerMsg;

  @override
  Widget build(BuildContext context) {
    final summary = EnterpriseAssetLifecycleEngine.summarize(widget.businessId);
    final assets = EnterpriseAssetLifecycleEngine.assetsForBusiness(
      widget.businessId,
    );
    return Container(
      key: const Key('enterprise_asset_lifecycle_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.precision_manufacturing_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Fixed Asset Register, Depreciation & Preventive Maintenance',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                'NBV: ${widget.currencyCode} ${summary.totalNetBookValue.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _chip(
                'Assets',
                summary.totalAssets.toString(),
                const Color(0xFF0F294A),
              ),
              _chip(
                'Maint. Due',
                summary.maintenanceDueCount.toString(),
                TmgColors.warning,
              ),
              _chip(
                'Warranty Alerts',
                summary.warrantyAlertsCount.toString(),
                TmgColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            key: const ValueKey('register_sample_asset_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F294A),
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () async {
              final ast = await EnterpriseAssetLifecycleEngine.registerAsset(
                businessId: widget.businessId,
                assetTag: 'EQ-COLD-${assets.length + 1}',
                name: 'Medical & Cold-Chain Chiller Unit',
                category: 'Cold-Chain',
                purchaseCost: 15000,
                salvageValue: 1500,
                usefulLifeYears: 5,
                warrantyExpiryUtc: DateTime.now().toUtc().add(
                  const Duration(days: 365),
                ),
                nextMaintenanceUtc: DateTime.now().toUtc().add(
                  const Duration(days: 90),
                ),
                registeredBy: widget.bossName,
              );
              if (!mounted) return;
              setState(() {
                _bannerMsg =
                    'Registered ${ast.assetTag} (${widget.currencyCode} 15,000) & posted to GL Fixed Equipment.';
              });
            },
            icon: const Icon(Icons.add_business_outlined, size: 16),
            label: const Text(
              'Register Fixed Asset + Capitalize GL',
              style: TextStyle(fontSize: 12),
            ),
          ),
          if (assets.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...assets.take(3).map((a) {
              return Container(
                key: ValueKey('asset_row_${a.id}'),
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${a.assetTag}: ${a.name} • NBV ${widget.currencyCode} ${a.netBookValue.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F294A),
                        ),
                      ),
                    ),
                    TextButton(
                      key: ValueKey('depreciate_asset_btn_${a.id}'),
                      onPressed: () async {
                        final dep =
                            await EnterpriseAssetLifecycleEngine.runAnnualDepreciation(
                              businessId: widget.businessId,
                              assetId: a.id,
                              runBy: widget.bossName,
                            );
                        if (!mounted) return;
                        setState(() {
                          _bannerMsg =
                              'Posted ${widget.currencyCode} ${dep.toStringAsFixed(0)} depreciation for ${a.assetTag}.';
                        });
                      },
                      child: const Text(
                        'Depreciate',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (_bannerMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('asset_lifecycle_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _bannerMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F294A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
