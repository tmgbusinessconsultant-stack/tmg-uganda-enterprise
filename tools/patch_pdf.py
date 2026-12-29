import pathlib, re
p = pathlib.Path('lib/services/exports/tmg_pdf_design.dart'); s = p.read_text()
def conv(m):
    v = int(m.group(1), 16)
    r, g, b = (v >> 16) & 255, (v >> 8) & 255, v & 255
    return f'PdfColor({r/255:.4f}, {g/255:.4f}, {b/255:.4f}) // 0xFF{m.group(1)}'
s = re.sub(r'PdfColor\.fromInt\(0xFF([0-9A-Fa-f]{6})\)', conv, s)
p.write_text(s); print('converted')
