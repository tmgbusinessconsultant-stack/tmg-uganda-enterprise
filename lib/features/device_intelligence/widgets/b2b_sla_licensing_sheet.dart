// F4 family: docs/families/F4.md
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/offline/tmg_store.dart';
import '../services/device_intelligence_engine.dart';

class B2bSlaContractRecord {
  final String contractId;
  final String clientCompany;
  final int deviceQuota;
  final double monthlyFee;
  final String slaTier;
  String status;
  final DateTime nextBillingDate;
  B2bSlaContractRecord({
    required this.contractId,
    required this.clientCompany,
    required this.deviceQuota,
    required this.monthlyFee,
    required this.slaTier,
    this.status = 'ACTIVE',
    required this.nextBillingDate,
  });
}

class B2bSlaLicensingSheet extends StatefulWidget {
  final TmgStore store;
  const B2bSlaLicensingSheet({super.key, required this.store});
  @override
  State<B2bSlaLicensingSheet> createState() => _B2bSlaLicensingSheetState();
}

class _B2bSlaLicensingSheetState extends State<B2bSlaLicensingSheet> {
  static final List<B2bSlaContractRecord> _contracts = <B2bSlaContractRecord>[];
  final _clientCtrl = TextEditingController();
  final _quotaCtrl = TextEditingController(text: '25');
  final _feeCtrl = TextEditingController(text: '450');
  String _tier = 'Gold 4-Hour SLA + Remote Support';
  bool _showForm = false;
  @override
  void dispose() {
    _clientCtrl.dispose();
    _quotaCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  Future<void> _syncContract(B2bSlaContractRecord c) async {
    try {
      await http
          .post(
            Uri.parse(
              'https://tmg-render-backend.onrender.com/api/device-intel/sla-contracts',
            ),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contractId': c.contractId,
              'businessId': widget.store.activeBusiness.id,
              'clientCompany': c.clientCompany,
              'deviceQuota': c.deviceQuota,
              'monthlyFee': c.monthlyFee,
              'slaTier': c.slaTier,
              'status': c.status,
              'nextBillingDate': c.nextBillingDate.toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  void _addContract() {
    final name = _clientCtrl.text.trim();
    if (name.isEmpty) return;
    final rec = B2bSlaContractRecord(
      contractId:
          'SLA-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      clientCompany: name,
      deviceQuota: int.tryParse(_quotaCtrl.text.trim()) ?? 10,
      monthlyFee: double.tryParse(_feeCtrl.text.trim()) ?? 250,
      slaTier: _tier,
      nextBillingDate: DateTime.now().add(const Duration(days: 30)),
    );
    setState(() {
      _contracts.insert(0, rec);
      _showForm = false;
      _clientCtrl.clear();
    });
    _syncContract(rec);
  }

  @override
  Widget build(BuildContext context) {
    final engine = DeviceIntelligenceEngine.instance;
    final totalMrr = _contracts
        .where((c) => c.status == 'ACTIVE')
        .fold<double>(0.0, (s, c) => s + c.monthlyFee);
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollCtrl) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: scrollCtrl,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.business_center,
                  color: TmgColors.primaryNavy,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'B2B Corporate SLA & Station Licenses',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.primaryNavy,
                    foregroundColor: TmgColors.onBrand,
                  ),
                  onPressed: () => setState(() => _showForm = !_showForm),
                  icon: Icon(_showForm ? Icons.close : Icons.add, size: 16),
                  label: Text(_showForm ? 'Cancel' : 'New SLA'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Text(
                'Active B2B Recurring Revenue (MRR): ${widget.store.formatMoney(totalMrr)}/mo - Licensed Stations: ${engine.stations.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: Color(0xFF065F46),
                ),
              ),
            ),
            if (_showForm) ...[
              const SizedBox(height: 10),
              Card(
                color: TmgColors.background,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _clientCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Corporate Client / Partner Shop Name *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _quotaCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Covered Devices',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _feeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Monthly SLA Fee',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _tier,
                        decoration: const InputDecoration(
                          labelText: 'SLA Service Tier',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items:
                            const [
                                  'Silver Remote IT & Patch Audit',
                                  'Gold 4-Hour SLA + Remote Support',
                                  'Platinum Franchise Station License',
                                ]
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(
                                      t,
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _tier = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TmgColors.statusGreen,
                            foregroundColor: TmgColors.onBrand,
                          ),
                          onPressed: _addContract,
                          icon: const Icon(Icons.verified_user, size: 20),
                          label: const Text('Activate B2B SLA Contract'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const Divider(height: 20),
            if (_contracts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No B2B SLA contracts yet. Tap "New SLA" to onboard a corporate fleet or partner repair branch.',
                    style: TextStyle(color: TmgColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ..._contracts.map(
                (c) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(
                      Icons.domain_verification,
                      color: TmgColors.primaryNavy,
                    ),
                    title: Text(
                      '${c.clientCompany} (${c.contractId})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${c.slaTier} - ${c.deviceQuota} Devices - Next Billing: ${DateFormat('dd MMM yyyy').format(c.nextBillingDate)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Text(
                      '${widget.store.formatMoney(c.monthlyFee)}/mo',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: TmgColors.statusGreen,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
