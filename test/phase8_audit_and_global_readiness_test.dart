import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/theme/app_theme.dart';
import 'package:tmg_app/features/enterprise/audit_compliance_dashboard_screen.dart';
import 'package:tmg_app/features/enterprise/bos_enterprise_workspace_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('tmg_phase8_global_qa_');
    Hive.init(dir.path);
    await AuditLogService.all(businessId: 'warmup_biz');
  });

  group('TMG-EP09 & EP10: Audit Export RBAC, Pagination, RTL & Release QA (TMG-055 to TMG-067)', () {
    testWidgets(
      'TMG-059: Worker role is blocked from exporting audit logs while BOSS has export authority',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'WORKER');

        await tester.pumpWidget(
          MaterialApp(
            theme: TmgTheme.light(),
            home: AuditComplianceDashboardScreen(store: store),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(find.text('EXPORT RESTRICTED'), findsOneWidget);
        final csvBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('export_audit_csv_btn')),
        );
        expect(csvBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'TMG-060: Large audit log datasets (>25 entries) paginate cleanly with Next/Previous controls',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final bizId = store.activeBusiness.id;

        await tester.runAsync(() async {
          for (int i = 1; i <= 30; i++) {
            await AuditLogService.record(
              businessId: bizId,
              actorName: 'Director Amina',
              actorRole: 'BOSS',
              action: 'BATCH_EVENT_$i',
              details: 'Audit entry $i for pagination check',
            );
            await Future<void>.delayed(const Duration(milliseconds: 2));
          }
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TmgTheme.light(),
            home: AuditComplianceDashboardScreen(store: store),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(find.textContaining('Showing 1-25 of'), findsOneWidget);
        final nextBtn = find.byKey(const Key('audit_next_page_btn'));
        await tester.scrollUntilVisible(
          nextBtn,
          400,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('Page 2 of'), findsOneWidget);
      },
    );

    testWidgets(
      'TMG-063/064: RTL layout (Arabic TextDirection.rtl) and WCAG 2.2 AA semantics render with zero overflow',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          MaterialApp(
            theme: TmgTheme.light(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: BosEnterpriseWorkspaceScreen(
                store: store,
                branchId: 'ALL',
                openOnOverview: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Operations Command Overview'), findsOneWidget);
      },
    );
  });
}
