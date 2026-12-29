import 'package:flutter/material.dart';

import '../../../services/platform_core/customer_success_adoption_engine.dart';

import '../../../core/theme/app_theme.dart';

class CustomerSuccessAdoptionCard extends StatefulWidget {
  final String businessId;
  final String businessName;
  final String industryCode;
  final int branchCount;

  const CustomerSuccessAdoptionCard({
    super.key,
    required this.businessId,
    required this.businessName,
    this.industryCode = 'CHEMICAL_PROCESS_ENERGY',
    this.branchCount = 1,
  });

  @override
  State<CustomerSuccessAdoptionCard> createState() =>
      _CustomerSuccessAdoptionCardState();
}

class _CustomerSuccessAdoptionCardState
    extends State<CustomerSuccessAdoptionCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final report = CustomerSuccessAdoptionEngine.generateValidationReport(
      businessId: widget.businessId,
      businessName: widget.businessName,
      industryCode: widget.industryCode,
      branchCount: widget.branchCount,
    );
    return Container(
      key: const Key('customer_success_adoption_card'),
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
                Icons.insights_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Team Adoption & Operational Performance',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                'Adoption: ${report.overallAdoptionPercent}%',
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
              _kpi(
                'Industry Success',
                '${report.industrySuccessScorePercent}%',
                const Color(0xFF0F294A),
              ),
              _kpi(
                'Tenant Health',
                '${report.tenantHealthPercent}%',
                TmgColors.info,
              ),
              _kpi(
                'Time-To-Value',
                '${report.timeToFirstValueMinutes}m',
                TmgColors.positive,
              ),
              _kpi(
                'CSAT Score',
                '${report.customerSatisfactionOutOfTen}/10',
                const Color(0xFF16A34A),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'MODULE UTILIZATION HEATMAP (OWNED VS ADOPTED)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          ...report.moduleHeatmap.take(6).map((m) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 155,
                    child: Text(
                      m.moduleName,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: m.usagePercent / 100.0,
                      minHeight: 7,
                      backgroundColor: const Color(0xFFE2E8F0),
                      color: m.usagePercent >= 70
                          ? const Color(0xFF16A34A)
                          : m.usagePercent >= 40
                          ? TmgColors.warning
                          : TmgColors.warning,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${m.usagePercent}%',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F294A),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            key: const ValueKey('trigger_cs_interventions_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F294A),
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () async {
              final count =
                  await CustomerSuccessAdoptionEngine.triggerCustomerSuccessInterventions(
                    businessId: widget.businessId,
                    businessName: widget.businessName,
                    industryCode: widget.industryCode,
                  );
              if (!mounted) return;
              setState(() {
                _statusMsg = count > 0
                    ? 'Created $count Customer Success onboarding task(s) for under-utilized modules.'
                    : 'All owned modules healthy — 0 Customer Success interventions required.';
              });
            },
            icon: const Icon(Icons.support_agent_outlined, size: 16),
            label: const Text(
              'Run Customer Success Check & Assign Training',
              style: TextStyle(fontSize: 12),
            ),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('cs_adoption_status_banner'),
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

  Widget _kpi(String label, String val, Color color) {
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
