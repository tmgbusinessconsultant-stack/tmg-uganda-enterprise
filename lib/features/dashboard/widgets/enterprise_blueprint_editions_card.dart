import 'package:flutter/material.dart';

import '../../../services/platform_core/enterprise_blueprint_and_editions.dart';
import '../../../services/security/enterprise_rbac_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseBlueprintEditionsCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseBlueprintEditionsCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseBlueprintEditionsCard> createState() =>
      _EnterpriseBlueprintEditionsCardState();
}

class _EnterpriseBlueprintEditionsCardState
    extends State<EnterpriseBlueprintEditionsCard> {
  String _selectedIndustry = 'CHEMICAL_PROCESS_ENERGY';
  final EnterpriseRole _previewRole = EnterpriseRole.bossOwner;
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final edition = EnterpriseEditionCatalog.editionForBusiness(
      widget.businessId,
    );
    final capCount = EnterpriseEditionCatalog.enabledCapabilityCount(
      widget.businessId,
    );
    final roleHome = RoleHomeWorkspaceRegistry.homeForRole(_previewRole);
    final readiness = IndustryReadinessScoreEngine.evaluateSector(
      businessId: widget.businessId,
      industryCode: _selectedIndustry,
    );
    return Container(
      key: const Key('enterprise_blueprint_editions_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.layers_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Industry Blueprint Setup & Day-1 Readiness',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${edition.code} ($capCount Caps)',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: EnterpriseEditionTier.values.map((tier) {
              return ChoiceChip(
                key: ValueKey('edition_chip_${tier.code}'),
                label: Text(tier.label, style: const TextStyle(fontSize: 11)),
                selected: edition == tier,
                onSelected: (bool _) {
                  setState(() {
                    EnterpriseEditionCatalog.setEditionForBusiness(
                      widget.businessId,
                      tier,
                    );
                    _statusMsg =
                        'Activated ${tier.label} (${EnterpriseEditionCatalog.enabledCapabilityCount(widget.businessId)} platform capabilities).';
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: IndustryBlueprintRegistry.blueprints.map((bp) {
              return ChoiceChip(
                key: ValueKey('blueprint_chip_${bp.industryCode}'),
                label: Text(
                  bp.displayName,
                  style: const TextStyle(fontSize: 11),
                ),
                selected: _selectedIndustry == bp.industryCode,
                onSelected: (bool _) =>
                    setState(() => _selectedIndustry = bp.industryCode),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Container(
            key: const Key('industry_readiness_score_panel'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: readiness.isLaunchReady
                    ? const Color(0xFF16A34A).withValues(alpha: 0.45)
                    : TmgColors.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Day-1 Readiness (${readiness.industryDisplayName}): ${readiness.overallScorePercent}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: readiness.isLaunchReady
                              ? const Color(0xFF15803D)
                              : TmgColors.warning,
                        ),
                      ),
                    ),
                    Text(
                      readiness.isLaunchReady
                          ? 'LAUNCH READY'
                          : '${readiness.missingItems.length} GAPS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: readiness.isLaunchReady
                            ? const Color(0xFF15803D)
                            : TmgColors.warning,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Blueprint ${readiness.blueprintReadinessPercent}% • Operational ${readiness.operationalReadinessPercent}% • Compliance ${readiness.complianceReadinessPercent}% • Adoption ${readiness.adoptionReadinessPercent}%',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF475569),
                  ),
                ),
                if (readiness.missingItems.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  ...readiness.missingItems
                      .take(3)
                      .map(
                        (m) => Text(
                          '• $m',
                          style: const TextStyle(
                            fontSize: 11,
                            color: TmgColors.warning,
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            key: const ValueKey('apply_industry_blueprint_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F294A),
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () async {
              final count =
                  await IndustryBlueprintRegistry.applyBlueprintToBusiness(
                    businessId: widget.businessId,
                    industryCode: _selectedIndustry,
                    bossName: widget.bossName,
                  );
              if (!mounted) return;
              setState(() {
                _statusMsg =
                    'Provisioned $_selectedIndustry blueprint ($count new docs + asset categories + workflows) -> 100% Day-1 Ready.';
              });
            },
            icon: const Icon(Icons.auto_awesome_outlined, size: 16),
            label: const Text(
              'Provision Industry Blueprint (Layer 1)',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Role Home: ${roleHome.workspaceTitle} (${roleHome.primaryKpis.join(" • ")})',
            style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('v41_blueprint_status_banner'),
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
}
