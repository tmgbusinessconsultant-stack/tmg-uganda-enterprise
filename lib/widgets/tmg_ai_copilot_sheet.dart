import '../services/analytics/tmg_ai_gateway_client.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/business_types.dart';
import '../core/theme/app_theme.dart';
import '../services/analytics/tmg_live_ai_service.dart';
import '../services/analytics/tmg_offline_feature_coach.dart';
import '../services/offline/tmg_store.dart';

class _CopilotMsg {
  final bool isUser;
  final String text;
  final bool isLiveOnline;
  final bool fromCache;
  final DateTime at;
  _CopilotMsg({
    required this.isUser,
    required this.text,
    this.isLiveOnline = false,
    this.fromCache = false,
    required this.at,
  });
}

class TmgAiCopilotSheet extends StatefulWidget {
  final TmgStore store;
  final String? initialPrompt;
  const TmgAiCopilotSheet({super.key, required this.store, this.initialPrompt});
  @override
  State<TmgAiCopilotSheet> createState() => _TmgAiCopilotSheetState();
}

class _TmgAiCopilotSheetState extends State<TmgAiCopilotSheet> {
  final _qCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_CopilotMsg> _history = [];
  bool _isThinking = false;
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
    final role = widget.store.isPersonalWorkspace
        ? 'PERSONAL'
        : (widget.store.currentUserRole ?? 'BOSS');
    final biz = widget.store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;
    final hasLiveKey =
        TmgAiGatewayClient.isGatewayOnline &&
        TmgAiGatewayClient.isGeminiConfiguredOnServer;
    final welcome = switch (role) {
      'PERSONAL' =>
        'Hello ${biz.bossName}! I am Gemmie, your Personal Wealth, Vault & Agenda AI Assistant.\nAsk me to review your personal wallets, plan a monthly savings budget, or check your Unified Agenda & upcoming holidays.',
      'WORKER' =>
        'Hello ${widget.store.loggedInUserName}! I am your TMG POS & Sector Assistant for ${config.title}.\n'
            'Ask me how to scan barcodes, record sales, print/WhatsApp receipts, or handle customer questions.',
      'SUPERVISOR' =>
        'Hello ${widget.store.loggedInUserName}! I am your TMG Operations & Inventory AI Advisor for ${biz.bossName}.\n'
            'Ask me about fast-moving stock, low-stock & expiry alerts, restock audits, or shift reconciliation.',
      'SUPPLIER' =>
        'Hello ${widget.store.currentSupplier?.name ?? 'Supplier'}! I am your TMG Supplier & Logistics Assistant.\n'
            'Ask me about client purchase orders, delivery status updates, or GPS drop-off navigation.',
      'ADMIN' =>
        'Welcome TMG Super Admin! I am your Enterprise Strategy & SaaS Operations AI Advisor.\n'
            'Ask me about fleet growth, multi-branch pricing strategy, tax & regulatory compliance, or GCC & international expansion.',
      _ =>
        'Hello ${biz.bossName}! I am your TMG Senior Business & Power BI AI Consultant for ${config.title}.\n'
            'Ask me to analyze today\'s sales, net profit, low stock, peak rush hours, or draft supplier/staff messages.',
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

  Future _sendQuestion(String raw) async {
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
    final reply = await TmgLiveAiService.askCoPilot(
      store: widget.store,
      question: trimmed,
      history: priorTurns,
    );
    if (!mounted) return;
    setState(() {
      _isThinking = false;
      _history.add(
        _CopilotMsg(
          isUser: false,
          text: reply.text,
          isLiveOnline: reply.isLiveOnline,
          fromCache: reply.fromCache,
          at: DateTime.now(),
        ),
      );
    });
    _scrollToBottom();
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
    final role = widget.store.currentUserRole ?? 'BOSS';
    final biz = widget.store.activeBusiness;
    final hasLiveKey =
        TmgAiGatewayClient.isGatewayOnline &&
        TmgAiGatewayClient.isGeminiConfiguredOnServer;
    final suggestions = TmgOfflineFeatureCoach.suggestedPrompts(
      role,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TMG AI CO-PILOT ($role)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        hasLiveKey
                            ? 'Live Gemini AI + Offline Coach'
                            : 'Offline App & Sector Coach',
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
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: hasLiveKey
                      ? TmgColors.statusGreen
                      : TmgColors.primaryNavy,
                  label: Text(
                    hasLiveKey ? 'LIVE' : 'OFFLINE',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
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
                              'TMG AI is analyzing...',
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
                      constraints: const BoxConstraints(maxWidth: 360),
                      decoration: BoxDecoration(
                        color: msg.isUser
                            ? TmgColors.primaryNavy
                            : Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: msg.isUser
                            ? null
                            : () {
                                Clipboard.setData(
                                  ClipboardData(text: msg.text),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'AI reply copied to clipboard!',
                                    ),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!msg.isUser)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  msg.isLiveOnline
                                      ? (msg.fromCache
                                            ? 'TMG AI INSTANT GUIDE \u2022 TAP TO COPY'
                                            : 'TMG LIVE GEMINI AI \u2022 TAP TO COPY')
                                      : 'TMG OFFLINE SECTOR COACH \u2022 TAP TO COPY',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    color: msg.isLiveOnline
                                        ? TmgColors.statusGreen
                                        : TmgColors.primaryNavy,
                                  ),
                                ),
                              ),
                            Text(
                              msg.text,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: msg.isUser
                                    ? Colors.white
                                    : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'TAP A QUICK GUIDE OR ASK ANY QUESTION:',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 110),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: suggestions
                      .map(
                        (s) => ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(s, style: const TextStyle(fontSize: 11)),
                          onPressed: () => _sendQuestion(s),
                        ),
                      )
                      .toList(),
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
                      hintText: 'Ask TMG AI anything about your business...',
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
                FilledButton.icon(
                  onPressed: _isThinking
                      ? null
                      : () => _sendQuestion(_qCtrl.text),
                  icon: const Icon(Icons.send, size: 16),
                  label: const Text('Ask'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
