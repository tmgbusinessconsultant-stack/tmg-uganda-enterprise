// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_customer_model.dart';
import '../../services/offline/tmg_store.dart';
import 'water_billing_screen.dart';

class WaterCustomerDetailsScreen extends StatelessWidget {
  final TmgStore store;
  final String customerId;
  const WaterCustomerDetailsScreen({
    super.key,
    required this.store,
    required this.customerId,
  });
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store
            .waterCustomersForActiveCompany()
            .where((c) => c.id == customerId)
            .toList();
        if (list.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Customer Details')),
            body: const Center(
              child: Text('Customer not found in active company.'),
            ),
          );
        }
        final c = list.first;
        final branchMatches = store.activeBusiness.branches
            .where((b) => b.id == c.branchId)
            .toList();
        final branchName = branchMatches.isNotEmpty
            ? branchMatches.first.name
            : c.branchId;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TmgColors.primaryNavy,
            foregroundColor: TmgColors.onBrand,
            title: Text(
              '${c.customerCode} - ${c.fullName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          WaterBillingScreen(store: store, customerId: c.id),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long),
                  label: const Text('Billing - Readings, Bills & Payments'),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              c.fullName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                          Chip(
                            backgroundColor: TmgColors.executiveGreen,
                            label: Text(
                              c.status.label,
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(),
                      Text(
                        'Customer ID: ${c.customerCode}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Meter Number: ${c.meterNumber}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Initial Reading: ${c.initialReading.toStringAsFixed(2)} m3',
                      ),
                      const SizedBox(height: 4),
                      Text('Phone: ${c.phone}'),
                      const SizedBox(height: 4),
                      Text('Branch: $branchName'),
                      const SizedBox(height: 4),
                      Text('Service Zone: ${c.zoneName}'),
                      if (c.address.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Address / Plot: ${c.address}'),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        'Registered: ${DateFormat('dd MMM yyyy HH:mm').format(c.createdAt)} - Updated: ${DateFormat('dd MMM yyyy HH:mm').format(c.updatedAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                      if (c.latitude != null && c.longitude != null) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => launchUrl(
                            Uri.parse(
                              'https://www.google.com/maps/search/?api=1&query=${c.latitude},${c.longitude}',
                            ),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.map, size: 16),
                          label: Text(
                            'Open Meter Map Pin (${c.latitude!.toStringAsFixed(4)}, ${c.longitude!.toStringAsFixed(4)})',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CUSTOMER LIFECYCLE STATUS',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<WaterCustomerStatus>(
                        isExpanded: true,
                        initialValue: c.status,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: WaterCustomerStatus.values
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(s.label),
                              ),
                            )
                            .toList(),
                        onChanged: (nextStatus) {
                          if (nextStatus != null) {
                            store.updateWaterCustomer(
                              customerId: c.id,
                              status: nextStatus,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
