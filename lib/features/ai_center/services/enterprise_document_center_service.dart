import '../../platform_v2/domain/platform_v2_models.dart';
import '../../../core/capabilities/trusted_execution_policy.dart';
import '../../../core/capabilities/trusted_execution_resolver.dart';
import '../../../services/firebase/firebase_auth_guard.dart';
import '../domain/document_permissions.dart';
import '../domain/enterprise_document.dart';
import 'document_approval_service.dart';
import 'document_audit_service.dart';
import 'document_governance_service.dart';
import 'document_repository.dart';

class IndustryDocumentTemplate {
  final String id;
  final String sector;
  final String title;
  final String category;
  final String documentType;
  final List<String> tags;
  final String bodyTemplate;

  const IndustryDocumentTemplate({
    required this.id,
    required this.sector,
    required this.title,
    required this.category,
    required this.documentType,
    required this.tags,
    required this.bodyTemplate,
  });
}

class EnterpriseDocumentSummary {
  final int totalDocuments;
  final int draftCount;
  final int inReviewCount;
  final int approvedCount;
  final int signedCount;
  final int totalVersions;

  const EnterpriseDocumentSummary({
    required this.totalDocuments,
    required this.draftCount,
    required this.inReviewCount,
    required this.approvedCount,
    required this.signedCount,
    required this.totalVersions,
  });
}

/// Phase 10.1 + TMG-EP02 P0 Hardening: Enterprise Document Center
class EnterpriseDocumentCenterService {
  static const List<IndustryDocumentTemplate> complianceTemplates = [
    IndustryDocumentTemplate(
      id: 'tpl_restaurant_food_safety',
      sector: 'Restaurant',
      title: 'Food Safety & Kitchen Hygiene Daily Checklist',
      category: 'Operations & Safety',
      documentType: 'SOP',
      tags: ['Restaurant', 'Food Safety', 'Checklist', 'SOP'],
      bodyTemplate:
          'RESTAURANT FOOD SAFETY & HYGIENE CHECKLIST\n\n'
          '1. Cold-chain chiller temperature verified between 1°C and 4°C.\n'
          '2. Freezer storage temperature verified at or below -18°C.\n'
          '3. Kitchen staff PPE, handwashing logs, and allergen separation verified before shift.\n'
          '4. End-of-day sanitization signed off by Shift Supervisor.',
    ),
    IndustryDocumentTemplate(
      id: 'tpl_pharmacy_drug_license',
      sector: 'Pharmacy',
      title: 'Controlled Drug License & Cold-Chain Inspection Log',
      category: 'Regulatory & Compliance',
      documentType: 'License',
      tags: ['Pharmacy', 'Drug License', 'Compliance', 'Audit'],
      bodyTemplate:
          'PHARMACY CONTROLLED DRUG LICENSE & COLD-CHAIN SOP\n\n'
          '1. Verify active National Drug Authority / Ministry of Health pharmacy operating license.\n'
          '2. Reconcile Schedule II/III controlled substance register against physical stock.\n'
          '3. Log vaccine and insulin refrigerator temperatures twice daily.\n'
          '4. Quarantine expired batches immediately for licensed disposal.',
    ),
    IndustryDocumentTemplate(
      id: 'tpl_construction_permit',
      sector: 'Construction',
      title: 'Site Safety Permit & Risk Assessment Method Statement',
      category: 'HSE & Permits',
      documentType: 'Permit',
      tags: ['Construction', 'Permit', 'Risk Assessment', 'HSE'],
      bodyTemplate:
          'SITE SAFETY PERMIT & METHOD STATEMENT\n\n'
          '1. Municipal building permit and site boundary hoarding verified.\n'
          '2. Mandatory PPE (helmets, harnesses, high-visibility vests) checked at site gate.\n'
          '3. Daily toolbox talk and hazard isolation signed by Site Engineer.',
    ),
    IndustryDocumentTemplate(
      id: 'tpl_manufacturing_sop',
      sector: 'Manufacturing',
      title: 'Production Line Standard Operating Procedure (SOP)',
      category: 'Quality Assurance',
      documentType: 'SOP',
      tags: ['Manufacturing', 'SOP', 'QA', 'Work Instruction'],
      bodyTemplate:
          'MANUFACTURING PRODUCTION LINE SOP\n\n'
          '1. Pre-start machine calibration and emergency stop check completed.\n'
          '2. Raw material batch lot numbers recorded prior to line feeding.\n'
          '3. Hourly QA weight/seal inspection logged; non-conforming units quarantined.',
    ),
    IndustryDocumentTemplate(
      id: 'tpl_hr_employee_contract',
      sector: 'HR & People',
      title: 'Standard Employee Employment Contract & NDA',
      category: 'Human Resources',
      documentType: 'Contract',
      tags: ['HR', 'Contract', 'NDA', 'Employee File'],
      bodyTemplate:
          'EMPLOYMENT CONTRACT & CONFIDENTIALITY AGREEMENT\n\n'
          '1. Role, working hours, branch assignment, and compensation schedule confirmed.\n'
          '2. Employee agrees to POS PIN security, customer data privacy, and confidentiality.\n'
          '3. Signed electronically by both Employee and Authorized Executive.',
    ),
  ];

  static void _assertAuthorized(
    TmgUserContext user,
    DocumentPermission requiredPermission, {
    String? targetBusinessId,
  }) {
    if (!user.hasVerifiedIdentity) {
      throw StateError(
        'Authorization denied: Unverified actor identity or missing tenant scope.',
      );
    }
    if (targetBusinessId != null &&
        targetBusinessId.trim().isNotEmpty &&
        targetBusinessId.trim() != user.businessId.trim()) {
      throw StateError(
        'Authorization denied: Cross-tenant document mutation blocked.',
      );
    }
    if (!user.hasPermission(requiredPermission)) {
      throw StateError(
        'Permission denied: ${user.roleCode} lacks ${requiredPermission.name}.',
      );
    }
  }

  static List<EnterpriseDocument> documentsForBusiness(String businessId) {
    final cleanId = businessId.trim();
    return DocumentRepository.instance.rawDocuments
        .where((d) => !d.isDeleted && d.businessId == cleanId)
        .toList()
      ..sort((a, b) => b.updatedAtUtc.compareTo(a.updatedAtUtc));
  }

  static EnterpriseDocumentSummary summarizeBusiness(String businessId) {
    final docs = documentsForBusiness(businessId);
    int draft = 0;
    int inReview = 0;
    int approved = 0;
    int signed = 0;
    int versions = 0;

    for (final d in docs) {
      versions += d.versions.isEmpty ? 1 : d.versions.length;
      if (d.documentStatus == DocumentWorkflowStatus.draft) draft++;
      if (d.documentStatus == DocumentWorkflowStatus.inReview) inReview++;
      if (d.documentStatus == DocumentWorkflowStatus.approved) approved++;
      final gov = DocumentGovernanceService.instance.recordFor(d.id);
      if (gov.signatureStatus == 'signed' || gov.signatures.isNotEmpty) {
        signed++;
      }
    }

    return EnterpriseDocumentSummary(
      totalDocuments: docs.length,
      draftCount: draft,
      inReviewCount: inReview,
      approvedCount: approved,
      signedCount: signed,
      totalVersions: versions,
    );
  }

  static Future<EnterpriseDocument> createFromTemplate({
    required TmgUserContext user,
    required IndustryDocumentTemplate template,
    String? customTitle,
  }) async {
    _assertAuthorized(user, DocumentPermission.createDocuments);
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: user.userId,
        businessId: user.businessId,
        branchId: user.branchId ?? 'MAIN',
      );
      if (!trusted.allowed) {
        throw StateError('Authorization denied: ${trusted.reason}');
      }
    }

    final nowUtc = DateTime.now().toUtc();
    final docId = 'doc_${template.id}_${nowUtc.microsecondsSinceEpoch}';
    final title = (customTitle != null && customTitle.trim().isNotEmpty)
        ? customTitle.trim()
        : template.title;

    final doc = EnterpriseDocument(
      id: docId,
      title: title,
      category: template.category,
      documentType: template.documentType,
      description:
          '${template.sector} compliance template (${template.documentType})',
      contentPlainText: template.bodyTemplate,
      templateId: template.id,
      ownerId: user.userId,
      businessId: user.businessId,
      branchId: user.branchId ?? 'MAIN',
      createdBy: user.userName,
      createdAtUtc: nowUtc,
      updatedAtUtc: nowUtc,
      tags: List<String>.from(template.tags),
      version: 'v1.0',
      revisionNumber: 1,
      documentStatus: DocumentWorkflowStatus.inReview,
      classification: DocumentClassification.internal,
      versions: [
        DocumentVersion(
          versionLabel: 'v1.0',
          contentPlainText: template.bodyTemplate,
          editorName: user.userName,
          changeSummary: 'Created from ${template.sector} template',
          timestampUtc: nowUtc,
        ),
      ],
    );

    final gov = DocumentGovernanceService.instance.recordFor(doc.id);
    gov.signatureRequired = true;

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'CreatedFromTemplate',
      details:
          '${user.userName} (${user.roleCode}) created ${doc.title} (${doc.version})',
    );

    await DocumentRepository.instance.saveAndSync(doc);
    if (DocumentRepository.instance.findByIdForTenant(
          user.businessId,
          doc.id,
        ) ==
        null) {
      await DocumentRepository.instance.upsertDocument(doc);
    }
    return doc;
  }

  static Future<EnterpriseDocument?> commitRevision({
    required TmgUserContext user,
    required String documentId,
    required String updatedPlainText,
    required String changeSummary,
  }) async {
    _assertAuthorized(user, DocumentPermission.editDocuments);
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentEdit,
        expectedActorUid: user.userId,
        businessId: user.businessId,
        branchId: user.branchId ?? 'MAIN',
      );
      if (!trusted.allowed) {
        throw StateError('Authorization denied: ${trusted.reason}');
      }
    }
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentEdit,
        expectedActorUid: user.userId,
        businessId: user.businessId,
        branchId: user.branchId ?? 'MAIN',
      );
      if (!trusted.allowed) {
        throw StateError('Authorization denied: ${trusted.reason}');
      }
    }

    final doc = DocumentRepository.instance.findByIdForTenant(
      user.businessId,
      documentId,
    );
    if (doc == null) return null;

    final gov = DocumentGovernanceService.instance.recordFor(doc.id);
    if (gov.lifecycleState == DocumentLifecycleState.legalHold ||
        gov.lifecycleState == DocumentLifecycleState.archived) {
      throw StateError(
        'Cannot revise a document in ${gov.lifecycleState.name} state.',
      );
    }

    final nowUtc = DateTime.now().toUtc();
    final nextRev = doc.revisionNumber + 1;
    final nextLabel = 'v1.${nextRev - 1}';

    doc.revisionNumber = nextRev;
    doc.version = nextLabel;
    doc.contentPlainText = updatedPlainText.trim();
    doc.contentDeltaJson = DocumentMigrationEngine.plainTextToDeltaJson(
      updatedPlainText.trim(),
    );
    doc.updatedAtUtc = nowUtc;

    // Editing an approved document requires fresh executive re-approval
    if (doc.documentStatus == DocumentWorkflowStatus.approved) {
      doc.documentStatus = DocumentWorkflowStatus.inReview;
    }

    doc.versions.add(
      DocumentVersion(
        versionLabel: nextLabel,
        contentPlainText: updatedPlainText.trim(),
        editorName: user.userName,
        changeSummary: changeSummary.trim().isEmpty
            ? 'Updated content'
            : changeSummary.trim(),
        timestampUtc: nowUtc,
      ),
    );

    DocumentAuditService.instance.record(
      user: user,
      document: doc,
      action: 'VersionCommitted',
      details:
          '${user.userName} (${user.roleCode}) committed $nextLabel: $changeSummary',
    );

    await DocumentRepository.instance.saveAndSync(doc);
    return doc;
  }

  static Future<EnterpriseDocument?> restoreVersion({
    required TmgUserContext user,
    required String documentId,
    required String targetVersionLabel,
  }) async {
    _assertAuthorized(user, DocumentPermission.editDocuments);

    final doc = DocumentRepository.instance.findByIdForTenant(
      user.businessId,
      documentId,
    );
    if (doc == null) return null;

    DocumentVersion? target;
    for (final v in doc.versions) {
      if (v is DocumentVersion && v.versionLabel == targetVersionLabel) {
        target = v;
        break;
      }
    }
    if (target == null) return null;
    return commitRevision(
      user: user,
      documentId: documentId,
      updatedPlainText: target.contentPlainText,
      changeSummary: 'Restored content from ${target.versionLabel}',
    );
  }

  static Future<String?> approveAndSign({
    required TmgUserContext user,
    required String documentId,
    String signatureNote = 'Executive Approval & E-Signature',
  }) async {
    if (!user.hasVerifiedIdentity) {
      return 'Authorization denied: Unverified signer identity.';
    }
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentApprove,
        expectedActorUid: user.userId,
        businessId: user.businessId,
        branchId: user.branchId ?? 'MAIN',
      );
      if (!trusted.allowed) {
        return 'Authorization denied: ${trusted.reason}';
      }
    }
    if (FirebaseAuthGuard.isFirebaseReady ||
        TrustedExecutionResolver.hasActiveTestOverride) {
      final trusted = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentApprove,
        expectedActorUid: user.userId,
        businessId: user.businessId,
        branchId: user.branchId ?? 'MAIN',
      );
      if (!trusted.allowed) {
        return 'Authorization denied: ${trusted.reason}';
      }
    }
    if (!user.hasPermission(DocumentPermission.approveDocuments)) {
      return 'Permission denied: ${user.roleCode} is not authorized to approve or sign documents.';
    }

    final doc = DocumentRepository.instance.findByIdForTenant(
      user.businessId,
      documentId,
    );
    if (doc == null) return 'Document not found or belongs to another tenant.';

    final gov = DocumentGovernanceService.instance.recordFor(doc.id);
    if (gov.lifecycleState == DocumentLifecycleState.legalHold ||
        gov.lifecycleState == DocumentLifecycleState.archived) {
      return 'Document cannot be signed while in ${gov.lifecycleState.name} state.';
    }

    final approvalErr = await DocumentApprovalService.instance
        .decideApprovalAsync(
          user: user,
          documentId: documentId,
          approve: true,
          reviewNote: signatureNote,
        );
    if (approvalErr != null) return approvalErr;

    final signErr = await DocumentGovernanceService.instance.signDocumentAsync(
      user: user,
      document: doc,
      captureType: SignatureCaptureType.typed,
      typedValue: user.userName,
    );
    if (signErr != null) return signErr;

    await DocumentRepository.instance.saveAndSync(doc);
    return null;
  }
}
