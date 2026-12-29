import pathlib,re
for name in ['ai_document_pdf_service.dart','quill_pdf_export_service.dart']:
 p=next(pathlib.Path('lib').rglob(name)); print('\n==',p)
 for i,l in enumerate(p.read_text(encoding='utf-8').splitlines(),1):
  if re.search(r'Signed|Approved|DRAFT|Draft|Generated|Watermark|watermark|isRtl|shareOrDownload|buildDocument|buildPdf',l): print(i,l.strip()[:200])
