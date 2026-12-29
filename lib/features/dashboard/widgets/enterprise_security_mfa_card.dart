import 'package:flutter/material.dart';

import '../../../services/security/enterprise_security_mfa_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseSecurityMfaCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseSecurityMfaCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseSecurityMfaCard> createState() =>
      _EnterpriseSecurityMfaCardState();
}

class _EnterpriseSecurityMfaCardState extends State<EnterpriseSecurityMfaCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final policy = EnterpriseSecurityMfaEngine.policyFor(widget.businessId);
    final devices = EnterpriseSecurityMfaEngine.trustedDevicesFor(
      widget.businessId,
    );
    final bossUserId = '${widget.businessId}_BOSS';
    final mfaActive = EnterpriseSecurityMfaEngine.isMfaEnrolled(
      widget.businessId,
      bossUserId,
    );
    return Container(
      key: const Key('enterprise_security_mfa_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Enterprise Security, Executive MFA & Tenant Isolation',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                mfaActive ? 'MFA ENROLLED' : 'MFA READY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: mfaActive ? const Color(0xFF16A34A) : TmgColors.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _pill(
                'Executive MFA',
                policy.enforceExecutiveMfa ? 'Enforced' : 'Optional',
                const Color(0xFF0F294A),
              ),
              _pill(
                'Session Timeout',
                '${policy.sessionTimeoutMinutes}m',
                TmgColors.info,
              ),
              _pill(
                'Trusted Devices',
                devices.length.toString(),
                TmgColors.positive,
              ),
              _pill(
                'Tenant Isolation',
                'Zero-Trust Active',
                const Color(0xFF16A34A),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('enroll_exec_mfa_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () {
                  final token = EnterpriseSecurityMfaEngine.enrollMfa(
                    businessId: widget.businessId,
                    userId: bossUserId,
                    secretCode: '998877',
                  );
                  setState(() {
                    _statusMsg =
                        'Enrolled Executive MFA for ${widget.bossName} (Key ID: $token).';
                  });
                },
                icon: const Icon(Icons.phonelink_lock_outlined, size: 16),
                label: const Text(
                  'Enroll Executive MFA',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('register_trusted_device_btn'),
                onPressed: () async {
                  final dev =
                      await EnterpriseSecurityMfaEngine.registerTrustedDevice(
                        businessId: widget.businessId,
                        userId: bossUserId,
                        deviceLabel:
                            'Flagship Executive Terminal #${devices.length + 1}',
                        actorName: widget.bossName,
                      );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Registered Trusted Device ${dev.deviceId} (${dev.deviceLabel}).';
                  });
                },
                icon: const Icon(Icons.devices_other_outlined, size: 16),
                label: const Text(
                  'Register Trusted Device',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('security_mfa_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F294A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pill(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
