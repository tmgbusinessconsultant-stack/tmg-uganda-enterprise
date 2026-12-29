import pathlib
p=pathlib.Path('lib/services/analytics/enterprise_reporting_engine.dart');ls=p.read_text(encoding='utf-8').splitlines(True)
for n in (449,502): ls[n-1]=ls[n-1].replace('const pw.TextStyle','pw.TextStyle')
p.write_text(''.join(ls),encoding='utf-8')
