import 'package:material_ui/material_ui.dart';
import '../core/constants/business_types.dart';
import '../core/theme/app_theme.dart';
import '../services/analytics/tmg_live_ai_service.dart';
import '../services/analytics/tmg_offline_feature_coach.dart';
import '../services/offline/tmg_store.dart';

class _CopilotMsg {
  final bool isUser;
  final String text;
  final bool isLiveOnline;
  final DateTime at;

  _CopilotMsg({
    required this.isUser,
    required this.text,
    this.isLiveOnline = false,
    required this.at,
  });
}

class TmgAiCopilotSheet extends StatefulWidget {
  final TmgStore store;
  const TmgAiCopilotSheet({super.key, required this.store});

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
    final role = widget.store.currentUserRole ?? 'BOSS';
    final biz = widget.store.activeBusiness;
    final config = BusinessTypeConfig.configs[biz.businessType]!;
    final hasLiveKey = widget.store.geminiApiKey.trim().isNotEmpty;

    final welcome = switch (role) {
      'WORKER' =>
        'Hello ${widget.store.loggedInUserName}! I am your TMG POS & Sector Assistant for ${config.title}.\n'
            'Ask me how to scan barcodes, apply discounts, print receipts, close the shop (24h rule), send photos/voice notes to Owner, or check branch stock.',
      'SUPERVISOR' =>
        'Hello ${widget.store.loggedInUserName.isEmpty ? "Supervisor" : widget.store.loggedInUserName}! I am your TMG Operations & Stock Rate AI Advisor for ${config.title}.\n'
            'Ask me about fast-moving goods, stock turnover rates, low-stock & expiry alerts, restock adjustments, branch transfers, credit approvals, or shift cash reconciliation.',
      'SUPPLIER' =>
        'Hello! I am your TMG Supplier & Logistics AI Assistant.\n'
            'Ask me how to confirm purchase orders, update delivery status, share live GPS drop-off location, or reset your 6-digit Supplier PIN.',
      'ADMIN' =>
        'Hello TMG Super Admin! I am your HQ Fleet & Operations AI.\n'
            'Ask me how to onboard clients, verify MoMo receipts, set 30-day price notices, configure Live Gemini AI, or draft client reminders.',
      _ =>
        'Hello ${biz.bossName}! I am your TMG Business & Power BI AI Consultant for ${config.title}.\n'
            'Ask me how to use any feature in your ${config.title} workspace, manage staff PINs, analyze profit margins, or review branch & expiry alerts.',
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

  Future<void> _ask(String prompt) async {
    final clean = prompt.trim();
    if (clean.isEmpty || _isThinking) return;

    setState(() {
      _history.add(_CopilotMsg(isUser: true, text: clean, at: DateTime.now()));
      _isThinking = true;
      _qCtrl.clear();
    });
    _scrollToBottom();

    final reply = await TmgLiveAiService.askCoPilot(
      store: widget.store,
      question: clean,
    );

    if (!mounted) return;
    setState(() {
      _isThinking = false;
      _history.add(
        _CopilotMsg(
          isUser: false,
          text: reply.text,
          isLiveOnline: reply.isLiveOnline,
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
    final hasLiveKey = widget.store.geminiApiKey.trim().isNotEmpty;
    final suggestions = TmgOfflineFeatureCoach.suggestedPrompts(role, biz.businessType);

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.84,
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
                const Icon(Icons.auto_awesome, color: TmgColors.accentGold, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TMG AI CO-PILOT ($role)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        hasLiveKey
                            ? 'Hybrid Mode: Live Gemini AI + Offline Sector Coach'
                            : '100% Offline App & Sector Coach Active',
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                Chip(
                  backgroundColor: hasLiveKey ? TmgColors.statusGreen : TmgColors.primaryNavy,
                  label: Text(
                    hasLiveKey ? 'LIVE + OFFLINE' : 'OFFLINE READY',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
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
                            Text('TMG AI is analyzing...', style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    );
                  }

                  final msg = _history[i];
                  return Align(
                    alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(11),
                      constraints: const BoxConstraints(maxWidth: 350),
                      decoration: BoxDecoration(
                        color: msg.isUser ? TmgColors.primaryNavy : Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!msg.isUser)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                msg.isLiveOnline ? 'TMG LIVE GEMINI AI' : 'TMG OFFLINE SECTOR COACH',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: msg.isLiveOnline ? TmgColors.statusGreen : TmgColors.primaryNavy,
                                ),
                              ),
                            ),
                          Text(
                            msg.text,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: msg.isUser ? Colors.white : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'TAP A QUICK GUIDE OR ASK ANY QUESTION:',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 115),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: suggestions
                      .map((s) => ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(s, style: const TextStyle(fontSize: 11)),
                            onPressed: _isThinking ? null : () => _ask(s),
                          ))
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
                    onSubmitted: _ask,
                    decoration: const InputDecoration(
                      hintText: 'Ask how to use any feature or ask business advice...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: TmgColors.primaryNavy),
                  onPressed: _isThinking ? null : () => _ask(_qCtrl.text),
                  icon: const Icon(Icons.send, color: Colors.amberAccent),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

