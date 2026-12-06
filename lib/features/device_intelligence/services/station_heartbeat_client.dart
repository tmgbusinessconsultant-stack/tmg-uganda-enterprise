import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../services/partners/partner_live_production_bridge.dart';
import '../domain/device_intelligence_models.dart';
import 'device_intelligence_engine.dart';

class StationHeartbeatClient {
  static Timer? _timer;
  static bool get isRunning => _timer != null && _timer!.isActive;
  static void start({
    required String stationId,
    required String deviceUuid,
    required String computerName,
    String appVersion = '5.3.0+134',
    http.Client? httpClient,
  }) {
    stop();
    final client = httpClient ?? http.Client();
    Future<void> beat() async {
      try {
        final uri = Uri.parse(
          '${PartnerLiveProductionBridge.functionsBaseUrl}/api/device-intel/heartbeat',
        );
        final res = await client.post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'stationId': stationId,
            'deviceUuid': deviceUuid,
            'computerName': computerName,
            'appVersion': appVersion,
          }),
        );
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final remoteStatus = (decoded['status'] ?? '')
              .toString()
              .toLowerCase();
          final idx = DeviceIntelligenceEngine.instance.stations.indexWhere(
            (s) => s.stationId == stationId,
          );
          if (idx != -1) {
            final cur = DeviceIntelligenceEngine.instance.stations[idx];
            final mapped = StationLifecycleStatus.values.firstWhere(
              (st) => st.name.toLowerCase() == remoteStatus,
              orElse: () => StationLifecycleStatus.online,
            );
            DeviceIntelligenceEngine.instance.stations[idx] = cur.copyWith(
              status: mapped,
              lastHeartbeatUtc: DateTime.now().toUtc(),
            );
          }
        }
      } catch (_) {}
    }

    unawaited(beat());
    _timer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => unawaited(beat()),
    );
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
