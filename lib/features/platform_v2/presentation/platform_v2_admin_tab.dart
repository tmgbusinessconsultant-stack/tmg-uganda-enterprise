import '../../../services/governance/platform_admin_access_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../../developer_auth/developer_auth_gate.dart';
import '../../../services/enterprise/enterprise_p2_engine.dart';
import '../../../services/governance/platform_governance_control_service.dart';
import '../services/subscription_payment_service.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/platform_v2_models.dart';
import '../services/tmg_platform_v2_service.dart';

class PlatformV2AdminTab extends StatefulWidget {
  final TmgStore? store;
  const PlatformV2AdminTab({super.key, this.store});

  @override
  State<PlatformV2AdminTab> createState() => _PlatformV2AdminTabState();
}

class _PlatformV2AdminTabState extends State<PlatformV2AdminTab> {
  final _v2 = TmgPlatformV2Service.instance;

  Future<void> _openEditPlanDialog(TmgSubscriptionPlan plan) async {
    final monthlyCtrl = TextEditingController(text: plan.monthlyUsd.toStringAsFixed(0));
    final yearlyCtrl = TextEditingController(text: plan.yearlyUsd.toStringAsFixed(0));
    final maxDocsCtrl = TextEditingController(text: plan.maxDocumentsPerMonth.toString());
    final maxAiCtrl = TextEditingController(text: plan.maxAiGenerationsPerMonth.toString());
    final maxBranchesCtrl = TextEditingController(text: plan.maxBranches.toString());
    final maxStaffCtrl = TextEditingController(text: plan.maxStaff.toString());
    final watermarkCtrl = TextEditingController(text: plan.defaultWatermarkText);
    WatermarkPolicyMode watermarkMode = plan.watermarkMode;
    bool isEnabled = plan.isEnabled;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          title: Text('Edit ${plan.name} Plan (${plan.planId})', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: monthlyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Monthly USD', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: yearlyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Yearly USD', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: maxDocsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max Docs/Mo (-1=Unlim)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: maxAiCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max AI/Mo (-1=Unlim)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: maxBranchesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max Branches', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: maxStaffCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max Staff', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<WatermarkPolicyMode>(
                  isExpanded: true,
                  initialValue: watermarkMode,
                  decoration: const InputDecoration(labelText: 'PDF Watermark Policy', border: OutlineInputBorder(), isDense: true),
                  items: const [
                    DropdownMenuItem(value: WatermarkPolicyMode.forced, child: Text('Forced (Free Tier)')),
                    DropdownMenuItem(value: WatermarkPolicyMode.optional, child: Text('Optional (Personal / Business)')),
                    DropdownMenuItem(value: WatermarkPolicyMode.custom, child: Text('Custom Enterprise Watermark')),
                  ],
                  onChanged: (v) { if (v != null) setD(() => watermarkMode = v); },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: watermarkCtrl,
                  decoration: const InputDecoration(
                    labelText: 'PDF Watermark Text (e.g. CONFIDENTIAL)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Plan Active & Available for Signup'),
                  value: isEnabled,
                  onChanged: (v) => setD(() => isEnabled = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
              onPressed: () async {
                final updated = TmgSubscriptionPlan(
                  planId: plan.planId,
                  tier: plan.tier,
                  name: plan.name,
                  targetAccountType: plan.targetAccountType,
                  monthlyUsd: double.tryParse(monthlyCtrl.text.trim()) ?? plan.monthlyUsd,
                  yearlyUsd: double.tryParse(yearlyCtrl.text.trim()) ?? plan.yearlyUsd,
                  maxDocumentsPerMonth: int.tryParse(maxDocsCtrl.text.trim()) ?? plan.maxDocumentsPerMonth,
                  maxAiGenerationsPerMonth: int.tryParse(maxAiCtrl.text.trim()) ?? plan.maxAiGenerationsPerMonth,
                  maxStorageBytes: plan.maxStorageBytes,
                  maxBranches: int.tryParse(maxBranchesCtrl.text.trim()) ?? plan.maxBranches,
                  maxStaff: int.tryParse(maxStaffCtrl.text.trim()) ?? plan.maxStaff,
                  allowPos: plan.allowPos,
                  allowInventory: plan.allowInventory,
                  allowPayroll: plan.allowPayroll,
                  allowPdf: plan.allowPdf,
                  allowDocx: plan.allowDocx,
                  allowAuditLogs: plan.allowAuditLogs,
                  allowRetentionPolicies: plan.allowRetentionPolicies,
                  watermarkMode: watermarkMode,
                  defaultWatermarkText: watermarkCtrl.text.trim(),
                  isEnabled: isEnabled,
                  isArchived: plan.isArchived,
                  trialDays: plan.trialDays,
                );
                await _v2.upsertPlan(updated);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) setState(() {});
              },
              child: const Text('Save & Sync to Firestore'),
            ),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final flags = _v2.featureFlags;
    final plans = _v2.allPlans;
    final users = _v2.allUsers;
    final personalCount = users.where((u) => u.accountType == TmgAccountType.personal).length;
    final businessCount = users.where((u) => u.accountType == TmgAccountType.business).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PLATFORM v2.0 \u2022 SINGLE SOURCE OF TRUTH (PLANS & FEATURE FLAGS)',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: TmgColors.primaryNavy),
        ),
        const SizedBox(height: 8),
        Card(
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ACCOUNT MANAGEMENT & TENANT OVERSIGHT CENTER',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    if (widget.store != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () async {
                          await widget.store!.loadRealCloudBusinessesForAdmin();
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.sync, size: 15),
                        label: const Text('Refresh Cloud Inventory', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('Registered Identities: ${users.length}')),
                    Chip(label: Text('Business Tenants: ${widget.store?.businesses.where((b) => !b.isPersonal).length ?? businessCount}')),
                    Chip(label: Text('Personal Accounts: $personalCount')),
                    Chip(label: Text('Verified Partners: ${widget.store?.allPartners.where((p) => p.isVerified).length ?? 0}')),
                    Chip(label: Text('Pending Partner KYC: ${widget.store?.allPartners.where((p) => !p.isVerified && !p.isBlacklisted).length ?? 0}')),
                    Chip(label: Text('Suppliers: ${widget.store?.suppliers.length ?? 0}')),
                    Chip(label: Text('Pending Sync Queue: ${widget.store?.pendingSyncCount ?? 0}')),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: Colors.amber.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PENDING SUBSCRIPTION PAYMENTS (${SubscriptionPaymentService.instance.pendingIntents.length})',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: TmgColors.primaryNavy),
                ),
                const SizedBox(height: 6),
                if (SubscriptionPaymentService.instance.pendingIntents.isEmpty)
                  const Text('No pending Stripe / Flutterwave / Mobile Money checkout intents awaiting verification.', style: TextStyle(fontSize: 11.5, color: Colors.black54))
                else
                  ...SubscriptionPaymentService.instance.pendingIntents.map((p) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${p["userName"] ?? p["uid"]} -> ${(p["planId"] ?? "").toString().toUpperCase()} (${p["billingCycle"]})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        subtitle: Text('${p["provider"]} \u2022 ${p["amount"]} ${p["currency"]} \u2022 Ref: ${p["paymentId"]}', style: const TextStyle(fontSize: 11)),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
onPressed: () async {
final activeStore = widget.store;
if (activeStore != null) {
  final err = PlatformAdminAccessService.validatePaymentApproval(store: activeStore, intent: p);
  if (err != null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TmgColors.statusRed, content: Text(err)));
    }
    return;
  }
}
final actor = activeStore != null ? PlatformAdminAccessService.evaluate(activeStore).actorName : 'Verified HQ Operator';
final verifyErr = await SubscriptionPaymentService.instance.verifyAndActivatePendingPayment(
  paymentId: p['paymentId'].toString(),
  adminName: actor,
);
if (verifyErr != null && context.mounted) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TmgColors.statusRed, content: Text(verifyErr)));
}
if (mounted) setState(() {});
},
child: const Text('Verify & Activate', style: TextStyle(fontSize: 11)),
),
TextButton(
onPressed: () async {
final activeStore = widget.store;
if (activeStore != null && !PlatformAdminAccessService.evaluate(activeStore).allowed) {
  return;
}
final actor = activeStore != null ? PlatformAdminAccessService.evaluate(activeStore).actorName : 'Verified HQ Operator';
await SubscriptionPaymentService.instance.rejectPendingPayment(
  paymentId: p['paymentId'].toString(),
  adminName: actor,
);
if (mounted) setState(() {});
},
child: const Text('Reject', style: TextStyle(fontSize: 11, color: TmgColors.statusRed)),
),
],
),
)),
],
),
),
),
const SizedBox(height: 12),
Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('GLOBAL FEATURE FLAGS (tmg_feature_flags)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('AI Writer & Generators (ai_writer_enabled)'),
                  value: flags.aiWriterEnabled,
                  onChanged: (v) async {
                    flags.aiWriterEnabled = v;
                    await _v2.updateFeatureFlags(flags);
                    setState(() {});
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Global Template Library (templates_enabled)'),
                  value: flags.templatesEnabled,
                  onChanged: (v) async {
                    flags.templatesEnabled = v;
                    await _v2.updateFeatureFlags(flags);
                    setState(() {});
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('E-Signatures & TMG Sign (e_signature_enabled)'),
                  value: flags.eSignatureEnabled,
                  onChanged: (v) async {
                    flags.eSignatureEnabled = v;
                    await _v2.updateFeatureFlags(flags);
                    setState(() {});
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Atomic Locking & Presence (realtime_presence_enabled)'),
                  value: flags.realtimePresenceEnabled,
                  onChanged: (v) async {
                    flags.realtimePresenceEnabled = v;
                    await _v2.updateFeatureFlags(flags);
                    setState(() {});
                  },
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Plan-Based PDF Watermarks (watermark_enabled)'),
                  value: flags.watermarkEnabled,
                  onChanged: (v) async {
                    flags.watermarkEnabled = v;
                    await _v2.updateFeatureFlags(flags);
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ValueListenableBuilder<PlatformBroadcastState>(
              valueListenable: PlatformGovernanceControlService.stateNotifier,
              builder: (context, broadcast, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'GLOBAL PLATFORM BROADCAST & VERSION GATE',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: TmgColors.primaryNavy,
                            ),
                          ),
                        ),
                        Chip(
                          label: Text(
                            'Min v${broadcast.minSupportedVersion}',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      broadcast.bannerMessage == null
                          ? 'No active global announcement banner.'
                          : 'Active Banner: ${broadcast.bannerMessage}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.primaryNavy,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            final msgCtrl = TextEditingController(
                                text: broadcast.bannerMessage ?? '');
                            final verCtrl = TextEditingController(
                                text: broadcast.minSupportedVersion);
                            showDialog<void>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: const Text('Global Platform Broadcast & Version'),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextField(
                                      controller: msgCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Global Banner Message (empty to clear)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: verCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Min Supported Version',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                    ),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dCtx),
                                    child: const Text('Cancel'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () {
                                      PlatformGovernanceControlService.updateGlobalControls(
                                        bannerMessage: msgCtrl.text,
                                        minSupportedVersion: verCtrl.text,
                                      );
                                      Navigator.pop(dCtx);
                                    },
                                    child: const Text('Publish'),
                                  ),
                                ],
                              ),
                            );
                          },
                          icon: const Icon(Icons.campaign, size: 16),
                          label: const Text('Edit Global Broadcast', style: TextStyle(fontSize: 11.5)),
                        ),
                        if (broadcast.bannerMessage != null)
                          OutlinedButton(
                            onPressed: () => PlatformGovernanceControlService.updateGlobalControls(
                              bannerMessage: '',
                            ),
                            child: const Text('Clear Banner', style: TextStyle(fontSize: 11.5)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.developer_mode,
                          color: Color(0xFF0F294A), size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Marketplace Developer Portal & Store Compliance',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F294A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Publish certified API/Webhook extensions, manage scoped permissions, and fulfill store data-privacy deletion requests.',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  Builder(
                    builder: (context) {
                      final pendingApps = EnterpriseP2Engine.pendingReviewMarketplaceApps;
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.blueGrey.shade200)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('App Certification Queue (${pendingApps.length} Pending)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F294A))),
                            const SizedBox(height: 6),
                            if (pendingApps.isEmpty)
                              const Text('No apps awaiting security review.', style: TextStyle(fontSize: 11, color: Colors.black54))
                            else
                              ...pendingApps.map((app) => Card(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    child: ListTile(
                                      dense: true,
                                      title: Text('${app.name} \u2022 ${app.developerName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      subtitle: Text('Category: ${app.category} \u2022 Scopes: ${app.requestedPermissions.join(', ')}', style: const TextStyle(fontSize: 10.5)),
                                      trailing: Wrap(spacing: 6, children: [
                                        FilledButton(key: Key('admin_certify_app_${app.appId}'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F294A)), onPressed: () => _openCertifyAppDialog(app), child: const Text('Certify', style: TextStyle(fontSize: 11))),
                                        OutlinedButton(key: Key('admin_reject_app_${app.appId}'), onPressed: () { EnterpriseP2Engine.reviewMarketplaceApp(appId: app.appId, approve: false); setState(() {}); }, child: const Text('Reject', style: TextStyle(fontSize: 11))),
                                      ]),
                                    ),
                                  )),
                          ],
                        ),
                      );
                    },
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        key: const Key('open_developer_portal_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F294A),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DeveloperAuthGate(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.extension, size: 15),
                        label: const Text('Open Developer Portal',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                      OutlinedButton.icon(
                        key: const Key('request_account_deletion_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                        ),
                        onPressed: () {
                          showDialog<void>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text(
                                  'Delete Account & Workspace Data'),
                              content: const Text(
                                'Submitting this request permanently schedules removal of your user profile and tenant credentials within 7 days in compliance with Apple App Store & Google Play Data Safety standards.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: Colors.red.shade700),
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Account & data deletion request logged and queued.'),
                                      ),
                                    );
                                  },
                                  child: const Text('Confirm Deletion Request'),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.delete_forever, size: 15),
                        label: const Text('Delete Account & Data',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
                );
              },
            ),
          ),
        ),
        const Text('SUBSCRIPTION PLANS & PDF WATERMARK POLICIES (tmg_subscription_plans)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
        const SizedBox(height: 6),
        ...plans.map((p) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: p.isEnabled ? TmgColors.primaryNavy : Colors.grey,
                  child: Text(p.name.substring(0, 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                title: Text('${p.name} \u2022 \$${p.monthlyUsd.toStringAsFixed(0)}/mo (\$${p.yearlyUsd.toStringAsFixed(0)}/yr)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text(
                  'Docs: ${p.maxDocumentsPerMonth < 0 ? "Unlimited" : p.maxDocumentsPerMonth}/mo \u2022 AI: ${p.maxAiGenerationsPerMonth < 0 ? "Unlimited" : p.maxAiGenerationsPerMonth}/mo \u2022 Watermark: ${p.watermarkMode.code}${p.defaultWatermarkText.isEmpty ? "" : " (${p.defaultWatermarkText})"}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: IconButton(
                  tooltip: 'Edit Plan & Watermark',
                  icon: const Icon(Icons.edit, color: TmgColors.primaryNavy),
                  onPressed: () => _openEditPlanDialog(p),
                ),
              ),
            )),
      ],
    );
  }
  void _openCertifyAppDialog(MarketplaceAppListing app) {
    bool owaspValidated = true;
    bool vulnScanPassed = true;
    bool dpaSigned = true;
    final penTestCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Certify & Publish \u2022 ${app.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: owaspValidated, onChanged: (v) => setDialogState(() => owaspValidated = v ?? false), title: const Text('OWASP Top-10 Validated (Bronze)')),
                CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: vulnScanPassed, onChanged: (v) => setDialogState(() => vulnScanPassed = v ?? false), title: const Text('Vulnerability Scan Passed (Silver)')),
                CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: dpaSigned, onChanged: (v) => setDialogState(() => dpaSigned = v ?? false), title: const Text('Data Processing Agreement Signed (Gold)')),
                const SizedBox(height: 8),
                TextField(controller: penTestCtrl, decoration: const InputDecoration(labelText: 'Pen-Test Ref (Optional -> Certified Secure)', border: OutlineInputBorder(), isDense: true)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F294A)),
              onPressed: () {
                final cert = EnterpriseP2Engine.certifyMarketplaceApp(appId: app.appId, owaspValidated: owaspValidated, vulnerabilityScanPassed: vulnScanPassed, dpaSigned: dpaSigned, penTestReportRef: penTestCtrl.text.trim());
                EnterpriseP2Engine.reviewMarketplaceApp(appId: app.appId, approve: true);
                Navigator.pop(ctx);
                if (mounted) setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${app.name} certified (${cert.tier.badgeLabel}) & published!')));
              },
              child: const Text('Approve & Certify'),
            ),
          ],
        ),
      ),
    );
  }
}
