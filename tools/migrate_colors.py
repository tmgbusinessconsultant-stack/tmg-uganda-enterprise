import re, sys, pathlib, os
p = pathlib.Path(sys.argv[1]); s = p.read_text(encoding='utf-8'); orig = s
def rel(target):
    return os.path.relpath(target, p.parent).replace(os.sep, '/')
# ordered longest-first literal map
M = {
 'backgroundColor: Colors.white':'backgroundColor: TmgColors.surface',
 'foregroundColor: Colors.white':'foregroundColor: TmgColors.onBrand',
 'foregroundColor: Colors.black':'foregroundColor: TmgColors.textPrimary',
 'Colors.transparent':'TmgColors.transparent',
 'Colors.white70':'TmgColors.onBrandMuted','Colors.white54':'TmgColors.onBrand54',
 'Colors.white38':'TmgColors.onBrand54','Colors.white24':'TmgColors.onBrand54','Colors.white12':'TmgColors.onBrand54','Colors.white10':'TmgColors.onBrand54',
 'Colors.black87':'TmgColors.textPrimary','Colors.black54':'TmgColors.textSecondary','Colors.black45':'TmgColors.textSecondary',
 'Colors.black38':'TmgColors.textMuted','Colors.black26':'TmgColors.border','Colors.black12':'TmgColors.border',
 'Colors.grey.shade50':'TmgColors.bgLight','Colors.grey.shade100':'TmgColors.bgLight','Colors.grey.shade200':'TmgColors.border',
 'Colors.grey.shade300':'TmgColors.border','Colors.grey.shade400':'TmgColors.disabled','Colors.grey.shade500':'TmgColors.textMuted',
 'Colors.grey.shade600':'TmgColors.textMuted','Colors.grey.shade700':'TmgColors.textSecondary','Colors.grey.shade800':'TmgColors.textDark','Colors.grey.shade900':'TmgColors.textDark',
 'Colors.blueGrey.shade50':'TmgColors.bgLight','Colors.blueGrey.shade100':'TmgColors.border','Colors.blueGrey.shade700':'TmgColors.textSecondary','Colors.blueGrey.shade800':'TmgColors.textDark','Colors.blueGrey.shade900':'TmgColors.textDark',
 'Colors.red.shade50':'TmgColors.negativeSurface','Colors.red.shade100':'TmgColors.negativeSurface','Colors.redAccent':'TmgColors.negative',
 'Colors.green.shade50':'TmgColors.activeSurface','Colors.green.shade100':'TmgColors.activeSurface','Colors.green.shade700':'TmgColors.positive','Colors.green.shade800':'TmgColors.executiveGreen','Colors.greenAccent':'TmgColors.positive',
 'Colors.blue.shade50':'TmgColors.infoSurface','Colors.blue.shade100':'TmgColors.infoSurface','Colors.blue.shade700':'TmgColors.info','Colors.blue.shade800':'TmgColors.primaryNavy','Colors.blueAccent':'TmgColors.info','Colors.lightBlue':'TmgColors.info',
 'Colors.orange.shade50':'TmgColors.warningSurface','Colors.orange.shade100':'TmgColors.warningSurface','Colors.orange.shade700':'TmgColors.warning','Colors.orange.shade800':'TmgColors.warning','Colors.orangeAccent':'TmgColors.warning',
 'Colors.amber.shade50':'TmgColors.warningSurface','Colors.amber.shade100':'TmgColors.warningSurface','Colors.amber.shade700':'TmgColors.warning','Colors.amber.shade800':'TmgColors.warning','Colors.amberAccent':'TmgColors.executiveGold','Colors.amber':'TmgColors.executiveGold',
 'Colors.yellow.shade50':'TmgColors.warningSurface','Colors.yellow':'TmgColors.statusYellow',
 'Colors.indigo.shade50':'TmgColors.infoSurface','Colors.indigo.shade100':'TmgColors.infoSurface','Colors.indigo.shade700':'TmgColors.info','Colors.indigo.shade800':'TmgColors.primaryNavy','Colors.indigo.shade900':'TmgColors.primaryNavy','Colors.indigoAccent':'TmgColors.info','Colors.indigo':'TmgColors.info',
 'Colors.teal.shade50':'TmgColors.activeSurface','Colors.teal.shade700':'TmgColors.positive','Colors.teal.shade800':'TmgColors.executiveGreen','Colors.teal.shade900':'TmgColors.executiveGreen','Colors.tealAccent':'TmgColors.positive','Colors.teal':'TmgColors.positive',
 'Colors.deepOrange.shade50':'TmgColors.warningSurface','Colors.deepOrange.shade800':'TmgColors.warning','Colors.deepOrangeAccent':'TmgColors.warning','Colors.deepOrange':'TmgColors.warning',
 'Colors.deepPurple.shade50':'TmgColors.infoSurface','Colors.deepPurple.shade700':'TmgColors.info','Colors.deepPurple.shade800':'TmgColors.primaryNavy','Colors.deepPurple':'TmgColors.info',
 'Colors.purple.shade50':'TmgColors.infoSurface','Colors.purpleAccent':'TmgColors.info','Colors.purple':'TmgColors.info',
 'Colors.cyan.shade50':'TmgColors.infoSurface','Colors.cyan.shade900':'TmgColors.primaryNavy','Colors.cyanAccent':'TmgColors.info','Colors.cyan':'TmgColors.info',
 'Colors.pink.shade50':'TmgColors.negativeSurface','Colors.pinkAccent':'TmgColors.negative','Colors.pink':'TmgColors.negative',
 'Colors.lightGreenAccent':'TmgColors.positive','Colors.white60':'TmgColors.onBrandMuted','Colors.brown':'TmgColors.warning','Colors.lime':'TmgColors.positive','Colors.lightGreen':'TmgColors.positive',
 'Colors.grey':'TmgColors.textMuted','Colors.blueGrey':'TmgColors.textSecondary',
 'Colors.red':'TmgColors.negative','Colors.green':'TmgColors.positive','Colors.blue':'TmgColors.info','Colors.orange':'TmgColors.warning',
 'Colors.white':'TmgColors.onBrand','Colors.black':'TmgColors.textPrimary',
}
for k in sorted(M, key=len, reverse=True):
    s = re.sub(r'(?<![A-Za-z])' + re.escape(k) + r'(?![A-Za-z0-9])', M[k], s)

SURF = {'negative':'negativeSurface','positive':'activeSurface','info':'infoSurface','warning':'warningSurface','executiveGold':'warningSurface','statusRed':'negativeSurface','statusGreen':'activeSurface','primaryNavy':'infoSurface'}
def shade_fix(m):
    tok, n = m.group(1), int(m.group(2))
    if n <= 300: return 'TmgColors.' + SURF.get(tok, 'bgLight')
    if tok == 'executiveGold': return 'TmgColors.warning'
    return 'TmgColors.' + tok
s = re.sub(r'TmgColors\.(\w+)\.shade(\d+)', shade_fix, s)
if 'TmgColors.' in s and 'app_theme.dart' not in s:
    imps = list(re.finditer(r"^import .*;\s*$", s, re.M))
    if imps:
        j = imps[-1].end(); s = s[:j] + f"\nimport '{rel('lib/core/theme/app_theme.dart')}';" + s[j:]
left = len(re.findall(r'(?<!Tmg)Colors\.', s))
if s != orig: p.write_text(s, encoding='utf-8')
print(f'{p}: colors_left={left}')
