enum MarketingTemplateCategory {
  retail('Retail & Supermarket'),
  restaurants('Restaurants & Cafes'),
  professionalServices('Professional Services'),
  realEstate('Real Estate & Rentals'),
  education('Education & Academies'),
  hospitality('Hospitality & Events'),
  manufacturing('Manufacturing & B2B'),
  generalBusiness('General Business');

  final String label;
  const MarketingTemplateCategory(this.label);
}

class MarketingTemplate {
  final String templateId;
  final MarketingTemplateCategory category;
  final String title;
  final String objective;
  final String defaultPlatform;
  final int defaultDurationSeconds;
  final String headlineHook;
  final String ctaLabel;
  final String visualDirectionHint;

  const MarketingTemplate({
    required this.templateId,
    required this.category,
    required this.title,
    required this.objective,
    required this.defaultPlatform,
    required this.defaultDurationSeconds,
    required this.headlineHook,
    required this.ctaLabel,
    required this.visualDirectionHint,
  });
}
