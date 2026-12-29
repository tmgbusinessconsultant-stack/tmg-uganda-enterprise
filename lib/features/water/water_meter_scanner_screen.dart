// F2 family: docs/families/F2.md
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/app_theme.dart';
import '../../services/offline/tmg_store.dart';
import 'water_billing_screen.dart';

import '../../widgets/tmg_messenger.dart';

class WaterMeterScannerScreen extends StatefulWidget {
  final TmgStore store;
  const WaterMeterScannerScreen({super.key, required this.store});

  @override
  State<WaterMeterScannerScreen> createState() =>
      _WaterMeterScannerScreenState();
}

class _WaterMeterScannerScreenState extends State<WaterMeterScannerScreen> {
  final _manualCodeCtrl = TextEditingController();
  bool _handled = false;

  @override
  void dispose() {
    _manualCodeCtrl.dispose();
    super.dispose();
  }

  void _lookupAndOpen(String rawCode) {
    if (_handled) return;
    final customer = widget.store.findWaterCustomerByScanCode(rawCode);
    if (customer == null) {
      TmgMessenger.error(
        context,
        'No active water meter found matching "${rawCode.trim()}".',
      );
      return;
    }
    _handled = true;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) =>
            WaterBillingScreen(store: widget.store, customerId: customer.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Scan Water Meter QR / Barcode',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.45,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: MobileScanner(
                  onDetect: (capture) {
                    for (final barcode in capture.barcodes) {
                      final val = barcode.rawValue;
                      if (val != null && val.trim().isNotEmpty) {
                        _lookupAndOpen(val);
                        break;
                      }
                    }
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Point camera at the Meter QR sticker, or enter Meter # / Customer ID manually:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualCodeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Meter # or WAT-ID (e.g. MTR-1001)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: _lookupAndOpen,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.executiveGreen,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () => _lookupAndOpen(_manualCodeCtrl.text),
                        icon: const Icon(Icons.search, size: 16),
                        label: const Text('Open Meter'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
