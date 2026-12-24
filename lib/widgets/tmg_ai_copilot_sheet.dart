import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/business_types.dart';
import '../core/theme/app_theme.dart';
import '../features/communications/presentation/communications_hub_screen.dart';
import '../features/enterprise/ai_executive_copilot_screen.dart';
import '../features/unified_agenda/presentation/unified_agenda_sheet.dart';
import '../models/ai_copilot_response.dart';
import '../services/analytics/tmg_ai_gateway_client.dart';
import '../services/analytics/tmg_ai_intent_router.dart';
import '../services/analytics/tmg_live_ai_service.dart';
import '../services/analytics/tmg_offline_feature_coach.dart';
import '../services/offline/tmg_store.dart';

class _CopilotMsg {
  final bool isUser;
  final String text;
  final CopilotResponse? structured;
  final bool isLiveOnline;
  final bool fromCache;
  final DateTime at;
  _CopilotMsg({
    required this.isUser,
    required this.text,
    this.structured,
    this.isLiveOnline = false,
    this.fromCache = false,
    required this.at,
  });
}

typedef CopilotReplyProvider = Future<AiCoPilotReply> Function({
  required TmgStore store,
  required String question,
  required List<AiChatTurn> history,
});

class TmgAiCopilotSheet extends StatefulWidget {
  final TmgStore store;
  final String? initialPrompt;
  final CopilotReplyProvider? replyProvider;

  const TmgAiCopilotSheet({
    super.key,
    required this.store,
    this.initialPrompt,
    this.replyProvider,
  });
  @override
  State<TmgAiCopilotSheet> createState() => _TmgAiCopilotSheetState();
}

class _TmgAiCopilotSheetState extends State<TmgAiCopilotSheet> {
  final _qCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_CopilotMsg> _history = [];
  bool _isThinking = false;
  bool? _lastReplyLiveOverride;
  bool? _lastReplyDemoOverride;

  String get _resolvedRole {
    if (widget.store.isPersonalWorkspace) return 'PERSONAL';
    final raw = (widget.store.currentUserRole ?? '').trim().toUpperCase();
    return raw.isEmpty ? 'GUEST' : raw;
  }

  @override
  void initState() {
    super.initState();
    _seedWelcomeMessage();
    TmgAiGatewayClient.refreshGatewayStatus().then((_) {
      if (mounted) setState(() {});
    });
    final seedPrompt = widget.initialPrompt?.trim() ?? '';
    if (seedPrompt.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _sendQuestion(seedPrompt);
        }
      });
    }
  }

  void _seedWelcomeMessage() {
    final role = _resolvedRole;
    final biz = widget.store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;
    final hasLiveKey =
        _lastReplyLiveOverride ??
        (TmgAiGatewayClient.isGatewayOnline &&
            TmgAiGatewayClient.isGeminiConfiguredOnServer);
    final welcome = switch (role) {
      'PERSONAL' =>
        'Hello ${biz.bossName}! I am Gemmie, your Personal Wealth, Vault & Agenda AI Assistant.\nAsk me to review your personal wallets, plan a monthly savings budget, or check your Unified Agenda & upcoming holidays.',
      'WORKER' =>
        'Hello ${widget.store.loggedInUserName}! I am your TMG POS & Sector Assistant for ${config.title}.\n'
            'Ask me how to scan barcodes, record sales, print/WhatsApp receipts, or handle customer questions.',
      'SUPERVISOR' || 'MANAGER' =>
        'Hello ${widget.store.loggedInUserName}! I am your TMG Operations & Inventory AI Advisor for ${biz.bossName}.\n'
            'Ask me about fast-moving stock, low-stock & expiry alerts, restock audits, or shift reconciliation.',
      'SUPPLIER' =>
        'Hello ${widget.store.currentSupplier?.name ?? 'Supplier'}! I am your TMG Supplier & Logistics Assistant.\n'
            'Ask me about client purchase orders, delivery status updates, or GPS drop-off navigation.',
      'ADMIN' =>
        'Welcome TMG Super Admin! I am your Enterprise Strategy & SaaS Operations AI Advisor.\n'
            'Ask me about fleet growth, multi-branch pricing strategy, tax & regulatory compliance, or GCC & international expansion.',
      'BOSS' || 'OWNER' =>
        'Hello ${biz.bossName}! I am your TMG Copilot — your intelligent business & everyday assistant for ${config.title}.\n'
            'Ask me to analyze this month\'s sales, explain profit margins, draft customer messages, or guide you through TMG.',
      _ => 'Welcome to TMG Copilot! Sign in to your business or staff account to unlock workspace analytics, or ask a general business question below.',
    };
    _history.add(
      _CopilotMsg(
        isUser: false,
        text: welcome,
        isLiveOnline: hasLiveKey,
        at: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _qCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendQuestion(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || _isThinking) return;
    setState(() {
      _qCtrl.clear();
      _history.add(
        _CopilotMsg(isUser: true, text: trimmed, at: DateTime.now()),
      );
      _isThinking = true;
    });
    _scrollToBottom();
    final priorTurns = _history.length <= 1
        ? <AiChatTurn>[]
        : _history
              .sublist(0, _history.length - 1)
              .map((m) => AiChatTurn(isUser: m.isUser, text: m.text))
              .toList();
    try {
      final reply = await (widget.replyProvider ?? TmgLiveAiService.askCoPilot)(
        store: widget.store,
        question: trimmed,
        history: priorTurns,
      );
      final structured = TmgAiIntentRouter.buildStructuredResponse(
        store: widget.store,
        question: trimmed,
        rawModelAnswer: reply.text,
      );
      if (!mounted) return;
      setState(() {
        _lastReplyLiveOverride = reply.isLiveOnline;
        _lastReplyDemoOverride = reply.isDemoMode;
        _history.add(
          _CopilotMsg(
            isUser: false,
            text: structured.type == CopilotResponseType.error
                ? structured.answer
                : reply.text,
            structured: structured,
            isLiveOnline: reply.isLiveOnline,
            fromCache: reply.fromCache,
            at: DateTime.now(),
          ),
        );
      });
    } catch (error) {
      debugPrint('TMG Copilot request failed: $error');
      if (!mounted) return;
      setState(() {
        _history.add(
          _CopilotMsg(
            isUser: false,
            text: 'TMG Copilot could not complete your request. Please try again.',
            at: DateTime.now(),
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isThinking = false;
        });
        _scrollToBottom();
      }
    }
  }

  bool _showAllSuggestions = false;

  Widget _buildFormattedAssistantBody(String rawText, {bool isError = false}) {
    final cleaned = rawText.trim();
    final splitIdx = cleaned.indexOf('\n### 2.');
    final primaryPart = splitIdx > 0
        ? cleaned.substring(0, splitIdx).trim()
        : cleaned;
    final secondaryPart = splitIdx > 0
        ? cleaned.substring(splitIdx + 1).trim()
        : '';

    List<Widget> renderLines(String block, {double bodySize = 13.5}) {
      final widgets = <Widget>[];
      for (final rawLine in block.split('\n')) {
        final line = rawLine.trim();
        if (line.isEmpty) {
          widgets.add(const SizedBox(height: 6));
          continue;
        }
        if (line.startsWith('### ')) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                line.substring(4).trim(),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isError ? TmgColors.statusRed : TmgColors.deepNavy,
                ),
              ),
            ),
          );
        } else {
          final displayLine = line.replaceAll('**', '');
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                displayLine,
                style: TextStyle(
                  fontSize: bodySize,
                  height: 1.45,
                  color: isError ? TmgColors.statusRed : TmgColors.textDark,
                ),
              ),
            ),
          );
        }
      }
      return widgets;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...renderLines(primaryPart, bodySize: 13.8),
        if (secondaryPart.isNotEmpty) ...[
          const SizedBox(height: 6),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 8),
              childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              dense: true,
              collapsedBackgroundColor: Colors.white.withValues(alpha: 0.7),
              backgroundColor: Colors.white.withValues(alpha: 0.9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              collapsedShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              title: const Text(
                'Shift Context & Security Guardrails',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.primaryNavy,
                ),
              ),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: renderLines(secondaryPart, bodySize: 12),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStructuredCard(CopilotResponse resp, String role) {
    final upperRole = role.toUpperCase();
    final isError = resp.type == CopilotResponseType.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isError
                ? Colors.red.shade50
                : TmgColors.primaryNavy.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isError
                  ? TmgColors.statusRed.withValues(alpha: 0.4)
                  : TmgColors.primaryNavy.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isError ? Icons.lock_outline : Icons.insights_rounded,
                size: 15,
                color: isError ? TmgColors.statusRed : TmgColors.primaryNavy,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  resp.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: isError
                        ? TmgColors.statusRed
                        : TmgColors.primaryNavy,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (resp.metrics.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: resp.metrics
                .map(
                  (m) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.indigo.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          m.label,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.black54,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.value,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
        ],
        _buildFormattedAssistantBody(resp.answer, isError: isError),
        if (resp.recommendations.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...resp.recommendations.map(
            (rec) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                  Expanded(
                    child: Text(rec, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (resp.sourceReferences.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Verified Source: ${resp.sourceReferences.join(' • ')}',
            style: const TextStyle(
              fontSize: 10,
              color: Colors.black54,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ActionChip(
                avatar: const Icon(
                  Icons.copy,
                  size: 13,
                  color: TmgColors.primaryNavy,
                ),
                label: const Text(
                  'Copy',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                ),
                visualDensity: VisualDensity.compact,
                backgroundColor: Colors.white,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: resp.answer));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copied to clipboard'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
              ),
              ...resp.actions.map(
                (act) => ActionChip(
                  avatar: Icon(
                    act.requiresApproval
                        ? Icons.send_to_mobile_outlined
                        : Icons.auto_awesome,
                    size: 13,
                    color: TmgColors.primaryNavy,
                  ),
                  label: Text(
                    act.label,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.white,
                  onPressed: () {
                    if (act.promptOrRoute == 'insert_composer') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              CommunicationsHubScreen(store: widget.store),
                        ),
                      );
                    } else if (act.promptOrRoute.startsWith('/')) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              AiExecutiveCopilotScreen(store: widget.store),
                        ),
                      );
                    } else {
                      _sendQuestion(act.promptOrRoute);
                    }
                  },
                ),
              ),
              if (upperRole == 'BOSS' ||
                  upperRole == 'OWNER' ||
                  upperRole == 'ADMIN')
                ActionChip(
                  avatar: const Icon(
                    Icons.analytics_outlined,
                    size: 13,
                    color: TmgColors.primaryNavy,
                  ),
                  label: const Text(
                    'Executive Briefing',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.white,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AiExecutiveCopilotScreen(store: widget.store),
                      ),
                    );
                  },
                ),
              if (upperRole == 'PERSONAL')
                ActionChip(
                  avatar: const Icon(
                    Icons.event_note_outlined,
                    size: 13,
                    color: TmgColors.primaryNavy,
                  ),
                  label: const Text(
                    'Open Agenda',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.white,
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => UnifiedAgendaSheet(store: widget.store),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = _resolvedRole;
    final biz = widget.store.activeBusiness;
    final hasLiveKey =
        _lastReplyLiveOverride ??
        (TmgAiGatewayClient.isGatewayOnline &&
            TmgAiGatewayClient.isGeminiConfiguredOnServer);
    final suggestions = TmgOfflineFeatureCoach.suggestedPrompts(
      role == 'GUEST' ? 'WORKER' : role,
      biz.businessType,
    );
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: TmgColors.accentGold,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TMG COPILOT V3 ($role)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        hasLiveKey
                            ? 'Live Gemini AI • Grounded Workspace Intelligence'
                            : ((_lastReplyDemoOverride ??
                                      widget.store.activeBusinessId
                                          .trim()
                                          .startsWith('demo'))
                                  ? 'Interactive Demo AI • Local Workspace & Sector Coach'
                                  : 'Offline App & Sector Coach'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Chip(
                    backgroundColor: hasLiveKey
                        ? TmgColors.statusGreen
                        : ((_lastReplyDemoOverride ??
                                  widget.store.activeBusinessId
                                      .trim()
                                      .startsWith('demo'))
                              ? Colors.amber.shade800
                              : TmgColors.primaryNavy),
                    label: Text(
                      hasLiveKey
                          ? 'LIVE'
                          : ((_lastReplyDemoOverride ??
                                    widget.store.activeBusinessId
                                        .trim()
                                        .startsWith('demo'))
                                ? 'DEMO'
                                : 'OFFLINE'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                IconButton(
                  tooltip: 'Communications Hub',
                  icon: const Icon(Icons.forum_outlined, size: 20),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            CommunicationsHubScreen(store: widget.store),
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Clear chat',
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: () {
                    TmgLiveAiService.clearSessionMemory();
                    setState(() {
                      _history.clear();
                      _seedWelcomeMessage();
                    });
                  },
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                itemCount: _history.length + (_isThinking ? 1 : 0),
                itemBuilder: (_, i) {
                  if (_isThinking && i == _history.length) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'TMG Copilot is analyzing...',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final msg = _history[i];
                  return Align(
                    alignment: msg.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(11),
                      constraints: BoxConstraints(
                        maxWidth: (MediaQuery.of(context).size.width * 0.86)
                            .clamp(280.0, 620.0),
                      ),
                      decoration: BoxDecoration(
                        color: msg.isUser
                            ? TmgColors.primaryNavy
                            : Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: msg.isUser
                          ? Text(
                              msg.text,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.white,
                              ),
                            )
                          : (msg.structured != null
                                ? _buildStructuredCard(msg.structured!, role)
                                : _buildFormattedAssistantBody(msg.text)),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'SUGGESTED PROMPTS OR ASK ANYTHING:',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 96),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ...(_showAllSuggestions ? suggestions : suggestions.take(3))
                        .map(
                          (s) => ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              s,
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () => _sendQuestion(s),
                          ),
                        ),
                    if (suggestions.length > 3)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          _showAllSuggestions
                              ? 'Show Less'
                              : 'More Suggestions (+${suggestions.length - 3})',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: TmgColors.primaryNavy,
                          ),
                        ),
                        onPressed: () => setState(
                          () => _showAllSuggestions = !_showAllSuggestions,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qCtrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _sendQuestion,
                    decoration: InputDecoration(
                      hintText: 'Ask TMG Copilot about sales, stock, help, or drafts...',
                      hintStyle: const TextStyle(fontSize: 12.5),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.accentGold,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _sendQuestion(_qCtrl.text),
                  child: const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
