import 'document_quality_scorer.dart';

enum DocumentReleaseDecision {
  clientReady('Client Ready'),
  draftOnly('Draft Only');

  final String label;
  const DocumentReleaseDecision(this.label);
}

class DocumentReleaseGate {
  static const int minimumClientReadyScore = 85;

  static DocumentReleaseDecision evaluate(DocumentQualityScore score) {
    if (score.hasCriticalDefect || score.overallScore < minimumClientReadyScore) {
      return DocumentReleaseDecision.draftOnly;
    }
    return DocumentReleaseDecision.clientReady;
  }

  static bool isClientReady(DocumentQualityScore score) {
    return evaluate(score) == DocumentReleaseDecision.clientReady;
  }
}
