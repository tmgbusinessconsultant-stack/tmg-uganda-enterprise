import pathlib
p=pathlib.Path('lib/features/ai_marketing_studio/data/services/marketing_export_service.dart');c=p.read_text(encoding='utf-8')
c=c.replace("required MarketConfig marketConfig,\n  }) {\n    final content","required MarketConfig marketConfig,\n    SupportedLanguage language = SupportedLanguage.english,\n  }) {\n    final content",1)
p.write_text(c,encoding='utf-8')
