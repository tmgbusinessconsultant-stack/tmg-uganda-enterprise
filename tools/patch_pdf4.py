import pathlib
p = pathlib.Path('lib/services/exports/ai_document_pdf_service.dart'); s = p.read_text(encoding='utf-8')
s = s.replace(r"RegExp(r'^([-\*\u2022]|\d+[\.\)])\s+')", r"RegExp('^([-\\*\\u2022]|\\d+[\\.\\)])\\s+')")
p.write_text(s, encoding='utf-8')
d = pathlib.Path('lib/services/exports/tmg_pdf_design.dart'); t = d.read_text()
if 'green800' not in t:
    t = t.replace('  static const red900', '  static const green800 = PdfColor(0.1804, 0.4902, 0.1961); // 0xFF2E7D32\n  static const grey900 = PdfColor(0.1294, 0.1294, 0.1294); // 0xFF212121\n  static const red900')
    d.write_text(t)
print('ok')
