import '../domain/device_intelligence_models.dart';
export 'process_runner_stub.dart' if (dart.library.io) 'process_runner_io.dart';

class HardwareProbeSnapshot {
  final bool connected;
  final TargetDeviceOs os;
  final String connectionMode;
  final String model;
  final String imeiOrSerial;
  final String cpuSpec;
  final String ramSpec;
  final String storageSpec;
  final String gpuSpec;
  final String osVersion;
  final String displayResolution;
  final int batteryHealthPercent;
  final Map<String, bool> hardwareChecks;
  final String statusNote;

  const HardwareProbeSnapshot({
    required this.connected,
    required this.os,
    required this.connectionMode,
    required this.model,
    required this.imeiOrSerial,
    required this.cpuSpec,
    required this.ramSpec,
    required this.storageSpec,
    required this.gpuSpec,
    required this.osVersion,
    this.displayResolution = 'Auto-Detected',
    required this.batteryHealthPercent,
    required this.hardwareChecks,
    required this.statusNote,
  });
}

abstract class DeviceConnectorService {
  TargetDeviceOs get targetOs;
  String get connectorName;
  Future<HardwareProbeSnapshot> probe();
}
