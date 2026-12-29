import pathlib, re
p = pathlib.Path('tools/migrate_snackbar.py'); s = p.read_text()
s = s.replace('import re, sys, pathlib', 'import re, sys, pathlib, os')
lines = s.splitlines()
for i, l in enumerate(lines):
    if 'tmg_messenger.dart' in l and 'import' in l and 's[:j]' in l:
        indent = l[:len(l)-len(l.lstrip())]
        lines[i] = indent + "r = os.path.relpath('lib/widgets/tmg_messenger.dart', p.parent).replace(os.sep, '/')"
        lines.insert(i+1, indent + 's = s[:j] + "\\nimport \'" + r + "\';" + s[j:]')
        break
p.write_text("\n".join(lines) + "\n")
print('patched')
