import 'dart:math' as math;

import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_profile.dart';

class PartnerMatchResult {
  final PartnerProfile partner;
  final double? distanceKm;
  final double workloadScore;
  final double matchScore;

  const PartnerMatchResult({
    required this.partner,
    this.distanceKm,
    this.workloadScore = 1.0,
    required this.matchScore,
  });
}

class PartnerTrustService {
  static double calculateTrustScore(
    PartnerProfile profile, {
    double responseSpeedScore = 0.85,
  }) {
    final verificationPoints = profile.isVerified ? 15.0 : 0.0;
    final completionRatio = profile.totalAssignedJobs <= 0
        ? 1.0
        : (profile.completedJobs / profile.totalAssignedJobs).clamp(0.0, 1.0);
    final completionPoints = completionRatio * 35.0;
    final ratingPoints = (profile.averageRating.clamp(0.0, 5.0) / 5.0) * 30.0;
    final volumeBonus =
        (profile.successfulDeliveries / 25.0).clamp(0.0, 1.0) * 10.0;
    final speedBonus = responseSpeedScore.clamp(0.0, 1.0) * 10.0;
    final disputePenalty = profile.disputesCount * 15.0;
    final raw =
        verificationPoints +
        completionPoints +
        ratingPoints +
        volumeBonus +
        speedBonus -
        disputePenalty;
    return double.parse(raw.clamp(0.0, 100.0).toStringAsFixed(1));
  }

  static double calculateMatchScore({
    required PartnerProfile profile,
    required double proximityScore,
    required double priceCompetitivenessScore,
    required double responseSpeedScore,
    double workloadScore = 1.0,
  }) {
    final trust = calculateTrustScore(
      profile,
      responseSpeedScore: responseSpeedScore,
    );
    final weighted =
        (0.35 * trust) +
        (0.25 * (proximityScore.clamp(0.0, 1.0) * 100.0)) +
        (0.15 * (workloadScore.clamp(0.0, 1.0) * 100.0)) +
        (0.15 * (priceCompetitivenessScore.clamp(0.0, 1.0) * 100.0)) +
        (0.10 * (responseSpeedScore.clamp(0.0, 1.0) * 100.0));
    return double.parse(weighted.clamp(0.0, 100.0).toStringAsFixed(1));
  }

  static double calculateDistanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return double.parse((earthRadiusKm * c).toStringAsFixed(2));
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  static List<PartnerMatchResult> rankPartnersForJob({
    required List<PartnerProfile> candidates,
    required PartnerJob job,
    double? maxRadiusKm,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    final matches = <PartnerMatchResult>[];
    for (final p in candidates) {
      if (!p.isDispatchEligibleAt(now)) continue;
      if (p.type != job.requiredPartnerType) continue;
      double? distKm;
      double proximityScore = 0.7;
      if (job.pickupLat != null &&
          job.pickupLng != null &&
          p.lastLat != null &&
          p.lastLng != null) {
        distKm = calculateDistanceKm(
          p.lastLat!,
          p.lastLng!,
          job.pickupLat!,
          job.pickupLng!,
        );
        if (maxRadiusKm != null && distKm > maxRadiusKm) {
          continue;
        }
        proximityScore = (1.0 - (distKm / 50.0)).clamp(0.05, 1.0);
      } else if (maxRadiusKm != null) {
        continue;
      }
      final cap = p.availability.maxDailyJobs <= 0
          ? 1
          : p.availability.maxDailyJobs;
      final workloadScore = (1.0 - (p.activeJobs / cap)).clamp(0.0, 1.0);
      final score = calculateMatchScore(
        profile: p,
        proximityScore: proximityScore,
        priceCompetitivenessScore: 0.85,
        responseSpeedScore: 0.85,
        workloadScore: workloadScore,
      );
      matches.add(
        PartnerMatchResult(
          partner: p,
          distanceKm: distKm,
          workloadScore: double.parse(workloadScore.toStringAsFixed(2)),
          matchScore: score,
        ),
      );
    }
    matches.sort((a, b) {
      final scoreCmp = b.matchScore.compareTo(a.matchScore);
      if (scoreCmp != 0) return scoreCmp;
      if (a.distanceKm != null && b.distanceKm != null) {
        return a.distanceKm!.compareTo(b.distanceKm!);
      }
      return 0;
    });
    return matches;
  }
}
