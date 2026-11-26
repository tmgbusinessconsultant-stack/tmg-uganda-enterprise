import '../../platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/config/market_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/offline/tmg_store.dart';
import '../domain/document_permissions.dart';
import '../services/document_repository.dart';
import 'widgets/audit_tab.dart';
import 'widgets/generator_tab.dart';
import 'widgets/vault_tab.dart';

class TmgAiCenterScreen extends StatefulWidget {
  final TmgStore store;
  const TmgAiCenterScreen({super.key, required this.store});

  @override
  State<TmgAiCenterScreen> createState() => _TmgAiCenterScreenState();
}

class _TmgAiCenterScreenState extends State<TmgAiCenterScreen> {
  final _repo = DocumentRepository.instance;
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    _repo.ensureHydrated();
    final user = TmgUserContext.fromStore(widget.store);
    if (!user.hasPermission(DocumentPermission.createDocuments)) {
      _activeTab = 1;
    }
  }

  MarketConfig get _market =>
      widget.store.isGlobalMarket ? MarketConfig.globalConfig : MarketConfig.ugandaConfig;

  @override
  Widget build(BuildContext context) {
    final user = TmgUserContext.fromStore(widget.store);
    final canCreate = user.hasPermission(DocumentPermission.createDocuments);
    final canAudit = user.hasPermission(DocumentPermission.globalSearch);

    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              canCreate ? 'TMG AI CENTER & ENTERPRISE DOCUMENT CLOUD' : 'MY DOCUMENTS & COMPANY KNOWLEDGE BASE',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy),
            ),
            Text(
              'Workspace: ${widget.store.activeBusiness.bossName} \u2022 Role: ${user.roleCode}',
              style: const TextStyle(fontSize: 11.5, color: Colors.black54),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (canCreate) ...[
                    ChoiceChip(
                      label: const Text('AI Generators'),
                      selected: _activeTab == 0,
                      onSelected: (_) => setState(() => _activeTab = 0),
                    ),
                    const SizedBox(width: 6),
                  ],
                  ChoiceChip(
                    label: Text(canCreate ? 'Document Vault' : 'Assigned Docs'),
                    selected: _activeTab == 1,
                    onSelected: (_) => setState(() => _activeTab = 1),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Knowledge Base'),
                    selected: _activeTab == 2,
                    onSelected: (_) => setState(() => _activeTab = 2),
                  ),
                  if (canAudit) ...[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('Audit Trail'),
                      selected: _activeTab == 3,
                      onSelected: (_) => setState(() => _activeTab = 3),
                    ),
                  ],
                  if (canCreate) ...[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('Marketplace'),
                      selected: _activeTab == 4,
                      onSelected: (_) => setState(() => _activeTab = 4),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_activeTab == 0 && canCreate)
              AiGeneratorTab(
                store: widget.store,
                user: user,
                market: _market,
                onDocumentCreated: () => setState(() => _activeTab = 1),
              )
            else if (_activeTab == 1)
              DocumentVaultTab(user: user, market: _market, knowledgeBaseOnly: false)
            else if (_activeTab == 2)
              DocumentVaultTab(user: user, market: _market, knowledgeBaseOnly: true)
            else if (_activeTab == 4 && canCreate)
              P3MarketplaceGrowthTab(
                store: widget.store,
                user: user,
                market: _market,
                onDocumentCloned: () => setState(() => _activeTab = 1),
              )
            else
              DocumentAuditTab(user: user),
          ],
        );
      },
    );
  }
}
