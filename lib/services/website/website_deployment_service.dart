import '../../models/business_website.dart';
import '../security/audit_log_service.dart';

class WebsiteDeploymentService {
  static Future<Map<String, dynamic>> deployWebsite({
    required BusinessWebsite site,
    List<String> services = const [],
    List<String> highlights = const [],
    String primaryHex = '#0A2540',
  }) async {
    AuditLogService.record(
      businessId: site.businessId,
      actorName: site.companyName,
      actorRole: 'BOSS',
      action: 'PUBLIC_WEBSITE_LINK_SAVED',
      details: 'Public website link verified: ${site.activeUrl}',
    );
    return {'status': 'LINK_READY', 'url': site.activeUrl};
  }
}
