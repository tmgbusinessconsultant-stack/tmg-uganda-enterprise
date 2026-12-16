class GlobalCurrencyInfo {
  final String code;
  final String name;
  final double usdRate;
  final bool zeroDecimals;
  const GlobalCurrencyInfo({required this.code, required this.name, required this.usdRate, this.zeroDecimals = false});
  String formatAmount(double usdBaseAmount) {
    final converted = usdBaseAmount * usdRate;
    if (zeroDecimals) {
      final rounded = ((converted / 500).round() * 500);
      final value = rounded > 0 ? rounded : converted.round();
      return '${_withCommas(value)} $code';
    }
    return '${converted.toStringAsFixed(2)} $code';
  }
  static String _withCommas(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class TelecomLookupResult {
  final String e164;
  final String dialCode;
  final String country;
  final String operatorHint;
  const TelecomLookupResult({required this.e164, required this.dialCode, required this.country, required this.operatorHint});
}

class GlobalTelecomAndCurrency {
  static const List<GlobalCurrencyInfo> currencies = [
    GlobalCurrencyInfo(code: 'QAR', name: 'Qatari Riyal', usdRate: 3.64),
    GlobalCurrencyInfo(code: 'UGX', name: 'Uganda Shilling', usdRate: 3700.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'USD', name: 'US Dollar', usdRate: 1.0),
    GlobalCurrencyInfo(code: 'KES', name: 'Kenyan Shilling', usdRate: 129.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'TZS', name: 'Tanzanian Shilling', usdRate: 2650.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'RWF', name: 'Rwandan Franc', usdRate: 1360.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'SSP', name: 'South Sudanese Pound', usdRate: 3200.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'AED', name: 'UAE Dirham', usdRate: 3.67),
    GlobalCurrencyInfo(code: 'SAR', name: 'Saudi Riyal', usdRate: 3.75),
    GlobalCurrencyInfo(code: 'KWD', name: 'Kuwaiti Dinar', usdRate: 0.31),
    GlobalCurrencyInfo(code: 'BHD', name: 'Bahraini Dinar', usdRate: 0.38),
    GlobalCurrencyInfo(code: 'OMR', name: 'Omani Rial', usdRate: 0.385),
    GlobalCurrencyInfo(code: 'EUR', name: 'Euro', usdRate: 0.92),
    GlobalCurrencyInfo(code: 'GBP', name: 'British Pound', usdRate: 0.79),
    GlobalCurrencyInfo(code: 'ZAR', name: 'South African Rand', usdRate: 18.2),
    GlobalCurrencyInfo(code: 'NGN', name: 'Nigerian Naira', usdRate: 1550.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'GHS', name: 'Ghanaian Cedi', usdRate: 15.8),
    GlobalCurrencyInfo(code: 'EGP', name: 'Egyptian Pound', usdRate: 49.5),
    GlobalCurrencyInfo(code: 'INR', name: 'Indian Rupee', usdRate: 84.5),
    GlobalCurrencyInfo(code: 'CAD', name: 'Canadian Dollar', usdRate: 1.39),
    GlobalCurrencyInfo(code: 'AUD', name: 'Australian Dollar', usdRate: 1.54),
    GlobalCurrencyInfo(code: 'JPY', name: 'Japanese Yen', usdRate: 153.0, zeroDecimals: true),
    GlobalCurrencyInfo(code: 'CNY', name: 'Chinese Yuan', usdRate: 7.25),
  ];

  static GlobalCurrencyInfo currencyByCode(String code) {
    final clean = code.trim().toUpperCase();
    for (final c in currencies) {
      if (c.code == clean) return c;
    }
    return GlobalCurrencyInfo(code: clean.isEmpty ? 'USD' : clean, name: clean.isEmpty ? 'US Dollar' : clean, usdRate: 1.0);
  }

  static const Map<String, String> countryPrefixes = {
    '+1242': 'Bahamas', '+1246': 'Barbados', '+1268': 'Antigua & Barbuda', '+1284': 'British Virgin Islands',
    '+1345': 'Cayman Islands', '+1441': 'Bermuda', '+1473': 'Grenada', '+1649': 'Turks & Caicos',
    '+1664': 'Montserrat', '+1758': 'Saint Lucia', '+1767': 'Dominica', '+1784': 'St. Vincent & Grenadines',
    '+1809': 'Dominican Republic', '+1829': 'Dominican Republic', '+1849': 'Dominican Republic',
    '+1868': 'Trinidad & Tobago', '+1869': 'Saint Kitts & Nevis', '+1876': 'Jamaica',
    '+1': 'United States / Canada', '+7': 'Russia / Kazakhstan',
    '+20': 'Egypt', '+27': 'South Africa', '+30': 'Greece', '+31': 'Netherlands', '+32': 'Belgium',
    '+33': 'France', '+34': 'Spain', '+36': 'Hungary', '+39': 'Italy', '+40': 'Romania', '+41': 'Switzerland',
    '+43': 'Austria', '+44': 'United Kingdom', '+45': 'Denmark', '+46': 'Sweden', '+47': 'Norway',
    '+48': 'Poland', '+49': 'Germany', '+51': 'Peru', '+52': 'Mexico', '+53': 'Cuba', '+54': 'Argentina',
    '+55': 'Brazil', '+56': 'Chile', '+57': 'Colombia', '+58': 'Venezuela', '+60': 'Malaysia', '+61': 'Australia',
    '+62': 'Indonesia', '+63': 'Philippines', '+64': 'New Zealand', '+65': 'Singapore', '+66': 'Thailand',
    '+81': 'Japan', '+82': 'South Korea', '+84': 'Vietnam', '+86': 'China', '+90': 'Turkey', '+91': 'India',
    '+92': 'Pakistan', '+93': 'Afghanistan', '+94': 'Sri Lanka', '+95': 'Myanmar', '+98': 'Iran',
    '+211': 'South Sudan', '+212': 'Morocco', '+213': 'Algeria', '+216': 'Tunisia', '+218': 'Libya',
    '+220': 'Gambia', '+221': 'Senegal', '+222': 'Mauritania', '+223': 'Mali', '+224': 'Guinea',
    '+225': 'Cote d Ivoire', '+226': 'Burkina Faso', '+227': 'Niger', '+228': 'Togo', '+229': 'Benin',
    '+230': 'Mauritius', '+231': 'Liberia', '+232': 'Sierra Leone', '+233': 'Ghana', '+234': 'Nigeria',
    '+235': 'Chad', '+236': 'Central African Republic', '+237': 'Cameroon', '+238': 'Cape Verde',
    '+239': 'Sao Tome & Principe', '+240': 'Equatorial Guinea', '+241': 'Gabon', '+242': 'Republic of the Congo',
    '+243': 'DR Congo', '+244': 'Angola', '+245': 'Guinea-Bissau', '+248': 'Seychelles', '+249': 'Sudan',
    '+250': 'Rwanda', '+251': 'Ethiopia', '+252': 'Somalia', '+253': 'Djibouti', '+254': 'Kenya',
    '+255': 'Tanzania', '+256': 'Uganda', '+257': 'Burundi', '+258': 'Mozambique', '+260': 'Zambia',
    '+261': 'Madagascar', '+262': 'Reunion / Mayotte', '+263': 'Zimbabwe', '+264': 'Namibia', '+265': 'Malawi',
    '+266': 'Lesotho', '+267': 'Botswana', '+268': 'Eswatini', '+269': 'Comoros', '+291': 'Eritrea',
    '+351': 'Portugal', '+352': 'Luxembourg', '+353': 'Ireland', '+354': 'Iceland', '+355': 'Albania',
    '+356': 'Malta', '+357': 'Cyprus', '+358': 'Finland', '+359': 'Bulgaria', '+370': 'Lithuania',
    '+371': 'Latvia', '+372': 'Estonia', '+373': 'Moldova', '+374': 'Armenia', '+375': 'Belarus',
    '+376': 'Andorra', '+380': 'Ukraine', '+381': 'Serbia', '+382': 'Montenegro', '+385': 'Croatia',
    '+386': 'Slovenia', '+387': 'Bosnia & Herzegovina', '+389': 'North Macedonia',
    '+420': 'Czech Republic', '+421': 'Slovakia',
    '+501': 'Belize', '+502': 'Guatemala', '+503': 'El Salvador', '+504': 'Honduras', '+505': 'Nicaragua',
    '+506': 'Costa Rica', '+507': 'Panama', '+591': 'Bolivia', '+592': 'Guyana', '+593': 'Ecuador',
    '+595': 'Paraguay', '+597': 'Suriname', '+598': 'Uruguay', '+673': 'Brunei', '+675': 'Papua New Guinea',
    '+679': 'Fiji', '+852': 'Hong Kong', '+853': 'Macau', '+855': 'Cambodia', '+856': 'Laos',
    '+880': 'Bangladesh', '+886': 'Taiwan', '+960': 'Maldives', '+961': 'Lebanon', '+962': 'Jordan',
    '+963': 'Syria', '+964': 'Iraq', '+965': 'Kuwait', '+966': 'Saudi Arabia', '+967': 'Yemen', '+968': 'Oman',
    '+970': 'Palestine', '+971': 'United Arab Emirates', '+972': 'Israel', '+973': 'Bahrain', '+974': 'Qatar',
    '+975': 'Bhutan', '+976': 'Mongolia', '+977': 'Nepal', '+992': 'Tajikistan', '+993': 'Turkmenistan',
    '+994': 'Azerbaijan', '+995': 'Georgia', '+996': 'Kyrgyzstan', '+998': 'Uzbekistan',
  };

  static bool looksLikePhoneNumber(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty || trimmed.contains('@') || trimmed.contains('.')) return false;
    final stripped = trimmed.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    return RegExp(r'^\+?[0-9]{7,15}$').hasMatch(stripped);
  }

  static TelecomLookupResult inspectPhone(String rawInput, {String fallbackDialCode = '+974'}) {
    var cleaned = rawInput.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.startsWith('00')) {
      cleaned = '+${cleaned.substring(2)}';
    } else if (!cleaned.startsWith('+')) {
      if (cleaned.startsWith('0')) {
        cleaned = '$fallbackDialCode${cleaned.substring(1)}';
      } else if (cleaned.length <= 8) {
        cleaned = '$fallbackDialCode$cleaned';
      } else {
        cleaned = '+$cleaned';
      }
    }
    final sortedKeys = countryPrefixes.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    String matchedPrefix = '';
    String matchedCountry = 'International E.164';
    for (final k in sortedKeys) {
      if (cleaned.startsWith(k)) { matchedPrefix = k; matchedCountry = countryPrefixes[k]!; break; }
    }
    String opHint = 'International Voice & WhatsApp Ready';
    final localPart = matchedPrefix.isNotEmpty ? cleaned.substring(matchedPrefix.length) : '';
    if (matchedPrefix == '+974' && localPart.length >= 2) {
      if (localPart.startsWith('33') || localPart.startsWith('55') || localPart.startsWith('66') || localPart.startsWith('77')) {
        opHint = 'Ooredoo Qatar Mobile';
      } else if (localPart.startsWith('30') || localPart.startsWith('31') || localPart.startsWith('70') || localPart.startsWith('71')) {
        opHint = 'Vodafone Qatar Mobile';
      }
    } else if (matchedPrefix == '+256' && localPart.length >= 2) {
      if (localPart.startsWith('77') || localPart.startsWith('78') || localPart.startsWith('76')) {
        opHint = 'MTN Uganda';
      } else if (localPart.startsWith('70') || localPart.startsWith('75') || localPart.startsWith('74')) {
        opHint = 'Airtel Uganda';
      }
    } else if (matchedPrefix == '+254' && localPart.length >= 2) {
      opHint = localPart.startsWith('73') || localPart.startsWith('10') ? 'Airtel Kenya' : 'Safaricom Kenya';
    } else if (matchedPrefix == '+971') {
      opHint = 'e& (Etisalat) / du UAE';
    } else if (matchedPrefix == '+966') {
      opHint = 'STC / Mobily / Zain KSA';
    }
    return TelecomLookupResult(e164: cleaned, dialCode: matchedPrefix, country: matchedCountry, operatorHint: opHint);
  }
}