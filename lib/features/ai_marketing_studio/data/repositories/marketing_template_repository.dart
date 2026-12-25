import '../../domain/models/marketing_template.dart';

class MarketingTemplateRepository {
  const MarketingTemplateRepository();

  static const List<MarketingTemplate> templates = [
    MarketingTemplate(
      templateId: 'tpl_retail_flash',
      category: MarketingTemplateCategory.retail,
      title: 'Weekend Stock & Bundle Offer',
      objective: 'Weekend Flash Offer',
      defaultPlatform: 'instagram_reels',
      defaultDurationSeconds: 15,
      headlineHook: 'Fresh Savings on Everyday Essentials',
      ctaLabel: 'Visit Our Store or Order on WhatsApp',
      visualDirectionHint: 'Clean product showcase with bold price badge',
    ),
    MarketingTemplate(
      templateId: 'tpl_restaurant_menu',
      category: MarketingTemplateCategory.restaurants,
      title: 'Signature Dish & Lunch Combo',
      objective: 'Product Promotion',
      defaultPlatform: 'tiktok',
      defaultDurationSeconds: 15,
      headlineHook: 'Freshly Prepared Daily — Hot & Ready',
      ctaLabel: 'Order Delivery or Reserve a Table',
      visualDirectionHint:
          'Close-up plated meal presentation with warm lighting',
    ),
    MarketingTemplate(
      templateId: 'tpl_services_consult',
      category: MarketingTemplateCategory.professionalServices,
      title: 'Expert Service & Fast Booking',
      objective: 'Brand Awareness',
      defaultPlatform: 'facebook',
      defaultDurationSeconds: 30,
      headlineHook: 'Trusted Specialists Ready When You Need Us',
      ctaLabel: 'Book Your Appointment Today',
      visualDirectionHint:
          'Clean service workspace with verified quality badge',
    ),
    MarketingTemplate(
      templateId: 'tpl_realestate_listing',
      category: MarketingTemplateCategory.realEstate,
      title: 'Featured Property & Virtual Tour',
      objective: 'New Arrival Launch',
      defaultPlatform: 'instagram_reels',
      defaultDurationSeconds: 30,
      headlineHook: 'Prime Location — Ready for Immediate Move-In',
      ctaLabel: 'Schedule a Viewing Today',
      visualDirectionHint: 'Bright exterior and interior property highlights',
    ),
    MarketingTemplate(
      templateId: 'tpl_education_intake',
      category: MarketingTemplateCategory.education,
      title: 'New Term Enrollment & Open Day',
      objective: 'Brand Awareness',
      defaultPlatform: 'facebook',
      defaultDurationSeconds: 30,
      headlineHook: 'Admissions Now Open — Build Practical Skills',
      ctaLabel: 'Register Now or Request Prospectus',
      visualDirectionHint: 'Modern classroom and campus highlights',
    ),
    MarketingTemplate(
      templateId: 'tpl_hospitality_event',
      category: MarketingTemplateCategory.hospitality,
      title: 'Staycation & Event Venue Showcase',
      objective: 'Weekend Flash Offer',
      defaultPlatform: 'youtube_shorts',
      defaultDurationSeconds: 30,
      headlineHook: 'Unforgettable Hospitality & Seamless Events',
      ctaLabel: 'Reserve Your Dates Now',
      visualDirectionHint: 'Welcoming lobby, suite, and banquet setup',
    ),
    MarketingTemplate(
      templateId: 'tpl_manufacturing_b2b',
      category: MarketingTemplateCategory.manufacturing,
      title: 'Wholesale Supply & Bulk Catalog',
      objective: 'Bulk / Wholesale Restock',
      defaultPlatform: 'whatsapp',
      defaultDurationSeconds: 30,
      headlineHook: 'Reliable Bulk Supply Direct from Our Depot',
      ctaLabel: 'Request a Wholesale Quote Today',
      visualDirectionHint: 'Palletized stock, warehouse readiness, and specs',
    ),
    MarketingTemplate(
      templateId: 'tpl_general_brand',
      category: MarketingTemplateCategory.generalBusiness,
      title: 'Brand Story & Customer Trust',
      objective: 'Brand Awareness',
      defaultPlatform: 'instagram_reels',
      defaultDurationSeconds: 30,
      headlineHook: 'Quality Service You Can Count On Every Day',
      ctaLabel: 'Message Us on WhatsApp',
      visualDirectionHint: 'Brand colors, storefront identity, and team pride',
    ),
  ];

  List<MarketingTemplate> listAll() => templates;

  List<MarketingTemplate> listByCategory(MarketingTemplateCategory category) =>
      templates.where((t) => t.category == category).toList(growable: false);
}
