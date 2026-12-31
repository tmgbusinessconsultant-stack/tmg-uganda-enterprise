import 'package:flutter/material.dart';

import '../../../services/backup/enterprise_disaster_recovery_engine.dart';
import '../../../services/field_ops/mobile_field_workforce_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseDrAndFieldOpsCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseDrAndFieldOpsCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseDrAndFieldOpsCard> createState() =>
      _EnterpriseDrAndFieldOpsCardState();
}

class _EnterpriseDrAndFieldOpsCardState
    extends State<EnterpriseDrAndFieldOpsCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final snaps = EnterpriseDisasterRecoveryEngine.snapshotsFor(
      widget.businessId,
    );
    final drills = EnterpriseDisasterRecoveryEngine.drillsFor(
      widget.businessId,
    );
    final insps = MobileFieldWorkforceEngine.inspectionsFor(widget.businessId);
    final latestDrScore = drills.isEmpty
        ? 'DEMO 95/100 (no drill run)'
        : 'SIMULATED ${drills.first.drReadinessScore}/100';
    return Container(
      key: const Key('enterprise_dr_field_ops_card'),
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
                Icons.backup_table_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Disaster Recovery Drills & Mobile Field Workforce',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  'DR Readiness: $latestDrScore',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.positive,
                  ),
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
                'PIT Snapshots',
                snaps.length.toString(),
                const Color(0xFF0F294A),
              ),
              _chip(
                'DR Drills',
                drills.length.toString(),
                const Color(0xFF16A34A),
              ),
              _chip('QR Field Audits', insps.length.toString(), TmgColors.info),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('run_dr_snapshot_drill_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final snap =
                      await EnterpriseDisasterRecoveryEngine.capturePointInTimeSnapshot(
                        businessId: widget.businessId,
                        label: 'Automated PIT Checkpoint #${snaps.length + 1}',
                        statePayload: {
                          'businessId': widget.businessId,
                          'modules': 12,
                        },
                        triggeredBy: widget.bossName,
                      );
                  final drill =
                      await EnterpriseDisasterRecoveryEngine.runRecoveryDrill(
                        businessId: widget.businessId,
                        snapshot: snap,
                        executedBy: widget.bossName,
                      );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'SIMULATED DR RESULT - not a live restore test: ${drill.drillId} (${drill.drReadinessScore}/100, simulated RTO ${drill.simulatedRtoSeconds}s) on ${snap.snapshotId}.';
                  });
                },
                icon: const Icon(Icons.health_and_safety_outlined, size: 16),
                label: const Text(
                  'Capture PIT Snapshot & Run DR Drill',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('run_qr_field_inspection_btn'),
                onPressed: () async {
                  final insp =
                      await MobileFieldWorkforceEngine.submitQrAssetInspection(
                        businessId: widget.businessId,
                        assetTag: 'EQ-COLD-1',
                        inspectorName: 'Field Engineer Omar',
                        passedChecklist: true,
                        notes: 'Doha site QR scan verified â€” compressor & temp normal',
                        latitude: 25.2854,
                        longitude: 51.5310,
                      );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'DEMO ONLY - no QR scan or GPS read occurred. Sample inspection ${insp.inspectionId} used fixed Doha coordinates (25.2854, 51.5310).';
                  });
                },
                icon: const Icon(Icons.qr_code_scanner_outlined, size: 16),
                label: const Text(
                  'Add Demo QR/GPS Inspection',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('dr_field_ops_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.executiveGold.withValues(alpha: 0.16),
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

