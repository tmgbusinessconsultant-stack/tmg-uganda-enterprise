import 'package:firebase_auth/firebase_auth.dart';
import 'document_governance_models.dart';

/// Single source of truth for authenticated identity, tenant boundary, roles, and executive titles.
/// Services resolve identity exclusively from this session rather than caller-supplied strings.
class AuthSessionContext {
  final String uid;
  final String tenantId;
  final String email;
  final String displayName;
  final Set<String> roles;
  final Set<String> titles;
  final bool isExternal;
  final String tierKey;
  final DateTime issuedAt;

  AuthSessionContext({
    required this.uid,
    required this.tenantId,
    this.email = '',
    this.displayName = '',
    Set<String> roles = const {},
    Set<String> titles = const {},
    this.isExternal = false,
    this.tierKey = 'business',
    DateTime? issuedAt,
  })  : assert(uid.trim().isNotEmpty, 'AuthSessionContext.uid cannot be empty'),
        assert(tenantId.trim().isNotEmpty, 'AuthSessionContext.tenantId cannot be empty'),
        roles = Set.unmodifiable(roles.map((r) => r.trim().toLowerCase())),
        titles = Set.unmodifiable(titles.map((t) => t.trim().toUpperCase())),
        issuedAt = issuedAt ?? DateTime.now();

  bool hasRole(String role) => roles.contains(role.trim().toLowerCase());
  bool hasTitle(String title) => titles.contains(title.trim().toUpperCase());

  WorkflowRole toWorkflowRole() {
    if (hasRole('administrator') || hasRole('admin') || hasRole('owner')) {
      return WorkflowRole.administrator;
    }
    if (hasRole('approver')) return WorkflowRole.approver;
    if (hasRole('reviewer')) return WorkflowRole.reviewer;
    return WorkflowRole.initiator;
  }

  /// Hydrates a trusted session directly from Firebase Auth User + verified ID Token Custom Claims.
  static Future<AuthSessionContext> fromFirebaseUser(
    User user, {
    bool forceRefresh = false,
  }) async {
    final tokenResult = await user.getIdTokenResult(forceRefresh);
    final claims = tokenResult.claims ?? const <String, dynamic>{};

    final tenantId = (claims['tenantId'] as String?)?.trim() ??
        (claims['businessId'] as String?)?.trim() ??
        'personal_${user.uid}';

    final rawRoles = claims['roles'];
    final parsedRoles = <String>{};
    if (rawRoles is List) {
      for (final r in rawRoles) {
        parsedRoles.add(r.toString());
      }
    } else if (claims['role'] is String) {
      parsedRoles.add(claims['role'] as String);
    }
    if (claims['admin'] == true) {
      parsedRoles.add('administrator');
    }

    final rawTitles = claims['titles'];
    final parsedTitles = <String>{};
    if (rawTitles is List) {
      for (final t in rawTitles) {
        parsedTitles.add(t.toString());
      }
    } else if (claims['title'] is String) {
      parsedTitles.add(claims['title'] as String);
    }

    return AuthSessionContext(
      uid: user.uid,
      tenantId: tenantId,
      email: user.email ?? '',
      displayName: user.displayName ?? (user.email ?? user.uid),
      roles: parsedRoles,
      titles: parsedTitles,
      isExternal: claims['isExternal'] == true,
      tierKey: (claims['tierKey'] as String?) ?? 'business',
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'tenantId': tenantId,
        'email': email,
        'displayName': displayName,
        'roles': roles.toList(),
        'titles': titles.toList(),
        'isExternal': isExternal,
        'tierKey': tierKey,
        'issuedAt': issuedAt.toIso8601String(),
      };
}
