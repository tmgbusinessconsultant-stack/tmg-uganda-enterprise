import 'android_connector_service.dart';
import 'device_connector_contract.dart';
import 'fastboot_connector_service.dart';
import 'ios_connector_service.dart';
import 'linux_connector_service.dart';
import 'macos_connector_service.dart';
import 'windows_connector_service.dart';

class DeviceHardwareProbeHub {
  static final List<DeviceConnectorService> connectors = [
    AndroidConnectorService(),
    FastbootConnectorService(),
    IosConnectorService(),
    WindowsConnectorService(),
    MacosConnectorService(),
    LinuxConnectorService(),
  ];
  static Future<HardwareProbeSnapshot?> autoDiscoverFirstConnected() async {
    for (final c in connectors) {
      final snap = await c.probe();
      if (snap.connected) return snap;
    }
    return null;
  }
}
