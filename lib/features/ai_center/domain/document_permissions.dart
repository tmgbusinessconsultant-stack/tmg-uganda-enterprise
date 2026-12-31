import '../../../services/firebase/firebase_auth_guard.dart';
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
  final String? authenticatedUid;
  final Set<DocumentPermission> _permissions;

  TmgUserContext({
    required this.userId,
    required this.userName,
    required this.roleCode,
    required this.businessId,
    this.branchId,
    this.authenticatedUid,
    required Set<DocumentPermission> permissions,
  }) : _permissions = Set<DocumentPermission>.unmodifiable(permissions);

  bool hasPermission(DocumentPermission permission) =>
      _permissions.contains(permission);

  bool get isPlatformWide => roleCode == 'ADMIN';

  bool get hasVerifiedIdentity =>
      userId.trim().isNotEmpty &&
      userName.trim().isNotEmpty &&
      businessId.trim().isNotEmpty;

  static Set<DocumentPermission> permissionsForRole(String roleCode) {
    final normalized = roleCode.trim().toUpperCase();
    return switch (normalized) {
      'ADMIN' => Set<DocumentPermission>.from(DocumentPermission.values),
      'BOSS' || 'OWNER' => {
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
      'MANAGER' || 'SUPERVISOR' => {
        DocumentPermission.viewDocuments,
        DocumentPermission.createDocuments,
        DocumentPermission.editDocuments,
        DocumentPermission.exportDocuments,
        DocumentPermission.globalSearch,
      },
      _ => {DocumentPermission.viewDocuments},
    };
  }

  /// Least-privilege read-only fallback when no authenticated session is bound.
  factory TmgUserContext.readOnlyViewer({
    required String businessId,
    String userName = 'Read-Only Viewer',
    String? branchId,
  }) {
    final cleanBiz = businessId.trim();
    return TmgUserContext(
      userId: cleanBiz.isEmpty ? '' : '${cleanBiz}_VIEWER',
      userName: userName.trim().isEmpty ? 'Read-Only Viewer' : userName.trim(),
      roleCode: 'WORKER',
      businessId: cleanBiz,
      branchId: branchId,
      permissions: const {DocumentPermission.viewDocuments},
    );
  }

  factory TmgUserContext.fromStore(TmgStore store) {
    final rawRole = (store.currentUserRole ?? '').trim().toUpperCase();
    final role = rawRole.isEmpty ? 'WORKER' : rawRole;
    final biz = store.activeBusiness;
    if (biz.isBlocked) {
      return TmgUserContext.readOnlyViewer(
        businessId: biz.id,
        userName: 'Suspended Session',
      );
    }

    final actorName = store.loggedInUserName.trim().isNotEmpty
        ? store.loggedInUserName.trim()
        : (role == 'ADMIN'
            ? 'TMG Super Admin'
            : (role == 'BOSS' || role == 'OWNER' ? biz.bossName : 'Staff Member'));

    final verifiedUid = (FirebaseAuthGuard.currentUid ?? '').trim();
    final stableUserId = verifiedUid.isNotEmpty
        ? verifiedUid
        : '${biz.id}_${role}_${actorName.toLowerCase().replaceAll(RegExp(r'\s+'), '_')}';

    return TmgUserContext(
      userId: stableUserId,
      userName: actorName,
      roleCode: role,
      businessId: biz.id,
      branchId: store.loggedInBranchId,
      authenticatedUid: verifiedUid.isEmpty ? null : verifiedUid,
      permissions: permissionsForRole(role),
    );
  }
}
