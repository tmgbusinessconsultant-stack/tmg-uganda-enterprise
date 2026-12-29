enum CopilotResponseType {
  generalKnowledge,
  businessIntelligence,
  financialAnalysis,
  tmgSystemHelp,
  everydayAssistance,
  documentGeneration,
  authorizedAction,
  error,
}

class CopilotMetricTile {
  final String label;
  final String value;
  final String? deltaLabel;

  const CopilotMetricTile({
    required this.label,
    required this.value,
    this.deltaLabel,
  });
}

class CopilotActionChip {
  final String id;
  final String label;
  final String promptOrRoute;
  final bool requiresApproval;

  const CopilotActionChip({
    required this.id,
    required this.label,
    required this.promptOrRoute,
    this.requiresApproval = false,
  });
}

class CopilotResponse {
  final CopilotResponseType type;
  final String title;
  final String answer;
  final List<CopilotMetricTile> metrics;
  final List<String> recommendations;
  final List<String> sourceReferences;
  final List<CopilotActionChip> actions;
  final bool requiresVerification;
  final bool isGroundedInRecords;

  const CopilotResponse({
    required this.type,
    required this.title,
    required this.answer,
    this.metrics = const [],
    this.recommendations = const [],
    this.sourceReferences = const [],
    this.actions = const [],
    this.requiresVerification = false,
    this.isGroundedInRecords = false,
  });
}
