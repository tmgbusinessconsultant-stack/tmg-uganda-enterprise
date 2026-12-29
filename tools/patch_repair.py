import pathlib
p = pathlib.Path('lib/services/analytics/tmg_ai_tools_engine.dart'); s = p.read_text()
s = s.replace("import 'tmg_ai_gateway_client.dart';",
              "import '../document_standards/document_quality_scorer.dart';\nimport 'tmg_ai_gateway_client.dart';")
s = s.replace('''          return AiToolExecutionResult(
            slug: tool.slug,
            title: tool.title,
            output: text,
            usedLiveGemini: true,
          );''',
'''          var body = text;
          final score = DocumentQualityScorer.evaluate(
            slug: tool.slug,
            content: body,
          );
          if (score.criticalIssues.isNotEmpty) {
            try {
              final repair = await TmgAiGatewayClient.generateText(
                businessId: cleanBizId,
                model: 'gemini-2.5-flash',
                prompt:
                    'Original brief: $cleanInput\\n\\n'
                    'Draft missing these critical sections: '
                    '${score.criticalIssues.join('; ')}.\\n'
                    'Write ONLY the missing numbered sections, '
                    'professional, no invented figures, label assumptions.',
                workspaceRole: cleanRole,
                systemInstruction:
                    '${tool.systemPrompt}\\n\\n$globalPromptStandards',
                timeout: const Duration(seconds: 45),
              );
              if (repair != null && repair.trim().isNotEmpty) {
                final merged = '$body\\n\\n${repair.trim()}';
                final rescored = DocumentQualityScorer.evaluate(
                  slug: tool.slug,
                  content: merged,
                );
                if (rescored.overallScore > score.overallScore) {
                  body = merged;
                }
              }
            } catch (_) {
              // Keep original draft; gate will mark Draft Only.
            }
          }
          return AiToolExecutionResult(
            slug: tool.slug,
            title: tool.title,
            output: body,
            usedLiveGemini: true,
          );''')
p.write_text(s); print('repair ok')
