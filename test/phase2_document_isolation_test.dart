import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/document_approval_service.dart';
import 'package:tmg_app/features/ai_center/services/document_governance_service.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/ai_center/services/document_sharing_service.dart';
import 'package:tmg_app/features/ai_center/services/document_task_service.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/ai_center/services/global_template_library.dart';
import 'package:tmg_app/features/ai_center/services/knowledge_base_service.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';

TmgUserContext _makeUser({
  required String businessId,
  required String roleCode,
  String? branchId = 'ALL',
  String userName = 'Test Actor',
}) {
  final perms = switch (roleCode) {
    'BOSS' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.deleteDocuments,
        DocumentPermission.shareDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.approveDocuments,
        DocumentPermission.manageTemplates,
        DocumentPermission.manageVault,
        DocumentPermission.globalSearch,
      },
    'SUPERVISOR' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.globalSearch,
      },
    _ => {
        DocumentPermission.viewDocuments,
      },
  };
  return TmgUserContext(
    userId: '${businessId}_${roleCode.toLowerCase()}_1',
    userName: userName,
    roleCode: roleCode,
    businessId: businessId,
    branchId: branchId,
    permissions: perms,
  );
}
void main() {
  late Directory tempDir;
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase2_doc_isolation_');
    Hive.init(tempDir.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });
  setUp(() {
    DocumentRepository.instance.clearInMemoryCacheForTests();
  });
  test('eliminates biz_001 fallback leakage across tenants in KnowledgeBaseService and DocumentCenter', () async {
    final repo = DocumentRepository.instance;
    final legacyBiz001Owner = _makeUser(businessId: 'biz_001', roleCode: 'BOSS', userName: 'Legacy Owner');
    final alphaOwner = _makeUser(businessId: 'biz_alpha', roleCode: 'BOSS', userName: 'Alpha Owner');
    final betaOwner = _makeUser(businessId: 'biz_beta', roleCode: 'BOSS', userName: 'Beta Owner');
    // Seed legacy biz_001 document and Tenant Alpha document
    repo.seedTenantStarterKnowledgeBase(legacyBiz001Owner);
    final createdAlpha = repo.createDocument(
      user: alphaOwner,
      title: 'Alpha Confidential Pricing Policy',
      category: 'Finance',
      contentPlainText: 'Strict pricing rules for Tenant Alpha only.',
      autoApprove: true,
    );
    expect(createdAlpha.error, isNull);
    // Tenant Alpha must never see biz_001 documents
    final alphaHits = KnowledgeBaseService.instance.searchDocuments(alphaOwner);
    expect(alphaHits.map((d) => d.businessId).toSet(), equals({'biz_alpha'}));
    expect(alphaHits.any((d) => d.businessId == 'biz_001'), isFalse);
    // Tenant Beta must see neither biz_001 nor biz_alpha documents
    final betaHits = KnowledgeBaseService.instance.searchDocuments(betaOwner);
    expect(betaHits, isEmpty);
    expect(EnterpriseDocumentCenterService.documentsForBusiness('biz_beta'), isEmpty);
  });
  test('enforces branch scope and blocks cross-tenant mutations across document services', () async {
    final repo = DocumentRepository.instance;
    final alphaBr1Boss = _makeUser(businessId: 'biz_alpha', roleCode: 'BOSS', branchId: 'br_1');
    final alphaBr2Boss = _makeUser(businessId: 'biz_alpha', roleCode: 'BOSS', branchId: 'br_2');
    final alphaBr1Worker = _makeUser(businessId: 'biz_alpha', roleCode: 'WORKER', branchId: 'br_1');
    final alphaBr2Worker = _makeUser(businessId: 'biz_alpha', roleCode: 'WORKER', branchId: 'br_2');
    final betaBoss = _makeUser(businessId: 'biz_beta', roleCode: 'BOSS', branchId: 'ALL');
    final br1Sop = repo.createDocument(
      user: alphaBr1Boss,
      title: 'Branch 1 Cash Handling SOP',
      category: 'Operations',
      contentPlainText: 'Branch 1 cash rules.',
      autoApprove: true,
    ).document!;
    final br2Sop = repo.createDocument(
      user: alphaBr2Boss,
      title: 'Branch 2 Vault SOP',
      category: 'Operations',
      contentPlainText: 'Branch 2 vault rules.',
      autoApprove: true,
    ).document!;
    // Branch 1 worker sees Branch 1 SOP, not Branch 2 SOP
    final br1WorkerDocs = KnowledgeBaseService.instance.searchDocuments(alphaBr1Worker);
    expect(br1WorkerDocs.map((d) => d.id), contains(br1Sop.id));
    expect(br1WorkerDocs.map((d) => d.id), isNot(contains(br2Sop.id)));
    // Branch 2 worker sees Branch 2 SOP, not Branch 1 SOP
    final br2WorkerDocs = KnowledgeBaseService.instance.searchDocuments(alphaBr2Worker);
    expect(br2WorkerDocs.map((d) => d.id), contains(br2Sop.id));
    expect(br2WorkerDocs.map((d) => d.id), isNot(contains(br1Sop.id)));
    // Tenant Beta cannot edit, delete, share, approve, sign, or lock Tenant Alpha documents
    expect(
      repo.saveNewVersion(
        user: betaBoss,
        documentId: br1Sop.id,
        updatedPlainText: 'Tampered',
        changeSummary: 'Cross-tenant edit',
      ),
      equals('Document not found.'),
    );
    expect(
      repo.moveToRecycleBin(user: betaBoss, documentId: br1Sop.id),
      equals('Document not found.'),
    );
    expect(
      DocumentSharingService.instance.shareDocument(
        user: betaBoss,
        documentId: br1Sop.id,
        targetType: 'User',
        targetLabel: 'Attacker',
        accessLevel: 'Edit',
      ),
      equals('Document not found.'),
    );
    expect(
      DocumentApprovalService.instance.decideApproval(
        user: betaBoss,
        documentId: br1Sop.id,
        approve: false,
      ),
      equals('Document not found.'),
    );
    expect(
      DocumentGovernanceService.instance.attachImage(
        user: betaBoss,
        document: br1Sop,
        fileName: 'tamper.png',
        fileSizeBytes: 1024,
      ),
      equals('Cross-tenant document access denied.'),
    );
    expect(await repo.acquireEditLock(betaBoss, br1Sop.id), isFalse);
    // Commenting on another tenant's document is a no-op
    DocumentTaskService.instance.addComment(
      user: betaBoss,
      documentId: br1Sop.id,
      message: 'Injected cross-tenant comment',
    );
    expect(br1Sop.comments, isEmpty);
  });
  test('separates global templates from tenant-isolated shared templates and AI history boxes', () async {
    final alphaBoss = _makeUser(businessId: 'biz_alpha', roleCode: 'BOSS');
    final alphaWorker = _makeUser(businessId: 'biz_alpha', roleCode: 'WORKER');
    final betaBoss = _makeUser(businessId: 'biz_beta', roleCode: 'BOSS');
    // Global templates remain platform-curated
    expect(GlobalTemplateLibrary.allTenTemplates.length, equals(10));
    // Worker cannot create tenant shared templates
    final deniedTpl = await TenantSharedTemplateLibrary.instance.saveTenantTemplate(
      user: alphaWorker,
      title: 'Unauthorized Template',
      category: 'Operations',
      documentType: 'SOP',
      contentPlainText: 'Body',
    );
    expect(deniedTpl.error, isNotNull);
    // Alpha Boss saves a tenant shared template; Beta Boss cannot see it
    final savedTpl = await TenantSharedTemplateLibrary.instance.saveTenantTemplate(
      user: alphaBoss,
      title: 'Alpha Custom SOP Template',
      category: 'Operations',
      documentType: 'SOP',
      contentPlainText: 'Alpha proprietary template content.',
    );
    expect(savedTpl.error, isNull);
    expect(TenantSharedTemplateLibrary.instance.templatesForTenant(alphaBoss).length, equals(1));
    expect(TenantSharedTemplateLibrary.instance.templatesForTenant(betaBoss), isEmpty);
    // AI document history partitions cleanly by businessId
    AiDocumentHistoryService.setActiveBusinessId('biz_alpha');
    await AiDocumentHistoryService.save(
      toolSlug: 'sop_gen',
      toolTitle: 'Alpha AI SOP',
      output: 'Confidential Alpha AI output',
      prompt: 'Generate SOP',
      usedLiveGemini: false,
    );
    expect((await AiDocumentHistoryService.all()).length, equals(1));
    AiDocumentHistoryService.setActiveBusinessId('biz_beta');
    expect(await AiDocumentHistoryService.all(), isEmpty);
  });
}