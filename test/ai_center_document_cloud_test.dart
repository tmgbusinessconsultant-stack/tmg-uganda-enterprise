import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/presentation/tmg_ai_center_screen.dart';
import 'package:tmg_app/features/ai_center/services/document_approval_service.dart';
import 'package:tmg_app/features/ai_center/services/document_audit_service.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/ai_center/services/document_sharing_service.dart';
import 'package:tmg_app/features/ai_center/services/document_task_service.dart';
import 'package:tmg_app/features/ai_center/services/knowledge_base_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
void main() {
setUpAll(() async {
await Hive.close();
final dir = Directory.systemTemp.createTempSync('tmg_ai_center_modular_');
Hive.init(dir.path);
});
testWidgets('Modular TMG AI Center & Document Cloud: PermissionService, Versioning, ApprovalService, SharingService, TaskService, KnowledgeBase, RecycleBin & AuditService', (tester) async {
final store = TmgStore();
final biz = store.activeBusiness;
final repo = DocumentRepository.instance;
store.currentUserRole = 'WORKER';
store.loggedInUserName = 'Amina';
final workerUser = TmgUserContext.fromStore(store);
expect(workerUser.hasPermission(DocumentPermission.createDocuments), isFalse);
expect(workerUser.hasPermission(DocumentPermission.approveDocuments), isFalse);
final blockedCreate = repo.createDocument(
user: workerUser,
title: 'Unauthorized Contract',
category: 'Legal',
content: 'Blocked',
);
expect(blockedCreate.error, isNotNull);
await tester.pumpWidget(MaterialApp(home: Scaffold(body: TmgAiCenterScreen(store: store))));
await tester.pumpAndSettle();
expect(find.text('AI Generators'), findsNothing);
expect(find.text('Assigned Docs'), findsOneWidget);
store.currentUserRole = 'SUPERVISOR';
store.loggedInUserName = 'Grace Supervisor';
final supUser = TmgUserContext.fromStore(store);
expect(supUser.hasPermission(DocumentPermission.createDocuments), isTrue);
expect(supUser.hasPermission(DocumentPermission.approveDocuments), isFalse);
final created = repo.createDocument(
user: supUser,
title: 'Cold Chain Storage SOP',
category: 'Operations',
content: 'Step 1: Keep fridge at 4C.',
tags: ['SOP', 'Cold Chain'],
);
expect(created.error, isNull);
final doc = created.document!;
expect(doc.version, 'v1.0');
repo.saveNewVersion(
user: supUser,
documentId: doc.id,
updatedContent: 'Step 1: Keep fridge at 4C.\nStep 2: Log temperature twice daily.',
changeSummary: 'Added twice-daily temperature log',
);
expect(doc.version, 'v1.1');
expect(doc.versions.length, 2);
DocumentApprovalService.instance.submitForApproval(user: supUser, documentId: doc.id);
expect(doc.documentStatus, DocumentWorkflowStatus.inReview);
store.loginAsBoss(phoneOrName: biz.phone, pin: biz.bossPin);
final bossUser = TmgUserContext.fromStore(store);
expect(bossUser.hasPermission(DocumentPermission.approveDocuments), isTrue);
expect(DocumentApprovalService.instance.decideApproval(user: bossUser, documentId: doc.id, approve: true), isNull);
expect(doc.documentStatus, DocumentWorkflowStatus.approved);
expect(
DocumentSharingService.instance.shareDocument(
user: bossUser,
documentId: doc.id,
targetType: 'Branch',
targetLabel: 'Nansana Supermarket',
accessLevel: 'View',
),
isNull,
);
DocumentTaskService.instance.addComment(user: bossUser, documentId: doc.id, message: 'Approved for all branches.');
DocumentTaskService.instance.addTask(user: bossUser, documentId: doc.id, title: 'Train branch cashiers', assigneeLabel: 'Grace Supervisor');
expect(doc.comments.length, 1);
expect(doc.tasks.length, 1);
final kbHits = KnowledgeBaseService.instance.searchDocuments(bossUser, query: 'Cold Chain', approvedKnowledgeOnly: true);
expect(kbHits.any((d) => d.id == doc.id), isTrue);
repo.moveToRecycleBin(user: bossUser, documentId: doc.id);
expect(KnowledgeBaseService.instance.searchDocuments(bossUser, query: 'Cold Chain'), isEmpty);
repo.restoreFromRecycleBin(user: bossUser, documentId: doc.id);
expect(KnowledgeBaseService.instance.searchDocuments(bossUser, query: 'Cold Chain').any((d) => d.id == doc.id), isTrue);
final audits = DocumentAuditService.instance.eventsForUser(bossUser);
expect(audits.any((e) => e.action == 'Approved'), isTrue);
expect(audits.any((e) => e.action == 'Shared'), isTrue);
expect(audits.any((e) => e.action == 'RestoredFromTrash'), isTrue);
});
}