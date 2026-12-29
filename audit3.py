import pathlib,re
names=['consulting_export_service.dart','pdf_certificate_generator.dart','ai_document_pdf_service.dart','quill_pdf_export_service.dart','supplier_audit_export_sheet.dart','marketing_export_service.dart','tmg_pdf_design.dart']
for name in names:
    p=next(pathlib.Path('lib').rglob(name)); c=p.read_text(encoding='utf-8')
    strs=sorted(set(s for s in re.findall(r"'([A-Z][A-Za-z /:&()\-]{2,60})'",c)))
    print('\n==',name); print(' | '.join(strs[:40]))
