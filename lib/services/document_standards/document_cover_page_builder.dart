class DocumentCoverPageBuilder {
  static String buildCoverPage({
    required String title,
    required String clientOrganization,
    required String preparedFor,
    required String classification,
    required String documentId,
    required String formattedDate,
  }) {
    final cleanTitle = title.toUpperCase();
    return '''

$cleanTitle

Company / Organization: $clientOrganization
Prepared For: $preparedFor
Prepared By: TMG Enterprise AI Studio
Date: $formattedDate
Document ID: $documentId
Classification: $classification
================================================================================''';
  }
}
