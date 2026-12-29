import pathlib
p = pathlib.Path('lib/services/exports/ai_document_pdf_service.dart')
s = p.read_bytes().decode('cp1252', errors='replace')
s = s.replace(chr(0x2022), r'\u2022').replace('\ufffd', r'\u2022')
# bullet inside regex char class: keep escape form
p.write_text(s, encoding='utf-8')
print('utf8 ok')
