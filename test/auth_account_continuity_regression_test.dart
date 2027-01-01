import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/partners/partner_onboarding_sheet.dart';
import 'package:tmg_app/features/platform_v2/presentation/platform_v2_admin_tab.dart';
import 'package:tmg_app/features/settings/data_management_screen.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/firebase/cloud_account_sync_service.dart';
import 'package:tmg_app/services/security/biometric_auth_service.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() async {
    tempHiveDir = await Directory.systemTemp.createTemp('tmg_auth_continuity_');
    Hive.init(tempHiveDir.path);
  });

  tearDownAll(() {
    try {
      if (tempHiveDir.existsSync()) {
        tempHiveDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('TMG Authentication & Account Continuity Regression Suite', () {
    test('AUTH-001: BiometricAuthService never persists plaintext PIN and scrubs legacy PINs', () async {
      await BiometricAuthService.clearProfile();
      await BiometricAuthService.rememberProfile(
        const SavedBiometricProfile(
          displayName: 'Doha Owner',
          role: 'BOSS',
          identifier: '+97455001122',
          pin: '8392',
        ),
      );

      final saved = BiometricAuthService.savedProfile;
      expect(saved, isNotNull);
      expect(saved!.identifier, '+97455001122');
      expect(saved.pin, isEmpty);
      expect(saved.toJson().containsKey('pin'), isFalse);

      final parsedLegacy = SavedBiometricProfile.fromJson({
        'displayName': 'Legacy User',
        'role': 'BOSS',
        'identifier': '+256700111222',
        'pin': '9999',
      });
      expect(parsedLegacy.pin, isEmpty);
    });

    test('AUTH-002: recoverBossPin enforces registered owner email when email is linked', () {
      final store = TmgStore();
      final regErr = store.tryRegisterAndLoginBoss(
        bossName: 'Amina Hassan',
        phone: '+97455112233',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'West Bay HQ',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier One',
        workerPin: '6193',
      );
      expect(regErr, isNull);

      final bIdx = store.businesses.indexWhere(
        (b) => b.id == store.activeBusiness.id,
      );
      store.businesses[bIdx] = store.businesses[bIdx].copyWith(
        email: 'amina@qatartrade.qa',
      );

      final rejectedErr = store.recoverBossPin(
        phone: '+97455112233',
        firstBranchName: 'West Bay HQ',
        ownerEmail: 'attacker@evil.test',
        newPin: '7391',
      );
      expect(rejectedErr, isNotNull);
      expect(store.activeBusiness.verifyBossPin('4829'), isTrue);

      final okErr = store.recoverBossPin(
        phone: '+97455112233',
        firstBranchName: 'West Bay HQ',
        ownerEmail: 'amina@qatartrade.qa',
        newPin: '7391',
      );
      expect(okErr, isNull);
      expect(store.activeBusiness.verifyBossPin('7391'), isTrue);
    });

    test('AUTH-003 & AUTH-005: hydrateCloudTenantToSession validates tenant id & logout preserves offline workspaces', () {
      final store = TmgStore();
      store.tryRegisterAndLoginBoss(
        bossName: 'Kampala Merchant',
        phone: '+256772334455',
        bossPin: '6142',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Nakasero Hub',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier Two',
        workerPin: '5281',
      );
      final savedBizId = store.activeBusiness.id;

      expect(
        () => store.hydrateCloudTenantToSession({
          'id': '',
          'bossName': 'Invalid',
        }),
        throwsArgumentError,
      );

      final hydrated = store.hydrateCloudTenantToSession({
        'id': 'biz_cloud_verified_01',
        'bossName': 'Verified Cloud Owner',
        'phone': '+97455889900',
        'email': 'owner@cloud.qa',
        'currencyCode': 'QAR',
        'countryCode': 'QA',
      });
      expect(hydrated.id, 'biz_cloud_verified_01');
      expect(store.currentUserRole, 'BOSS');

      store.logout(signOutCloud: false);
      expect(store.currentUserRole, isNull);
      expect(store.activeWorkerId, isNull);
      expect(store.businesses.any((b) => b.id == savedBizId), isTrue);
      expect(
        store.businesses.any((b) => b.id == 'biz_cloud_verified_01'),
        isTrue,
      );
    });

    test('AUTH-004: bindPartnerFirebaseUid enforces caller authority & prevents cross-partner hijacking', () {
      final store = TmgStore();
      store.tryRegisterAndLoginBoss(
        bossName: 'Platform Owner',
        phone: '+97455000011',
        bossPin: '5824',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Doha HQ',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier Three',
        workerPin: '3917',
      );

      final p1 = PartnerProfile(
        partnerId: 'PRT-QA-01',
        fullName: 'Tariq Logistics',
        phone: '+97455007701',
        type: PartnerType.deliveryRider,
        countryCode: 'QA',
        currencyCode: 'QAR',
        city: 'Doha',
        createdAt: DateTime.now(),
        verificationStatus: PartnerVerificationStatus.verified,
      );
      final p2 = PartnerProfile(
        partnerId: 'PRT-KE-02',
        fullName: 'Nairobi Dispatch',
        phone: '+254711002233',
        type: PartnerType.deliveryRider,
        countryCode: 'KE',
        currencyCode: 'KES',
        city: 'Nairobi',
        createdAt: DateTime.now(),
        verificationStatus: PartnerVerificationStatus.verified,
      );
      store.allPartners.addAll([p1, p2]);

      final unauthBind = store.bindPartnerFirebaseUid(
        partnerId: p1.partnerId,
        firebaseUid: 'uid_partner_1',
      );
      expect(unauthBind, isNotNull);

      store.currentUserRole = 'PLATFORM_ADMIN';
      expect(
        store.bindPartnerFirebaseUid(
          partnerId: p1.partnerId,
          firebaseUid: 'uid_partner_1',
        ),
        isNull,
      );

      final dupBind = store.bindPartnerFirebaseUid(
        partnerId: p2.partnerId,
        firebaseUid: 'uid_partner_1',
      );
      expect(dupBind, isNotNull);

      expect(store.loginPartnerWithFirebaseUid('uid_partner_1'), isNull);
      expect(store.activePartnerSession?.partnerId, p1.partnerId);
      store.logoutPartner();
      expect(store.activePartnerSession, isNull);
    });

    testWidgets(
      'Phase 8 & 9: DataManagementScreen shows Account & Security Cloud Account status and activation entry',
      (tester) async {
        final store = TmgStore();
        store.tryRegisterAndLoginBoss(
          bossName: 'Offline First Owner',
          phone: '+256771009988',
          bossPin: '7349',
          type: BusinessType.retail,
          planName: 'Business Plan',
          feeUGX: 60000,
          branchName: 'Entebbe Branch',
          openTime: '08:00',
          closeTime: '21:00',
          workerName: 'Cashier Four',
          workerPin: '4921',
        );

        await tester.pumpWidget(
          MaterialApp(home: DataManagementScreen(store: store)),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Account & Security'), findsOneWidget);
        expect(find.textContaining('Email not connected'), findsOneWidget);
        expect(find.text('Activate Cloud Account'), findsOneWidget);
      },
    );

    testWidgets(
      'Phase 13: PartnerOnboardingSheet supports global countries beyond 4 presets',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: PartnerOnboardingSheet(onSubmitted: (_) {})),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Qatar (QAR)'));
        await tester.pumpAndSettle();
        expect(find.text('Saudi Arabia (SAR)'), findsWidgets);
        expect(find.text('Tanzania (TZS)'), findsWidgets);
      },
    );
    test('Phase 9 & 15: requestEmailChange enforces auth session & Offline AI reports transparent status', () async {
      final store = TmgStore();
      store.tryRegisterAndLoginBoss(
        bossName: 'Doha Cloud Merchant',
        phone: '+97455778899',
        bossPin: '8146',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 60000,
        branchName: 'Lusail Tower',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: 'Cashier Five',
        workerPin: '9274',
      );

      final unauthChange = await CloudAccountSyncService.requestEmailChange(
        currentPassword: 'Password123!',
        newEmail: 'new@lusail.qa',
        business: store.activeBusiness,
      );
      expect(unauthChange.ok, isFalse);

      TmgLiveAiService.forceOfflineMode = true;
      try {
        final aiReply = await TmgLiveAiService.askCoPilot(
          store: store,
          question: 'How do I check daily profit?',
        );
        expect(aiReply.isLiveOnline, isFalse);
        expect(aiReply.text, contains('Offline Sector Coach Active'));
      } finally {
        TmgLiveAiService.forceOfflineMode = false;
      }
    });
    testWidgets(
      'Phase 11 & 12: Compact Login uses single Account Type selector & consolidated More Sign-In Options',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final store = TmgStore();
        await tester.pumpWidget(
          MaterialApp(
            home: TmgAppLockEntryScreen(
              store: store,
              initialMarketConfig: MarketConfig.globalConfig,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Compact default view: single Account Type selector, collapsed More Sign-In Options
        expect(
          find.byKey(const Key('login_account_type_dropdown')),
          findsOneWidget,
        );
        expect(find.text('Get Help'), findsOneWidget);
        expect(
          find.text('Google'),
          findsOneWidget,
        ); // premium login: SSO visible, not hidden in More
        expect(find.text('Join TMG Partner Network'), findsNothing);

        // Expand More Sign-In Options reveals Partner Network & Cloud Account Recovery (SSO already visible)
        await tester.ensureVisible(find.text('Get Help'));
        await tester.tap(find.text('Get Help'));
        await tester.pumpAndSettle();

        expect(find.text('Google'), findsOneWidget);
        expect(find.text('Microsoft'), findsOneWidget);
        expect(find.text('Join TMG Partner Network'), findsOneWidget);
        expect(find.text('Cloud Account & Recovery'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Compact Account Type dropdown switches roles cleanly
        await tester.ensureVisible(
          find.byKey(const Key('login_account_type_dropdown')),
        );
        await tester.tap(find.byKey(const Key('login_account_type_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Network Partner').last);
        await tester.pumpAndSettle();
        expect(find.text('Partner Phone or ID *'), findsOneWidget);
      },
    );

    testWidgets(
      'Phase 14: PlatformV2AdminTab renders Account Management & Tenant Oversight Center',
      (tester) async {
        final store = TmgStore();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PlatformV2AdminTab(store: store),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('ACCOUNT MANAGEMENT & TENANT OVERSIGHT CENTER'),
          findsOneWidget,
        );
        expect(find.textContaining('Verified Partners:'), findsOneWidget);
        expect(find.textContaining('Pending Partner KYC:'), findsOneWidget);
        expect(find.textContaining('Pending Sync Queue:'), findsOneWidget);
      },
    );
    test('Phase A: Partner PINs use PBKDF2-salted hashes, migrate legacy SHA-256 hashes, and block pending/blacklisted login', () async {
      final store = TmgStore();
      final registered = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'draft_1',
          type: PartnerType.deliveryRider,
          fullName: 'Salim Al-Mansoor',
          phone: '+97455123456',
          email: 'salim@dohadelivery.qa',
          countryCode: 'QA',
          city: 'Doha',
          currencyCode: 'QAR',
          accessPin: '4927',
          createdAt: DateTime.now(),
        ),
      );
      expect(registered.accessPin.startsWith('pbkdf2:'), isTrue);

      // Pending partner cannot gain verified session via loginAsPartner, but can check application status
      expect(
        store.loginAsPartner(phoneOrId: '+97455123456', plainPin: '4927'),
        contains('pending KYC verification'),
      );
      expect(
        store.checkPartnerApplicationStatus(
          phoneOrId: '+97455123456',
          plainPin: '4927',
        ),
        PartnerVerificationStatus.pendingVerification,
      );

      // Simulate legacy SHA-256 partner hash and verify seamless PBKDF2 migration after verification
      final legacySha = sha256
          .convert(utf8.encode('tmg_partner_salt:7384'))
          .toString();
      final legacyPartner = PartnerProfile(
        partnerId: 'PRT-LEGACY-01',
        type: PartnerType.serviceProvider,
        fullName: 'Legacy Partner',
        phone: '+256772998877',
        accessPin: legacySha,
        verificationStatus: PartnerVerificationStatus.verified,
        createdAt: DateTime.now(),
      );
      store.allPartners.add(legacyPartner);

      expect(
        store.loginAsPartner(phoneOrId: '+256772998877', plainPin: '7384'),
        isNull,
      );
      final migrated = store.allPartners.firstWhere(
        (p) => p.partnerId == 'PRT-LEGACY-01',
      );
      expect(migrated.accessPin.startsWith('pbkdf2:'), isTrue);

      // Blacklisted partner is immediately blocked from establishing a session
      store.logoutPartner();
      final bIdx = store.allPartners.indexWhere(
        (p) => p.partnerId == 'PRT-LEGACY-01',
      );
      store.allPartners[bIdx] = store.allPartners[bIdx].copyWith(
        isBlacklisted: true,
      );
      expect(
        store.loginAsPartner(phoneOrId: '+256772998877', plainPin: '7384'),
        contains('blacklisted'),
      );
    });

    test('Phase B: logoutAllDevices increments sessionGeneration, clears all sessions & preserves local workspaces', () async {
      final store = TmgStore();
      store.tryRegisterAndLoginBoss(
        bossName: 'Doha HQ Enterprise',
        phone: '+97455990011',
        bossPin: '6183',
        type: BusinessType.retail,
        planName: 'Enterprise Plan',
        feeUGX: 150000,
        branchName: 'West Bay Main',
        openTime: '08:00',
        closeTime: '22:00',
        workerName: 'Cashier Alpha',
        workerPin: '4729',
      );
      final bizId = store.activeBusiness.id;
      final beforeGen = store.sessionGeneration;

      await store.logoutAllDevices();
      expect(store.sessionGeneration, beforeGen + 1);
      expect(store.currentUserRole, isNull);
      expect(store.activeWorkerId, isNull);
      expect(store.businesses.any((b) => b.id == bizId), isTrue);
    });
    test('Phase C: Cross-device tenant restoration hydrates tenant-scoped inventory & customers while blocking cross-tenant injection', () {
      final store = TmgStore();
      final restored = store.hydrateCloudTenantToSession({
        'id': 'biz_doha_cross_01',
        'bossName': 'Doha Global Foods',
        'phone': '+97455443322',
        'email': 'ops@dohaglobal.qa',
        'currencyCode': 'QAR',
        'countryCode': 'QA',
        'products': [
          {
            'id': 'prod_valid_01',
            'businessId': 'biz_doha_cross_01',
            'branchId': 'br_main_biz_doha_cross_01',
            'name': 'Premium Saffron 10g',
            'sellingPriceUGX': 120.0,
            'buyingPriceUGX': 80.0,
            'stockQty': 25,
          },
          {
            'id': 'prod_forged_other_tenant',
            'businessId': 'biz_unrelated_99',
            'branchId': 'br_other',
            'name': 'Injected Item',
            'sellingPriceUGX': 50.0,
            'buyingPriceUGX': 20.0,
            'stockQty': 5,
          },
        ],
        'customers': [
          {
            'id': 'cust_valid_01',
            'businessId': 'biz_doha_cross_01',
            'name': 'Al Rayyan Hotel Group',
            'phone': '+97444001122',
          },
        ],
      });

      expect(restored.id, 'biz_doha_cross_01');
      expect(store.allCatalogItems.any((p) => p.id == 'prod_valid_01'), isTrue);
      expect(
        store.allCatalogItems.any((p) => p.id == 'prod_forged_other_tenant'),
        isFalse,
      );
      expect(store.allCustomers.any((c) => c.id == 'cust_valid_01'), isTrue);
    });
  });
}
