import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/offline/tmg_store.dart';

class DemoWorkspaceBanner extends StatelessWidget {
  final TmgStore store;

  const DemoWorkspaceBanner({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    if (!store.isDemoSession) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F3D3E), Color(0xFF132A4A)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        border: Border(bottom: BorderSide(color: TmgColors.positive, width: 1)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.timer_outlined,
                color: TmgColors.positive,
                size: 16,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'LIVE DEMO WORKSPACE \u2022 ${store.demoRemainingFormatted}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: TmgColors.onBrand,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.executiveGold,
                  foregroundColor: TmgColors.textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => store.exitDemoWorkspace(openRegister: true),
                icon: const Icon(Icons.rocket_launch, size: 14),
                label: const Text(
                  'Convert to My Real Business',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: TmgColors.onBrand,
                  side: const BorderSide(color: TmgColors.onBrand54),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => store.exitDemoWorkspace(openRegister: false),
                child: const Text(
                  'Exit Demo',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
