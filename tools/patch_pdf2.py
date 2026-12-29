import pathlib, re
p = pathlib.Path('lib/services/exports/tmg_pdf_design.dart'); s = p.read_text()
s = re.sub(r'\) // (0xFF[0-9A-F]+);', r'); // \1', s)
p.write_text(s); print('fixed')
