import pathlib
p = pathlib.Path('tools/migrate_snackbar.py'); s = p.read_text()
s = s.replace(r"pat = re.compile(r'ScaffoldMessenger\.of\(\s*context,?\s*\)\s*\.showSnackBar\(')",
              r"pat = re.compile(r'ScaffoldMessenger\.(?:maybeOf|of)\(\s*(\w+),?\s*\)\s*\??\.showSnackBar\(')")
s = s.replace("out.append(f'TmgMessenger.{kind}(context, {msg})')",
              "out.append(f'TmgMessenger.{kind}({m.group(1)}, {msg})')")
p.write_text(s)
p = pathlib.Path('tools/migrate_colors.py'); s = p.read_text()
s = s.replace("'Colors.brown'", "'Colors.lightGreenAccent':'TmgColors.positive','Colors.white60':'TmgColors.onBrandMuted','Colors.brown'")
post = '''
SURF = {'negative':'negativeSurface','positive':'activeSurface','info':'infoSurface','warning':'warningSurface','executiveGold':'warningSurface','statusRed':'negativeSurface','statusGreen':'activeSurface','primaryNavy':'infoSurface'}
def shade_fix(m):
    tok, n = m.group(1), int(m.group(2))
    if n <= 300: return 'TmgColors.' + SURF.get(tok, 'bgLight')
    if tok == 'executiveGold': return 'TmgColors.warning'
    return 'TmgColors.' + tok
s = re.sub(r'TmgColors\\.(\\w+)\\.shade(\\d+)', shade_fix, s)
'''
s = s.replace("if 'TmgColors.' in s", post + "if 'TmgColors.' in s")
p.write_text(s)
print('patched both')
