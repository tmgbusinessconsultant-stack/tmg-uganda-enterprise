class BusinessWebsite {
  final String id;
  final String businessId;
  final String companyName;
  final String industry;
  final String theme;
  final String heroTitle;
  final String heroSubtitle;
  final String phone;
  final String email;
  final String address;
  final String generatedSubdomain;
  final String customDomain;
  final bool published;
  final DateTime createdAt;

  const BusinessWebsite({
    required this.id,
    required this.businessId,
    required this.companyName,
    required this.industry,
    required this.theme,
    required this.heroTitle,
    required this.heroSubtitle,
    this.phone = '',
    this.email = '',
    this.address = '',
    required this.generatedSubdomain,
    this.customDomain = '',
    this.published = false,
    required this.createdAt,
  });

  String get activeUrl {
    if (customDomain.trim().isNotEmpty) {
      return 'https://${customDomain.trim().toLowerCase()}';
    }
    return 'https://$generatedSubdomain';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'businessId': businessId,
      'companyName': companyName,
      'industry': industry,
      'theme': theme,
      'heroTitle': heroTitle,
      'heroSubtitle': heroSubtitle,
      'phone': phone,
      'email': email,
      'address': address,
      'generatedSubdomain': generatedSubdomain,
      'customDomain': customDomain,
      'published': published,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory BusinessWebsite.fromMap(Map<String, dynamic> map) {
    return BusinessWebsite(
      id: (map['id'] ?? '').toString(),
      businessId: (map['businessId'] ?? '').toString(),
      companyName: (map['companyName'] ?? '').toString(),
      industry: (map['industry'] ?? '').toString(),
      theme: (map['theme'] ?? '').toString(),
      heroTitle: (map['heroTitle'] ?? '').toString(),
      heroSubtitle: (map['heroSubtitle'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      generatedSubdomain: (map['generatedSubdomain'] ?? '').toString(),
      customDomain: (map['customDomain'] ?? '').toString(),
      published: map['published'] == true,
      createdAt:
          DateTime.tryParse((map['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
