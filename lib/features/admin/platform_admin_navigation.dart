import 'package:flutter/material.dart';

enum PlatformAdminCategory {
  overview,
  tenants,
  billingAndRevenue,
  aiGovernance,
  supportAndServices,
  partners,
  devices,
  infrastructure,
  securityAndAudit,
  platformSettings,
}

class PlatformAdminNavItem {
  final PlatformAdminCategory category;
  final String label;
  final IconData icon;
  final int legacyAdminTab;

  const PlatformAdminNavItem({
    required this.category,
    required this.label,
    required this.icon,
    required this.legacyAdminTab,
  });
}

class PlatformAdminNavigation {
  static const List<PlatformAdminNavItem> items = <PlatformAdminNavItem>[
    PlatformAdminNavItem(
      category: PlatformAdminCategory.overview,
      label: 'Overview',
      icon: Icons.dashboard_customize_outlined,
      legacyAdminTab: 0,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.tenants,
      label: 'Tenants',
      icon: Icons.storefront_outlined,
      legacyAdminTab: 0,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.billingAndRevenue,
      label: 'Billing & Revenue',
      icon: Icons.payments_outlined,
      legacyAdminTab: 1,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.aiGovernance,
      label: 'AI Governance',
      icon: Icons.psychology_alt_outlined,
      legacyAdminTab: 1,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.supportAndServices,
      label: 'Support & Services',
      icon: Icons.support_agent_outlined,
      legacyAdminTab: 2,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.partners,
      label: 'Partners',
      icon: Icons.verified_user_outlined,
      legacyAdminTab: 6,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.devices,
      label: 'Devices',
      icon: Icons.memory_rounded,
      legacyAdminTab: 7,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.infrastructure,
      label: 'Infrastructure',
      icon: Icons.dns_outlined,
      legacyAdminTab: 3,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.securityAndAudit,
      label: 'Security & Audit',
      icon: Icons.shield_outlined,
      legacyAdminTab: 3,
    ),
    PlatformAdminNavItem(
      category: PlatformAdminCategory.platformSettings,
      label: 'Platform Settings',
      icon: Icons.tune_outlined,
      legacyAdminTab: 5,
    ),
  ];

  static PlatformAdminNavItem itemFor(PlatformAdminCategory category) {
    return items.firstWhere((e) => e.category == category);
  }
}
