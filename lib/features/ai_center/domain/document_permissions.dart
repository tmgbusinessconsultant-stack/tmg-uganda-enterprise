import '../../../services/offline/tmg_store.dart';

enum DocumentPermission {
  viewDocuments,
  createDocuments,
  editDocuments,
  deleteDocuments,
  shareDocuments,
  exportDocuments,
  approveDocuments,
  manageTemplates,
  manageVault,
  manageCompliance,
  globalSearch,
}

class TmgUserContext {
  final String userId;
  final String userName;
  final String roleCode;
  final String businessId;
  final String? branchId;
  final Set<DocumentPermission> _permissions;

  TmgUserContext({
    required this.userId,
    required this.userName,
    required this.roleCode,
    required this.businessId,
    this.branchId,
    required Set<DocumentPermission> permissions,
  }) : _permissions = Set<DocumentPermission>.unmodifiable(permissions);

  bool hasPermission(DocumentPermission permission) => _permissions.contains(permission);

  bool get isPlatformWide => roleCode == 'ADMIN';

  factory TmgUserContext.fromStore(TmgStore store) {
    final role = (store.currentUserRole ?? 'WORKER').toUpperCase();
    final biz = store.activeBusiness;
    final actorName = store.loggedInUserName.trim().isNotEmpty
        ? store.loggedInUserName.trim()
        : (role == 'ADMIN' ? 'TMG Super Admin' : biz.bossName);

    final Set<DocumentPermission> perms = switch (role) {
      'ADMIN' => Set<DocumentPermission>.from(DocumentPermission.values),
      'BOSS' => {
          DocumentPermission.viewDocuments,
          DocumentPermission.createDocuments,
          DocumentPermission.editDocuments,
          DocumentPermission.deleteDocuments,
          DocumentPermission.shareDocuments,
          DocumentPermission.exportDocuments,
          DocumentPermission.approveDocuments,
          DocumentPermission.manageTemplates,
          DocumentPermission.manageVault,
          DocumentPermission.globalSearch,
        },
      'SUPERVISOR' => {
          DocumentPermission.viewDocuments,
          DocumentPermission.createDocuments,
          DocumentPermission.editDocuments,
          DocumentPermission.exportDocuments,
          DocumentPermission.globalSearch,
        },
      _ => {
          DocumentPermission.viewDocuments,
        },
    };

    return TmgUserContext(
      userId: '${biz.id}_${role}_${actorName.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}',
      userName: actorName,
      roleCode: role,
      businessId: biz.id,
      branchId: store.loggedInBranchId,
      permissions: perms,
    );
  }
}

