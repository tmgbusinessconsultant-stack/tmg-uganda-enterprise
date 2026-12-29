import pathlib, re
p = pathlib.Path('tools/migrate_pdf_colors.py'); s = p.read_text()
s = s.replace("'transparent':'surface'}", "'transparent':'surface','green800':'green800','grey900':'grey900'}")
s = s.replace(r"re.findall(r'PdfColors\.(\w+)'", r"re.findall(r'(?<!Tmg)PdfColors\.(\w+)'")
s = s.replace("s.replace(f'PdfColors.{t}'", "re.sub(r'(?<!Tmg)PdfColors\\.' + t + r'\\b', f'TmgPdfColors.{known[t]}', s) if False else s.replace(f'PdfColors.{t}'")
# simpler: guard via placeholder
s = s.replace("    for t in toks & set(known):\n        s = re.sub(r'(?<!Tmg)PdfColors\\.' + t + r'\\b', f'TmgPdfColors.{known[t]}', s) if False else s.replace(f'PdfColors.{t}', f'TmgPdfColors.{known[t]}')",
              "    s = s.replace('TmgPdfColors.', '@@TMG@@')\n    for t in toks & set(known):\n        s = s.replace(f'PdfColors.{t}', f'TmgPdfColors.{known[t]}')\n    s = s.replace('@@TMG@@', 'TmgPdfColors.')")
p.write_text(s)
for f in pathlib.Path('lib').rglob('*.dart'):
    t = f.read_text(errors='ignore')
    if 'TmgTmgPdfColors' in t or 'PdfColor.fromInt(0xFF0A1628)' in t or 'PdfColor.fromInt(0xFF0D1B2A)' in t:
        t = t.replace('TmgTmgPdfColors','TmgPdfColors')
        t = t.replace('PdfColor.fromInt(0xFF0A1628)','TmgPdfColors.brand')
        t = t.replace('PdfColor.fromInt(0xFF0D1B2A)','TmgPdfColors.brand')
        t = t.replace('const TmgPdfColors.brand','TmgPdfColors.brand')
        f.write_text(t, encoding='utf-8'); print('fixed', f)
print('ok')
