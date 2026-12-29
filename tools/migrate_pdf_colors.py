import pathlib, os, re
root = pathlib.Path('lib')
known = {'white':'onBrand','black':'textPrimary','grey200':'grey200','grey300':'grey300','grey400':'grey400','grey600':'grey600','grey700':'grey700','amber':'amber','amber200':'amber200','blue900':'blue900','green700':'green700','green900':'green900','red700':'red700','red900':'red900','transparent':'surface','green800':'green800','grey900':'grey900'}
target = root/'services/exports/tmg_pdf_design.dart'
for f in root.rglob('*.dart'):
    if f == target: continue
    s = f.read_text(errors='ignore')
    toks = set(re.findall(r'(?<!Tmg)PdfColors\.(\w+)', s))
    if not toks: continue
    unknown = toks - set(known)
    print(f, sorted(toks), 'UNKNOWN='+str(sorted(unknown)) if unknown else '')
    s = s.replace('TmgPdfColors.', '@@TMG@@')
    for t in toks & set(known):
        s = s.replace(f'PdfColors.{t}', f'TmgPdfColors.{known[t]}')
    s = s.replace('@@TMG@@', 'TmgPdfColors.')
    if 'tmg_pdf_design.dart' not in s:
        rel = os.path.relpath(target, f.parent).replace(os.sep, '/')
        lines = s.splitlines(True)
        idx = max(i for i,l in enumerate(lines) if l.startswith('import '))
        lines.insert(idx+1, f"import '{rel}';\n")
        s = ''.join(lines)
    f.write_text(s)
print('done')
