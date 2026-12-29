import pathlib
p = pathlib.Path('lib/services/exports/tmg_pdf_design.dart'); s = p.read_text()
for n in ['title','heading','tableHeader','total']:
    s = s.replace(f'static const {n} =', f'static final {n} =')
p.write_text(s); print('ok')
