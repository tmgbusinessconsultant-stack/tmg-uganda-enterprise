import '../../../services/platform_core/enterprise_tenant_health_and_routing.dart';
import '../../enterprise/role_tailored_workspace_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../models/business_model.dart';
import '../../../services/analytics/executive_360_command_engine.dart';

class Executive360CeoDashboardCard extends StatefulWidget {
  final String businessId;
  final String businessName;
  final String currencyCode;
  final List<BranchModel> branches;

  const Executive360CeoDashboardCard({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.currencyCode,
    required this.branches,
  });

  @override
  State<Executive360CeoDashboardCard> createState() =>
      _Executive360CeoDashboardCardState();
}

class _Executive360CeoDashboardCardState
    extends State<Executive360CeoDashboardCard> {
  Executive360Snapshot? _snap;
  String? _copiedBanner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await Executive360CommandEngine.evaluate(
      businessId: widget.businessId,
      businessName: widget.businessName,
      currencyCode: widget.currencyCode,
      branches: widget.branches,
    );
    if (!mounted) return;
    setState(() => _snap = res);
  }

  @override
  Widget build(BuildContext context) {
    final s = _snap;
    return Container(
      key: const Key('executive_360_ceo_dashboard_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F294A), Color(0xFF173D6E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: s == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.radar_rounded, size: 19, color: Colors.amberAccent),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Executive 360° CEO Command View',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('refresh_exec_360_btn'),
                      tooltip: 'Refresh 360° KPIs',
                      icon: const Icon(Icons.refresh, size: 17, color: Colors.white70),
                      onPressed: _load,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _metricTile('GL Revenue', '${s.currencyCode} ${s.recognizedRevenue.toStringAsFixed(0)}'),
                    _metricTile('Net Margin', '${s.netMarginPercent}%'),
                    _metricTile('Net Cash', '${s.currencyCode} ${s.netCashPosition.toStringAsFixed(0)}'),
                    _metricTile('Weighted CRM', '${s.currencyCode} ${s.weightedForecastValue.toStringAsFixed(0)}'),
                    _metricTile('Compliance', '${s.enterpriseComplianceScore}/100'),
                    _metricTile('Asset NBV', '${s.currencyCode} ${s.totalAssetNetBookValue.toStringAsFixed(0)}'),
                    _metricTile('Action Queue', '${s.openApprovalsAndTasks} Open'),
                    _metricTile('Unread Alerts', '${s.unreadNotificationsCount} Alerts'),
                    _metricTile('Tenant Health', '${EnterpriseTenantHealthEngine.evaluate(widget.businessId).overallHealthPercent}% (${EnterpriseTenantHealthEngine.evaluate(widget.businessId).healthStatus})'),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('copy_ceo_360_briefing_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                  onPressed: () {
                    final text = s.toCeoBriefingText();
                    Clipboard.setData(ClipboardData(text: text));
                    setState(() => _copiedBanner = text);
                  },
                  icon: const Icon(Icons.copy_all_outlined, size: 15),
                  label: const Text('Copy Executive 360° Board Briefing', style: TextStyle(fontSize: 11.5)),
                ),
                if (_copiedBanner != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('ceo_360_briefing_preview'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _copiedBanner!,
                      style: const TextStyle(fontSize: 10.5, color: Colors.white),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _metricTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
        ],
      ),
    );
  }
}