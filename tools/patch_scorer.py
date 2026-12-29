import pathlib, re
p = pathlib.Path('lib/services/document_standards/document_quality_scorer.dart')
s = p.read_text()
if 'ai_document_design_registry' not in s:
    s = "import 'ai_document_design_registry.dart';\n" + s
s2 = re.sub(r'  static List<String> _requiredKeywordsFor\(String slug\) \{.*?\n  \}\n',
            '  static List<String> _requiredKeywordsFor(String slug) =>\n      AiDocumentDesignRegistry.bySlug(slug).requiredSections;\n',
            s, flags=re.S)
print('changed', s2 != s)
p.write_text(s2)
