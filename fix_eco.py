import pathlib,re
p=pathlib.Path('lib/features/ecosystem/tmg_ecosystem_hub_screen.dart');c=p.read_text(encoding='utf-8')
i=c.index('TmgDocumentVaultScreen(');print(repr(c[i:i+200]))
c=c[:i]+c[i:].replace('embedded: true,','language: widget.language,\n            embedded: true,',1)
p.write_text(c,encoding='utf-8')
for f in ['lib/main.dart','lib/features/ai_center/presentation/tmg_ai_center_screen.dart']:
 c=pathlib.Path(f).read_text(encoding='utf-8')
 print(f,[l.strip() for l in c.splitlines() if 'preferredLanguageCode' in l or 'final TmgStore' in l or 'language_governance' in l])
