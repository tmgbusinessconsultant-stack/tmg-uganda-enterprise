import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_notification_center_card.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';
import 'package:tmg_app/services/crm/enterprise_crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';
import 'package:tmg_app/services/notifications/enterprise_notification_center_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p112_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseNotificationCenterEngine.resetForTesting();
    EnterpriseTaskApprovalEngine.resetForTesting();
    EnterpriseHrWorkforceEngine.resetForTesting();
    EnterpriseCrmPipelineEngine.resetForTesting();
    EnterpriseAssetLifecycleEngine.resetForTesting();
  });
  group(
    'Phase 11.2 (v3.82.0): Cross-Module Enterprise Notification Center',
    () {
      test('1. Aggregates live signals across Tasks, Leave, CRM Follow-Ups & Asset Maintenance/Warranty', () async {
        const bizId = 'biz_phase112_feed';
        final now = DateTime.now().toUtc();
        await EnterpriseTaskApprovalEngine.assignTask(
          businessId: bizId,
          title: 'Audit Cold-Chain Sensor',
          assigneeName: 'Staff A',
          dueAtUtc: now.subtract(const Duration(hours: 1)),
          assignedBy: 'Boss',
          actor: EnterpriseGovernanceActor.verified(
            userId: 'usr_boss',
            name: 'Boss',
            role: 'BOSS',
            businessId: bizId,
          ),
        );
        await EnterpriseHrWorkforceEngine.submitLeaveRequest(
          businessId: bizId,
          workerId: 'W-1',
          workerName: 'Fatima',
          leaveType: 'ANNUAL',
          daysRequested: 3,
        );
        await EnterpriseCrmPipelineEngine.createLead(
          businessId: bizId,
          leadName: 'Hamad',
          companyName: 'West Bay Clinic',
          dealValue: 18000,
          currencyCode: 'QAR',
          ownerName: 'Boss',
          nextFollowUpUtc: now.add(const Duration(hours: 4)),
        );
        await EnterpriseAssetLifecycleEngine.registerAsset(
          businessId: bizId,
          assetTag: 'GEN-01',
          name: 'Backup Power Generator',
          category: 'Facilities',
          purchaseCost: 22000,
          warrantyExpiryUtc: now.add(const Duration(days: 10)),
          nextMaintenanceUtc: now.subtract(const Duration(days: 1)),
          registeredBy: 'Boss',
          postCapitalizationToGl: false,
        );
        final feed = EnterpriseNotificationCenterEngine.feedForBusiness(
          bizId,
          nowOverride: now,
        );
        expect(
          feed.length,
          5,
        ); // Task + Leave + CRM + Asset Maint + Asset Warranty
        expect(
          EnterpriseNotificationCenterEngine.unreadCount(
            bizId,
            nowOverride: now,
          ),
          5,
        );
        EnterpriseNotificationCenterEngine.markAllRead(bizId, nowOverride: now);
        expect(
          EnterpriseNotificationCenterEngine.unreadCount(
            bizId,
            nowOverride: now,
          ),
          0,
        );
      });
      testWidgets(
        '2. EnterpriseNotificationCenterCard renders unread badge & Acknowledge All action',
        (tester) async {
          const bizId = 'biz_phase112_ui';
          await tester.runAsync(() async {
            await EnterpriseHrWorkforceEngine.submitLeaveRequest(
              businessId: bizId,
              workerId: 'W-2',
              workerName: 'David',
              leaveType: 'SICK',
              daysRequested: 1,
            );
          });
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: EnterpriseNotificationCenterCard(businessId: bizId),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.byKey(const Key('enterprise_notification_center_card')),
            findsOneWidget,
          );
          expect(find.text('1 Unread'), findsOneWidget);
          await tester.tap(
            find.byKey(const ValueKey('mark_all_notifications_read_btn')),
          );
          await tester.pump();
          expect(find.text('0 Unread'), findsOneWidget);
        },
      );
    },
  );
}
