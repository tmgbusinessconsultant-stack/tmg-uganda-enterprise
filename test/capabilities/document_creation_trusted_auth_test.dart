import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/capabilities/trusted_execution_resolver.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_stage11a7a_doc_');
    Hive.init(dir.path);
  });

  tearDown(() {
    TrustedExecutionResolver.claimsResolverOverride = null;
  });

  group('Stage 11A-7A: EnterpriseDocumentCenterService.createFromTemplate Trusted Auth', () {
    final template = EnterpriseDocumentCenterService.complianceTemplates.first;

    test('1. Verified online actor with matching UID, tenant, branch & documents.write creates document', () async {
      const uid = 'uid_amina_qa';
      const bizId = 'biz_doha_7a';
      final user = TmgUserContext.verified(
        userId: uid,
        userName: 'Director Amina',
        roleCode: 'BOSS',
        businessId: bizId,
        branchId: 'MAIN',
      );

      TrustedExecutionResolver.claimsResolverOverride =
          ({String? expectedBusinessId}) async => {
            'uid': uid,
            'businessId': bizId,
            'branchId': 'ALL',
            'role': 'BOSS',
            'permissions': ['documents.write'],
          };

      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: user,
        template: template,
        customTitle: 'QAR Board Charter',
      );
      expect(doc.title, 'QAR Board Charter');
      expect(doc.businessId, bizId);
      expect(doc.ownerId, uid);
    });

    test('2. Spoofed UID in TmgUserContext is rejected against authenticated Firebase session', () async {
      const bizId = 'biz_doha_7a';
      final spoofedUser = TmgUserContext.verified(
        userId: 'uid_spoofed_boss',
        userName: 'Spoofed Actor',
        roleCode: 'BOSS',
        businessId: bizId,
        branchId: 'MAIN',
      );

      TrustedExecutionResolver.claimsResolverOverride =
          ({String? expectedBusinessId}) async => {
            'uid': 'uid_real_session',
            'businessId': bizId,
            'branchId': 'ALL',
            'role': 'BOSS',
            'permissions': ['documents.write'],
          };

      await expectLater(
        () => EnterpriseDocumentCenterService.createFromTemplate(
          user: spoofedUser,
          template: template,
        ),
        throwsStateError,
      );
    });

    test('3. Online session lacking documents.write permission is rejected even for BOSS role', () async {
      const uid = 'uid_readonly_boss';
      const bizId = 'biz_doha_7a';
      final user = TmgUserContext.verified(
        userId: uid,
        userName: 'Read Only Director',
        roleCode: 'BOSS',
        businessId: bizId,
        branchId: 'MAIN',
      );

      TrustedExecutionResolver.claimsResolverOverride =
          ({String? expectedBusinessId}) async => {
            'uid': uid,
            'businessId': bizId,
            'branchId': 'ALL',
            'role': 'BOSS',
            'permissions': ['documents.read'],
          };

      await expectLater(
        () => EnterpriseDocumentCenterService.createFromTemplate(
          user: user,
          template: template,
        ),
        throwsStateError,
      );
    });
  });
}
