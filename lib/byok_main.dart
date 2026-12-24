import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/config/buyer_backend_config.dart';
import 'core/config/market_config.dart';
import 'core/theme/app_theme.dart';
import 'features/ai_marketing_studio/domain/contracts/marketing_workspace.dart';
import 'features/ai_marketing_studio/presentation/widgets/marketing_studio_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  final workspace = BuyerMarketingWorkspaceAdapter(
    businessId: const String.fromEnvironment(
      'FIREBASE_PROJECT_ID',
      defaultValue: 'buyer_workspace_default',
    ),
    businessName: BuyerBackendConfig.appBrandName,
    currencyCode: BuyerBackendConfig.defaultCurrencyCode,
    userId: 'buyer_operator_pending_auth',
    userRoleCode: 'CREATOR',
    canGenerateCampaign: true,
    canApproveCampaign: false,
  );
  runApp(TmgByokMarketingApp(workspace: workspace));
}

class TmgByokMarketingApp extends StatelessWidget {
  final MarketingWorkspace workspace;

  const TmgByokMarketingApp({super.key, required this.workspace});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: BuyerBackendConfig.appBrandName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: TmgColors.primaryNavy,
      ),
      home: Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: Colors.white,
          title: Text(BuyerBackendConfig.appBrandName),
        ),
        body: SingleChildScrollView(
          child: MarketingStudioTab(
            workspace: workspace,
            market: MarketConfig.globalConfig,
          ),
        ),
      ),
    );
  }
}
