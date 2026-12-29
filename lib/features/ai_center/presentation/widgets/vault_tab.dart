// F2 family: docs/families/F2.md
import 'package:flutter/material.dart';

import '../../../../core/config/market_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/document_permissions.dart';
import '../../domain/enterprise_document.dart';
import '../../services/document_repository.dart';
import '../../services/knowledge_base_service.dart';
import 'document_editor_sheet.dart';

class DocumentVaultTab extends StatefulWidget {
  final TmgUserContext user;
  final MarketConfig market;
  final bool knowledgeBaseOnly;

  const DocumentVaultTab({
    super.key,
    required this.user,
    required this.market,
    this.knowledgeBaseOnly = false,
  });

  @override
  State<DocumentVaultTab> createState() => _DocumentVaultTabState();
}

class _DocumentVaultTabState extends State<DocumentVaultTab> {
  String _query = '';
  String _category = 'ALL';
  bool _starredOnly = false;
  bool _showRecycleBin = false;

  @override
  Widget build(BuildContext context) {
    final canSearch = widget.user.hasPermission(
      DocumentPermission.globalSearch,
    );
    final canDelete = widget.user.hasPermission(
      DocumentPermission.deleteDocuments,
    );
    final docs = KnowledgeBaseService.instance.searchDocuments(
      widget.user,
      query: _query,
      category: _category,
      approvedKnowledgeOnly: widget.knowledgeBaseOnly,
      starredOnly: _starredOnly,
      includeRecycleBin: !widget.knowledgeBaseOnly && _showRecycleBin,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canSearch) ...[
          TextField(
            decoration: InputDecoration(
              hintText: widget.knowledgeBaseOnly
                  ? 'Search approved SOPs, Policies & Training...'
                  : 'Global Search: title, SOPs, contracts, tags...',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...[
                'ALL',
                'Executive',
                'Legal',
                'HR',
                'Operations',
                'Finance',
              ].map(
                (cat) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(cat, style: const TextStyle(fontSize: 11)),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  ),
                ),
              ),
              if (!widget.knowledgeBaseOnly) ...[
                ChoiceChip(
                  label: const Text('Starred', style: TextStyle(fontSize: 11)),
                  selected: _starredOnly,
                  onSelected: (v) => setState(() => _starredOnly = v),
                ),
                if (canDelete) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text(
                      'Recycle Bin',
                      style: TextStyle(fontSize: 11),
                    ),
                    selected: _showRecycleBin,
                    onSelected: (v) => setState(() => _showRecycleBin = v),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (docs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _showRecycleBin ? 'Recycle Bin is empty.' : 'No documents match your current role permissions or search filter.',
              ),
            ),
          )
        else
          ...docs.map(
            (doc) => Card(
              child: ListTile(
                leading: Icon(
                  doc.documentStatus == DocumentWorkflowStatus.approved
                      ? Icons.verified
                      : Icons.description_outlined,
                  color: doc.documentStatus == DocumentWorkflowStatus.approved
                      ? TmgColors.statusGreen
                      : TmgColors.primaryNavy,
                ),
                title: Text(
                  doc.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '${doc.category} \u2022 ${doc.version} \u2022 ${doc.documentStatus.label} \u2022 ${doc.classification.label}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: _showRecycleBin
                    ? TextButton(
                        onPressed: () {
                          DocumentRepository.instance.restoreFromRecycleBin(
                            user: widget.user,
                            documentId: doc.id,
                          );
                          setState(() {});
                        },
                        child: const Text('Restore'),
                      )
                    : const Icon(Icons.open_in_new, size: 20),
                onTap: _showRecycleBin
                    ? null
                    : () => showEnterpriseDocumentSheet(
                        context: context,
                        user: widget.user,
                        document: doc,
                        market: widget.market,
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
