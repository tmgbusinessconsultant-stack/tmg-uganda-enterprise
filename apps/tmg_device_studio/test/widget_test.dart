import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tmg_device_studio/services/device_studio_agent_service.dart';

void main() {
  test(
    'DeviceStudioAgentService activates bound station.json with cloud and enters ONLINE state',
    () async {
      final agent = DeviceStudioAgentService();
      agent.deviceUuid = 'UUID-TEST-100';
      agent.computerName = 'DOHA-STATION-01';
      agent.windowsId = 'WIN-11-PRO';
      agent.config = const BoundStationConfig(
        companyId: 'biz_01',
        branchId: 'br_1',
        stationId: 'STN-01',
        stationName: 'Doha Branch Repair 01',
        licenseId: 'LIC-01',
        bindingSignature: 'ABCDEF1234567890ABCDEF12',
      );
      final mockClient = MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['stationId'], 'STN-01');
        expect(body['deviceUuid'], 'UUID-TEST-100');
        return http.Response(jsonEncode({'ok': true, 'status': 'online'}), 200);
      });
      final ok = await agent.registerAndActivateWithCloud(client: mockClient);
      expect(ok, isTrue);
      expect(agent.stationStatus, 'ONLINE');
      agent.dispose();
    },
  );
}
