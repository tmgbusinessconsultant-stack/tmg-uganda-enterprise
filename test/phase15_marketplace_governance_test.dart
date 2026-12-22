import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/partners/partner_onboarding_sheet.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test(
    'Phase 15 Gate 1-3: Role-gated seller verification, unverified storefront block & suspension revocation',
    () {
      final store = TmgStore();
      store.registerNewClient(
        businessName: 'Al-Noor Medical Supplies',
        bossName: 'Dr. Yusuf Rahman',
        bossPin: '8492',
        phone: '+97470454450',
        type: BusinessType.pharmacy,
        planName: 'Business Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        branchName: 'Doha Central',
        openTime: '08:00',
        closeTime: '22:00',
      managerPin: '6193'
      );
      final bizId = store.activeBusiness.id;
      final branchId = store.activeBusiness.branches.first.id;

      // 1. Unverified seller cannot go public on Marketplace
      expect(store.activeBusiness.isVerifiedSeller, isFalse);
      store.updateMarketplaceStorefront(
        isOnMarketplace: true,
        locationText: 'West Bay, Doha',
        whatsappPhone: '+97470454450',
      );
      expect(store.activeBusiness.isOnMarketplace, isFalse);

      // 2. Non-admin role (BOSS) is blocked from self-verifying
      store.currentUserRole = 'BOSS';
      final bossAttempt = store.updateSellerVerificationStatus(
        businessId: bizId,
        status: SellerVerificationStatus.verified,
        verifiedBy: 'Dr. Yusuf Rahman',
      );
      expect(bossAttempt, isFalse);
      expect(store.activeBusiness.isVerifiedSeller, isFalse);

      // 3. Compliance ADMIN verifies seller -> storefront can now publish publicly
      store.currentUserRole = 'ADMIN';
      final adminVerified = store.updateSellerVerificationStatus(
        businessId: bizId,
        status: SellerVerificationStatus.verified,
        verifiedBy: 'TMG Compliance Admin',
        verificationReference: 'MOPH-QA-2026-881',
      );
      expect(adminVerified, isTrue);
      expect(store.activeBusiness.isVerifiedSeller, isTrue);

      store.currentUserRole = 'BOSS';
      store.updateMarketplaceStorefront(
        isOnMarketplace: true,
        locationText: 'West Bay, Doha',
        whatsappPhone: '+97470454450',
      );
      expect(store.activeBusiness.isOnMarketplace, isTrue);

      final item = CatalogItemModel(
        id: 'itm_mp_1',
        businessId: bizId,
        branchId: branchId,
        name: 'Digital Blood Pressure Monitor',
        category: 'Medical Devices',
        sellingPriceUGX: 185.0,
        currencyCode: 'QAR',
        isPublishedToMarketplace: true,
        industryAttributes: const {'marketplaceModerationStatus': 'approved'},
      );
      final publicListing = PublicMarketplaceListing.fromBusinessAndProduct(
        biz: store.activeBusiness,
        item: item,
      );
      expect(publicListing.businessName, 'Al-Noor Medical Supplies');
      expect(publicListing.isVerifiedSeller, isTrue);
      expect(publicListing.isApprovedForPublic, isTrue);

      // 4. Suspending seller immediately revokes public storefront access
      store.currentUserRole = 'ADMIN';
      store.updateSellerVerificationStatus(
        businessId: bizId,
        status: SellerVerificationStatus.suspended,
        verifiedBy: 'TMG Compliance Admin',
      );
      expect(store.activeBusiness.isVerifiedSeller, isFalse);
      expect(store.activeBusiness.isOnMarketplace, isFalse);
    },
  );

  testWidgets(
    'Phase 15 Gate 4: PartnerOnboardingSheet enforces KYC, Proof of Address & Partner Agreement',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      PartnerProfile? submitted;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PartnerOnboardingSheet(
              defaultCountryCode: 'QA',
              defaultCurrencyCode: 'QAR',
              onSubmitted: (p) => submitted = p,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1 -> Step 2
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 2: Personal Details & PIN
      await tester.enterText(
        find.widgetWithText(TextField, 'Full Name *'),
        'Tariq Al-Kuwari',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Phone Number *'),
        '+97433124567',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Create 4-Digit Login PIN *'),
        '8391',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 3: KYC & Proof of Address
      await tester.enterText(
        find.widgetWithText(TextField, 'National ID / Passport Number *'),
        '29163400981',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Proof of Address / Physical Base *'),
        'Al Sadd Street, Building 14, Doha',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 4: Payout & Terms Acceptance
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Mobile Money Number / IBAN / Wallet ID *',
        ),
        'QA58DOHB00001234567890',
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Submit Partner Application'));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.fullName, 'Tariq Al-Kuwari');
      expect(
        submitted!.verificationStatus,
        PartnerVerificationStatus.pendingVerification,
      );
      expect(
        submitted!.skillsOrCategories,
        contains('Base: Al Sadd Street, Building 14, Doha'),
      );
    },
  );
}