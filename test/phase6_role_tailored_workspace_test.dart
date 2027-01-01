import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/enterprise/role_tailored_workspace_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase6_role_ws_');
    Hive.init(dir.path);
  });

  group('TMG-EP07 Phase 6: Role-Tailored Workspaces (TMG-043 to TMG-047)', () {
    testWidgets(
      'TMG-044/045/046: Derives currency from store context instead of hardcoded QAR and renders contextual KPIs',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final biz = store.activeBusiness;

        await tester.pumpWidget(
          MaterialApp(
            home: RoleTailoredWorkspaceScreen(
              businessId: biz.id,
              actorName: 'Director Amina',
              roleCode: 'FINANCE',
              store: store,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('role_tailored_workspace_screen')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Currency: ${store.currencyCode}'),
          findsOneWidget,
        );
        expect(find.text('TENANT GOVERNANCE HEALTH'), findsOneWidget);
        expect(find.text('REPORTING CURRENCY'), findsOneWidget);
      },
    );

    testWidgets(
      'TMG-047: Denies cross-tenant mismatch when actor businessId does not match workspace businessId',
      (tester) async {
        final otherTenantActor = TmgUserContext(
          userId: 'u_other',
          userName: 'Other Boss',
          roleCode: 'BOSS',
          businessId: 'biz_other_999',
          permissions: TmgUserContext.permissionsForRole('BOSS'),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: RoleTailoredWorkspaceScreen(
              businessId: 'biz_target_111',
              actorName: 'Other Boss',
              roleCode: 'BOSS',
              currentUser: otherTenantActor,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Access Denied'), findsOneWidget);
      },
    );
  });
}
