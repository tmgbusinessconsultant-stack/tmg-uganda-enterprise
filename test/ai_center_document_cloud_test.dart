import 'dart:convert';
import 'dart:io';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/presentation/tmg_ai_center_screen.dart';
import 'package:tmg_app/features/ai_center/services/document_approval_service.dart';
import 'package:tmg_app/features/ai_center/services/document_audit_service.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/ai_center/services/document_sharing_service.dart';
import 'package:tmg_app/features/ai_center/services/document_task_service.dart';
import 'package:tmg_app/features/ai_center/services/global_template_library.dart';
import 'package:tmg_app/features/ai_center/services/knowledge_base_service.dart';
import 'package:tmg_app/features/ai_center/services/quill_pdf_export_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('tmg_ai_center_p0_p1_');
    Hive.init(dir.path);
    await DocumentRepository.instance.ensureHydrated();
  });

  testWidgets(
    'TMG Global Document Platform P0 + P1: Zero-Loss Migration, Quill Delta, Autosave Draft Recovery, Document Locking, 10 Global Templates, Direct Delta->PDF & RBAC',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final repo = DocumentRepository.instance;

      final legacyMigrated = EnterpriseDocument.fromJson({
        'id': 'legacy_doc_01',
        'title': 'Legacy Plain Text Policy',
        'category': 'HR',
        'content': 'Rule 1: Always verify shift totals.',
        'ownerId': 'boss_1',
        'businessId': biz.id,
        'createdBy': 'Admin',
        'createdAt': '2026-01-10T08:00:00Z',
        'updatedAt': '2026-01-10T08:00:00Z',
      });
      expect(
        legacyMigrated.contentPlainText,
        'Rule 1: Always verify shift totals.',
      );
      expect(
        legacyMigrated.contentDeltaJson,
        contains('Rule 1: Always verify shift totals.'),
      );
      expect(legacyMigrated.createdAtUtc.isUtc, isTrue);

      store.currentUserRole = 'WORKER';
      store.loggedInUserName = 'Amina';
      final workerUser = TmgUserContext.fromStore(store);
      expect(
        workerUser.hasPermission(DocumentPermission.createDocuments),
        isFalse,
      );

      final blockedCreate = repo.createDocument(
        user: workerUser,
        title: 'Unauthorized Contract',
        category: 'Legal',
        contentPlainText: 'Blocked',
      );
      expect(blockedCreate.error, isNotNull);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Scaffold(body: TmgAiCenterScreen(store: store)),
        ),
      );
      await tester.pump();
      expect(find.text('AI Generators'), findsNothing);
      expect(find.text('Assigned Docs'), findsOneWidget);

      await tester.runAsync(() async {
        store.loginAsBossWithTrustedAuth(
          businessId: biz.id,
          authMethod: 'TRUSTED_TEST',
        );
        await store.updateCompanyCurrency('QAR');
        final bossUser = TmgUserContext.fromStore(store);
        final locale = GlobalTemplateLibrary.resolveLocaleFromStore(store);
        expect(locale.currencyCode, 'QAR');
        expect(GlobalTemplateLibrary.allTenTemplates.length, 10);

        final invoiceTpl = GlobalTemplateLibrary.allTenTemplates.firstWhere(
          (t) => t.id == 'tpl_invoice_03',
        );
        final invoiceDelta = invoiceTpl.buildDeltaJson(store, locale);
        final invoicePlain = invoiceTpl.buildContent(store, locale);
        expect(invoicePlain, contains('Billing Currency: QAR'));
        expect(jsonDecode(invoiceDelta), isA<List<dynamic>>());

        final created = repo.createDocument(
          user: bossUser,
          title: 'Commercial Invoice #1001',
          category: invoiceTpl.category,
          contentDeltaJson: invoiceDelta,
          contentPlainText: invoicePlain,
          templateId: invoiceTpl.id,
          documentType: invoiceTpl.documentType,
          localeSettings: locale,
          tags: invoiceTpl.tags,
        );
        expect(created.error, isNull);
        final doc = created.document!;

        await repo.saveRecoveryDraft(
          businessId: bossUser.businessId,
          documentId: doc.id,
          deltaJson: DocumentMigrationEngine.plainTextToDeltaJson(
            'Recovered unsaved invoice line',
          ),
          plainText: 'Recovered unsaved invoice line',
        );
        final recovered = await repo.getRecoveryDraft(
          businessId: bossUser.businessId,
          documentId: doc.id,
        );
        expect(recovered, isNotNull);
        expect(recovered!['plainText'], 'Recovered unsaved invoice line');
        await repo.clearRecoveryDraft(
          businessId: bossUser.businessId,
          documentId: doc.id,
        );
        expect(
          await repo.getRecoveryDraft(
            businessId: bossUser.businessId,
            documentId: doc.id,
          ),
          isNull,
        );

        store.currentUserRole = 'SUPERVISOR';
        store.loggedInUserName = 'Grace Supervisor';
        final supUser = TmgUserContext(
          userId: 'sup_grace_02',
          userName: 'Grace Supervisor',
          roleCode: 'SUPERVISOR',
          businessId: biz.id,
          permissions: {
            DocumentPermission.viewDocuments,
            DocumentPermission.editDocuments,
          },
        );

        expect(await repo.acquireEditLock(bossUser, doc.id), isTrue);
        expect(await repo.acquireEditLock(supUser, doc.id), isFalse);
        await repo.releaseEditLock(bossUser, doc.id);
        expect(await repo.acquireEditLock(supUser, doc.id), isTrue);
        await repo.releaseEditLock(supUser, doc.id);

        final pdfBytes = await QuillPdfExportService.buildPdfFromDelta(
          document: doc,
          deltaJson: doc.contentDeltaJson,
          organizationName: biz.bossName,
        );
        expect(pdfBytes.length, greaterThan(500));
        expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');

        expect(
          DocumentApprovalService.instance.decideApproval(
            user: bossUser,
            documentId: doc.id,
            approve: true,
          ),
          isNull,
        );
        expect(
          DocumentSharingService.instance.shareDocument(
            user: bossUser,
            documentId: doc.id,
            targetType: 'Branch',
            targetLabel: 'Main Branch',
            accessLevel: 'View',
          ),
          isNull,
        );
        DocumentTaskService.instance.addComment(
          user: bossUser,
          documentId: doc.id,
          message: 'Verified QAR invoice.',
        );
        DocumentTaskService.instance.addTask(
          user: bossUser,
          documentId: doc.id,
          title: 'Send to client',
          assigneeLabel: 'Grace Supervisor',
        );

        final kbHits = KnowledgeBaseService.instance.searchDocuments(
          bossUser,
          query: 'Commercial Invoice',
          approvedKnowledgeOnly: true,
        );
        expect(kbHits.any((d) => d.id == doc.id), isTrue);

        repo.moveToRecycleBin(user: bossUser, documentId: doc.id);
        expect(
          KnowledgeBaseService.instance.searchDocuments(
            bossUser,
            query: 'Commercial Invoice',
          ),
          isEmpty,
        );
        repo.restoreFromRecycleBin(user: bossUser, documentId: doc.id);
        expect(
          KnowledgeBaseService.instance
              .searchDocuments(bossUser, query: 'Commercial Invoice')
              .any((d) => d.id == doc.id),
          isTrue,
        );

        final audits = DocumentAuditService.instance.eventsForUser(bossUser);
        expect(audits.any((e) => e.action == 'Approved'), isTrue);
        expect(audits.any((e) => e.action == 'RestoredFromTrash'), isTrue);
      });
    },
  );
}
