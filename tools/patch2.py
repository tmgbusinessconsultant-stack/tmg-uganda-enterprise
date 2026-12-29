import pathlib
p = pathlib.Path('tools/migrate_colors.py'); s = p.read_text()
s = s.replace("s = re.sub(re.escape(k)", "s = re.sub(r'(?<!Tmg)' + re.escape(k)")
p.write_text(s); print('guarded')
