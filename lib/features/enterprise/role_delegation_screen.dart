import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../services/governance/role_delegation_engine.dart';
import '../../services/offline/tmg_store.dart';

class RoleDelegationScreen extends StatefulWidget {
  final TmgStore store;

  const RoleDelegationScreen({super.key, required this.store});

  @override
  State<RoleDelegationScreen> createState() => _RoleDelegationScreenState();
}

class _RoleDelegationScreenState extends State<RoleDelegationScreen> {
  final _delegateeCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  EnterpriseAuthorityTier _grantedTier = EnterpriseAuthorityTier.manager;
  int _durationDays = 7;
  String? _statusBanner;

  @override
  void dispose() {
    _delegateeCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _grantDelegation() async {
    final delegatee = _delegateeCtrl.text.trim().isEmpty
        ? 'Acting Branch Manager'
        : _delegateeCtrl.text.trim();
    final reason = _reasonCtrl.text.trim().isEmpty
        ? 'Executive travel / leave coverage'
        : _reasonCtrl.text.trim();
    final delegator = widget.store.loggedInUserName.isNotEmpty
        ? widget.store.loggedInUserName
        : widget.store.activeBusiness.bossName;

    final now = DateTime.now();
    await RoleDelegationEngine.createDelegation(
      store: widget.store,
      delegatorName: delegator,
      delegatorTier: EnterpriseAuthorityTier.ceo,
      delegateeName: delegatee,
      grantedTier: _grantedTier,
      reason: reason,
      validFrom: now,
      validTo: now.add(Duration(days: _durationDays)),
    );
    _delegateeCtrl.clear();
    _reasonCtrl.clear();
    if (!mounted) return;
    setState(() {
      _statusBanner =
          'Delegated ${_grantedTier.label} authority to $delegatee for $_durationDays day(s).';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bizId = widget.store.activeBusiness.id;
    final grants = RoleDelegationEngine.grantsForBusiness(bizId);
    final fmt = DateFormat('dd MMM yyyy HH:mm');
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Advanced Role Delegation & RBAC',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_statusBanner != null) ...[
            Card(
              color: Colors.green.shade50,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.check_circle, color: TmgColors.statusGreen),
                title: Text(_statusBanner!,
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Card(
            color: TmgColors.primaryNavy,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'ENTERPRISE AUTHORITY TIERS & DUAL-APPROVAL POLICY',
                    style: TextStyle(
                        color: Colors.amberAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Supervisor: <= 1,000,000 | Manager: <= 10,000,000\n'
                    '• Director: <= 100,000,000 | CEO / Owner: Unlimited\n'
                    '• Dual Sign-Off Rule: Automatically enforced above 50,000,000',
                    style: TextStyle(
                        color: Colors.white, fontSize: 11, height: 1.35),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GRANT TIME-BOUND ACTING AUTHORITY',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _delegateeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Acting Staff / Manager Name',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Delegation Reason (e.g. Annual Leave / Travel)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField(
                          initialValue: _grantedTier,
                          decoration: const InputDecoration(
                            labelText: 'Delegated Tier',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: EnterpriseAuthorityTier.values
                              .map((t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t.label,
                                        style: const TextStyle(fontSize: 11)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _grantedTier = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField(
                          initialValue: _durationDays,
                          decoration: const InputDecoration(
                            labelText: 'Validity Window',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 3,
                                child: Text('3 Days',
                                    style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(
                                value: 7,
                                child: Text('7 Days',
                                    style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(
                                value: 14,
                                child: Text('14 Days',
                                    style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(
                                value: 30,
                                child: Text('30 Days',
                                    style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _durationDays = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _grantDelegation,
                    icon: const Icon(Icons.admin_panel_settings, size: 15),
                    label: const Text('Activate Delegation Grant',
                        style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'DELEGATION AUDIT REGISTRY (${grants.length})',
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: Colors.black54),
          ),
          const SizedBox(height: 6),
          if (grants.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'No active or historical role delegations recorded yet.',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            )
          else
            ...grants.map((g) {
              final active = g.isActiveAt(now);
              return Card(
                child: ListTile(
                  dense: true,
                  title: Text(
                    '${g.delegateeName} (${g.grantedTier.label})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  subtitle: Text(
                    'By: ${g.delegatorName} • ${g.reason}\nExpires: ${fmt.format(g.validTo)} • Perms: ${g.grantedPermissions.length}',
                    style: const TextStyle(fontSize: 10.5),
                  ),
                  trailing: active
                      ? TextButton(
                          onPressed: () async {
                            await RoleDelegationEngine.revokeDelegation(
                              store: widget.store,
                              grantId: g.id,
                            );
                            if (!mounted) return;
                            setState(() {
                              _statusBanner =
                                  'Revoked delegation for ${g.delegateeName}.';
                            });
                          },
                          child: const Text('Revoke',
                              style:
                                  TextStyle(color: Colors.red, fontSize: 11)),
                        )
                      : Chip(
                          label: Text(g.revoked ? 'REVOKED' : 'EXPIRED',
                              style: const TextStyle(fontSize: 9.5)),
                          visualDensity: VisualDensity.compact,
                        ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
