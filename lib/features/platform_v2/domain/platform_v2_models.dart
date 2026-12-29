import 'dart:convert';

import 'package:crypto/crypto.dart';

enum WorkspaceLifecycleState {
  draft('Draft'),
  pendingActivation('Pending Activation'),
  trial('Trial'),
  active('Active'),
  suspended('Suspended'),
  expired('Expired'),
  archived('Archived');

  final String label;
  const WorkspaceLifecycleState(this.label);

  static WorkspaceLifecycleState fromName(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll('_', '');
    for (final v in WorkspaceLifecycleState.values) {
      if (v.name.toLowerCase() == clean) return v;
    }
    return WorkspaceLifecycleState.trial;
  }
}

enum WorkspaceMemberRole {
  owner('Owner'),
  manager('Manager'),
  accountant('Accountant'),
  cashier('Cashier'),
  auditor('Auditor');

  final String label;
  const WorkspaceMemberRole(this.label);

  static WorkspaceMemberRole fromName(String raw) {
    final clean = raw.trim().toLowerCase();
    for (final v in WorkspaceMemberRole.values) {
      if (v.name.toLowerCase() == clean) return v;
    }
    return WorkspaceMemberRole.cashier;
  }
}

class WorkspaceMember {
  final String memberId;
  final String userId;
  final String displayName;
  final WorkspaceMemberRole role;
  final List<String> branchIds;
  final DateTime joinedAt;

  const WorkspaceMember({
    required this.memberId,
    required this.userId,
    required this.displayName,
    required this.role,
    this.branchIds = const [],
    required this.joinedAt,
  });

  Map<String, dynamic> toJson() => {
    'memberId': memberId,
    'userId': userId,
    'displayName': displayName,
    'role': role.name,
    'branchIds': branchIds,
    'joinedAt': joinedAt.toIso8601String(),
  };

  factory WorkspaceMember.fromJson(Map<String, dynamic> json) {
    return WorkspaceMember(
      memberId: (json['memberId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      role: WorkspaceMemberRole.fromName(
        (json['role'] ?? 'cashier').toString(),
      ),
      branchIds: (json['branchIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      joinedAt:
          DateTime.tryParse((json['joinedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

enum TmgAccountType {
  personal('Personal'),
  business('Business');

  final String label;
  const TmgAccountType(this.label);

  static TmgAccountType fromName(String raw) {
    return raw.toLowerCase() == 'personal'
        ? TmgAccountType.personal
        : TmgAccountType.business;
  }
}

enum TmgPlanTier {
  free('Free'),
  personal('Personal'),
  business('Business'),
  enterprise('Enterprise');

  final String label;
  const TmgPlanTier(this.label);

  static TmgPlanTier fromName(String raw) {
    final clean = raw.trim().toLowerCase();
    if (clean.contains('enterprise')) return TmgPlanTier.enterprise;
    if (clean.contains('personal')) return TmgPlanTier.personal;
    if (clean.contains('business') ||
        clean.contains('growth') ||
        clean.contains('starter')) {
      return TmgPlanTier.business;
    }
    return TmgPlanTier.free;
  }
}

enum WatermarkPolicyMode {
  forced('forced'),
  optional('optional'),
  custom('custom');

  final String code;
  const WatermarkPolicyMode(this.code);

  static WatermarkPolicyMode fromCode(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'forced':
        return WatermarkPolicyMode.forced;
      case 'custom':
        return WatermarkPolicyMode.custom;
      default:
        return WatermarkPolicyMode.optional;
    }
  }
}

class TmgSubscriptionPlan {
  final String planId;
  final TmgPlanTier tier;
  final String name;
  final TmgAccountType? targetAccountType;
  final double monthlyUsd;
  final double yearlyUsd;
  final int maxDocumentsPerMonth; // -1 = unlimited
  final int maxAiGenerationsPerMonth; // -1 = unlimited
  final int maxStorageBytes; // -1 = unlimited
  final int maxBranches; // -1 = unlimited
  final int maxStaff; // -1 = unlimited
  final bool allowPos;
  final bool allowInventory;
  final bool allowPayroll;
  final bool allowPdf;
  final bool allowDocx;
  final bool allowAuditLogs;
  final bool allowRetentionPolicies;
  final WatermarkPolicyMode watermarkMode;
  final String defaultWatermarkText;
  final bool isEnabled;
  final bool isArchived;
  final int trialDays;

  const TmgSubscriptionPlan({
    required this.planId,
    required this.tier,
    required this.name,
    this.targetAccountType,
    required this.monthlyUsd,
    required this.yearlyUsd,
    required this.maxDocumentsPerMonth,
    required this.maxAiGenerationsPerMonth,
    required this.maxStorageBytes,
    required this.maxBranches,
    required this.maxStaff,
    required this.allowPos,
    required this.allowInventory,
    required this.allowPayroll,
    required this.allowPdf,
    required this.allowDocx,
    required this.allowAuditLogs,
    required this.allowRetentionPolicies,
    required this.watermarkMode,
    required this.defaultWatermarkText,
    this.isEnabled = true,
    this.isArchived = false,
    this.trialDays = 14,
  });

  Map<String, dynamic> toJson() => {
    'planId': planId,
    'tier': tier.name,
    'name': name,
    'targetAccountType': targetAccountType?.name,
    'monthlyUsd': monthlyUsd,
    'yearlyUsd': yearlyUsd,
    'maxDocumentsPerMonth': maxDocumentsPerMonth,
    'maxAiGenerationsPerMonth': maxAiGenerationsPerMonth,
    'maxStorageBytes': maxStorageBytes,
    'maxBranches': maxBranches,
    'maxStaff': maxStaff,
    'allowPos': allowPos,
    'allowInventory': allowInventory,
    'allowPayroll': allowPayroll,
    'allowPdf': allowPdf,
    'allowDocx': allowDocx,
    'allowAuditLogs': allowAuditLogs,
    'allowRetentionPolicies': allowRetentionPolicies,
    'watermarkMode': watermarkMode.code,
    'defaultWatermarkText': defaultWatermarkText,
    'isEnabled': isEnabled,
    'isArchived': isArchived,
    'trialDays': trialDays,
  };

  factory TmgSubscriptionPlan.fromJson(Map<String, dynamic> map) {
    final tier = TmgPlanTier.fromName(
      (map['tier'] ?? map['planId'] ?? 'free').toString(),
    );
    return TmgSubscriptionPlan(
      planId: (map['planId'] ?? tier.name).toString(),
      tier: tier,
      name: (map['name'] ?? tier.label).toString(),
      targetAccountType: map['targetAccountType'] != null
          ? TmgAccountType.fromName(map['targetAccountType'].toString())
          : null,
      monthlyUsd: double.tryParse((map['monthlyUsd'] ?? '0').toString()) ?? 0.0,
      yearlyUsd: double.tryParse((map['yearlyUsd'] ?? '0').toString()) ?? 0.0,
      maxDocumentsPerMonth:
          int.tryParse((map['maxDocumentsPerMonth'] ?? '3').toString()) ?? 3,
      maxAiGenerationsPerMonth:
          int.tryParse((map['maxAiGenerationsPerMonth'] ?? '2').toString()) ??
          2,
      maxStorageBytes:
          int.tryParse((map['maxStorageBytes'] ?? '52428800').toString()) ??
          52428800,
      maxBranches: int.tryParse((map['maxBranches'] ?? '1').toString()) ?? 1,
      maxStaff: int.tryParse((map['maxStaff'] ?? '2').toString()) ?? 2,
      allowPos: map['allowPos'] == true,
      allowInventory: map['allowInventory'] == true,
      allowPayroll: map['allowPayroll'] == true,
      allowPdf: map['allowPdf'] != false,
      allowDocx: map['allowDocx'] == true,
      allowAuditLogs: map['allowAuditLogs'] == true,
      allowRetentionPolicies: map['allowRetentionPolicies'] == true,
      watermarkMode: WatermarkPolicyMode.fromCode(
        (map['watermarkMode'] ?? 'optional').toString(),
      ),
      defaultWatermarkText: (map['defaultWatermarkText'] ?? '').toString(),
      isEnabled: map['isEnabled'] != false,
      isArchived: map['isArchived'] == true,
      trialDays: int.tryParse((map['trialDays'] ?? '14').toString()) ?? 14,
    );
  }
}

class TmgFeatureFlags {
  bool aiWriterEnabled;
  bool realtimePresenceEnabled;
  bool eSignatureEnabled;
  bool templatesEnabled;
  bool watermarkEnabled;

  TmgFeatureFlags({
    this.aiWriterEnabled = true,
    this.realtimePresenceEnabled = true,
    this.eSignatureEnabled = true,
    this.templatesEnabled = true,
    this.watermarkEnabled = true,
  });

  Map<String, dynamic> toJson() => {
    'ai_writer_enabled': aiWriterEnabled,
    'realtime_presence_enabled': realtimePresenceEnabled,
    'e_signature_enabled': eSignatureEnabled,
    'templates_enabled': templatesEnabled,
    'watermark_enabled': watermarkEnabled,
  };

  factory TmgFeatureFlags.fromJson(Map<String, dynamic> map) => TmgFeatureFlags(
    aiWriterEnabled: map['ai_writer_enabled'] != false,
    realtimePresenceEnabled: map['realtime_presence_enabled'] != false,
    eSignatureEnabled: map['e_signature_enabled'] != false,
    templatesEnabled: map['templates_enabled'] != false,
    watermarkEnabled: map['watermark_enabled'] != false,
  );
}

class TmgUserAccount {
  final String uid;
  TmgAccountType accountType;
  String subscriptionPlanId;
  String fullName;
  String phone;
  String email;
  String pinHash;
  String countryCode;
  String currencyCode;
  String localeCode;
  String timezoneId;
  String? linkedBusinessId;
  final DateTime createdAtUtc;
  String status;
  int failedLoginAttempts;
  DateTime? lockUntilUtc;
  String lastDeviceFingerprint;
  int documentsCreatedThisMonth;
  int aiGenerationsThisMonth;
  int storageBytesUsed;

  TmgUserAccount({
    required this.uid,
    required this.accountType,
    required this.subscriptionPlanId,
    required this.fullName,
    required this.phone,
    this.email = '',
    required this.pinHash,
    this.countryCode = 'US',
    this.currencyCode = 'USD',
    this.localeCode = 'en_US',
    this.timezoneId = 'UTC',
    this.linkedBusinessId,
    DateTime? createdAtUtc,
    this.status = 'ACTIVE',
    this.failedLoginAttempts = 0,
    this.lockUntilUtc,
    this.lastDeviceFingerprint = 'web_client',
    this.documentsCreatedThisMonth = 0,
    this.aiGenerationsThisMonth = 0,
    this.storageBytesUsed = 0,
  }) : createdAtUtc = (createdAtUtc ?? DateTime.now()).toUtc();

  bool get isLocked =>
      lockUntilUtc != null && DateTime.now().toUtc().isBefore(lockUntilUtc!);

  static String hashPin(String pin) =>
      sha256.convert(utf8.encode('tmg_v2_salt:${pin.trim()}')).toString();

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'accountType': accountType.name,
    'subscriptionPlanId': subscriptionPlanId,
    'fullName': fullName,
    'phone': phone,
    'email': email,
    'pinHash': pinHash,
    'countryCode': countryCode,
    'currencyCode': currencyCode,
    'localeCode': localeCode,
    'timezoneId': timezoneId,
    'linkedBusinessId': linkedBusinessId,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'status': status,
    'failedLoginAttempts': failedLoginAttempts,
    'lockUntilUtc': lockUntilUtc?.toIso8601String(),
    'lastDeviceFingerprint': lastDeviceFingerprint,
    'documentsCreatedThisMonth': documentsCreatedThisMonth,
    'aiGenerationsThisMonth': aiGenerationsThisMonth,
    'storageBytesUsed': storageBytesUsed,
  };

  factory TmgUserAccount.fromJson(Map<String, dynamic> map) => TmgUserAccount(
    uid: (map['uid'] ?? '').toString(),
    accountType: TmgAccountType.fromName(
      (map['accountType'] ?? 'business').toString(),
    ),
    subscriptionPlanId: (map['subscriptionPlanId'] ?? 'free').toString(),
    fullName: (map['fullName'] ?? '').toString(),
    phone: (map['phone'] ?? '').toString(),
    email: (map['email'] ?? '').toString(),
    pinHash: (map['pinHash'] ?? '').toString(),
    countryCode: (map['countryCode'] ?? 'US').toString(),
    currencyCode: (map['currencyCode'] ?? 'USD').toString(),
    localeCode: (map['localeCode'] ?? 'en_US').toString(),
    timezoneId: (map['timezoneId'] ?? 'UTC').toString(),
    linkedBusinessId: map['linkedBusinessId']?.toString(),
    createdAtUtc:
        (DateTime.tryParse((map['createdAtUtc'] ?? '').toString()) ??
                DateTime.now())
            .toUtc(),
    status: (map['status'] ?? 'ACTIVE').toString(),
    failedLoginAttempts:
        int.tryParse((map['failedLoginAttempts'] ?? '0').toString()) ?? 0,
    lockUntilUtc: map['lockUntilUtc'] != null
        ? DateTime.tryParse(map['lockUntilUtc'].toString())?.toUtc()
        : null,
    lastDeviceFingerprint: (map['lastDeviceFingerprint'] ?? 'web_client')
        .toString(),
    documentsCreatedThisMonth:
        int.tryParse((map['documentsCreatedThisMonth'] ?? '0').toString()) ?? 0,
    aiGenerationsThisMonth:
        int.tryParse((map['aiGenerationsThisMonth'] ?? '0').toString()) ?? 0,
    storageBytesUsed:
        int.tryParse((map['storageBytesUsed'] ?? '0').toString()) ?? 0,
  );
}

/// Updated P2: Embedded Image Metadata (Firebase Storage: document_images/{workspaceId}/{documentId}/...)
class DocumentImageAttachment {
  final String imageId;
  final String documentId;
  final String storagePath;
  final String downloadUrl;
  final String uploadedBy;
  final DateTime uploadedAtUtc;
  final int fileSizeBytes;
  final String contentType;
  DocumentImageAttachment({
    required this.imageId,
    required this.documentId,
    required this.storagePath,
    this.downloadUrl = '',
    required this.uploadedBy,
    DateTime? uploadedAtUtc,
    required this.fileSizeBytes,
    this.contentType = 'image/png',
  }) : uploadedAtUtc = (uploadedAtUtc ?? DateTime.now()).toUtc();
  Map<String, dynamic> toJson() => {
    'imageId': imageId,
    'documentId': documentId,
    'storagePath': storagePath,
    'downloadUrl': downloadUrl,
    'uploadedBy': uploadedBy,
    'uploadedAtUtc': uploadedAtUtc.toIso8601String(),
    'fileSizeBytes': fileSizeBytes,
    'contentType': contentType,
  };
  factory DocumentImageAttachment.fromJson(Map<String, dynamic> map) =>
      DocumentImageAttachment(
        imageId: (map['imageId'] ?? '').toString(),
        documentId: (map['documentId'] ?? '').toString(),
        storagePath: (map['storagePath'] ?? '').toString(),
        downloadUrl: (map['downloadUrl'] ?? '').toString(),
        uploadedBy: (map['uploadedBy'] ?? '').toString(),
        uploadedAtUtc:
            (DateTime.tryParse((map['uploadedAtUtc'] ?? '').toString()) ??
                    DateTime.now())
                .toUtc(),
        fileSizeBytes:
            int.tryParse((map['fileSizeBytes'] ?? '0').toString()) ?? 0,
        contentType: (map['contentType'] ?? 'image/png').toString(),
      );
}

/// Updated P2: Signature System (Typed, Drawn, Uploaded -> signatures/{userId}/primary_signature.png)
enum SignatureCaptureType {
  typed('Typed'),
  drawn('Drawn'),
  uploaded('Uploaded');

  final String label;
  const SignatureCaptureType(this.label);
  static SignatureCaptureType fromName(String raw) {
    return SignatureCaptureType.values.firstWhere(
      (e) => e.name == raw || e.label.toLowerCase() == raw.toLowerCase(),
      orElse: () => SignatureCaptureType.typed,
    );
  }
}

class DocumentSignatureRecord {
  final String signatureId;
  final SignatureCaptureType captureType;
  final String signerUserId;
  final String signerName;
  final String typedValue;
  final String storagePath;
  final DateTime signedAtUtc;
  final String signatureHash;
  DocumentSignatureRecord({
    required this.signatureId,
    required this.captureType,
    required this.signerUserId,
    required this.signerName,
    this.typedValue = '',
    this.storagePath = '',
    DateTime? signedAtUtc,
    required this.signatureHash,
  }) : signedAtUtc = (signedAtUtc ?? DateTime.now()).toUtc();
  static String computeHash({
    required String documentId,
    required String signerUserId,
    required String documentDeltaJson,
    required DateTime signedAtUtc,
  }) {
    final payload =
        '$documentId|$signerUserId|${signedAtUtc.toIso8601String()}|$documentDeltaJson';
    return sha256.convert(utf8.encode(payload)).toString();
  }

  Map<String, dynamic> toJson() => {
    'signatureId': signatureId,
    'captureType': captureType.name,
    'signerUserId': signerUserId,
    'signerName': signerName,
    'typedValue': typedValue,
    'storagePath': storagePath,
    'signedAtUtc': signedAtUtc.toIso8601String(),
    'signatureHash': signatureHash,
  };
  factory DocumentSignatureRecord.fromJson(Map<String, dynamic> map) =>
      DocumentSignatureRecord(
        signatureId: (map['signatureId'] ?? '').toString(),
        captureType: SignatureCaptureType.fromName(
          (map['captureType'] ?? 'typed').toString(),
        ),
        signerUserId: (map['signerUserId'] ?? '').toString(),
        signerName: (map['signerName'] ?? '').toString(),
        typedValue: (map['typedValue'] ?? '').toString(),
        storagePath: (map['storagePath'] ?? '').toString(),
        signedAtUtc:
            (DateTime.tryParse((map['signedAtUtc'] ?? '').toString()) ??
                    DateTime.now())
                .toUtc(),
        signatureHash: (map['signatureHash'] ?? '').toString(),
      );
}

/// Updated P2: Compliance Retention & Legal Hold Engine
enum DocumentLifecycleState {
  active('ACTIVE'),
  archived('ARCHIVED'),
  legalHold('LEGAL_HOLD'),
  deleted('DELETED');

  final String code;
  const DocumentLifecycleState(this.code);
  static DocumentLifecycleState fromCode(String raw) {
    return DocumentLifecycleState.values.firstWhere(
      (e) =>
          e.code == raw.toUpperCase() ||
          e.name.toLowerCase() == raw.toLowerCase(),
      orElse: () => DocumentLifecycleState.active,
    );
  }
}

class RetentionPolicy {
  final String policyId;
  final String name;
  final int retainYears;
  final bool autoArchive;
  final bool autoDelete;
  final bool legalHoldSupported;
  const RetentionPolicy({
    required this.policyId,
    required this.name,
    this.retainYears = 7,
    this.autoArchive = true,
    this.autoDelete = false,
    this.legalHoldSupported = true,
  });
  Map<String, dynamic> toJson() => {
    'policyId': policyId,
    'name': name,
    'retainYears': retainYears,
    'autoArchive': autoArchive,
    'autoDelete': autoDelete,
    'legalHoldSupported': legalHoldSupported,
  };
  factory RetentionPolicy.fromJson(Map<String, dynamic> map) => RetentionPolicy(
    policyId: (map['policyId'] ?? 'default_enterprise').toString(),
    name: (map['name'] ?? 'Default 7-Year Enterprise Retention').toString(),
    retainYears: int.tryParse((map['retainYears'] ?? '7').toString()) ?? 7,
    autoArchive: map['autoArchive'] != false,
    autoDelete: map['autoDelete'] == true,
    legalHoldSupported: map['legalHoldSupported'] != false,
  );
}

extension TmgSubscriptionPlanDisplayExt on TmgSubscriptionPlan {
  TmgSubscriptionPlan copyWith({
    String? name,
    double? monthlyUsd,
    double? yearlyUsd,
    int? maxDocumentsPerMonth,
    int? maxAiGenerationsPerMonth,
    int? maxStorageBytes,
    int? maxBranches,
    int? maxStaff,
    bool? allowPos,
    bool? allowInventory,
    bool? allowPayroll,
    bool? allowPdf,
    bool? allowDocx,
    bool? allowAuditLogs,
    bool? allowRetentionPolicies,
    WatermarkPolicyMode? watermarkMode,
    String? defaultWatermarkText,
    bool? isEnabled,
    bool? isArchived,
    int? trialDays,
  }) {
    return TmgSubscriptionPlan(
      planId: planId,
      tier: tier,
      name: name ?? this.name,
      targetAccountType: targetAccountType,
      monthlyUsd: monthlyUsd ?? this.monthlyUsd,
      yearlyUsd: yearlyUsd ?? this.yearlyUsd,
      maxDocumentsPerMonth: maxDocumentsPerMonth ?? this.maxDocumentsPerMonth,
      maxAiGenerationsPerMonth:
          maxAiGenerationsPerMonth ?? this.maxAiGenerationsPerMonth,
      maxStorageBytes: maxStorageBytes ?? this.maxStorageBytes,
      maxBranches: maxBranches ?? this.maxBranches,
      maxStaff: maxStaff ?? this.maxStaff,
      allowPos: allowPos ?? this.allowPos,
      allowInventory: allowInventory ?? this.allowInventory,
      allowPayroll: allowPayroll ?? this.allowPayroll,
      allowPdf: allowPdf ?? this.allowPdf,
      allowDocx: allowDocx ?? this.allowDocx,
      allowAuditLogs: allowAuditLogs ?? this.allowAuditLogs,
      allowRetentionPolicies:
          allowRetentionPolicies ?? this.allowRetentionPolicies,
      watermarkMode: watermarkMode ?? this.watermarkMode,
      defaultWatermarkText: defaultWatermarkText ?? this.defaultWatermarkText,
      isEnabled: isEnabled ?? this.isEnabled,
      isArchived: isArchived ?? this.isArchived,
      trialDays: trialDays ?? this.trialDays,
    );
  }

  String dynamicSubtitle(String displayCurrency) {
    final baseTag = displayCurrency.trim().toUpperCase() == 'USD'
        ? 'Canonical USD ${monthlyUsd.toStringAsFixed(0)}/mo'
        : 'Base USD ${monthlyUsd.toStringAsFixed(0)}/mo';
    if (tier == TmgPlanTier.enterprise) return 'Enterprise - $baseTag';
    if (planId == 'business') return 'Most Popular - $baseTag';
    final scope = targetAccountType == TmgAccountType.personal
        ? 'Personal'
        : 'Business';
    return '$scope - $baseTag';
  }

  List<String> get dynamicFeatureBullets {
    if (targetAccountType == TmgAccountType.personal) {
      final docsLabel = maxDocumentsPerMonth < 0
          ? 'Unlimited Personal Documents'
          : 'Up to $maxDocumentsPerMonth Personal Documents/mo';
      final aiLabel = maxAiGenerationsPerMonth < 0
          ? 'Unlimited AI Finance Coach'
          : 'AI Finance Coach ($maxAiGenerationsPerMonth/mo)';
      return [
        'Personal Income, Savings & Debt Wallet',
        docsLabel,
        aiLabel,
        allowDocx
            ? 'PDF & DOCX Export + Vault'
            : 'PDF Statements (No POS Clutter)',
      ];
    }
    final branchText = maxBranches < 0
        ? 'Unlimited Branches'
        : (maxBranches == 1 ? '1 Branch' : 'Up to $maxBranches Branches');
    final staffText = maxStaff < 0
        ? 'Unlimited Staff'
        : (maxStaff == 1 ? '1 Cashier' : '$maxStaff Staff');
    final aiText = maxAiGenerationsPerMonth < 0
        ? 'Unlimited AI & Analytics'
        : '$maxAiGenerationsPerMonth AI Generations/mo';
    return [
      '$branchText & $staffText',
      allowPayroll
          ? 'POS, Inventory & Staff Payroll'
          : 'POS & Inventory Management',
      allowRetentionPolicies
          ? 'Compliance Vault, Legal Hold & Retention'
          : (allowAuditLogs
                ? 'Supplier Hub, Marketplace & Audit Logs'
                : 'POS & WhatsApp Receipts'),
      aiText,
    ];
  }
}
