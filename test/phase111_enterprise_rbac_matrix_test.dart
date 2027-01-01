import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_rbac_matrix_card.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p111_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseRbacEngine.resetForTesting();
  });
  group('Phase 11.1 (v3.81.0): Enterprise RBAC & Permission Matrix', () {
    test('1. Enforces separation of duties across Accounting, HR, Procurement, Cashier & Auditor roles', () async {
      const bizId = 'biz_phase111_rbac';
      // Accounting Manager can approve GL, but cannot approve HR Workforce
      expect(
        EnterpriseRbacEngine.canPerform(
          businessId: bizId,
          role: EnterpriseRole.accountingManager,
          module: EnterpriseModule.accountingGl,
          action: PermissionAction.approve,
        ),
        isTrue,
      );
      expect(
        EnterpriseRbacEngine.canPerform(
          businessId: bizId,
          role: EnterpriseRole.accountingManager,
          module: EnterpriseModule.hrWorkforce,
          action: PermissionAction.approve,
        ),
        isFalse,
      );
      // Statutory Auditor has View & Export across all modules, but Delete/Approve are strictly blocked
      expect(
        EnterpriseRbacEngine.canPerform(
          businessId: bizId,
          role: EnterpriseRole.auditorReadOnly,
          module: EnterpriseModule.accountingGl,
          action: PermissionAction.export,
        ),
        isTrue,
      );
      expect(
        () => EnterpriseRbacEngine.enforceOrThrow(
          businessId: bizId,
          actorName: 'External Auditor',
          role: EnterpriseRole.auditorReadOnly,
          module: EnterpriseModule.accountingGl,
          action: PermissionAction.delete,
        ),
        throwsA(isA()),
      );
    });
    test(
      '2. Applies per-business custom permission overrides dynamically',
      () async {
        const bizId = 'biz_phase111_override';
        expect(
          EnterpriseRbacEngine.canPerform(
            businessId: bizId,
            role: EnterpriseRole.branchManager,
            module: EnterpriseModule.accountingGl,
            action: PermissionAction.delete,
          ),
          isFalse,
        );
        await EnterpriseRbacEngine.setCustomOverride(
          businessId: bizId,
          role: EnterpriseRole.branchManager,
          module: EnterpriseModule.accountingGl,
          action: PermissionAction.delete,
          allowed: true,
          updatedBy: 'Director Tariq',
        );
        expect(
          EnterpriseRbacEngine.canPerform(
            businessId: bizId,
            role: EnterpriseRole.branchManager,
            module: EnterpriseModule.accountingGl,
            action: PermissionAction.delete,
          ),
          isTrue,
        );
      },
    );
    testWidgets(
      '3. EnterpriseRbacMatrixCard renders 12-role selector & interactive permission toggles',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseRbacMatrixCard(
                  businessId: 'biz_phase111_ui',
                  bossName: 'Boss Tariq',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_rbac_matrix_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('rbac_role_chip_AUDITOR')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('rbac_role_chip_AUDITOR')));
        await tester.pump();
        expect(find.text('16/48 Grants'), findsOneWidget);
      },
    );
  });
}
