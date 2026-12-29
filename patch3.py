import pathlib,re
p=pathlib.Path('lib/widgets/receipt_preview_sheet.dart')
c=p.read_text(encoding='utf-8')
c=re.sub(r'Future<void> _prepareArabicRtlReceiptIfNeeded\(.*?\n\}\n\n','',c,flags=re.S)
p.write_text(c,encoding='utf-8'); print('removed')
