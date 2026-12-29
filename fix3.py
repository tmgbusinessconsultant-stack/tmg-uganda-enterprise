import pathlib
p=pathlib.Path('lib/services/analytics/enterprise_reporting_engine.dart');c=p.read_text(encoding='utf-8')
c=c.replace("for (final k in keys) out = out.replaceAll(k, m[k]!);","for (final k in keys) { out = out.replaceAll(k, m[k]!); }")
p.write_text(c,encoding='utf-8')
