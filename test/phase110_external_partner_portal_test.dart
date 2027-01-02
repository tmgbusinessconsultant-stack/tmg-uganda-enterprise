import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/external_partner_portal_card.dart';
import 'package:tmg_app/services/portal/external_partner_portal_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p110_');
    Hive.init(dir.path);
  });
  setUp(() {
    ExternalPartnerPortalEngine.resetForTesting();
  });
  group(
    'Phase 11.0 (v3.80.0): External Client & Supplier Self-Service Portal',
    () {
      test('1. Enforces scoped partner roles, external contract e-signing, invoice approval & supplier uploads', () async {
        const bizId = 'biz_phase110_portal';
        final clientSession = ExternalPartnerPortalEngine.issuePartnerSession(
          businessId: bizId,
          partnerName: 'Lusail Tower Client',
          role: PartnerPortalRole.client,
        );
        expect(clientSession.isActive(), isTrue);
        final signed = await ExternalPartnerPortalEngine.signContractExternally(
          sessionToken: clientSession.token,
          contractTitle: 'Master Supply Agreement',
          signerFullName: 'Tariq Al-Kuwari',
        );
        expect(signed, isNotNull);
        expect(signed!.verificationHash.length, 64);
        final invApproved =
            await ExternalPartnerPortalEngine.approveInvoiceExternally(
              sessionToken: clientSession.token,
              invoiceRef: 'INV-2026-88',
              amount: 14500,
              currencyCode: 'QAR',
            );
        expect(invApproved, isNotNull);
        // Client token must NOT allow supplier document upload
        final blockedUpload =
            await ExternalPartnerPortalEngine.uploadSupplierComplianceDocument(
              sessionToken: clientSession.token,
              documentTitle: 'Fake Supplier Doc',
              fileName: 'test.pdf',
            );
        expect(blockedUpload, isNull);
        // Supplier token succeeds
        final supSession = ExternalPartnerPortalEngine.issuePartnerSession(
          businessId: bizId,
          partnerName: 'Gulf Medical Logistics',
          role: PartnerPortalRole.supplier,
        );
        final uploaded =
            await ExternalPartnerPortalEngine.uploadSupplierComplianceDocument(
              sessionToken: supSession.token,
              documentTitle: 'Ministry of Health Import Permit',
              fileName: 'moh_permit.pdf',
            );
        expect(uploaded, isNotNull);
        expect(
          ExternalPartnerPortalEngine.activitiesForBusiness(bizId).length,
          3,
        );
      });
      testWidgets(
        '2. ExternalPartnerPortalCard renders Client & Supplier self-service actions',
        (tester) async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: ExternalPartnerPortalCard(
                    businessId: 'biz_phase110_ui',
                    currencyCode: 'QAR',
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.byKey(const Key('external_partner_portal_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('issue_client_portal_btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('issue_supplier_portal_btn')),
            findsOneWidget,
          );
        },
      );
    },
  );
}
