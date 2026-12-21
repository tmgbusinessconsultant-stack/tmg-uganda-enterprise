import 'dart:convert';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:hive/hive.dart';
import '../../features/platform_v2/domain/platform_v2_models.dart';
import '../../models/business_model.dart';

enum WorkspaceLicenseStatus {
  active,
  trial,
  free,
  expired,
  suspended,
  missing,
  invalid,
}

class SignedWorkspaceLicense {
  final String licenseId;
  final String tenantId;
  final String uid;
  final String planId;
  final DateTime issuedAtUtc;
  final DateTime expiresAtUtc;
  final int offlineGraceDays;
  final int maxMonthlyReceipts;
  final String signatureBase64;

  const SignedWorkspaceLicense({
    required this.licenseId,
    required this.tenantId,
    required this.uid,
    required this.planId,
    required this.issuedAtUtc,
    required this.expiresAtUtc,
    this.offlineGraceDays = 7,
    this.maxMonthlyReceipts = 30,
    required this.signatureBase64,
  });

  String canonicalPayload() =>
      '$licenseId|$tenantId|$uid|${planId.toLowerCase()}|${issuedAtUtc.toUtc().toIso8601String()}|${expiresAtUtc.toUtc().toIso8601String()}|$offlineGraceDays|$maxMonthlyReceipts';

  Map<String, dynamic> toJson() => {
        'licenseId': licenseId,
        'tenantId': tenantId,
        'uid': uid,
        'planId': planId,
        'issuedAtUtc': issuedAtUtc.toUtc().toIso8601String(),
        'expiresAtUtc': expiresAtUtc.toUtc().toIso8601String(),
        'offlineGraceDays': offlineGraceDays,
        'maxMonthlyReceipts': maxMonthlyReceipts,
        'signatureBase64': signatureBase64,
      };

  static SignedWorkspaceLicense? fromJson(Map<String, dynamic> map) {
    try {
      return SignedWorkspaceLicense(
        licenseId: (map['licenseId'] ?? '').toString(),
        tenantId: (map['tenantId'] ?? '').toString(),
        uid: (map['uid'] ?? '').toString(),
        planId: (map['planId'] ?? '').toString(),
        issuedAtUtc: DateTime.parse(map['issuedAtUtc'].toString()).toUtc(),
        expiresAtUtc: DateTime.parse(map['expiresAtUtc'].toString()).toUtc(),
        offlineGraceDays: int.tryParse((map['offlineGraceDays'] ?? '7').toString()) ?? 7,
        maxMonthlyReceipts: int.tryParse((map['maxMonthlyReceipts'] ?? '30').toString()) ?? 30,
        signatureBase64: (map['signatureBase64'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }
}

class WorkspaceEntitlementDecision {
  final WorkspaceLicenseStatus status;
  final bool canEnterWorkspace;
  final bool canCreateTransactions;
  final bool isReadOnlyMode;
  final int maxMonthlyReceipts;
  final String denialReason;

  const WorkspaceEntitlementDecision({
    required this.status,
    required this.canEnterWorkspace,
    required this.canCreateTransactions,
    required this.isReadOnlyMode,
    this.maxMonthlyReceipts = 0,
    this.denialReason = '',
  });
}

class TmgWorkspaceAuthorizationService {
  static const String _boxName = 'tmg_signed_licenses_v1';
  static final Map<String, SignedWorkspaceLicense> _memoryLicenses = {};
  static final Map<String, DateTime> _highestClockPerTenant = {};

  static const String defaultPublicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAmgH1oMX+g7NdwoS26ZiT
Zzu/Hp+fYTsgKQj3NnpF3pnmi0vZofsfvaWAtcu3M9oiHilq6L4uEebmB5egElH1
Vk/hy8iFfuKMCWI04RmyeBrL1fpmlIXlv67aWeLdosz9QW2W2j/Gsu8wtFcEZXHd
orBZNPDO1ZHacpGiRacC6JAkaWlgUVUt8eCsIPFpygupt/Fij7oxF55jH4uAY9mC
4IIiZGGOFYoCFUboRZBM/BvZQ3ogzYS4oOj17zjNbbiVDv1by75Wsp0taoaDvqaR
U42arPPx+tts59n+RSL1pikitb6PoPRkKPw+gSBfTy2tXgx/ZBVCcE5EHB3NY8RL
vwIDAQAB
-----END PUBLIC KEY-----
''';

  static String publicKeyPem = defaultPublicKeyPem;

  static void resetStateForTesting() {
    _memoryLicenses.clear();
    _highestClockPerTenant.clear();
    publicKeyPem = defaultPublicKeyPem;
  }

  static Future<Box<dynamic>?> _openStorageBox() async {
    try {
      if (Hive.isBoxOpen(_boxName)) return Hive.box(_boxName);
      return await Hive.openBox(_boxName);
    } catch (_) {
      return null;
    }
  }

  static bool verifyLicenseSignature(
    SignedWorkspaceLicense license, {
    String? overridePublicKeyPem,
  }) {
    if (license.signatureBase64.trim().isEmpty || license.tenantId.trim().isEmpty) {
      return false;
    }
    try {
      final parser = enc.RSAKeyParser();
      final dynamic pubKey = parser.parse(overridePublicKeyPem ?? publicKeyPem);
      final signer = enc.Signer(enc.RSASigner(enc.RSASignDigest.SHA256, publicKey: pubKey));
      final sigBytes = base64Decode(license.signatureBase64.trim());
      return signer.verifyBytes(
        Uint8List.fromList(utf8.encode(license.canonicalPayload())),
        enc.Encrypted(sigBytes),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<bool> storeServerIssuedLicense(
    SignedWorkspaceLicense license, {
    String? overridePublicKeyPem,
  }) async {
    if (!verifyLicenseSignature(license, overridePublicKeyPem: overridePublicKeyPem)) {
      return false;
    }
    final cleanTenant = license.tenantId.trim();
    final existing = await getStoredLicenseAsync(cleanTenant);
    if (existing != null && license.issuedAtUtc.isBefore(existing.issuedAtUtc)) {
      return false;
    }

    _memoryLicenses[cleanTenant] = license;
    final prevHigh = _highestClockPerTenant[cleanTenant];
    if (prevHigh == null || license.issuedAtUtc.isAfter(prevHigh)) {
      _highestClockPerTenant[cleanTenant] = license.issuedAtUtc;
    }

    final box = await _openStorageBox();
    if (box != null) {
      await box.put(cleanTenant, jsonEncode(license.toJson()));
      await box.put('clock::$cleanTenant', _highestClockPerTenant[cleanTenant]!.toIso8601String());
    }
    return true;
  }

  static SignedWorkspaceLicense? getStoredLicense(String tenantId) {
    final cleanTenant = tenantId.trim();
    if (_memoryLicenses.containsKey(cleanTenant)) {
      return _memoryLicenses[cleanTenant];
    }
    try {
      if (Hive.isBoxOpen(_boxName)) {
        final raw = Hive.box(_boxName).get(cleanTenant);
        if (raw is String && raw.isNotEmpty) {
          final parsed = SignedWorkspaceLicense.fromJson(
            Map<String, dynamic>.from(jsonDecode(raw) as Map),
          );
          if (parsed != null) {
            _memoryLicenses[cleanTenant] = parsed;
            return parsed;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<SignedWorkspaceLicense?> getStoredLicenseAsync(String tenantId) async {
    final inMem = getStoredLicense(tenantId);
    if (inMem != null) return inMem;
    final box = await _openStorageBox();
    if (box == null) return null;
    final raw = box.get(tenantId.trim());
    if (raw is String && raw.isNotEmpty) {
      final parsed = SignedWorkspaceLicense.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      if (parsed != null) {
        _memoryLicenses[tenantId.trim()] = parsed;
        return parsed;
      }
    }
    return null;
  }

  static bool _detectTenantClockRollback(String tenantId, DateTime nowUtc) {
    final cleanTenant = tenantId.trim();
    DateTime? highest = _highestClockPerTenant[cleanTenant];
    if (highest == null && Hive.isBoxOpen(_boxName)) {
      final raw = Hive.box(_boxName).get('clock::$cleanTenant');
      if (raw is String && raw.isNotEmpty) {
        highest = DateTime.tryParse(raw)?.toUtc();
      }
    }
    if (highest != null &&
        nowUtc.isBefore(highest.subtract(const Duration(minutes: 15)))) {
      return true;
    }
    if (highest == null || nowUtc.isAfter(highest)) {
      _highestClockPerTenant[cleanTenant] = nowUtc;
      if (Hive.isBoxOpen(_boxName)) {
        Hive.box(_boxName).put('clock::$cleanTenant', nowUtc.toIso8601String());
      }
    }
    return false;
  }

  static WorkspaceEntitlementDecision evaluateWorkspace(
    BusinessModel business, {
    DateTime? nowUtc,
    String? activeActorUid,
    int currentMonthReceipts = 0,
    String? overridePublicKeyPem,
  }) {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final tenantId = business.id.trim();

    // Demo sandbox: transactable by design, no server license required. Purged on exit.
    if (business.isDemo) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.trial,
        canEnterWorkspace: true,
        canCreateTransactions: true,
        isReadOnlyMode: false,
        maxMonthlyReceipts: 999999,
      );
    }

    if (business.isBlocked ||
        business.lifecycleState == WorkspaceLifecycleState.suspended) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.suspended,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'Workspace is suspended. Contact TMG Support or renew billing.',
      );
    }

    if (_detectTenantClockRollback(tenantId, now)) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.invalid,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'Device clock anomaly detected. Connect online to verify workspace license.',
      );
    }

    // Trial without stored license yet (just registered, server license pending):
    // allow transactions until trialEndsAt. Time-bound, not a bypass.
    try {
      final trialEnd = (business as dynamic).trialEndsAt as DateTime?;
      if (trialEnd != null && now.isBefore(trialEnd.toUtc())) {
        return const WorkspaceEntitlementDecision(
          status: WorkspaceLicenseStatus.trial,
          canEnterWorkspace: true,
          canCreateTransactions: true,
          isReadOnlyMode: false,
          maxMonthlyReceipts: 999999,
        );
      }
    } catch (_) {}

    final license = getStoredLicense(tenantId);
    if (license == null) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.missing,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'No server-issued workspace license found. Connect online and verify your email.',
      );
    }

    if (license.tenantId.trim() != tenantId ||
        !verifyLicenseSignature(license, overridePublicKeyPem: overridePublicKeyPem)) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.invalid,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'Workspace license signature is invalid or belongs to another tenant.',
      );
    }

    final cleanActorUid = (activeActorUid ?? '').trim();
    if (cleanActorUid.isNotEmpty &&
        license.uid.trim().isNotEmpty &&
        license.uid.trim() != cleanActorUid) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.invalid,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'Workspace license is bound to a different authorized user.',
      );
    }

    if (now.isAfter(license.expiresAtUtc)) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.expired,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'Subscription or trial license has expired. Renew online to restore transactions.',
      );
    }

    final offlineLeaseEnd = license.issuedAtUtc.add(Duration(days: license.offlineGraceDays));
    if (now.isAfter(offlineLeaseEnd)) {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.expired,
        canEnterWorkspace: true,
        canCreateTransactions: false,
        isReadOnlyMode: true,
        denialReason: 'Offline grace period expired. Connect online to refresh your workspace license.',
      );
    }

    final plan = license.planId.trim().toLowerCase();
    if (plan == 'free') {
      final limit = license.maxMonthlyReceipts > 0 ? license.maxMonthlyReceipts : 30;
      if (currentMonthReceipts >= limit) {
        return WorkspaceEntitlementDecision(
          status: WorkspaceLicenseStatus.free,
          canEnterWorkspace: true,
          canCreateTransactions: false,
          isReadOnlyMode: true,
          maxMonthlyReceipts: limit,
          denialReason: 'Free-tier monthly receipt limit ($limit) reached. Upgrade plan to continue.',
        );
      }
      return WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.free,
        canEnterWorkspace: true,
        canCreateTransactions: true,
        isReadOnlyMode: false,
        maxMonthlyReceipts: limit,
      );
    }

    if (plan == 'trial') {
      return const WorkspaceEntitlementDecision(
        status: WorkspaceLicenseStatus.trial,
        canEnterWorkspace: true,
        canCreateTransactions: true,
        isReadOnlyMode: false,
        maxMonthlyReceipts: 999999,
      );
    }

    return const WorkspaceEntitlementDecision(
      status: WorkspaceLicenseStatus.active,
      canEnterWorkspace: true,
      canCreateTransactions: true,
      isReadOnlyMode: false,
      maxMonthlyReceipts: 999999,
    );
  }
}