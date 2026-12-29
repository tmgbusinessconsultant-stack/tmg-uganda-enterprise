import pathlib
p = pathlib.Path('tools/migrate_colors.py'); s = p.read_text()
s = s.replace(r"r'(?<!Tmg)'", r"r'(?<![A-Za-z])'")
p.write_text(s); print('guarded2')
