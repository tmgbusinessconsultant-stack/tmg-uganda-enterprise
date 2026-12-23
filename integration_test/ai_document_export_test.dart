import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';
import 'package:tmg_app/services/document_standards/document_release_gate.dart';
import 'package:tmg_app/services/exports/ai_document_docx_service.dart';
import 'package:tmg_app/services/exports/ai_document_pdf_service.dart';
import 'package:tmg_app/services/exports/docx_validator.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('tmg_int_export_');
    Hive.init(tempDir.path);
  });

  testWidgets('AI-024 & AI-025: End-to-end deliverable generation passes Quality Gate and produces valid PDF & DOCX archives', (tester) async {
    final result = await TmgAiToolsEngine.generate(
      slug: 'sop-builder',
      userInput: 'Daily cash reconciliation and cold-chain pharmacy storage SOP.',
      marketConfig: MarketConfig.ugandaConfig,
      businessId: 'biz_export_cert_01',
      workspaceRole: 'BOSS',
      clientOrganization: 'Kampala Health & Retail Ltd',
    );

    final score = DocumentQualityScorer.evaluate(
      slug: result.slug,
      content: result.output,
    );
    expect(score.hasCriticalDefect, isFalse);
    expect(DocumentReleaseGate.isClientReady(score), isTrue);

    final pdfBytes = await AiDocumentPdfService.buildDocumentPdfBytes(
      toolTitle: result.title,
      content: result.output,
      marketConfig: MarketConfig.ugandaConfig,
    );
    expect(pdfBytes.length, greaterThan(1000));
    expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

    final docxBytes = AiDocumentDocxService.buildDocxBytes(
      title: result.title,
      content: result.output,
    );
    expect(docxBytes.length, greaterThan(1000));
    expect(DocxValidator.validate(docxBytes).valid, isTrue);
  });
}
