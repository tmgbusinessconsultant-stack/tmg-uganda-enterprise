import pathlib
p=pathlib.Path('lib/services/exports/consulting_export_service.dart'); ls=p.read_text(encoding='utf-8').splitlines(True)
del ls[92]; p.write_text(''.join(ls),encoding='utf-8'); print('ok')
