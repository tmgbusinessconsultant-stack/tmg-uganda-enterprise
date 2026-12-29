import 'country_phone_field.dart';

import 'package:flutter/material.dart';

import '../core/config/market_config.dart';
import '../core/theme/app_theme.dart';
import '../models/service_request_model.dart';
import '../services/offline/tmg_store.dart';

class OutcomeCardSpec {
  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final String recommendedToolName;
  final String servicePackageTitle;
  final double baseUsdQuote;

  const OutcomeCardSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.recommendedToolName,
    required this.servicePackageTitle,
    required this.baseUsdQuote,
  });
}

const List<OutcomeCardSpec> kSixOutcomeCards = [
  OutcomeCardSpec(
    id: 'register_business',
    title: 'Register Business',
    subtitle: 'Company incorporation, tax ID setup, licensing & compliance readiness.',
    badge: 'LEGAL LAUNCH',
    icon: Icons.account_balance,
    recommendedToolName: 'Company Policy & Compliance Generator',
    servicePackageTitle: 'Full Company Registration & Tax Setup',
    baseUsdQuote: 150,
  ),
  OutcomeCardSpec(
    id: 'business_plan',
    title: 'Business Plan',
    subtitle: 'Bank-ready executive summary, SWOT, market sizing & 3-year projections.',
    badge: 'FUNDING READY',
    icon: Icons.description,
    recommendedToolName: 'AI Business Plan Generator',
    servicePackageTitle: 'Custom Bank & Investor Business Plan',
    baseUsdQuote: 120,
  ),
  OutcomeCardSpec(
    id: 'branding',
    title: 'Branding',
    subtitle: 'Visual identity, brand guidelines, company profile & pitch deck assets.',
    badge: 'BRAND IDENTITY',
    icon: Icons.palette,
    recommendedToolName: 'Client Proposal & Brand Pack',
    servicePackageTitle: 'Complete Brand Identity & Profile Design',
    baseUsdQuote: 95,
  ),
  OutcomeCardSpec(
    id: 'website',
    title: 'Website',
    subtitle:
        'High-converting company website, domain setup & online storefront.',
    badge: 'WEB PRESENCE',
    icon: Icons.language,
    recommendedToolName: 'Instant Website Builder',
    servicePackageTitle: 'Done-For-You Corporate Website Build',
    baseUsdQuote: 220,
  ),
  OutcomeCardSpec(
    id: 'marketing',
    title: 'Marketing',
    subtitle: '90-day customer acquisition roadmap, social campaigns & sales scripts.',
    badge: 'GROWTH ENGINE',
    icon: Icons.campaign,
    recommendedToolName: '90-Day Execution & Growth Planner',
    servicePackageTitle: 'Managed 90-Day Launch Marketing Campaign',
    baseUsdQuote: 140,
  ),
  OutcomeCardSpec(
    id: 'finance',
    title: 'Finance',
    subtitle: 'POS cashflow tracking, invoicing, debt recovery & Power BI profit analytics.',
    badge: 'PROFIT CONTROL',
    icon: Icons.analytics,
    recommendedToolName: 'POS, Invoicing & Power BI Suite',
    servicePackageTitle: 'Accounting, Tax & Financial Systems Setup',
    baseUsdQuote: 130,
  ),
];

void showOutcomeActionSheet({
  required BuildContext context,
  required OutcomeCardSpec outcome,
  required TmgStore store,
  required MarketConfig marketConfig,
  required VoidCallback onUseTool,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: TmgColors.primaryNavy.withValues(alpha: 0.1),
                child: Icon(outcome.icon, color: TmgColors.primaryNavy),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outcome.badge,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: TmgColors.statusGreen,
                      ),
                    ),
                    Text(
                      outcome.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            outcome.subtitle,
            style: const TextStyle(
              fontSize: 13,
              color: TmgColors.textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TmgColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DIY Tool Option: ${outcome.recommendedToolName} (Included)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Done-For-You Service: ${outcome.servicePackageTitle}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: TmgColors.primaryNavy,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.executiveGreen,
                foregroundColor: TmgColors.onBrand,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                showServiceRequestDialog(
                  context: context,
                  store: store,
                  marketConfig: marketConfig,
                  initialOutcome: outcome,
                );
              },
              icon: const Icon(Icons.handshake, size: 20),
              label: const Text(
                'Request Professional Service',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void showServiceRequestDialog({
  required BuildContext context,
  required TmgStore store,
  required MarketConfig marketConfig,
  OutcomeCardSpec? initialOutcome,
}) {
  OutcomeCardSpec selected = initialOutcome ?? kSixOutcomeCards.first;
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  String fullPhone = '';
  final detailsCtrl = TextEditingController();
  ServiceRequestModel? submitted;

  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final estAmount = selected.baseUsdQuote;

        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),
          title: Text(
            submitted == null
                ? 'Request Professional Service'
                : 'Service Request Submitted',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: submitted != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: TmgColors.statusGreen,
                          size: 42,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Reference: ${submitted!.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Service: ${submitted!.serviceTitle}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Status: ${submitted!.status.label}',
                          style: const TextStyle(
                            color: TmgColors.statusGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'A TMG consultant will review your brief and update your quote & deliverables right inside the app.',
                          style: TextStyle(
                            fontSize: 12,
                            color: TmgColors.textSecondary,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField(
                          isExpanded: true,
                          initialValue: selected,
                          decoration: const InputDecoration(
                            labelText: '1. Choose Service Outcome',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          selectedItemBuilder: (ctx) => kSixOutcomeCards
                              .map(
                                (o) => Text(
                                  '${o.title} - ${o.servicePackageTitle}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )
                              .toList(),
                          items: kSixOutcomeCards
                              .map(
                                (o) => DropdownMenuItem(
                                  value: o,
                                  child: Text(
                                    '${o.title} - ${o.servicePackageTitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setD(() => selected = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: '2. Your Full Name / Company *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: '3. Work Email (Optional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        CountryPhoneField(
                          controller: phoneCtrl,
                          marketConfig: marketConfig,
                          initialDialCode: marketConfig.isGlobal
                              ? '+974'
                              : '+256',
                          labelText: '4. Phone / WhatsApp (Local Number) *',
                          onChanged: (val) => fullPhone = val,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: detailsCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText:
                                '5. Business Goals & Deliverables Needed *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(submitted == null ? 'Cancel' : 'Done'),
            ),
            if (submitted == null)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.executiveGreen,
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () {
                  final phoneToUse = fullPhone.trim().isNotEmpty
                      ? fullPhone.trim()
                      : phoneCtrl.text.trim();
                  if (nameCtrl.text.trim().isEmpty || phoneToUse.isEmpty) {
                    return;
                  }
                  final rawDetails = detailsCtrl.text.trim().isEmpty
                      ? selected.subtitle
                      : detailsCtrl.text.trim();
                  final emailText = emailCtrl.text.trim();
                  final enrichedDetails = emailText.isEmpty
                      ? rawDetails
                      : '$rawDetails (Email: $emailText)';
                  final created = store.submitServiceRequest(
                    serviceCategory: selected.title,
                    serviceTitle: selected.servicePackageTitle,
                    clientName: nameCtrl.text.trim(),
                    clientPhone: phoneToUse,
                    businessDetails: enrichedDetails,
                    currencyCode: marketConfig.currencyCode,
                    estimatedQuote: estAmount,
                  );
                  setD(() => submitted = created);
                },
                child: const Text('Submit Request'),
              ),
          ],
        );
      },
    ),
  );
}

void showHelpMeDecideWizard({
  required BuildContext context,
  required TmgStore store,
  required MarketConfig marketConfig,
  required VoidCallback onOpenTools,
}) {
  int step = 0;
  OutcomeCardSpec chosenOutcome = kSixOutcomeCards.first;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Row(
            children: [
              Icon(Icons.explore, color: TmgColors.primaryNavy),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Help Me Decide',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (step == 0) ...[
                  const Text(
                    'Step 1 of 2: What is your #1 priority right now?',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: kSixOutcomeCards.map((o) {
                      final isSel = o.id == chosenOutcome.id;
                      return ChoiceChip(
                        label: Text(o.title),
                        selected: isSel,
                        onSelected: (_) => setD(() => chosenOutcome = o),
                      );
                    }).toList(),
                  ),
                ] else ...[
                  const Text(
                    'Step 2 of 2: Recommended TMG Consulting Package',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    color: TmgColors.activeSurface,
                    child: ListTile(
                      leading: const Icon(
                        Icons.handshake,
                        color: TmgColors.executiveGreen,
                      ),
                      title: Text(
                        chosenOutcome.servicePackageTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        chosenOutcome.subtitle,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (step > 0)
              TextButton(
                onPressed: () => setD(() => step = 0),
                child: const Text('Back'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.executiveGreen,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () {
                if (step == 0) {
                  setD(() => step = 1);
                } else {
                  Navigator.pop(ctx);
                  showServiceRequestDialog(
                    context: context,
                    store: store,
                    marketConfig: marketConfig,
                    initialOutcome: chosenOutcome,
                  );
                }
              },
              child: Text(step == 0 ? 'Next' : 'Request Service'),
            ),
          ],
        );
      },
    ),
  );
}
