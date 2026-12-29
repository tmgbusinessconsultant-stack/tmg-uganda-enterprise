import 'document_quality_scorer.dart';

enum DocumentReleaseDecision {
  clientReady('Client Ready'),
  draftOnly('Draft Only');

  final String label;
  const DocumentReleaseDecision(this.label);
}

class DocumentReleaseGate {
  static DocumentReleaseDecision evaluate(DocumentQualityScore score) {
    if (score.hasCriticalDefect || score.overallScore < score.threshold) {
      return DocumentReleaseDecision.draftOnly;
    }
    return DocumentReleaseDecision.clientReady;
  }

  static bool isClientReady(DocumentQualityScore score) =>
      evaluate(score) == DocumentReleaseDecision.clientReady;
}
