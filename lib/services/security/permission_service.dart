enum TmgAppRole { boss, manager, cashier, accountant, admin }

class PermissionService {
  static TmgAppRole parseRole(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'ADMIN':
        return TmgAppRole.admin;
      case 'BOSS':
        return TmgAppRole.boss;
      case 'MANAGER':
        return TmgAppRole.manager;
      case 'ACCOUNTANT':
        return TmgAppRole.accountant;
      case 'WORKER':
      case 'CASHIER':
      default:
        return TmgAppRole.cashier;
    }
  }

  static bool canManageBackups(String? role) {
    final r = parseRole(role);
    return r == TmgAppRole.boss || r == TmgAppRole.admin;
  }

  static bool canViewAuditLogs(String? role) {
    final r = parseRole(role);
    return r == TmgAppRole.boss ||
        r == TmgAppRole.accountant ||
        r == TmgAppRole.admin;
  }

  static bool canEditInventoryCost(String? role) {
    final r = parseRole(role);
    return r == TmgAppRole.boss ||
        r == TmgAppRole.manager ||
        r == TmgAppRole.admin;
  }

  static bool canApproveRefunds(String? role) {
    final r = parseRole(role);
    return r == TmgAppRole.boss ||
        r == TmgAppRole.manager ||
        r == TmgAppRole.admin;
  }

  static bool canAccessSuperAdmin(String? role) {
    return parseRole(role) == TmgAppRole.admin;
  }
}
