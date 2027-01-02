import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/theme/app_theme.dart';
import 'package:tmg_app/core/theme/tmg_components.dart';

void main() {
  group(
    'TMG-EP04 Phase 3: Global Enterprise Design System (TMG-022 to TMG-030)',
    () {
      testWidgets(
        'TmgAdaptiveShell switches NavigationBar (<600dp) to NavigationRail + Detail Panel (>=1200dp)',
        (tester) async {
          int selected = 0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          tester.view.devicePixelRatio = 1.0;

          Widget buildShell() {
            return MaterialApp(
              theme: TmgTheme.light(),
              home: TmgAdaptiveShell(
                appBar: AppBar(title: const Text('Test Workspace')),
                destinations: const [
                  TmgNavDestination(
                    label: 'Overview',
                    icon: Icons.dashboard_outlined,
                    selectedIcon: Icons.dashboard,
                  ),
                  TmgNavDestination(
                    label: 'Procurement',
                    icon: Icons.shopping_bag_outlined,
                    selectedIcon: Icons.shopping_bag,
                    badgeCount: 3,
                  ),
                ],
                selectedIndex: selected,
                onDestinationSelected: (i) => selected = i,
                body: const Center(child: Text('Main Content')),
                detailPanel: const Center(child: Text('Contextual Inspector')),
              ),
            );
          }

          // Mobile (<600dp)
          tester.view.physicalSize = const Size(390, 900);
          await tester.pumpWidget(buildShell());
          expect(find.byType(NavigationBar), findsOneWidget);
          expect(find.byType(NavigationRail), findsNothing);
          expect(find.text('Contextual Inspector'), findsNothing);

          // Desktop (>=1200dp)
          tester.view.physicalSize = const Size(1366, 900);
          await tester.pumpWidget(buildShell());
          expect(find.byType(NavigationRail), findsOneWidget);
          expect(find.byType(NavigationBar), findsNothing);
          expect(find.text('Contextual Inspector'), findsOneWidget);
        },
      );

      testWidgets(
        'Shared enterprise components render status badges, search toolbar, record card & error retry',
        (tester) async {
          String query = '';
          bool retried = false;

          await tester.pumpWidget(
            MaterialApp(
              theme: TmgTheme.light(),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const TmgEnterprisePageHeader(
                        title: 'Operations Center',
                        subtitle: 'Multi-branch live workflow',
                      ),
                      const SizedBox(height: 12),
                      TmgSearchFilterToolbar(
                        searchHint: 'Search records...',
                        searchQuery: query,
                        onSearchChanged: (v) => query = v,
                      ),
                      const SizedBox(height: 12),
                      const TmgRecordCard(
                        title: 'PO-2026-001',
                        subtitle: 'Verified Supplier Ltd',
                        badge: TmgStatusBadge(
                          label: 'Approved',
                          tone: TmgBadgeTone.positive,
                        ),
                        isSelected: true,
                      ),
                      const SizedBox(height: 12),
                      TmgErrorState(
                        message: 'Sync failed',
                        onRetry: () => retried = true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          expect(find.text('Operations Center'), findsOneWidget);
          expect(find.text('APPROVED'), findsOneWidget);

          await tester.enterText(find.byType(TextFormField), 'Generator');
          expect(query, 'Generator');

          await tester.tap(find.text('Retry'));
          expect(retried, isTrue);
        },
      );
    },
  );
}
