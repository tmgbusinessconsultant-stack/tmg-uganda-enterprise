import 'package:tmg_app/models/partners/partner_job.dart';

import '../../models/business_model.dart';
import '../../models/message_model.dart';

import 'package:tmg_app/models/partners/partner_profile.dart';

import '../firebase/firebase_auth_guard.dart';

class MessagingActor {
  final String uid;
  final String businessId;
  final String branchId;
  final String role;
  final String displayName;
  final String? partnerId;

  const MessagingActor({
    required this.uid,
    required this.businessId,
    required this.branchId,
    required this.role,
    required this.displayName,
    this.partnerId,
  });

  bool get isModerator =>
      const {'BOSS', 'OWNER', 'ADMIN', 'MANAGER'}.contains(role.toUpperCase());
}

/// Enforces trusted sender identity, conversation membership, deletion ownership,
/// and cross-tenant isolation across all TMG Enterprise messaging channels.
class ConversationAuthorizationService {
  static MessagingActor? resolveCurrentActor({
    required BusinessModel activeBusiness,
    required String? currentUserRole,
    required String? activeWorkerId,
    required String? loggedInUserName,
    required String? loggedInBranchId,
    PartnerProfile? activePartnerSession,
    String? overrideAuthUid,
  }) {
    final verifiedUid = (overrideAuthUid ?? FirebaseAuthGuard.currentUid ?? '')
        .trim();

    // Partner session path
    if (activePartnerSession != null) {
      if (activePartnerSession.isBlacklisted ||
          !activePartnerSession.isVerified) {
        return null;
      }
      if (verifiedUid.isNotEmpty &&
          (activePartnerSession.firebaseUid ?? '').trim().isNotEmpty &&
          (activePartnerSession.firebaseUid ?? '').trim() != verifiedUid) {
        return null;
      }
      return MessagingActor(
        uid: verifiedUid.isNotEmpty
            ? verifiedUid
            : 'partner:${activePartnerSession.partnerId}',
        businessId: activeBusiness.id,
        branchId: 'PARTNER',
        role: 'PARTNER',
        displayName: activePartnerSession.fullName,
        partnerId: activePartnerSession.partnerId,
      );
    }

    if (activeBusiness.isBlocked) return null;

    final role = (currentUserRole ?? '').trim().toUpperCase();
    if (role.isEmpty) return null;

    if (role == 'BOSS' || role == 'OWNER' || role == 'ADMIN') {
      final name = (loggedInUserName ?? '').trim().isNotEmpty
          ? loggedInUserName!.trim()
          : activeBusiness.bossName;
      return MessagingActor(
        uid: verifiedUid.isNotEmpty ? verifiedUid : 'boss:${activeBusiness.id}',
        businessId: activeBusiness.id,
        branchId: (loggedInBranchId ?? '').trim().isEmpty
            ? 'ALL'
            : (loggedInBranchId ?? '').trim(),
        role: role,
        displayName: name,
      );
    }

    // Staff/Worker path: verify worker still exists in activeBusiness branches
    final workerId = (activeWorkerId ?? '').trim();
    if (workerId.isEmpty) return null;
    for (final br in activeBusiness.branches) {
      for (final w in br.workers) {
        if (w.id == workerId) {
          final resolvedRole =
              const {'MANAGER', 'SUPERVISOR'}.contains(w.role.toUpperCase())
              ? w.role.toUpperCase()
              : 'WORKER';
          return MessagingActor(
            uid: verifiedUid.isNotEmpty ? verifiedUid : 'worker:${w.id}',
            businessId: activeBusiness.id,
            branchId: br.id,
            role: resolvedRole,
            displayName: w.name,
          );
        }
      }
    }
    return null;
  }

  static bool canDeleteMessage({
    required MessagingActor? actor,
    required ChatMessageModel message,
  }) {
    if (actor == null) return false;
    if (message.businessId.trim() != actor.businessId.trim()) return false;
    if (actor.isModerator) return true;
    return message.senderName.trim().toLowerCase() ==
            actor.displayName.trim().toLowerCase() &&
        message.senderRole.trim().toUpperCase() ==
            actor.role.trim().toUpperCase();
  }

  static bool canAccessPartnerJob({
    required MessagingActor? actor,
    required PartnerJob job,
  }) {
    if (actor == null) return false;
    if (actor.role == 'PARTNER') {
      return actor.partnerId != null &&
          actor.partnerId!.isNotEmpty &&
          actor.partnerId == job.assignedPartnerId;
    }
    return actor.businessId.trim() == job.businessId.trim();
  }

  static bool canSwitchBusiness({
    required BusinessModel targetBusiness,
    required String? currentUserRole,
    required String? activeWorkerId,
  }) {
    if (targetBusiness.isBlocked) return false;
    final role = (currentUserRole ?? '').trim().toUpperCase();
    if (role == 'ADMIN' || role == 'BOSS' || role == 'OWNER') return true;
    final wId = (activeWorkerId ?? '').trim();
    if (wId.isEmpty) return false;
    return targetBusiness.branches.any(
      (br) => br.workers.any((w) => w.id == wId),
    );
  }
}
