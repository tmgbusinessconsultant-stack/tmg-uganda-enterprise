import pathlib
p = pathlib.Path('lib/features/ai_center/services/quill_pdf_export_service.dart'); s = p.read_text()
s = s.replace('''    final effectiveWatermark = resolveEffectiveWatermark(
      customWatermarkOverride: customWatermarkOverride,
    );''',
'''    final isDraftOnly = document.qualityGate == 'Draft Only';
    final effectiveWatermark = isDraftOnly
        ? 'DRAFT - NOT CLIENT READY'
        : resolveEffectiveWatermark(
            customWatermarkOverride: customWatermarkOverride,
          );''')
s = s.replace("'Status: ${document.documentStatus.label}'",
              "'Status: ${document.documentStatus.label}${document.qualityGate == null ? '' : ' | ${document.qualityGate} ${document.qualityScore ?? ''}/100'}'")
s = s.replace("'Currency: ${document.localeSettings.currencyCode} | Exported: $exportedUtc UTC'",
              "'${document.aiSlug ?? document.category} | Currency: ${document.localeSettings.currencyCode} | Exported: $exportedUtc UTC'")
p.write_text(s); print('pdf gate ok')
