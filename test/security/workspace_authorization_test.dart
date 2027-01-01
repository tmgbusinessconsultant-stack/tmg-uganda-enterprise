import 'dart:io';

import 'package:hive/hive.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

const String _testServerPrivateKeyPem = '''
-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCfEAmwWBtvNToC
/qxc495FJd5kEv4Jdv/YGlXaNdF+lVgqBQM2Imy792+RdgHCDI6lOYeOqrY4qPM0
oQEeaUE9/t6iIaeGpsVVMimHDbX+FCffhRDWHacpIkXgUpKLLzyWlULG6pC9U4iM
yKMdYbwPMFwEPtyhAH66OpUPKhUZ0KUUbl6zxQzhfCr8aaOFlcfmT4ifGPpL+X0E
ZME29TNpYz7NzQo0l36zlnRqf6OwTtdCJg8gECXjEKVx1yiwdM9kh6yBrHqZ4jGK
tS5EaYzJ9RPIWpvGhv+dX5CxLjYNEYaSMZbCPLCPu07uLc8VQ8urYrsLDviaUrqU
9YRsswzvAgMBAAECggEAEVOq6oW+f0+6AQeC+R9tX/TvE9Gp0Jgg6IZ94aZJKtPT
5cfkAKqhU5xxj9Pd/yhlBYSNyrG35dYpoAsF1y06CSnRULH/0MAr8MrlESwiLgo+
CbAyFFDom6d7GyODiRvdKr4Zpxd4KteFoWhdtF6oILNw4pmCaRtnspudDyjTYZtX
vmSTGyoqTyRDMcCcd+X1GAAQgQPzOR8vVnUdqqD0pwcDsPYt8HSVLhgXU5/cmalT
Rq0Py9c3rUYMtVG9f43zttehv9XHJF5CrtbE1IRCTcY2MJuP7PPiUSRvgs786hCP
CUpzR0J5zYjEMl7nb8zc129XELKN08MhTamyu8bJSQKBgQDYTpJdRy6DahG3nxMX
QXDXB5x7yyGUudF7eOmkKcFyDCMTw5VJrbNGQ7b35epQKkphSw/U4u6m8eC5Pzj5
l1WIawFxGJHJWlyQcA5Gc6HEMijTWo6v5vz/UJaM8s9O/Two46VdO9J46FVY6Mbi
UqnujOklw8JauOG9Xl1NkaJYmwKBgQC8QE7GA7m736yijhPy/CjHM+5zdGKJNmnT
zRZYHwCAkSaupQb8o+s54gobrAWYCDCIwWSrvLfMvUXMKX5Y73kqwsEzEw8J9X5r
dHamk76cKXnZH+IQN1RhuphwB7iYx2qb5zlVU5M8/yAwN0dgIV3ZF5VbL1vfvjFx
p/Ir1HLQPQKBgBb4wTKGzLnIGfmWO0DNAl7TwBqlh/tzgHvMa4Ozq4ehIliG/OPG
PrPHnTbWg/vfgeazQgspzo6MQYFq5XIcUEkclBqesVzg69OrEtkIjrV3Xj6T73Ne
5J94v4RYhQuueSUeiAFOyRtuESJQFk8S2FktPdV05L8dw1uJGf+S59rhAoGAdqeh
/zWB8GU/jwY2lMVTfpvBBIyrPwlJEvMFzm1cB6110Ea8bKl1LnrHHEIFFJq03L3p
EkZVI3t5bwIIXU4z9TvkQqkUpZZTJK+3ya7+Sbfq0WxDNS1qxl6yjoqPU9z92V6Y
yKtw9tVoGHv/RRxC5v7yaRMkuZZL2/ObtPynkZECgYEAp1Q4QoDBRStiAmjPoSgI
3zZGmMQhvunuwHpIrSccVEzLCK6KwzH3dv49hpJL3w6vEMLPOHUAqAL6cmAU28Ap
3TROhQ5P8QusRRaYQizYCxJIIMLx5ndhehqQyPOZ4A0+Ql2qowrl05uyrGVEfaz2
rYnaF2Jis0V0puShdX2qScs=
-----END PRIVATE KEY-----
''';

const String _testClientPublicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAnxAJsFgbbzU6Av6sXOPe
RSXeZBL+CXb/2BpV2jXRfpVYKgUDNiJsu/dvkXYBwgyOpTmHjqq2OKjzNKEBHmlB
Pf7eoiGnhqbFVTIphw21/hQn34UQ1h2nKSJF4FKSiy88lpVCxuqQvVOIjMijHWG8
DzBcBD7coQB+ujqVDyoVGdClFG5es8UM4Xwq/GmjhZXH5k+Inxj6S/l9BGTBNvUz
aWM+zc0KNJd+s5Z0an+jsE7XQiYPIBAl4xClcdcosHTPZIesgax6meIxirUuRGmM
yfUTyFqbxob/nV+QsS42DRGGkjGWwjywj7tO7i3PFUPLq2K7Cw74mlK6lPWEbLMM
7wIDAQAB
-----END PUBLIC KEY-----
''';

String _signWithServerPrivateKey(String canonicalPayload) {
  final parser = enc.RSAKeyParser();
  final dynamic privKey = parser.parse(_testServerPrivateKeyPem);
  final signer = enc.Signer(
    enc.RSASigner(enc.RSASignDigest.SHA256, privateKey: privKey),
  );
  return signer
      .signBytes(Uint8List.fromList(utf8.encode(canonicalPayload)))
      .base64;
}

BusinessModel _sampleBusiness({
  String id = 'biz_test_01',
  String planId = 'business',
  bool isBlocked = false,
  WorkspaceLifecycleState lifecycleState = WorkspaceLifecycleState.active,
  double monthlyFeeUGX = 70000,
  double amountPaidUGX = 70000,
  required DateTime trialEndsAt,
}) {
  return BusinessModel(
    id: id,
    businessName: 'Test Enterprise',
    businessType: BusinessType.values.first,
    planName: 'Business',
    planId: planId,
    bossName: 'Owner',
    phone: '+256700000001',
    bossPin: '1234',
    isBlocked: isBlocked,
    lifecycleState: lifecycleState,
    monthlyFeeUGX: monthlyFeeUGX,
    amountPaidUGX: amountPaidUGX,
    trialEndsAt: trialEndsAt,
    branches: [
      BranchModel(
        id: 'br_1',
        name: 'Main Branch',
        openTime: '08:00',
        closeTime: '20:00',
        workers: const [],
      ),
    ],
  );
}

SignedWorkspaceLicense _issueAsymmetricLicense({
  String tenantId = 'biz_test_01',
  String uid = 'uid_owner_01',
  String planId = 'business',
  required DateTime issuedAtUtc,
  required DateTime expiresAtUtc,
  int offlineGraceDays = 7,
  int maxMonthlyReceipts = 30,
  String? overrideSignatureBase64,
}) {
  final unsigned = SignedWorkspaceLicense(
    licenseId: 'lic_001',
    tenantId: tenantId,
    uid: uid,
    planId: planId,
    issuedAtUtc: issuedAtUtc,
    expiresAtUtc: expiresAtUtc,
    offlineGraceDays: offlineGraceDays,
    maxMonthlyReceipts: maxMonthlyReceipts,
    signatureBase64: '',
  );
  final sig =
      overrideSignatureBase64 ??
      _signWithServerPrivateKey(unsigned.canonicalPayload());
  return SignedWorkspaceLicense(
    licenseId: unsigned.licenseId,
    tenantId: unsigned.tenantId,
    uid: unsigned.uid,
    planId: unsigned.planId,
    issuedAtUtc: unsigned.issuedAtUtc,
    expiresAtUtc: unsigned.expiresAtUtc,
    offlineGraceDays: unsigned.offlineGraceDays,
    maxMonthlyReceipts: unsigned.maxMonthlyReceipts,
    signatureBase64: sig,
  );
}

void main() {
  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_lic_test_');
    Hive.init(dir.path);
    await Hive.openBox('tmg_signed_licenses_v1');
    TmgWorkspaceAuthorizationService.resetStateForTesting();
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
  });

  test('1. Missing license denies transactions even if local BusinessModel says paid', () {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final forgedLocalBiz = _sampleBusiness(
      amountPaidUGX: 999999,
      trialEndsAt: now.add(const Duration(days: 365)),
    );
    final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      forgedLocalBiz,
      nowUtc: now,
    );
    expect(decision.status, WorkspaceLicenseStatus.missing);
    expect(decision.canCreateTransactions, isFalse);
    expect(decision.isReadOnlyMode, isTrue);
  });

  test('2. Forged RSA signature or tampered plan/expiry is rejected', () async {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final valid = _issueAsymmetricLicense(
      planId: 'free',
      issuedAtUtc: now,
      expiresAtUtc: now.add(const Duration(days: 30)),
    );
    final tampered = SignedWorkspaceLicense(
      licenseId: valid.licenseId,
      tenantId: valid.tenantId,
      uid: valid.uid,
      planId: 'enterprise',
      issuedAtUtc: valid.issuedAtUtc,
      expiresAtUtc: valid.expiresAtUtc,
      offlineGraceDays: valid.offlineGraceDays,
      maxMonthlyReceipts: valid.maxMonthlyReceipts,
      signatureBase64: valid.signatureBase64,
    );
    expect(
      await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(tampered),
      isFalse,
    );

    final biz = _sampleBusiness(trialEndsAt: now.add(const Duration(days: 30)));
    final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      biz,
      nowUtc: now,
    );
    expect(decision.status, WorkspaceLicenseStatus.missing);
    expect(decision.canCreateTransactions, isFalse);
  });

  test('3. Valid RSA-signed active license permits transactions within offline grace window', () async {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final valid = _issueAsymmetricLicense(
      issuedAtUtc: now,
      expiresAtUtc: now.add(const Duration(days: 30)),
      offlineGraceDays: 7,
    );
    expect(
      await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(valid),
      isTrue,
    );

    final biz = _sampleBusiness(trialEndsAt: now.add(const Duration(days: 30)));
    final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      biz,
      nowUtc: now.add(const Duration(days: 3)),
      activeActorUid: 'uid_owner_01',
    );
    expect(decision.status, WorkspaceLicenseStatus.active);
    expect(decision.canCreateTransactions, isTrue);
  });

  test('4. License bound to another UID is rejected', () async {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final valid = _issueAsymmetricLicense(
      uid: 'uid_owner_01',
      issuedAtUtc: now,
      expiresAtUtc: now.add(const Duration(days: 30)),
    );
    await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(valid);

    final biz = _sampleBusiness(trialEndsAt: now.add(const Duration(days: 30)));
    final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      biz,
      nowUtc: now,
      activeActorUid: 'uid_other_user_99',
    );
    expect(decision.status, WorkspaceLicenseStatus.invalid);
    expect(decision.canCreateTransactions, isFalse);
  });

  test('5. Free-tier license enforces explicit monthly receipt cap', () async {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final freeLic = _issueAsymmetricLicense(
      planId: 'free',
      issuedAtUtc: now,
      expiresAtUtc: now.add(const Duration(days: 365)),
      maxMonthlyReceipts: 30,
    );
    await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(freeLic);

    final biz = _sampleBusiness(
      planId: 'free',
      trialEndsAt: now.add(const Duration(days: 365)),
    );
    expect(
      TmgWorkspaceAuthorizationService.evaluateWorkspace(
        biz,
        nowUtc: now,
        currentMonthReceipts: 29,
      ).canCreateTransactions,
      isTrue,
    );
    expect(
      TmgWorkspaceAuthorizationService.evaluateWorkspace(
        biz,
        nowUtc: now,
        currentMonthReceipts: 30,
      ).canCreateTransactions,
      isFalse,
    );
  });

  test('6. Expired license & 7-day offline grace expiration lock workspace to read-only', () async {
    final issued = DateTime.utc(2026, 12, 1, 10, 0);
    final lic = _issueAsymmetricLicense(
      issuedAtUtc: issued,
      expiresAtUtc: issued.add(const Duration(days: 30)),
      offlineGraceDays: 7,
    );
    await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(lic);

    final biz = _sampleBusiness(
      trialEndsAt: issued.add(const Duration(days: 30)),
    );
    final nineDaysLater = issued.add(const Duration(days: 9));
    final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      biz,
      nowUtc: nineDaysLater,
    );
    expect(decision.status, WorkspaceLicenseStatus.expired);
    expect(decision.canCreateTransactions, isFalse);
  });

  test('7. Per-tenant isolation & device clock rollback detection', () async {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final licA = _issueAsymmetricLicense(
      tenantId: 'biz_A',
      issuedAtUtc: now,
      expiresAtUtc: now.add(const Duration(days: 30)),
    );
    await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(licA);

    final bizB = _sampleBusiness(
      id: 'biz_B',
      trialEndsAt: now.add(const Duration(days: 30)),
    );
    expect(
      TmgWorkspaceAuthorizationService.evaluateWorkspace(
        bizB,
        nowUtc: now,
      ).status,
      WorkspaceLicenseStatus.missing,
    );

    final bizA = _sampleBusiness(
      id: 'biz_A',
      trialEndsAt: now.add(const Duration(days: 30)),
    );
    final rolledBack = now.subtract(const Duration(hours: 2));
    expect(
      TmgWorkspaceAuthorizationService.evaluateWorkspace(
        bizA,
        nowUtc: rolledBack,
      ).status,
      WorkspaceLicenseStatus.invalid,
    );
  });

  test('8. Stored RSA-signed license persists across simulated offline app restart', () async {
    final now = DateTime.utc(2026, 12, 20, 10, 0);
    final lic = _issueAsymmetricLicense(
      tenantId: 'biz_restart_01',
      issuedAtUtc: now,
      expiresAtUtc: now.add(const Duration(days: 30)),
    );
    expect(
      await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(lic),
      isTrue,
    );

    // Clear in-memory cache to simulate cold app restart offline
    TmgWorkspaceAuthorizationService.resetStateForTesting();
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;

    final biz = _sampleBusiness(
      id: 'biz_restart_01',
      trialEndsAt: now.add(const Duration(days: 30)),
    );
    final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
      biz,
      nowUtc: now.add(const Duration(hours: 6)),
    );
    expect(decision.status, WorkspaceLicenseStatus.active);
    expect(decision.canCreateTransactions, isTrue);
  });
}
