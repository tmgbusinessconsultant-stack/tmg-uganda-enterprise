import re, sys, pathlib, os, os
# Usage: python tools\migrate_snackbar.py <file.dart>
p = pathlib.Path(sys.argv[1]); s = p.read_text(encoding='utf-8'); orig = s

def balanced(s, i):
    # i at '(' return index after matching ')', string-aware
    depth = 0; q = None; esc = False
    while i < len(s):
        c = s[i]
        if q:
            if esc: esc = False
            elif c == '\\': esc = True
            elif c == q: q = None
        elif c in "'\"": q = c
        elif c == '(': depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0: return i + 1
        i += 1
    return -1

out = []; i = 0; n = 0
pat = re.compile(r'ScaffoldMessenger\.(?:maybeOf|of)\(\s*(\w+),?\s*\)\s*\??\.showSnackBar\(')
while True:
    m = pat.search(s, i)
    if not m: out.append(s[i:]); break
    end = balanced(s, m.end() - 1)
    block = s[m.start():end]
    if 'SnackBar(' not in block or 'action:' in block:
        out.append(s[i:end]); i = end; continue
    cm = re.search(r'content:\s*(?:const\s+)?Text\(', block)
    if not cm:
        out.append(s[i:end]); i = end; continue
    cend = balanced(block, cm.end() - 1)
    msg = block[cm.end():cend - 1].strip()
    kind = 'error' if ('statusRed' in block or 'Colors.red' in block) else 'success' if ('statusGreen' in block or '24A148' in block or 'Colors.green' in block) else 'info'
    out.append(s[i:m.start()])
    out.append(f'TmgMessenger.{kind}({m.group(1)}, {msg})')
    i = end; n += 1
s = ''.join(out)
if n and 'tmg_messenger' not in s:
    # insert after last import
    imports = list(re.finditer(r"^import .*;\s*$", s, re.M))
    if imports:
        j = imports[-1].end()
        r = os.path.relpath('lib/widgets/tmg_messenger.dart', p.parent).replace(os.sep, '/')
        s = s[:j] + "\nimport '" + r + "';" + s[j:]
if s != orig: p.write_text(s, encoding='utf-8')
print(f'migrated={n}')
