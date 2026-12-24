import '../../../../models/catalog_item_model.dart';

abstract class MarketingWorkspace {
  String get businessId;
  String get businessName;
  String get contactPhone;
  String get branchId;
  String get currencyCode;
  String get userId;
  String get userRoleCode;

  bool get canGenerateCampaign;
  bool get canApproveCampaign;

  List<CatalogItemModel> get catalogProducts;

  String? checkAiGenerationQuota();
  void recordAiGenerated();
}

class BuyerMarketingWorkspaceAdapter implements MarketingWorkspace {
  @override
  final String businessId;
  @override
  final String businessName;
  @override
  final String contactPhone;
  @override
  final String branchId;
  @override
  final String currencyCode;
  @override
  final String userId;
  @override
  final String userRoleCode;
  @override
  final bool canGenerateCampaign;
  @override
  final bool canApproveCampaign;
  @override
  final List<CatalogItemModel> catalogProducts;

  int _generatedCount = 0;
  final int maxDailyGenerations;

  BuyerMarketingWorkspaceAdapter({
    required this.businessId,
    required this.businessName,
    this.contactPhone = '',
    this.branchId = 'main',
    this.currencyCode = 'USD',
    required this.userId,
    required this.userRoleCode,
    this.canGenerateCampaign = true,
    this.canApproveCampaign = false,
    this.catalogProducts = const <CatalogItemModel>[],
    this.maxDailyGenerations = 100,
  });

  @override
  String? checkAiGenerationQuota() {
    if (_generatedCount >= maxDailyGenerations) {
      return 'Daily AI campaign quota ($maxDailyGenerations) reached for this workspace.';
    }
    return null;
  }

  @override
  void recordAiGenerated() {
    _generatedCount++;
  }
}
