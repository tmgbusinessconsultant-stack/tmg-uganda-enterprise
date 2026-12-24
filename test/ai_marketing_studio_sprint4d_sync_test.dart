import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_s4d_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group(
    'Sprint 4D: Durable Sync Queue, Conflict Protection & Cache Isolation',
    () {
      final brand = MarketingBrandProfile(
        businessId: 'biz_sync_01',
        businessName: 'Lusail Auto Care',
        contactPhone: '+97433001122',
        updatedAtUtc: DateTime.utc(2026, 12, 24),
      );

      MarketingCampaign sampleCampaign({
        String id = 'cmp_sync_1',
        int revision = 1,
        MarketingCampaignStatus status = MarketingCampaignStatus.generated,
        String headline = 'Full Ceramic Coating at Lusail Auto Care',
        String? approvedByUid,
        DateTime? approvedAtUtc,
      }) {
        final now = DateTime.utc(2026, 12, 24);
        return MarketingCampaign(
          campaignId: id,
          businessId: 'biz_sync_01',
          revision: revision,
          status: status,
          title: 'Ceramic Promo',
          platform: 'instagram_reels',
          language: 'en',
          durationSeconds: 15,
          headline: headline,
          caption: 'Book your ceramic coating at Lusail Auto Care today.',
          callToAction: 'WhatsApp +97433001122',
          approvedByUid: approvedByUid,
          approvedAtUtc: approvedAtUtc,
          scenes: const [
            CampaignScene(
              startSeconds: 0,
              endSeconds: 15,
              visualDirection: 'Glossy car hood reflection',
              voiceover: 'Protect your car at Lusail Auto Care.',
              onScreenText: 'Lusail Auto Care',
            ),
          ],
          createdAtUtc: now,
          updatedAtUtc: now,
        );
      }

      test('Failed cloud write queues durably as syncFailed and retries cleanly to synced', () async {
        bool cloudOnline = false;
        final repo = MarketingRepository(
          enableCloudSync: true,
          cloudWriterOverride: (_, _, _) async {
            if (!cloudOnline) {
              throw const SocketException('Network unreachable');
            }
          },
        );

        final firstAttempt = await repo.saveCampaign(sampleCampaign());
        expect(firstAttempt.syncStatus, MarketingSyncStatus.syncFailed);
        expect(firstAttempt.lastSyncError, contains('Network unreachable'));

        // Restore connectivity and flush queue
        cloudOnline = true;
        final flushedCount = await repo.flushPendingSyncQueue(
          businessId: 'biz_sync_01',
        );
        expect(flushedCount, 1);

        final reloaded = await repo.listCampaigns(businessId: 'biz_sync_01');
        expect(reloaded.first.syncStatus, MarketingSyncStatus.synced);
        expect(reloaded.first.lastSyncError, isNull);
      });

      test('Stale revision downgrade and in-place overwrite of approved revision are rejected', () async {
        final repo = MarketingRepository(
          enableCloudSync: false,
          actorResolver: (bizId) async => VerifiedMarketingActor(
            uid: 'uid_owner_sync',
            businessId: bizId,
            role: EnterpriseRole.bossOwner,
          ),
        );

        final rev2 = await repo.saveCampaign(
          sampleCampaign(id: 'cmp_conflict_1', revision: 2),
        );
        final approvedRev2 = await repo.approveCampaign(
          campaign: rev2,
          brand: brand,
        );
        expect(approvedRev2.status, MarketingCampaignStatus.approved);

        // Stale device attempting to push revision 1 is rejected
        await expectLater(
          repo.saveCampaign(sampleCampaign(id: 'cmp_conflict_1', revision: 1)),
          throwsStateError,
        );

        // Mutating copy of approved revision 2 in-place without invalidating approval is rejected
        final tamperedApproved = approvedRev2.copyWith(
          headline: 'Tampered Headline While Still Approved',
        );
        await expectLater(
          repo.saveCampaign(tamperedApproved),
          throwsStateError,
        );
      });

      test('purgeTenantCache clears tenant data cleanly on account switch without touching other tenants', () async {
        final repo = MarketingRepository(enableCloudSync: false);
        await repo.saveCampaign(sampleCampaign(id: 'cmp_purge_a'));
        await repo.saveCampaign(
          sampleCampaign(id: 'cmp_keep_b').copyWith().let((_) {
            final now = DateTime.utc(2026, 12, 24);
            return MarketingCampaign(
              campaignId: 'cmp_keep_b',
              businessId: 'biz_other_02',
              title: 'Other Tenant Ad',
              platform: 'tiktok',
              language: 'en',
              headline: 'Other Tenant',
              caption: 'Other Tenant',
              callToAction: 'Call',
              createdAtUtc: now,
              updatedAtUtc: now,
            );
          }),
        );

        await repo.purgeTenantCache(businessId: 'biz_sync_01');
        expect(await repo.listCampaigns(businessId: 'biz_sync_01'), isEmpty);
        expect(
          (await repo.listCampaigns(businessId: 'biz_other_02')).length,
          1,
        );
      });
    },
  );
}

extension _LetExt<T> on T {
  R let<R>(R Function(T) block) => block(this);
}
