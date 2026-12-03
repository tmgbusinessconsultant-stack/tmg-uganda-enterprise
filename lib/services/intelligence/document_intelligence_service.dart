import '../../models/personal_finance_models.dart';

class VaultSearchHit {
  final TmgVaultDocument document;
  final double relevanceScore;
  final String matchedSnippet;
  final List<String> matchedFields;

  const VaultSearchHit({
    required this.document,
    required this.relevanceScore,
    required this.matchedSnippet,
    required this.matchedFields,
  });
}

class DocumentExtractionSummary {
  final String documentId;
  final String title;
  final String summary;
  final List<String> detectedAmounts;
  final List<String> detectedDates;
  final List<String> detectedReferences;

  const DocumentExtractionSummary({
    required this.documentId,
    required this.title,
    required this.summary,
    required this.detectedAmounts,
    required this.detectedDates,
    required this.detectedReferences,
  });
}

class DocumentIntelligenceService {
  /// Full-content ranked search across title, OCR extractedText, folder, and tags.
  static List<VaultSearchHit> searchFullContent({
    required List<TmgVaultDocument> documents,
    required String query,
    String folder = 'All',
    bool favoritesOnly = false,
  }) {
    final trimmed = query.trim();
    final tokens = trimmed
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final hits = <VaultSearchHit>[];
    for (final doc in documents) {
      if (favoritesOnly && !doc.isFavorite) continue;
      if (folder != 'All' && doc.folder.toLowerCase() != folder.toLowerCase()) {
        continue;
      }

      if (tokens.isEmpty) {
        hits.add(
          VaultSearchHit(
            document: doc,
            relevanceScore: doc.isFavorite ? 1.5 : 1.0,
            matchedSnippet: _buildSnippet(doc.extractedText, ''),
            matchedFields: const [],
          ),
        );
        continue;
      }

      double score = 0.0;
      final fields = <String>{};
      final titleLower = doc.title.toLowerCase();
      final ocrLower = doc.extractedText.toLowerCase();
      final folderLower = doc.folder.toLowerCase();
      final tagsLower = doc.tags.map((t) => t.toLowerCase()).toList();

      for (final tok in tokens) {
        if (titleLower.contains(tok)) {
          score += 4.0;
          fields.add('title');
        }
        if (tagsLower.any((t) => t.contains(tok))) {
          score += 3.0;
          fields.add('tags');
        }
        if (folderLower.contains(tok)) {
          score += 2.0;
          fields.add('folder');
        }
        if (ocrLower.contains(tok)) {
          score += 2.5;
          fields.add('ocr_text');
        }
      }

      if (score > 0) {
        if (doc.isFavorite) score += 0.5;
        hits.add(
          VaultSearchHit(
            document: doc,
            relevanceScore: score,
            matchedSnippet: _buildSnippet(doc.extractedText, tokens.first),
            matchedFields: fields.toList(),
          ),
        );
      }
    }

    hits.sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));
    return hits;
  }

  static DocumentExtractionSummary analyzeDocument(TmgVaultDocument doc) {
    final text = doc.extractedText.trim();
    final amounts = RegExp(
      r'(?:usd|ugx|qar|eur|gbp|\$|\u20AC|\u00A3)\s*[0-9]+(?:,[0-9]{3})*(?:\.[0-9]{1,2})?|[0-9]+(?:,[0-9]{3})*(?:\.[0-9]{1,2})?\s*(?:usd|ugx|qar|eur|gbp)\b',
      caseSensitive: false,
    ).allMatches(text).map((m) => m.group(0)!.trim()).toSet().toList();

    final dates = RegExp(
      r'\b(?:\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}/\d{2,4}|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s+\d{1,2},?\s+\d{4})\b',
      caseSensitive: false,
    ).allMatches(text).map((m) => m.group(0)!.trim()).toSet().toList();

    final refs = RegExp(
      r'\b(?:inv|ref|receipt|ticket|order|no)[#:\-\s]*([a-z0-9\-]{4,})\b',
      caseSensitive: false,
    ).allMatches(text).map((m) => m.group(0)!.trim()).toSet().toList();

    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final summary = lines.isEmpty
        ? '${doc.title} (${doc.folder}) - No OCR text extracted yet.'
        : lines.take(2).join(' | ');

    return DocumentExtractionSummary(
      documentId: doc.id,
      title: doc.title,
      summary: summary,
      detectedAmounts: amounts,
      detectedDates: dates,
      detectedReferences: refs,
    );
  }

  static String _buildSnippet(String text, String token) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.isEmpty) return '';
    if (token.isEmpty) {
      return clean.length <= 90 ? clean : '${clean.substring(0, 87)}...';
    }
    final idx = clean.toLowerCase().indexOf(token.toLowerCase());
    if (idx == -1) {
      return clean.length <= 90 ? clean : '${clean.substring(0, 87)}...';
    }
    final start = (idx - 30).clamp(0, clean.length);
    final end = (idx + token.length + 50).clamp(0, clean.length);
    final prefix = start > 0 ? '...' : '';
    final suffix = end < clean.length ? '...' : '';
    return '$prefix${clean.substring(start, end)}$suffix';
  }
}
