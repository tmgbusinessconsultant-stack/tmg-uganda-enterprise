import 'package:flutter/material.dart';

import '../../../services/portal/external_partner_portal_engine.dart';

import '../../../core/theme/app_theme.dart';

class ExternalPartnerPortalCard extends StatefulWidget {
  final String businessId;
  final String currencyCode;

  const ExternalPartnerPortalCard({
    super.key,
    required this.businessId,
    this.currencyCode = 'QAR',
  });

  @override
  State<ExternalPartnerPortalCard> createState() =>
      _ExternalPartnerPortalCardState();
}

class _ExternalPartnerPortalCardState extends State<ExternalPartnerPortalCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final sessions = ExternalPartnerPortalEngine.sessionsForBusiness(
      widget.businessId,
    );
    final activities = ExternalPartnerPortalEngine.activitiesForBusiness(
      widget.businessId,
    );

    return Container(
      key: const Key('external_partner_portal_card'),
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
                Icons.public_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'External Client & Supplier Self-Service Portal',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${sessions.length} Active Links • ${activities.length} Actions',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('issue_client_portal_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final session =
                      ExternalPartnerPortalEngine.issuePartnerSession(
                        businessId: widget.businessId,
                        partnerName: 'Al-Rayyan Enterprise Client',
                        role: PartnerPortalRole.client,
                      );
                  await ExternalPartnerPortalEngine.signContractExternally(
                    sessionToken: session.token,
                    contractTitle: 'Annual Supply & SLA Agreement',
                    signerFullName: 'Sheikh Hamad Al-Thani',
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Issued Client Portal (${session.token}) & verified external SHA-256 contract e-signature.';
                  });
                },
                icon: const Icon(Icons.verified_outlined, size: 16),
                label: const Text(
                  'Client Portal: E-Sign Contract',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('issue_supplier_portal_btn'),
                onPressed: () async {
                  final session =
                      ExternalPartnerPortalEngine.issuePartnerSession(
                        businessId: widget.businessId,
                        partnerName: 'Doha Cold-Chain Logistics',
                        role: PartnerPortalRole.supplier,
                      );
                  await ExternalPartnerPortalEngine.uploadSupplierComplianceDocument(
                    sessionToken: session.token,
                    documentTitle: 'ISO-22000 Food & Pharma License',
                    fileName: 'iso22000_cert_2026.pdf',
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Supplier Portal (${session.token}): Uploaded ISO-22000 compliance certificate.';
                  });
                },
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: const Text(
                  'Supplier Portal: Upload Cert',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (activities.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...activities.take(3).map((a) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '• [${a.actionType}] ${a.partnerName}: ${a.referenceTitle}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1E293B),
                  ),
                ),
              );
            }),
          ],
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('partner_portal_status_banner'),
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
}
