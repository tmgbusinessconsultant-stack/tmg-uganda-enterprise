import 'package:flutter/material.dart';

import '../../../services/compliance/enterprise_retention_legal_hold_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseRetentionLegalHoldCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseRetentionLegalHoldCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseRetentionLegalHoldCard> createState() =>
      _EnterpriseRetentionLegalHoldCardState();
}

class _EnterpriseRetentionLegalHoldCardState
    extends State<EnterpriseRetentionLegalHoldCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final holds = EnterpriseRetentionLegalHoldEngine.activeHoldsForBusiness(
      widget.businessId,
    );
    final certs = EnterpriseRetentionLegalHoldEngine.certificatesForBusiness(
      widget.businessId,
    );

    return Container(
      key: const Key('enterprise_retention_legal_hold_card'),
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
                Icons.gavel_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Data Retention Schedules, Legal Hold & Archival Policy',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                holds.isEmpty
                    ? 'NORMAL RETENTION'
                    : '${holds.length} LEGAL HOLD',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: holds.isEmpty
                      ? TmgColors.positive
                      : TmgColors.negative,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _badge('GL & Audit', '7 Years', const Color(0xFF0F294A)),
              _badge('Healthcare/Pharma', '10 Years', TmgColors.info),
              _badge(
                'Active Holds',
                holds.length.toString(),
                holds.isEmpty ? TmgColors.positive : TmgColors.negative,
              ),
              _badge(
                'Destruction Certs',
                certs.length.toString(),
                const Color(0xFF16A34A),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('place_legal_hold_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final hold =
                      await EnterpriseRetentionLegalHoldEngine.placeLegalHold(
                        businessId: widget.businessId,
                        caseReference:
                            'REG-AUDIT-${DateTime.now().year}-${holds.length + 1}',
                        reason: 'Statutory Tax & Regulatory Audit Preservation',
                        placedBy: widget.bossName,
                      );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Placed Legal Hold ${hold.holdId} (${hold.caseReference}) — record deletion locked.';
                  });
                },
                icon: const Icon(Icons.lock_outline, size: 16),
                label: const Text(
                  'Place Regulatory Legal Hold',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              if (holds.isNotEmpty)
                OutlinedButton.icon(
                  key: const ValueKey('release_legal_hold_btn'),
                  onPressed: () async {
                    final target = holds.first;
                    await EnterpriseRetentionLegalHoldEngine.releaseLegalHold(
                      businessId: widget.businessId,
                      holdId: target.holdId,
                      releasedBy: widget.bossName,
                    );
                    if (!mounted) return;
                    setState(() {
                      _statusMsg =
                          'Released Legal Hold ${target.holdId} (${target.caseReference}).';
                    });
                  },
                  icon: const Icon(Icons.lock_open_outlined, size: 16),
                  label: const Text(
                    'Release Active Hold',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('retention_legal_hold_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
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

  Widget _badge(String label, String val, Color color) {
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
