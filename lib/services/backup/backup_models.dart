class WorkspaceBackup {
  static const String currentVersion = 'TMG_WORKSPACE_V1';
  final String version;
  final String exportedAt;
  final Map<String, dynamic> business;
  final List catalog;
  final List workers;
  final List sales;
  final List payroll;
  final List procurement;
  final List assets;
  final List maintenance;
  final List crm;
  final List approvals;
  final Map<String, dynamic> settings;
  final List auditLogs;

  const WorkspaceBackup({
    required this.version,
    required this.exportedAt,
    required this.business,
    required this.catalog,
    required this.workers,
    required this.sales,
    this.payroll = const [],
    this.procurement = const [],
    this.assets = const [],
    this.maintenance = const [],
    this.crm = const [],
    this.approvals = const [],
    this.settings = const {},
    required this.auditLogs,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'exportedAt': exportedAt,
        'business': business,
        'catalog': catalog,
        'workers': workers,
        'sales': sales,
        'payroll': payroll,
        'procurement': procurement,
        'assets': assets,
        'maintenance': maintenance,
        'crm': crm,
        'approvals': approvals,
        'settings': settings,
        'auditLogs': auditLogs,
      };

  factory WorkspaceBackup.fromJson(Map<String, dynamic> json) {
    return WorkspaceBackup(
      version: (json['version'] ?? '').toString(),
      exportedAt: (json['exportedAt'] ?? '').toString(),
      business: Map<String, dynamic>.from(json['business'] as Map? ?? {}),
      catalog: List.from(json['catalog'] as List? ?? []),
      workers: List.from(json['workers'] as List? ?? []),
      sales: List.from(json['sales'] as List? ?? []),
      payroll: List.from(json['payroll'] as List? ?? []),
      procurement: List.from(json['procurement'] as List? ?? []),
      assets: List.from(json['assets'] as List? ?? []),
      maintenance: List.from(json['maintenance'] as List? ?? []),
      crm: List.from(json['crm'] as List? ?? []),
      approvals: List.from(json['approvals'] as List? ?? []),
      settings: Map<String, dynamic>.from(json['settings'] as Map? ?? {}),
      auditLogs: List.from(json['auditLogs'] as List? ?? []),
    );
  }
}

class BackupVerificationReport {
  final bool isValid;
  final String statusLabel;
  final String version;
  final String exportDate;
  final String businessName;
  final int productCount;
  final int workerCount;
  final int saleCount;
  final String? errorMessage;

  const BackupVerificationReport({
    required this.isValid,
    required this.statusLabel,
    required this.version,
    required this.exportDate,
    required this.businessName,
    required this.productCount,
    required this.workerCount,
    required this.saleCount,
    this.errorMessage,
  });
}
