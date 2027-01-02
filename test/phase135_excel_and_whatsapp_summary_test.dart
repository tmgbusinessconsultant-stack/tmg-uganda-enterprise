import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/analytics/enterprise_reporting_engine.dart';

void main() {
  test('Phase 135: Statutory Tax Z-Report, multi-sheet Excel (.xlsx), and WhatsApp Daily Summary', () {
    final doc = EnterpriseReportDocument(
      pack: EnterpriseReportPack.statutoryTaxZReport,
      businessId: 'biz_kampala_hq',
      businessName: 'TMG Enterprise Ltd',
      generatedAt: DateTime(2026, 12, 1, 14, 30),
      summaryKpis: const {
        'Gross POS Sales': 'UGX 10,000,000',
        'Output VAT (18%)': 'UGX 1,800,000',
        'WHT Provision (6%)': 'UGX 600,000',
        'Net Cash After VAT': 'UGX 7,200,000',
      },
      rows: const [
        EnterpriseReportRow(
          label: 'Kampala Main Branch',
          metric1: 'Sales: UGX 10,000,000',
          metric2: 'VAT 18%: UGX 1,800,000',
          status: 'ACTIVE',
        ),
      ],
    );

    final xlsxBytes = EnterpriseReportingEngine.buildReportExcelBytes(doc);
    expect(xlsxBytes.length, greaterThan(100));
    expect(xlsxBytes[0], 0x50);
    expect(xlsxBytes[1], 0x4B);

    final waText = EnterpriseReportingEngine.buildWhatsAppDailySummary(doc);
    expect(waText, contains('*TMG ENTERPRISE - DAILY EXECUTIVE SUMMARY*'));
    expect(waText, contains('Output VAT (18%)'));
    expect(waText, contains('Kampala Main Branch'));
  });
}
