// F9 family: docs/families/F9.md
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/message_model.dart';
import '../../../services/messaging/conversation_authorization_service.dart';
import '../../../services/offline/tmg_store.dart';
import '../../../widgets/tmg_chat_box.dart';
import '../../../widgets/tmg_notification_center.dart';

/// Responsive TMG Unified Enterprise Communications Hub.
/// Enforces fail-closed actor identity: missing authentication never grants BOSS access.
class CommunicationsHubScreen extends StatefulWidget {
  final TmgStore store;
  const CommunicationsHubScreen({super.key, required this.store});

  @override
  State<CommunicationsHubScreen> createState() =>
      _CommunicationsHubScreenState();
}

class _CommunicationsHubScreenState extends State<CommunicationsHubScreen> {
  MessageChannel _selectedChannel = MessageChannel.bossToWorker;
  String _selectedBranchId = 'ALL';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _selectedBranchId =
        widget.store.loggedInBranchId ??
        (widget.store.activeBusiness.branches.isNotEmpty
            ? widget.store.activeBusiness.branches.first.id
            : 'ALL');
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: biz,
      currentUserRole: widget.store.currentUserRole,
      activeWorkerId: widget.store.activeWorkerId,
      loggedInUserName: widget.store.loggedInUserName,
      loggedInBranchId: widget.store.loggedInBranchId,
      activePartnerSession: widget.store.activePartnerSession,
    );

    if (actor == null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text(
            'TMG Unified Enterprise Communications',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.lock_outline,
                      size: 40,
                      color: TmgColors.statusRed,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Verified Session Required',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Sign in with an authorized business owner, staff, or partner session to view or send messages.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final canAccessExecutiveChannel =
        actor.isModerator || actor.role == 'ADMIN';
    if (!canAccessExecutiveChannel &&
        _selectedChannel == MessageChannel.adminToBoss) {
      _selectedChannel = MessageChannel.bossToWorker;
    }

    final isDesktop = MediaQuery.of(context).size.width >= 840;
    final channelTitle = _selectedChannel == MessageChannel.bossToWorker
        ? 'Team & Branch Operations Chat'
        : 'Executive & Platform Support Channel';

    final allowedBranches = canAccessExecutiveChannel
        ? biz.branches
        : biz.branches.where((b) => b.id == actor.branchId).toList();

    final sidebar = Container(
      width: isDesktop ? 260 : double.infinity,
      color: TmgColors.primaryNavy,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.forum_rounded, color: TmgColors.accentGold, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'TMG COMMUNICATIONS HUB',
                  style: TextStyle(
                    color: TmgColors.accentGold,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) =>
                setState(() => _searchQuery = v.trim().toLowerCase()),
            style: const TextStyle(color: TmgColors.onBrand, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Filter branches...',
              hintStyle: const TextStyle(
                color: TmgColors.onBrand54,
                fontSize: 12,
              ),
              prefixIcon: const Icon(
                Icons.search,
                color: TmgColors.onBrand54,
                size: 20,
              ),
              filled: true,
              fillColor: TmgColors.onBrand54,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _channelTile(
            icon: Icons.groups_rounded,
            label: 'Team & Branch Chat',
            subtitle: 'Staff & daily operations',
            selected: _selectedChannel == MessageChannel.bossToWorker,
            onTap: () =>
                setState(() => _selectedChannel = MessageChannel.bossToWorker),
          ),
          if (canAccessExecutiveChannel) ...[
            const SizedBox(height: 6),
            _channelTile(
              icon: Icons.admin_panel_settings_rounded,
              label: 'Executive & Support',
              subtitle: 'Owner & platform governance',
              selected: _selectedChannel == MessageChannel.adminToBoss,
              onTap: () =>
                  setState(() => _selectedChannel = MessageChannel.adminToBoss),
            ),
          ],
          if (allowedBranches.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'AUTHORIZED BRANCHES',
              style: TextStyle(
                color: TmgColors.onBrand54,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            ...allowedBranches
                .where(
                  (b) =>
                      _searchQuery.isEmpty ||
                      b.name.toLowerCase().contains(_searchQuery),
                )
                .map(
                  (br) => Material(
                    color: TmgColors.transparent,
                    child: ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      selected: _selectedBranchId == br.id,
                      selectedTileColor: TmgColors.onBrand54,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      leading: const Icon(
                        Icons.store_mall_directory_outlined,
                        color: TmgColors.accentGold,
                        size: 16,
                      ),
                      title: Text(
                        br.name,
                        style: const TextStyle(
                          color: TmgColors.onBrand,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () => setState(() => _selectedBranchId = br.id),
                    ),
                  ),
                ),
          ],
          const Spacer(),
          TmgNotificationCenter(store: widget.store),
        ],
      ),
    );

    final chatArea = Expanded(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: TmgChatBox(
          store: widget.store,
          channel: _selectedChannel,
          branchId: canAccessExecutiveChannel
              ? _selectedBranchId
              : actor.branchId,
          currentRole: actor.role,
          currentSenderName: actor.displayName,
          title: channelTitle,
        ),
      ),
    );

    final contextPanel = Container(
      width: 260,
      decoration: BoxDecoration(
        color: TmgColors.bgLight,
        border: Border(left: BorderSide(color: TmgColors.border)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'WORKSPACE CONTEXT',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: TmgColors.primaryNavy,
            ),
          ),
          const Divider(),
          Text(
            biz.businessName,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            'Verified Actor: ${actor.displayName} (${actor.role})',
            style: const TextStyle(fontSize: 12, color: TmgColors.textPrimary),
          ),
          Text(
            'Plan: ${biz.planName}',
            style: const TextStyle(
              fontSize: 12,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Pending Sync Queue: ${widget.store.pendingSyncCount}',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            'Partner Jobs: ${widget.store.allPartnerJobs.length}',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'TMG Unified Enterprise Communications',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (!isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TmgNotificationCenter(store: widget.store),
            ),
        ],
      ),
      body: isDesktop
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [sidebar, chatArea, contextPanel],
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: TmgColors.primaryNavy,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Team Chat'),
                          selected:
                              _selectedChannel == MessageChannel.bossToWorker,
                          onSelected: (_) => setState(
                            () =>
                                _selectedChannel = MessageChannel.bossToWorker,
                          ),
                        ),
                        if (canAccessExecutiveChannel) ...[
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Executive & Support'),
                            selected:
                                _selectedChannel == MessageChannel.adminToBoss,
                            onSelected: (_) => setState(
                              () =>
                                  _selectedChannel = MessageChannel.adminToBoss,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                chatArea,
              ],
            ),
    );
  }

  Widget _channelTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? TmgColors.onBrand54 : TmgColors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Icon(
          icon,
          color: selected ? TmgColors.accentGold : TmgColors.onBrandMuted,
          size: 20,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? TmgColors.accentGold : TmgColors.onBrand,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: TmgColors.onBrandMuted, fontSize: 11),
        ),
      ),
    );
  }
}
