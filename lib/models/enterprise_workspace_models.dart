enum SpaceMemberRole {
  reader,
  contributor,
  spaceAdmin,
}

class CollaborationSpace {
  final String id;
  final String tenantId;
  final String name;
  final String department;
  final List<String> defaultFolders;
  final Map<String, SpaceMemberRole> memberRoles;
  final DateTime createdAt;

  CollaborationSpace({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.department,
    List<String>? defaultFolders,
    Map<String, SpaceMemberRole>? memberRoles,
    DateTime? createdAt,
  })  : defaultFolders = List.unmodifiable(defaultFolders ?? const ['General', 'Policies', 'Records']),
        memberRoles = Map.unmodifiable(memberRoles ?? const {}),
        createdAt = createdAt ?? DateTime.now();

  CollaborationSpace copyWith({
    String? name,
    String? department,
    List<String>? defaultFolders,
    Map<String, SpaceMemberRole>? memberRoles,
  }) {
    return CollaborationSpace(
      id: id,
      tenantId: tenantId,
      name: name ?? this.name,
      department: department ?? this.department,
      defaultFolders: defaultFolders ?? this.defaultFolders,
      memberRoles: memberRoles ?? this.memberRoles,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'tenantId': tenantId,
        'name': name,
        'department': department,
        'defaultFolders': defaultFolders,
        'memberRoles': memberRoles.map((k, v) => MapEntry(k, v.name)),
        'createdAt': createdAt.toIso8601String(),
      };
}

class ApprovalMatrixRule {
  final String id;
  final String name;
  final double minAmountUsd;
  final double? maxAmountUsd;
  final int requiredApproverCount;
  final List<String> requiredApproverTitles;

  const ApprovalMatrixRule({
    required this.id,
    required this.name,
    required this.minAmountUsd,
    this.maxAmountUsd,
    required this.requiredApproverCount,
    required this.requiredApproverTitles,
  });

  bool matchesAmount(double amountUsd) {
    if (amountUsd < minAmountUsd) return false;
    if (maxAmountUsd != null && amountUsd > maxAmountUsd!) return false;
    return true;
  }
}

class MultiStageApprovalState {
  final String workflowId;
  final double amountUsd;
  final ApprovalMatrixRule matchedRule;
  final List<String> approvedByActors;
  final List<String> approvedByTitles;

  const MultiStageApprovalState({
    required this.workflowId,
    required this.amountUsd,
    required this.matchedRule,
    this.approvedByActors = const [],
    this.approvedByTitles = const [],
  });

  bool get isSatisfied =>
      approvedByActors.length >= matchedRule.requiredApproverCount &&
      matchedRule.requiredApproverTitles.every((t) => approvedByTitles.contains(t));

  List<String> get missingTitles => matchedRule.requiredApproverTitles
      .where((t) => !approvedByTitles.contains(t))
      .toList();
}

class ComplianceStandardPack {
  final String code;
  final String displayName;
  final List<String> requiredFolders;
  final int defaultRetentionYears;
  final List<String> mandatoryControls;

  const ComplianceStandardPack({
    required this.code,
    required this.displayName,
    required this.requiredFolders,
    required this.defaultRetentionYears,
    required this.mandatoryControls,
  });

  static const ComplianceStandardPack iso9001 = ComplianceStandardPack(
    code: 'ISO_9001',
    displayName: 'ISO 9001:2015 Quality Management',
    requiredFolders: ['Quality Manual', 'SOPs & Work Instructions', 'Internal Audits', 'CAPA Records'],
    defaultRetentionYears: 7,
    mandatoryControls: [
      'Documented Quality Policy & Objectives',
      'Controlled Document Versioning & Approval',
      'Management Review & Internal Audit Trail',
    ],
  );

  static const ComplianceStandardPack iso45001 = ComplianceStandardPack(
    code: 'ISO_45001',
    displayName: 'ISO 45001 Occupational Health & Safety',
    requiredFolders: ['HSE Policies', 'Risk Assessments', 'Incident Logs', 'Safety Training'],
    defaultRetentionYears: 10,
    mandatoryControls: [
      'Hazard Identification & Risk Assessment',
      'Incident Investigation & Corrective Action Log',
      'Worker Safety Training Verification',
    ],
  );

  static const ComplianceStandardPack soc2 = ComplianceStandardPack(
    code: 'SOC2',
    displayName: 'SOC 2 Type II Security & Availability',
    requiredFolders: ['Security Policies', 'Access Reviews', 'Vendor Risk', 'Change Management'],
    defaultRetentionYears: 7,
    mandatoryControls: [
      'Role-Based Access Control & Segregation of Duties',
      'Tamper-Evident SHA-256 Audit Chain',
      'Quarterly External Auditor Evidence Packet',
    ],
  );

  static const ComplianceStandardPack gdpr = ComplianceStandardPack(
    code: 'GDPR',
    displayName: 'EU/UK GDPR Data Protection',
    requiredFolders: ['Privacy Notices', 'DPAs & SCCs', 'DSAR Logs', 'Retention Schedules'],
    defaultRetentionYears: 6,
    mandatoryControls: [
      'Data Processing Agreements & Cross-Border Transfers',
      'Jurisdiction-Aware Retention Expiry Enforcement',
      'Immutable Access & Deletion Audit Log',
    ],
  );

  static List<ComplianceStandardPack> get allPacks => const [
        iso9001,
        iso45001,
        soc2,
        gdpr,
      ];
}
