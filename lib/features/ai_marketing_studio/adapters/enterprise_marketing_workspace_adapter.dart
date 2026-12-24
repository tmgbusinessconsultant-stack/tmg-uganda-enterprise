import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/contracts/marketing_workspace.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

class EnterpriseMarketingWorkspaceAdapter implements MarketingWorkspace {
  final TmgStore store;
  final TmgUserContext user;

  const EnterpriseMarketingWorkspaceAdapter({
    required this.store,
    required this.user,
  });

  @override
  String get businessId => user.businessId.trim().isNotEmpty
      ? user.businessId.trim()
      : store.activeBusiness.id.trim();

  @override
  String get businessName {
    final boss = store.activeBusiness.bossName.trim();
    if (boss.isNotEmpty) return boss;
    return store.activeBusiness.id;
  }

  @override
  String get contactPhone => store.activeBusiness.phone.trim();

  @override
  String get branchId {
    final raw = (user.branchId ?? '').trim();
    return raw.isNotEmpty ? raw : 'main';
  }

  @override
  String get currencyCode => store.activeBusiness.currencyCode;

  @override
  String get userId => user.userId;

  @override
  String get userRoleCode => user.roleCode;

  @override
  bool get canGenerateCampaign =>
      user.hasPermission(DocumentPermission.createDocuments) ||
      user.hasPermission(DocumentPermission.editDocuments);

  @override
  bool get canApproveCampaign =>
      user.hasPermission(DocumentPermission.approveDocuments);

  @override
  List<CatalogItemModel> get catalogProducts {
    final biz = businessId;
    return store.allCatalogItems
        .where((item) => item.businessId == biz)
        .toList();
  }

  @override
  String? checkAiGenerationQuota() =>
      TmgPlatformV2Service.instance.checkAiGenerationQuota();

  @override
  void recordAiGenerated() {
    try {
      TmgPlatformV2Service.instance.recordAiGenerated();
    } catch (_) {}
  }
}
