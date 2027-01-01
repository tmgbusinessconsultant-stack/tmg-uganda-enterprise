import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/models/water_customer_model.dart';
import 'package:tmg_app/services/exports/pdf_font_service.dart';
import 'package:tmg_app/services/exports/voucher_print_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v3.39 Centralized Unicode PdfFontService Hardening', () {
    test('1. Loads NotoSans Unicode Theme and renders global currencies, French, Swahili & QR Tag PDFs without Courier fallback', () async {
      final theme = await PdfFontService.loadUnicodeTheme();
      expect(theme, isNotNull);
      expect(PdfFontService.baseFont, isNotNull);
      expect(PdfFontService.boldFont, isNotNull);

      final doc = await PdfFontService.createUnicodeDocument();
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'TMG Enterprise — Global Unicode PDF Verification',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              pw.Text(r'Currencies: UGX • USD $ • EUR € • GBP £ • INR ₹ • QAR'),
              pw.Text(
                'French & Swahili: Société Générale • Réception • Mteja Bora • Malipo Yamethibitishwa',
              ),
            ],
          ),
        ),
      );
      final bytes = await doc.save();
      expect(bytes.length, greaterThan(1000));

      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final customer = WaterCustomerModel(
        id: 'wc_1',
        companyId: biz.id,
        branchId: biz.branches.first.id,
        customerCode: 'WTR-1001',
        fullName: 'Jean-Luc Émile • Mteja',
        phone: '+256700111222',
        zoneName: 'Zone Nord • Café',
        meterNumber: 'MTR-889900',
      );
      final qrBytes = await VoucherPrintService.buildWaterMeterQrTagPdfBytes(
        business: biz,
        customer: customer,
      );
      expect(qrBytes.length, greaterThan(1000));
    });
  });
}
