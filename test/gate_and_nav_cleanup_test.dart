import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/market_gate_screen.dart';
import 'package:tmg_app/features/ecosystem/tmg_ecosystem_hub_screen.dart';

void main() {
  testWidgets(
    'Market Gate keeps One System Two Worlds + Uganda & Global cards and removes 4 crowded product buttons',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));

      await tester.pumpWidget(
        MaterialApp(
          home: TmgMarketGateScreen(
            onSelectMarket: (_) {},
            onOpenEcosystemSection: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('One System. Two Worlds.'), findsOneWidget);
      expect(find.text('TMG Business Suite'), findsWidgets);
      expect(find.text('TMG AI Hub'), findsNothing);
      expect(find.text('TMG Commerce'), findsNothing);
      expect(find.text('TMG Launch'), findsNothing);
      expect(find.text('TMG Advisory'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'Ecosystem Hub removes Digital Store (/shop) and displays clean 4-item navigation with Use Tools CTA',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));

      await tester.pumpWidget(
        MaterialApp(
          home: TmgEcosystemHubScreen(
            initialSection: 'tools',
            marketConfig: MarketConfig.globalConfig,
            onBackToGate: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Use Tools'), findsOneWidget);
      expect(find.text('My Workplace'), findsOneWidget);
      expect(find.text('Vault'), findsOneWidget);
      expect(find.text('Website Builder'), findsNothing);
      expect(find.textContaining('Digital Store'), findsNothing);
      expect(find.textContaining('/shop'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
    },
  );
}
