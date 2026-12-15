class DocumentVersioningEngine {
  static String formatDate(DateTime date) {
    const months = <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final day = date.day.toString().padLeft(2, '0');
    final month = months[date.month - 1];
    return '$day $month ${date.year}';
  }

  static String buildVersionControlBlock({
    required String documentId,
    required String ownerRole,
    required DateTime generatedAt,
    String version = '1.0',
    int revision = 0,
    String status = 'Draft',
    String approvalStatus = 'Pending',
  }) {
    final dateStr = formatDate(generatedAt);
    return '''

DOCUMENT CONTROL & VERSION HISTORY

Document ID: $documentId
Version: $version
Revision: $revision
Status: $status
Owner / Author: $ownerRole ($dateStr)
Generated: $dateStr
Last Modified: $dateStr
Approval Status: $approvalStatus
Authorized Sign-Off: __________________________   Date: ____________________
--------------------------------------------------------------------------------''';
  }
}
