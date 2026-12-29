// F4 family: docs/families/F4.md
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/app_theme.dart';

class BarcodeScannerSheet extends StatefulWidget {
  const BarcodeScannerSheet({super.key});
  @override
  State<BarcodeScannerSheet> createState() => _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends State<BarcodeScannerSheet> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualCtrl = TextEditingController();
  bool _handled = false;
  bool _cameraError = false;
  bool _torchOn = false;

  bool get _canTryCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  void _completeScan(String code) {
    final clean = code.trim();
    if (_handled || clean.isEmpty) return;
    _handled = true;
    Navigator.of(context).pop(clean);
  }

  @override
  void dispose() {
    _controller.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showLiveCamera = _canTryCamera && !_cameraError;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'POS CAMERA BARCODE SCANNER',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                if (showLiveCamera) ...[
                  IconButton(
                    tooltip: _torchOn ? 'Turn Flash Off' : 'Turn Flash On',
                    icon: Icon(
                      _torchOn ? Icons.flash_on : Icons.flash_off,
                      color: _torchOn
                          ? TmgColors.executiveGold
                          : TmgColors.primaryNavy,
                    ),
                    onPressed: () async {
                      try {
                        await _controller.toggleTorch();
                        if (mounted) setState(() => _torchOn = !_torchOn);
                      } catch (_) {}
                    },
                  ),
                  IconButton(
                    tooltip: 'Switch Front / Back Camera',
                    icon: const Icon(
                      Icons.cameraswitch,
                      color: TmgColors.primaryNavy,
                    ),
                    onPressed: () async {
                      try {
                        await _controller.switchCamera();
                      } catch (_) {}
                    },
                  ),
                ],
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (showLiveCamera)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 230,
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      MobileScanner(
                        controller: _controller,
                        errorBuilder: (context, error) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && !_cameraError) {
                              setState(() => _cameraError = true);
                            }
                          });
                          return const SizedBox.shrink();
                        },
                        onDetect: (capture) {
                          for (final barcode in capture.barcodes) {
                            final raw = barcode.rawValue;
                            if (raw != null && raw.trim().isNotEmpty) {
                              _completeScan(raw);
                              break;
                            }
                          }
                        },
                      ),
                      Container(
                        width: 220,
                        height: 110,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: TmgColors.accentGold,
                            width: 2.5,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      Positioned(
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: TmgColors.textSecondary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Align barcode inside frame to scan automatically',
                            style: TextStyle(
                              color: TmgColors.onBrand,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: TmgColors.bgLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TmgColors.bgLight),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.qr_code_scanner,
                      color: TmgColors.primaryNavy,
                      size: 28,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Allow camera permission in your browser to scan with your phone/webcam, OR type/USB-scan any barcode below:',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualCtrl,
                    autofocus: !showLiveCamera,
                    decoration: const InputDecoration(
                      labelText: 'Barcode Value (e.g. 6001001)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: _completeScan,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TmgColors.statusGreen,
                    foregroundColor: TmgColors.onBrand,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  onPressed: () => _completeScan(_manualCtrl.text),
                  child: const Text('Add'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
