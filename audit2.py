import pathlib,re
for name in ['consulting_export_service.dart','pdf_certificate_generator.dart','ai_document_pdf_service.dart','quill_pdf_export_service.dart']:
    p=next(pathlib.Path('lib').rglob(name)); c=p.read_text(encoding='utf-8')
    print('\n==',name)
    for m in re.finditer(r'static [^\n{]+\([^)]*\)',c,re.S): print(' '.join(m.group(0).split())[:220])
