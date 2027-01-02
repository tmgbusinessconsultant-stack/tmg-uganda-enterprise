import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/features/platform_v2/presentation/widgets/marketplace_listing_card.dart';
import 'package:tmg_app/models/business_model.dart';

void main() {
  PublicMarketplaceListing makeListing({
    String sectorType = 'retail',
    String unitLabel = 'unit',
    bool isAvailable = true,
    SellerVerificationStatus verification = SellerVerificationStatus.verified,
    String websiteUrl = '',
  }) {
    return PublicMarketplaceListing(
      listingId: 'biz1_prod1',
      businessId: 'biz1',
      productId: 'prod1',
      productName: 'Solar Water Pump 1.5HP',
      category: 'Energy',
      description: 'High-efficiency submersible agricultural solar pump.',
      price: 1250000,
      currency: 'UGX',
      isAvailable: isAvailable,
      businessName: 'Nile Clean Energy Ltd',
      locationText: 'Kampala, Uganda',
      countryCode: 'UG',
      city: 'Kampala',
      whatsappPhone: '+256700123456',
      websiteUrl: websiteUrl,
      sectorType: sectorType,
      sectorLabel: 'Hardware & Solar',
      unitLabel: unitLabel,
      verificationStatus: verification,
      moderationStatus: MarketplaceListingStatus.approved,
    );
  }

  group('MarketplaceListingCard Widget & Accessibility Verification (REV-004 & REV-006)', () {
    testWidgets(
      'Renders product details, verified badge, and triggers all callbacks',
      (tester) async {
        bool rfqAdded = false;
        bool savedToggled = false;
        bool whatsappTapped = false;
        bool shareTapped = false;
        bool websiteTapped = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarketplaceListingCard(
                  item: makeListing(websiteUrl: 'https://nilecleanenergy.ug'),
                  isSaved: false,
                  thumbnail: const SizedBox(width: 76, height: 76),
                  onOpenStorefront: () {},
                  onToggleSaved: () => savedToggled = true,
                  onAddToRfq: () => rfqAdded = true,
                  onOrderWhatsApp: () => whatsappTapped = true,
                  onShareLink: () => shareTapped = true,
                  onOpenWebsite: () => websiteTapped = true,
                ),
              ),
            ),
          ),
        );
        expect(find.text('Solar Water Pump 1.5HP'), findsOneWidget);
        expect(find.text('In Stock'), findsOneWidget);
        expect(find.text('Nile Clean Energy Ltd'), findsOneWidget);
        expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
        expect(find.text('+ Add to RFQ'), findsOneWidget);
        await tester.tap(find.text('+ Add to RFQ'));
        expect(rfqAdded, isTrue);
        await tester.tap(find.text('WhatsApp'));
        expect(whatsappTapped, isTrue);
        await tester.tap(find.text('Share'));
        expect(shareTapped, isTrue);
        await tester.tap(find.text('Website'));
        expect(websiteTapped, isTrue);
        await tester.tap(find.byIcon(Icons.favorite_border_rounded));
        expect(savedToggled, isTrue);
      },
    );

    testWidgets(
      'Hides verified badge when seller is unverified and shows Out of Stock',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MarketplaceListingCard(
                item: makeListing(
                  isAvailable: false,
                  verification: SellerVerificationStatus.pending,
                ),
                isSaved: true,
                thumbnail: const SizedBox(width: 76, height: 76),
                onOpenStorefront: () {},
                onToggleSaved: () {},
                onAddToRfq: () {},
                onOrderWhatsApp: () {},
                onShareLink: () {},
              ),
            ),
          ),
        );
        expect(find.text('Out of Stock'), findsOneWidget);
        expect(find.byIcon(Icons.verified_rounded), findsNothing);
        expect(find.text('Website'), findsNothing);
      },
    );

    testWidgets(
      'Displays Request Quote CTA for service listings on mobile & desktop widths without overflow',
      (tester) async {
        for (final width in [320.0, 390.0, 768.0, 1280.0]) {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: MarketplaceListingCard(
                    item: makeListing(
                      sectorType: 'services',
                      unitLabel: 'session',
                    ),
                    isSaved: false,
                    thumbnail: const SizedBox(width: 76, height: 76),
                    onOpenStorefront: () {},
                    onToggleSaved: () {},
                    onAddToRfq: () {},
                    onOrderWhatsApp: () {},
                    onShareLink: () {},
                  ),
                ),
              ),
            ),
          );
          expect(find.text('Request Quote'), findsOneWidget);
          expect(find.text('+ Add to RFQ'), findsNothing);
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });
}
