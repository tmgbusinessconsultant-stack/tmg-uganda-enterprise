import pathlib
for fp in ['lib/features/device_intelligence/services/pdf_certificate_generator.dart','lib/features/platform_v2/services/subscription_billing_center_engine.dart','lib/services/exports/consulting_export_service.dart']:
    p = pathlib.Path(fp); lines = p.read_text(encoding='utf-8').splitlines(True)
    p.write_text(''.join(l for l in lines if 'core/theme/app_theme.dart' not in l), encoding='utf-8')
    print('cleaned', fp)
