import 'dart:convert';
import 'dart:typed_data';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/business_website.dart';
import '../security/audit_log_service.dart';

class WebsiteGeneratorService {
  static const String _boxName = 'business_websites';
  static final List<BusinessWebsite> _exportedSites = [];

  static List<BusinessWebsite> get exportedSites =>
      List.unmodifiable(_exportedSites);

  // Backwards-compat alias - old code used publishedSites
  static List<BusinessWebsite> get publishedSites => exportedSites;

  static Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box(_boxName);
    return Hive.openBox(_boxName);
  }

  static Future<void> loadFromDisk() async {
    try {
      final box = await _openBox();
      _exportedSites.clear();
      for (final raw in box.values) {
        if (raw is Map) {
          _exportedSites.add(
            BusinessWebsite.fromMap(Map<String, dynamic>.from(raw)),
          );
        } else if (raw is String && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            _exportedSites.add(BusinessWebsite.fromMap(decoded));
          }
        }
      }
      _exportedSites.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (_) {
      // Offline-safe fallback when Hive is not yet initialized in pure unit tests
    }
  }

  static Future<void> _saveSiteToDisk(BusinessWebsite site) async {
    try {
      final box = await _openBox();
      await box.put(site.id, jsonEncode(site.toMap()));
    } catch (_) {
      // Safe fallback in headless tests
    }
  }

  static String slugify(String raw) {
    final clean = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return clean.isEmpty ? 'enterprise-site' : clean;
  }

  static String renderStandaloneHtml({
    required BusinessWebsite site,
    required List<String> services,
    required List<String> highlights,
    required String primaryHex,
  }) {
    final waDigits = site.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final waText = Uri.encodeComponent(
      'Hello ${site.companyName}, I visited your website (${site.activeUrl}).',
    );
    final waHref =
        waDigits.isNotEmpty ? 'https://wa.me/$waDigits?text=$waText' : '#contact';

    final serviceCardsHtml = services
        .map(
          (s) => '''
          <div class="card">
            <h3>${_esc(s)}</h3>
            <p>Enterprise-grade ${_esc(site.industry.toLowerCase())} delivery backed by verified quality standards.</p>
          </div>''',
        )
        .join('\n');

    final statsHtml =
        highlights.map((h) => '<span class="pill">${_esc(h)}</span>').join('\n');

    return '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${_esc(site.companyName)} - Official Website</title>
  <meta name="description" content="${_esc(site.heroSubtitle)}" />
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; color: #0f172a; background: #f8fafc; line-height: 1.6; }
    header { background: $primaryHex; color: #ffffff; padding: 18px 6%; display: flex; justify-content: space-between; align-items: center; border-bottom: 2px solid #d4af37; }
    header .brand { font-weight: 900; font-size: 1.2rem; letter-spacing: 0.4px; }
    header nav a { color: #e2e8f0; text-decoration: none; margin-left: 18px; font-size: 0.9rem; font-weight: 600; }
    .hero { background: linear-gradient(135deg, $primaryHex 0%, #091526 100%); color: #ffffff; padding: 72px 6%; text-align: left; }
    .badge { display: inline-block; background: rgba(212,175,55,0.18); color: #facc15; border: 1px solid #d4af37; padding: 4px 12px; border-radius: 999px; font-size: 0.78rem; font-weight: 800; margin-bottom: 16px; }
    .hero h1 { font-size: 2.35rem; font-weight: 900; max-width: 760px; margin-bottom: 14px; line-height: 1.2; }
    .hero p { color: #cbd5e1; max-width: 680px; font-size: 1.05rem; margin-bottom: 26px; }
    .cta-row { display: flex; flex-wrap: wrap; gap: 12px; }
    .btn-primary { background: #d4af37; color: #0a192f; padding: 13px 24px; border-radius: 10px; text-decoration: none; font-weight: 800; }
    .btn-outline { border: 1.5px solid #ffffff; color: #ffffff; padding: 13px 24px; border-radius: 10px; text-decoration: none; font-weight: 700; }
    .section { padding: 56px 6%; max-width: 1180px; margin: 0 auto; }
    .section h2 { font-size: 1.65rem; font-weight: 900; color: #0a192f; margin-bottom: 18px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(230px, 1fr)); gap: 18px; }
    .card { background: #ffffff; border: 1px solid #e2e8f0; border-radius: 14px; padding: 22px; box-shadow: 0 4px 14px rgba(15,23,42,0.04); }
    .card h3 { color: #0a192f; font-size: 1.05rem; margin-bottom: 8px; }
    .card p { color: #475569; font-size: 0.9rem; }
    .pill { display: inline-block; background: #ecfdf5; color: #065f46; border: 1px solid #a7f3d0; padding: 6px 14px; border-radius: 999px; font-weight: 700; font-size: 0.84rem; margin: 4px 8px 4px 0; }
    .contact-box { background: #0a192f; color: #ffffff; border-radius: 16px; padding: 32px; margin-top: 24px; }
    footer { text-align: center; padding: 24px; color: #64748b; font-size: 0.85rem; border-top: 1px solid #e2e8f0; }
  </style>
</head>
<body>
  <header>
    <div class="brand">${_esc(site.companyName)}</div>
    <nav>
      <a href="#services">Services</a>
      <a href="#highlights">Why Us</a>
      <a href="#contact">Contact</a>
    </nav>
  </header>
  <section class="hero">
    <div class="badge">${_esc(site.industry.toUpperCase())} - SSL READY</div>
    <h1>${_esc(site.heroTitle)}</h1>
    <p>${_esc(site.heroSubtitle)}</p>
    <div class="cta-row">
      <a class="btn-primary" href="$waHref">Chat on WhatsApp</a>
      <a class="btn-outline" href="#services">Explore Services</a>
    </div>
  </section>
  <section id="services" class="section">
    <h2>Core Solutions &amp; Offerings</h2>
    <div class="grid">
      $serviceCardsHtml
    </div>
  </section>
  <section id="highlights" class="section">
    <h2>Verified Performance Highlights</h2>
    $statsHtml
    <div id="contact" class="contact-box">
      <h2 style="color:#ffffff;">Contact ${_esc(site.companyName)}</h2>
      ${site.phone.isNotEmpty ? '<p>Phone / WhatsApp: ${_esc(site.phone)}</p>' : ''}
      ${site.email.isNotEmpty ? '<p>Email: ${_esc(site.email)}</p>' : ''}
      ${site.address.isNotEmpty ? '<p>Location: ${_esc(site.address)}</p>' : ''}
      <p>Target Domain: <a href="${_esc(site.activeUrl)}">${_esc(site.activeUrl)}</a></p>
    </div>
  </section>
  <footer>
    <p>&copy; ${DateTime.now().year} ${_esc(site.companyName)}. Exported via TMG Website Export Studio.</p>
  </footer>
</body>
</html>''';
  }

  static Future<BusinessWebsite> generateAndExportHtml({
    required BusinessWebsite site,
    required List<String> services,
    required List<String> highlights,
    required String primaryHex,
    bool triggerShareSheet = true,
  }) async {
    _exportedSites.removeWhere((s) => s.id == site.id);
    _exportedSites.insert(0, site);
    await _saveSiteToDisk(site);

    final html = renderStandaloneHtml(
      site: site,
      services: services,
      highlights: highlights,
      primaryHex: primaryHex,
    );

    await AuditLogService.record(
      actorRole: 'BOSS',
      actorName: site.companyName,
      businessId: site.businessId,
      action: AuditEvents.websiteExported,
      details: 'Exported HTML5 website package for ${site.companyName} (${site.activeUrl})',
    );

    if (triggerShareSheet) {
      final bytes = Uint8List.fromList(utf8.encode(html));
      final fileName = '${slugify(site.companyName)}_index.html';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'text/html', name: fileName)],
          subject: '${site.companyName} - Ready-to-Deploy HTML5 Website ($fileName)',
        ),
      );
    }

    return site;
  }

  // Backwards-compat alias - old callers used publishAndExportHtml
  static Future<BusinessWebsite> publishAndExportHtml({
    required BusinessWebsite site,
    required List<String> services,
    required List<String> highlights,
    required String primaryHex,
    bool triggerShareSheet = true,
  }) =>
      generateAndExportHtml(
        site: site,
        services: services,
        highlights: highlights,
        primaryHex: primaryHex,
        triggerShareSheet: triggerShareSheet,
      );

  static String _esc(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }
}
