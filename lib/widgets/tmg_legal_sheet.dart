import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_release_config.dart';

/// Standard legal hub: one source for Privacy, Terms, Refund, Support.
class TmgLegal {
  static const List<(String, String, String)> sections = [
    (
      'Privacy Policy',
      'Privacy Policy - Your Data Belongs 100% to You',
      '1. Data Ownership: Every product, receipt, customer record, financial ledger, and document you create belongs exclusively to your business or personal account.\n\n2. Offline-First & Encrypted Cloud Sync: Records are stored locally for instant offline speed and synced over TLS encryption to isolated tenant collections.\n\n3. Zero Data Selling: TMG never sells, rents, or shares your business or personal data with third-party advertisers.\n\n4. Export & Deletion Rights: Export your full data to CSV/Excel/PDF anytime or request full account deletion via ${TmgBrand.supportEmail}.',
    ),
    (
      'Terms',
      'Terms of Service - Platform Usage Agreement',
      '1. Authorized Workspaces: Register accurate account details and safeguard staff PINs and device sessions.\n\n2. Multi-Role Accountability: Owners control branch permissions, approvals, and device revocation. Staff actions are logged in the audit trail.\n\n3. Tax & Regulatory Compliance: TMG provides configurable VAT/tax calculators and exports; each organization remains responsible for local statutory returns.\n\n4. Service Uptime: Core features operate offline and sync automatically once reconnected.',
    ),
    (
      'Refund Policy',
      'Refund & Cancellation Policy',
      '1. 30-Day Free Trial: Every new Business workspace starts with a 30-day free trial before any charge applies.\n\n2. Cancel Anytime: Downgrade or cancel at any time with zero penalties. You retain read/export access to historical records.\n\n3. 14-Day Refund Guarantee: Billed in error or unsatisfied within 14 days of a new paid upgrade? Contact ${TmgBrand.supportEmail} with your receipt ID for a full refund to your original payment method.',
    ),
    (
      'Support',
      'Contact Us - Global Support Desk',
      'Official Email: ${TmgBrand.supportEmail}\nWebsite: ${TmgBrand.websiteUrl}\nRegional Coverage: Middle East (Doha / GCC), East Africa (Kampala / EAC) & Global Remote\nSupport Hours: Monday - Saturday, 08:00 - 20:00 (GMT+3)',
    ),
  ];

  static void show(BuildContext context, String section) {
    final match = sections.firstWhere(
      (e) => e.$1 == section,
      orElse: () => sections.last,
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          match.$2,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Text(match.$3, style: const TextStyle(height: 1.45)),
        actions: [
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(TmgBrand.websiteUrl),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text(TmgBrand.domain),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// Standard footer links row, place anywhere: footer, Settings, paywall.
class TmgLegalLinks extends StatelessWidget {
  const TmgLegalLinks({super.key});
  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      children: [
        for (final s in TmgLegal.sections)
          TextButton(
            onPressed: () => TmgLegal.show(context, s.$1),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            child: Text(s.$1, style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}
