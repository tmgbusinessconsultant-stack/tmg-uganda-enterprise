// F7 family: docs/families/F7.md
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/security/enterprise_sso_engine.dart';

class EnterpriseSsoScreen extends StatefulWidget {
  final TmgStore store;

  const EnterpriseSsoScreen({super.key, required this.store});

  @override
  State<EnterpriseSsoScreen> createState() => _EnterpriseSsoScreenState();
}

class _EnterpriseSsoScreenState extends State<EnterpriseSsoScreen> {
  final _domainCtrl = TextEditingController();
  final _tenantCtrl = TextEditingController();
  final _probeEmailCtrl = TextEditingController();
  SsoIdentityProvider _provider = SsoIdentityProvider.microsoftEntraId;
  String _defaultRole = 'WORKER';
  String? _banner;
  String? _domainError;
  String? _tenantError;
  String? _probeEmailError;

  @override
  void dispose() {
    _domainCtrl.dispose();
    _tenantCtrl.dispose();
    _probeEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePolicy() async {
    final domain = _domainCtrl.text.trim().toLowerCase().replaceFirst(
      RegExp(r'^@'),
      '',
    );
    final tenant = _tenantCtrl.text.trim();
    final domainError = domain.isEmpty
        ? 'Corporate Domain is required.'
        : !RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$')
              .hasMatch(domain)
        ? 'Enter a valid corporate domain (e.g. company.com).'
        : null;
    final tenantError = tenant.isEmpty
        ? 'Tenant / Client ID is required.'
        : null;
    setState(() {
      _domainError = domainError;
      _tenantError = tenantError;
    });
    if (domainError != null || tenantError != null) return;

    final policy = await EnterpriseSsoEngine.registerDomainPolicy(
      store: widget.store,
      domain: domain,
      provider: _provider,
      tenantId: tenant,
      defaultRole: _defaultRole,
    );
    _domainCtrl.clear();
    _tenantCtrl.clear();
    if (!mounted) return;
    setState(() {
      _banner =
          'DEMO ONLY - saved a local policy for @${policy.domain}; no identity provider was connected.';
    });
  }

  Future<void> _testSsoSignIn() async {
    final email = _probeEmailCtrl.text.trim();
    final emailError = email.isEmpty
        ? 'Corporate Email is required.'
        : !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? 'Enter a valid corporate email address.'
        : null;
    setState(() => _probeEmailError = emailError);
    if (emailError != null) return;

    final session = await EnterpriseSsoEngine.authenticateCorporateEmail(
      store: widget.store,
      corporateEmail: email,
    );
    if (!mounted) return;
    setState(() {
      _banner = 'SIMULATED / NOT CONNECTED: ${session.message}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final bizId = widget.store.activeBusiness.id;
    final policies = EnterpriseSsoEngine.policiesForBusiness(bizId);
    final sessions = EnterpriseSsoEngine.recentSessions;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Enterprise SSO & Domain Governance',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: TmgColors.warningSurface,
            child: const ListTile(
              dense: true,
              leading: Icon(Icons.info_outline, color: TmgColors.warning),
              title: Text(
                'DEMO / NOT CONNECTED TO AN IDENTITY PROVIDER',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Policies are stored locally and login probes are simulated. No corporate SSO or MFA provider is contacted or enforced.',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_banner != null) ...[
            Card(
              color: TmgColors.infoSurface,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.verified_user, color: TmgColors.info),
                title: Text(
                  _banner!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CONFIGURE CORPORATE IDENTITY FEDERATION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField(
                    initialValue: _provider,
                    decoration: const InputDecoration(
                      labelText: 'Identity Provider (IdP)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: SsoIdentityProvider.values
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              p.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _provider = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _domainCtrl,
                    onChanged: (_) {
                      if (_domainError != null) {
                        setState(() => _domainError = null);
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Corporate Domain (local demo only)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ).copyWith(errorText: _domainError),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _tenantCtrl,
                          onChanged: (_) {
                            if (_tenantError != null) {
                              setState(() => _tenantError = null);
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Tenant / Client ID',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ).copyWith(errorText: _tenantError),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField(
                          initialValue: _defaultRole,
                          decoration: const InputDecoration(
                            labelText: 'Default Provisioned Role',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'WORKER',
                              child: Text(
                                'WORKER',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'SUPERVISOR',
                              child: Text(
                                'SUPERVISOR',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'BOSS',
                              child: Text(
                                'BOSS',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _defaultRole = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: _savePolicy,
                    icon: const Icon(Icons.security, size: 16),
                    label: const Text(
                      'Bind Corporate SSO Domain',
                      style: TextStyle(fontSize: 12),
                    ),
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
                    'TEST CORPORATE SSO & AUTO ROLE PROVISIONING',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _probeEmailCtrl,
                    onChanged: (_) {
                      if (_probeEmailError != null) {
                        setState(() => _probeEmailError = null);
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Corporate Email (e.g. director@company.com)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ).copyWith(errorText: _probeEmailError),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: _testSsoSignIn,
                    icon: const Icon(Icons.login, size: 16),
                    label: const Text(
                      'Simulate Corporate SSO Login',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'ACTIVE DOMAIN POLICIES (${policies.length}) & SSO SESSIONS (${sessions.length})',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TmgColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ...policies.map(
            (p) => Card(
              child: ListTile(
                dense: true,
                title: Text(
                  '@${p.domain} • ${p.provider.label}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  'Tenant: ${p.tenantId} • Default Role: ${p.defaultRole} • MFA Required: ${p.requireMfa}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: const Chip(
                  label: Text('LOCAL DEMO', style: TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
          ...sessions.map(
            (s) => Card(
              child: ListTile(
                dense: true,
                leading: Icon(
                  s.allowed ? Icons.check_circle : Icons.block,
                  color: s.allowed ? TmgColors.statusGreen : TmgColors.negative,
                ),
                title: Text(
                  '${s.email} -> ${s.provisionedRole}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(s.message, style: const TextStyle(fontSize: 11)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
