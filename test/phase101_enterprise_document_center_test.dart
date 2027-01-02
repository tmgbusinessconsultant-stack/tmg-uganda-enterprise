import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/services/document_governance_service.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_document_center_card.dart';

void main() {
  late Directory tempDir;
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase101_test_');
    Hive.init(tempDir.path);
  });
  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (e) {
      // Ignore close error on Windows
    }
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (e) {
      // Ignore temp folder lock on Windows
    }
  });
  TmgUserContext bossCtx(String bizId) => TmgUserContext.verified(
    userId: '${bizId}_BOSS',
    userName: 'Director Amina',
    roleCode: 'BOSS',
    businessId: bizId,
  );
  group('Phase 10.1 (v3.71.0): Enterprise Document Center', () {
    test('1. Creates industry compliance documents from templates with v1.0 version snapshot', () async {
      const bizId = 'biz_phase101_tpl';
      expect(EnterpriseDocumentCenterService.complianceTemplates.length, 5);
      final tpl = EnterpriseDocumentCenterService.complianceTemplates.first;
      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: bossCtx(bizId),
        template: tpl,
      );
      expect(doc.version, 'v1.0');
      expect(doc.documentStatus, DocumentWorkflowStatus.inReview);
      expect(doc.versions.length, 1);
      expect(doc.title, contains('Food Safety'));
    });
    test('2. Approves & E-Signs document, commits v1.1 revision (resetting review), and restores v1.0', () async {
      const bizId = 'biz_phase101_rev';
      final user = bossCtx(bizId);
      final tpl =
          EnterpriseDocumentCenterService.complianceTemplates[1]; // Pharmacy
      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: user,
        template: tpl,
      );
      final signErr = await EnterpriseDocumentCenterService.approveAndSign(
        user: user,
        documentId: doc.id,
      );
      expect(signErr, isNull);
      expect(doc.documentStatus, DocumentWorkflowStatus.approved);
      final gov = DocumentGovernanceService.instance.recordFor(doc.id);
      expect(gov.signatureStatus, 'signed');
      expect(gov.signatures.first.signatureHash.length, greaterThan(16));
      // Commit v1.1 revision -> must reset approved status back to inReview
      final revised = await EnterpriseDocumentCenterService.commitRevision(
        user: user,
        documentId: doc.id,
        updatedPlainText: 'Updated cold-chain temperature log v1.1',
        changeSummary: 'Added backup generator check',
      );
      expect(revised!.version, 'v1.1');
      expect(revised.versions.length, 2);
      expect(revised.documentStatus, DocumentWorkflowStatus.inReview);
      // Restore v1.0 -> creates v1.2 with v1.0 content
      final restored = await EnterpriseDocumentCenterService.restoreVersion(
        user: user,
        documentId: doc.id,
        targetVersionLabel: 'v1.0',
      );
      expect(restored!.version, 'v1.2');
      expect(restored.versions.length, 3);
      expect(
        restored.contentPlainText,
        contains('PHARMACY CONTROLLED DRUG LICENSE'),
      );
    });
    testWidgets(
      '3. EnterpriseDocumentCenterCard renders templates, version controls & Approve + E-Sign',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseDocumentCenterCard(
                  businessId: 'biz_phase101_ui',
                  bossName: 'Boss Daniel',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('enterprise_document_center_card')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Enterprise Document Center'),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey('create_doc_tpl_tpl_restaurant_food_safety'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
