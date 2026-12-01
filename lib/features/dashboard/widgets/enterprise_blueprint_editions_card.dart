import 'package:flutter/material.dart';
import '../../../services/platform_core/enterprise_blueprint_and_editions.dart';
import '../../../services/security/enterprise_rbac_engine.dart';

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

class _EnterpriseBlueprintEditionsCardState extends State<EnterpriseBlueprintEditionsCard> {
  String _selectedIndustry = 'PHARMACY_HEALTHCARE';
  final EnterpriseRole _previewRole = EnterpriseRole.bossOwner;
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final edition = EnterpriseEditionCatalog.editionForBusiness(widget.businessId);
    final capCount = EnterpriseEditionCatalog.enabledCapabilityCount(widget.businessId);
    final roleHome = RoleHomeWorkspaceRegistry.homeForRole(_previewRole);
    return Container(
      key: const Key('enterprise_blueprint_editions_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0F294A).withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.layers_outlined, size: 18, color: Color(0xFF0F294A)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'v4.1.0 Industry Blueprints, Role-Home Workspaces & SaaS Editions',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${edition.code} ($capCount Caps)',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.teal),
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
                    EnterpriseEditionCatalog.setEditionForBusiness(widget.businessId, tier);
                    _statusMsg = 'Activated ${tier.label} (${EnterpriseEditionCatalog.enabledCapabilityCount(widget.businessId)} platform capabilities).';
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              'PHARMACY_HEALTHCARE',
              'CONSTRUCTION_ENGINEERING',
              'RESTAURANT_HOSPITALITY',
              'MANUFACTURING_INDUSTRIAL',
              'GOVERNMENT_PUBLIC',
            ].map((code) {
              final bp = IndustryBlueprintRegistry.byCode(code)!;
              return ChoiceChip(
                key: ValueKey('blueprint_chip_$code'),
                label: Text(bp.displayName, style: const TextStyle(fontSize: 11)),
                selected: _selectedIndustry == code,
                onSelected: (bool _) => setState(() => _selectedIndustry = code),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            key: const ValueKey('apply_industry_blueprint_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F294A),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final count = await IndustryBlueprintRegistry.applyBlueprintToBusiness(
                businessId: widget.businessId,
                industryCode: _selectedIndustry,
                bossName: widget.bossName,
              );
              if (!mounted) return;
              setState(() {
                _statusMsg = 'Provisioned $_selectedIndustry blueprint ($count compliance docs + asset taxonomy + workflows).';
              });
            },
            icon: const Icon(Icons.auto_awesome_outlined, size: 15),
            label: const Text('Provision Industry Blueprint (Zero Custom Code)', style: TextStyle(fontSize: 11.5)),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Role Home Preview: ${roleHome.workspaceTitle}',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F294A)),
                ),
                Text(
                  'Pinned KPIs: ${roleHome.primaryKpis.join(" • ")}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                ),
              ],
            ),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('v41_blueprint_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0F294A)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}