import pathlib, re
# Engine: return raw body, formatting happens once in generator
p = pathlib.Path('lib/services/analytics/tmg_ai_tools_engine.dart'); s = p.read_text()
s = s.replace("import '../document_standards/enterprise_document_formatter.dart';\n", '')
s = re.sub(r"final formattedLive = EnterpriseDocumentFormatter\.formatDeliverable\(.*?\);\n", '', s, flags=re.S)
s = s.replace('output: formattedLive,', 'output: text,')
s = re.sub(r"final formattedOffline = EnterpriseDocumentFormatter\.formatDeliverable\(.*?\);\n", '', s, flags=re.S)
s = s.replace('output: formattedOffline,', 'output: rawOffline,')
p.write_text(s)

# Formatter: family-aware wrapper, score raw body only
p = pathlib.Path('lib/services/document_standards/enterprise_document_formatter.dart'); s = p.read_text()
s = s.replace("import 'document_branding_engine.dart';",
              "import 'ai_document_design_registry.dart';\nimport 'document_branding_engine.dart';")
s = s.replace('''    final preliminaryAssembly = [
      header,
      coverPage,
      snapshot,
      normalizedBody,
      initialVersionControl,
    ].join('\\n\\n');
    final score = DocumentQualityScorer.evaluate(
      slug: slug,
      content: preliminaryAssembly,
    );''',
'''    final design = AiDocumentDesignRegistry.bySlug(slug);
    final isPeople = design.family == AiDocFamily.people;
    final score = DocumentQualityScorer.evaluate(
      slug: slug,
      content: normalizedBody,
    );''')
s = s.replace('''    final assembledWithoutScore = [
      header,
      coverPage,
      snapshot,
      normalizedBody,
      finalVersionControl,
    ].join('\\n\\n');''',
'''    final assembledWithoutScore = [
      if (!isPeople) header,
      if (!isPeople) coverPage,
      if (design.family == AiDocFamily.board ||
          design.family == AiDocFamily.commercial ||
          design.family == AiDocFamily.audit)
        snapshot,
      normalizedBody,
      if (!isPeople) finalVersionControl,
    ].join('\\n\\n');''')
# initialVersionControl now unused
s = re.sub(r"    final initialVersionControl =\n.*?        \);\n", '', s, flags=re.S)
p.write_text(s); print('pipeline ok')
