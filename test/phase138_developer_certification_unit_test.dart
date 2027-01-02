import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/enterprise/enterprise_p2_engine.dart';

void main() {
  test('Phase 138 (Unit): Sandbox key rotation, HMAC webhook simulation, 5-point preflight & certificate badge', () {
    const devId = 'dev_phase138_builder';
    final credsV1 = EnterpriseP2Engine.generateDeveloperSandboxCredentials(
      devId,
      rotationVersion: 1,
    );
    final credsV2 = EnterpriseP2Engine.generateDeveloperSandboxCredentials(
      devId,
      rotationVersion: 2,
    );
    expect(credsV1['sandboxApiKey'], startsWith('tmg_test_'));
    expect(credsV1['webhookSigningSecret'], startsWith('whsec_'));
    expect(credsV1['sandboxApiKey'], isNot(equals(credsV2['sandboxApiKey'])));

    final beforeTest = EnterpriseP2Engine.evaluateAppCertificationPreflight(
      developerId: devId,
      appName: 'URA EFRIS Fiscal Connector',
    );
    expect(
      (beforeTest['blockers'] as List).contains('Sandbox Webhook Event Tested'),
      isTrue,
    );

    final delivery = EnterpriseP2Engine.simulateSandboxWebhookEvent(
      developerId: devId,
      rotationVersion: 2,
    );
    expect(delivery['delivered'], isTrue);
    expect(delivery['httpStatus'], 200);
    expect(delivery['signatureHeader'], startsWith('sha256='));

    final afterTest = EnterpriseP2Engine.evaluateAppCertificationPreflight(
      developerId: devId,
      appName: 'URA EFRIS Fiscal Connector',
    );
    expect(
      (afterTest['blockers'] as List).contains('Sandbox Webhook Event Tested'),
      isFalse,
    );

    final cert = EnterpriseP2Engine.issueCertificationBadge(
      developerId: devId,
      appId: 'app_efris_01',
      appName: 'URA EFRIS Fiscal Connector',
    );
    expect(cert['certificateId'], startsWith('TMG-CERT-2026-'));
    expect(cert['manifestSha256']!.length, 64);
  });
}
