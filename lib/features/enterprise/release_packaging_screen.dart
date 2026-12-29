// F7 family: docs/families/F7.md
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/governance/release_packaging_service.dart';
import '../../services/offline/tmg_store.dart';

class ReleasePackagingScreen extends StatefulWidget {
  final TmgStore store;

  const ReleasePackagingScreen({super.key, required this.store});

  @override
  State<ReleasePackagingScreen> createState() => _ReleasePackagingScreenState();
}

class _ReleasePackagingScreenState extends State<ReleasePackagingScreen> {
  String? _banner;

  @override
  Widget build(BuildContext context) {
    final activeRole = widget.store.currentUserRole;
    if (activeRole != null && activeRole != 'ADMIN') {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text('Restricted Platform Module'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Access Denied: Multi-Platform Release & Packaging is restricted to Platform Owner (TMG_ADMIN) accounts.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: TmgColors.statusRed,
              ),
            ),
          ),
        ),
      );
    }
    final channel = ReleasePackagingService.activeChannel;
    final crumbs = ReleasePackagingService.recentBreadcrumbs;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Multi-Platform Release & Packaging',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_banner != null) ...[
            Card(
              color: TmgColors.activeSurface,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.check_circle, color: TmgColors.statusGreen),
                title: Text(
                  _banner!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Card(
            color: TmgColors.primaryNavy,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TMG ENTERPRISE RELEASE MANIFEST',
                    style: TextStyle(
                      color: TmgColors.executiveGold,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Version: v${ReleasePackagingService.semanticVersion}+${ReleasePackagingService.buildNumber} • Channel: ${channel.label}',
                    style: const TextStyle(
                      color: TmgColors.onBrand,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Crash Guard Active • Captured Diagnostics: ${crumbs.length}',
                    style: const TextStyle(
                      color: TmgColors.onBrandMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'RELEASE CHANNEL GOVERNANCE',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: ReleaseChannel.values
                .map(
                  (c) => ChoiceChip(
                    label: Text(c.label, style: const TextStyle(fontSize: 11)),
                    selected: channel == c,
                    onSelected: (_) async {
                      await ReleasePackagingService.switchChannel(
                        store: widget.store,
                        channel: c,
                      );
                      if (!mounted) return;
                      setState(() {
                        _banner =
                            'Active release channel switched to ${c.label}.';
                      });
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'PLATFORM DISTRIBUTION ARTIFACTS (WEB, ANDROID, WINDOWS)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...ReleasePackagingService.enterpriseArtifacts.map(
            (a) => Card(
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.install_desktop),
                title: Text(
                  '${a.platform} (${a.format})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  'Artifact: ${a.outputPath}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: const Chip(
                  label: Text('READY', style: TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
