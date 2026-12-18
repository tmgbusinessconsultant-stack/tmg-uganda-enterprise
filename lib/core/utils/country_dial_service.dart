import 'dart:ui' as ui;
import '../config/market_config.dart';

class CountryDialInfo {
  final String isoCode;
  final String name;
  final String dialCode;
  final String currencyCode;
  final String sampleLocalNumber;
  final int minDigits;
  final int maxDigits;
  final List<String> allowedStarts;
  final List<String> searchAliases;

  const CountryDialInfo({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.currencyCode,
    required this.sampleLocalNumber,
    this.minDigits = 7,
    this.maxDigits = 14,
    this.allowedStarts = const [],
    this.searchAliases = const [],
  });

  String get flagEmoji {
    final upper = isoCode.trim().toUpperCase();
    if (upper.length != 2 || upper == 'WW') return '??';
    final first = upper.codeUnitAt(0) - 0x41 + 0x1F1E6;
    final second = upper.codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCodes([first, second]);
  }

  String get dropdownLabel => '$flagEmoji $dialCode ($isoCode)';

  String get fullDisplayLabel => '$flagEmoji $name ($dialCode)';

  bool matchesQuery(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final qDigits = q.replaceAll('+', '');
    if (name.toLowerCase().contains(q)) return true;
    if (isoCode.toLowerCase().contains(q)) return true;
    if (dialCode.toLowerCase().contains(q) || dialCode.replaceAll('+', '').startsWith(qDigits)) return true;
    if (currencyCode.toLowerCase().contains(q)) return true;
    return searchAliases.any((a) => a.toLowerCase().contains(q));
  }
}

class CountryDialService {
  static const List<CountryDialInfo> countries = [
    // Priority & Tested Markets (Exact rules preserved)
    CountryDialInfo(isoCode: 'QA', name: 'Qatar', dialCode: '+974', currencyCode: 'QAR', sampleLocalNumber: '70454450', minDigits: 8, maxDigits: 8, allowedStarts: ['3', '5', '6', '7'], searchAliases: ['doha', 'lusail', 'al wakrah']),
    CountryDialInfo(isoCode: 'UG', name: 'Uganda', dialCode: '+256', currencyCode: 'UGX', sampleLocalNumber: '772123456', minDigits: 9, maxDigits: 9, allowedStarts: ['7', '3', '4'], searchAliases: ['kampala', 'entebbe', 'jinja']),
    CountryDialInfo(isoCode: 'KE', name: 'Kenya', dialCode: '+254', currencyCode: 'KES', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, allowedStarts: ['7', '1'], searchAliases: ['nairobi', 'mombasa']),
    CountryDialInfo(isoCode: 'TZ', name: 'Tanzania', dialCode: '+255', currencyCode: 'TZS', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, allowedStarts: ['6', '7'], searchAliases: ['dar es salaam', 'zanzibar']),
    CountryDialInfo(isoCode: 'SS', name: 'South Sudan', dialCode: '+211', currencyCode: 'SSP', sampleLocalNumber: '921234567', searchAliases: ['juba']),
    CountryDialInfo(isoCode: 'RW', name: 'Rwanda', dialCode: '+250', currencyCode: 'RWF', sampleLocalNumber: '788123456', minDigits: 9, maxDigits: 9, allowedStarts: ['7'], searchAliases: ['kigali']),
    CountryDialInfo(isoCode: 'AE', name: 'United Arab Emirates', dialCode: '+971', currencyCode: 'AED', sampleLocalNumber: '501234567', minDigits: 9, maxDigits: 9, allowedStarts: ['5'], searchAliases: ['uae', 'dubai', 'abu dhabi', 'sharjah']),
    CountryDialInfo(isoCode: 'SA', name: 'Saudi Arabia', dialCode: '+966', currencyCode: 'SAR', sampleLocalNumber: '501234567', minDigits: 9, maxDigits: 9, allowedStarts: ['5'], searchAliases: ['ksa', 'riyadh', 'jeddah', 'makkah']),
    CountryDialInfo(isoCode: 'GB', name: 'United Kingdom', dialCode: '+44', currencyCode: 'GBP', sampleLocalNumber: '7700900123', minDigits: 10, maxDigits: 10, allowedStarts: ['7', '1', '2', '3'], searchAliases: ['uk', 'england', 'london', 'britain']),
    CountryDialInfo(isoCode: 'US', name: 'United States', dialCode: '+1', currencyCode: 'USD', sampleLocalNumber: '2025550143', minDigits: 10, maxDigits: 10, searchAliases: ['usa', 'america', 'new york']),
    CountryDialInfo(isoCode: 'CA', name: 'Canada', dialCode: '+1', currencyCode: 'CAD', sampleLocalNumber: '4165550199', minDigits: 10, maxDigits: 10, searchAliases: ['toronto', 'vancouver', 'montreal']),
    CountryDialInfo(isoCode: 'DE', name: 'Germany', dialCode: '+49', currencyCode: 'EUR', sampleLocalNumber: '15123456789', minDigits: 10, maxDigits: 12, searchAliases: ['deutschland', 'berlin', 'eu']),
    CountryDialInfo(isoCode: 'FR', name: 'France', dialCode: '+33', currencyCode: 'EUR', sampleLocalNumber: '612345678', minDigits: 9, maxDigits: 9, searchAliases: ['paris', 'eu']),
    CountryDialInfo(isoCode: 'ZA', name: 'South Africa', dialCode: '+27', currencyCode: 'ZAR', sampleLocalNumber: '821234567', minDigits: 9, maxDigits: 9, searchAliases: ['johannesburg', 'cape town']),
    CountryDialInfo(isoCode: 'NG', name: 'Nigeria', dialCode: '+234', currencyCode: 'NGN', sampleLocalNumber: '8021234567', minDigits: 10, maxDigits: 10, allowedStarts: ['7', '8', '9'], searchAliases: ['lagos', 'abuja']),
    CountryDialInfo(isoCode: 'GH', name: 'Ghana', dialCode: '+233', currencyCode: 'GHS', sampleLocalNumber: '241234567', minDigits: 9, maxDigits: 9, searchAliases: ['accra']),
    CountryDialInfo(isoCode: 'EG', name: 'Egypt', dialCode: '+20', currencyCode: 'EGP', sampleLocalNumber: '1001234567', minDigits: 10, maxDigits: 10, allowedStarts: ['1'], searchAliases: ['cairo', 'alexandria']),
    CountryDialInfo(isoCode: 'ET', name: 'Ethiopia', dialCode: '+251', currencyCode: 'ETB', sampleLocalNumber: '911234567', minDigits: 9, maxDigits: 9, allowedStarts: ['9', '7'], searchAliases: ['addis ababa']),
    CountryDialInfo(isoCode: 'IN', name: 'India', dialCode: '+91', currencyCode: 'INR', sampleLocalNumber: '9876543210', minDigits: 10, maxDigits: 10, allowedStarts: ['6', '7', '8', '9'], searchAliases: ['mumbai', 'delhi', 'bangalore']),
    CountryDialInfo(isoCode: 'AU', name: 'Australia', dialCode: '+61', currencyCode: 'AUD', sampleLocalNumber: '412345678', minDigits: 9, maxDigits: 9, allowedStarts: ['4'], searchAliases: ['sydney', 'melbourne']),
    CountryDialInfo(isoCode: 'JP', name: 'Japan', dialCode: '+81', currencyCode: 'JPY', sampleLocalNumber: '9012345678', minDigits: 10, maxDigits: 10, searchAliases: ['tokyo']),
    CountryDialInfo(isoCode: 'CN', name: 'China', dialCode: '+86', currencyCode: 'CNY', sampleLocalNumber: '13800138000', minDigits: 11, maxDigits: 11, allowedStarts: ['1'], searchAliases: ['beijing', 'shanghai']),

    // Complete Global Directory (A-Z)
    CountryDialInfo(isoCode: 'AF', name: 'Afghanistan', dialCode: '+93', currencyCode: 'AFN', sampleLocalNumber: '701234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'AL', name: 'Albania', dialCode: '+355', currencyCode: 'ALL', sampleLocalNumber: '672123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'DZ', name: 'Algeria', dialCode: '+213', currencyCode: 'DZD', sampleLocalNumber: '551234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'AD', name: 'Andorra', dialCode: '+376', currencyCode: 'EUR', sampleLocalNumber: '312345', minDigits: 6, maxDigits: 9),
    CountryDialInfo(isoCode: 'AO', name: 'Angola', dialCode: '+244', currencyCode: 'AOA', sampleLocalNumber: '923123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'AR', name: 'Argentina', dialCode: '+54', currencyCode: 'ARS', sampleLocalNumber: '91123456789', minDigits: 10, maxDigits: 11),
    CountryDialInfo(isoCode: 'AM', name: 'Armenia', dialCode: '+374', currencyCode: 'AMD', sampleLocalNumber: '77123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'AT', name: 'Austria', dialCode: '+43', currencyCode: 'EUR', sampleLocalNumber: '6641234567', minDigits: 10, maxDigits: 13),
    CountryDialInfo(isoCode: 'AZ', name: 'Azerbaijan', dialCode: '+994', currencyCode: 'AZN', sampleLocalNumber: '401234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'BS', name: 'Bahamas', dialCode: '+1242', currencyCode: 'BSD', sampleLocalNumber: '3591234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'BH', name: 'Bahrain', dialCode: '+973', currencyCode: 'BHD', sampleLocalNumber: '36001234', minDigits: 8, maxDigits: 8, searchAliases: ['manama']),
    CountryDialInfo(isoCode: 'BD', name: 'Bangladesh', dialCode: '+880', currencyCode: 'BDT', sampleLocalNumber: '1812345678', minDigits: 10, maxDigits: 10, searchAliases: ['dhaka']),
    CountryDialInfo(isoCode: 'BB', name: 'Barbados', dialCode: '+1246', currencyCode: 'BBD', sampleLocalNumber: '2501234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'BY', name: 'Belarus', dialCode: '+375', currencyCode: 'BYN', sampleLocalNumber: '294911911', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'BE', name: 'Belgium', dialCode: '+32', currencyCode: 'EUR', sampleLocalNumber: '470123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'BZ', name: 'Belize', dialCode: '+501', currencyCode: 'BZD', sampleLocalNumber: '6221234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'BJ', name: 'Benin', dialCode: '+229', currencyCode: 'XOF', sampleLocalNumber: '90011234', minDigits: 8, maxDigits: 10),
    CountryDialInfo(isoCode: 'BT', name: 'Bhutan', dialCode: '+975', currencyCode: 'BTN', sampleLocalNumber: '17123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'BO', name: 'Bolivia', dialCode: '+591', currencyCode: 'BOB', sampleLocalNumber: '71234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'BA', name: 'Bosnia and Herzegovina', dialCode: '+387', currencyCode: 'BAM', sampleLocalNumber: '61123456', minDigits: 8, maxDigits: 9),
    CountryDialInfo(isoCode: 'BW', name: 'Botswana', dialCode: '+267', currencyCode: 'BWP', sampleLocalNumber: '71123456', minDigits: 8, maxDigits: 8, searchAliases: ['gaborone']),
    CountryDialInfo(isoCode: 'BR', name: 'Brazil', dialCode: '+55', currencyCode: 'BRL', sampleLocalNumber: '11961234567', minDigits: 10, maxDigits: 11, searchAliases: ['sao paulo', 'rio']),
    CountryDialInfo(isoCode: 'BN', name: 'Brunei', dialCode: '+673', currencyCode: 'BND', sampleLocalNumber: '7123456', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'BG', name: 'Bulgaria', dialCode: '+359', currencyCode: 'BGN', sampleLocalNumber: '48123456', minDigits: 8, maxDigits: 9),
    CountryDialInfo(isoCode: 'BF', name: 'Burkina Faso', dialCode: '+226', currencyCode: 'XOF', sampleLocalNumber: '70123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'BI', name: 'Burundi', dialCode: '+257', currencyCode: 'BIF', sampleLocalNumber: '79561234', minDigits: 8, maxDigits: 8, searchAliases: ['bujumbura']),
    CountryDialInfo(isoCode: 'KH', name: 'Cambodia', dialCode: '+855', currencyCode: 'KHR', sampleLocalNumber: '91234567', minDigits: 8, maxDigits: 9),
    CountryDialInfo(isoCode: 'CM', name: 'Cameroon', dialCode: '+237', currencyCode: 'XAF', sampleLocalNumber: '671234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'CV', name: 'Cape Verde', dialCode: '+238', currencyCode: 'CVE', sampleLocalNumber: '9911234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'CF', name: 'Central African Republic', dialCode: '+236', currencyCode: 'XAF', sampleLocalNumber: '70012345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'TD', name: 'Chad', dialCode: '+235', currencyCode: 'XAF', sampleLocalNumber: '63012345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'CL', name: 'Chile', dialCode: '+56', currencyCode: 'CLP', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'CO', name: 'Colombia', dialCode: '+57', currencyCode: 'COP', sampleLocalNumber: '3211234567', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'KM', name: 'Comoros', dialCode: '+269', currencyCode: 'KMF', sampleLocalNumber: '3212345', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'CG', name: 'Congo (Brazzaville)', dialCode: '+242', currencyCode: 'XAF', sampleLocalNumber: '061234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'CD', name: 'Congo (DRC)', dialCode: '+243', currencyCode: 'CDF', sampleLocalNumber: '991234567', minDigits: 9, maxDigits: 9, searchAliases: ['kinshasa', 'goma', 'lubumbashi']),
    CountryDialInfo(isoCode: 'CR', name: 'Costa Rica', dialCode: '+506', currencyCode: 'CRC', sampleLocalNumber: '83123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'CI', name: "C�te d'Ivoire", dialCode: '+225', currencyCode: 'XOF', sampleLocalNumber: '0123456789', minDigits: 10, maxDigits: 10, searchAliases: ['ivory coast', 'abidjan']),
    CountryDialInfo(isoCode: 'HR', name: 'Croatia', dialCode: '+385', currencyCode: 'EUR', sampleLocalNumber: '912345678', minDigits: 8, maxDigits: 9),
    CountryDialInfo(isoCode: 'CU', name: 'Cuba', dialCode: '+53', currencyCode: 'CUP', sampleLocalNumber: '51234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'CY', name: 'Cyprus', dialCode: '+357', currencyCode: 'EUR', sampleLocalNumber: '96123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'CZ', name: 'Czech Republic', dialCode: '+420', currencyCode: 'CZK', sampleLocalNumber: '601123456', minDigits: 9, maxDigits: 9, searchAliases: ['czechia', 'prague']),
    CountryDialInfo(isoCode: 'DK', name: 'Denmark', dialCode: '+45', currencyCode: 'DKK', sampleLocalNumber: '32123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'DJ', name: 'Djibouti', dialCode: '+253', currencyCode: 'DJF', sampleLocalNumber: '77831001', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'DO', name: 'Dominican Republic', dialCode: '+1809', currencyCode: 'DOP', sampleLocalNumber: '2345678', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'EC', name: 'Ecuador', dialCode: '+593', currencyCode: 'USD', sampleLocalNumber: '991234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'SV', name: 'El Salvador', dialCode: '+503', currencyCode: 'USD', sampleLocalNumber: '70123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'GQ', name: 'Equatorial Guinea', dialCode: '+240', currencyCode: 'XAF', sampleLocalNumber: '222123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'ER', name: 'Eritrea', dialCode: '+291', currencyCode: 'ERN', sampleLocalNumber: '7123456', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'EE', name: 'Estonia', dialCode: '+372', currencyCode: 'EUR', sampleLocalNumber: '51234567', minDigits: 7, maxDigits: 8),
    CountryDialInfo(isoCode: 'SZ', name: 'Eswatini', dialCode: '+268', currencyCode: 'SZL', sampleLocalNumber: '76123456', minDigits: 8, maxDigits: 8, searchAliases: ['swaziland']),
    CountryDialInfo(isoCode: 'FJ', name: 'Fiji', dialCode: '+679', currencyCode: 'FJD', sampleLocalNumber: '7012345', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'FI', name: 'Finland', dialCode: '+358', currencyCode: 'EUR', sampleLocalNumber: '412345678', minDigits: 9, maxDigits: 10),
    CountryDialInfo(isoCode: 'GA', name: 'Gabon', dialCode: '+241', currencyCode: 'XAF', sampleLocalNumber: '06031234', minDigits: 7, maxDigits: 8),
    CountryDialInfo(isoCode: 'GM', name: 'Gambia', dialCode: '+220', currencyCode: 'GMD', sampleLocalNumber: '3012345', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'GE', name: 'Georgia', dialCode: '+995', currencyCode: 'GEL', sampleLocalNumber: '555123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'GR', name: 'Greece', dialCode: '+30', currencyCode: 'EUR', sampleLocalNumber: '6912345678', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'GT', name: 'Guatemala', dialCode: '+502', currencyCode: 'GTQ', sampleLocalNumber: '51234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'GN', name: 'Guinea', dialCode: '+224', currencyCode: 'GNF', sampleLocalNumber: '601123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'GW', name: 'Guinea-Bissau', dialCode: '+245', currencyCode: 'XOF', sampleLocalNumber: '955012345', minDigits: 7, maxDigits: 9),
    CountryDialInfo(isoCode: 'GY', name: 'Guyana', dialCode: '+592', currencyCode: 'GYD', sampleLocalNumber: '6091234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'HT', name: 'Haiti', dialCode: '+509', currencyCode: 'HTG', sampleLocalNumber: '34101234', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'HN', name: 'Honduras', dialCode: '+504', currencyCode: 'HNL', sampleLocalNumber: '91234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'HK', name: 'Hong Kong', dialCode: '+852', currencyCode: 'HKD', sampleLocalNumber: '51234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'HU', name: 'Hungary', dialCode: '+36', currencyCode: 'HUF', sampleLocalNumber: '201234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'IS', name: 'Iceland', dialCode: '+354', currencyCode: 'ISK', sampleLocalNumber: '6111234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'ID', name: 'Indonesia', dialCode: '+62', currencyCode: 'IDR', sampleLocalNumber: '81234567890', minDigits: 9, maxDigits: 12, searchAliases: ['jakarta', 'bali']),
    CountryDialInfo(isoCode: 'IR', name: 'Iran', dialCode: '+98', currencyCode: 'IRR', sampleLocalNumber: '9123456789', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'IQ', name: 'Iraq', dialCode: '+964', currencyCode: 'IQD', sampleLocalNumber: '7912345678', minDigits: 10, maxDigits: 10, searchAliases: ['baghdad', 'erbil']),
    CountryDialInfo(isoCode: 'IE', name: 'Ireland', dialCode: '+353', currencyCode: 'EUR', sampleLocalNumber: '850123456', minDigits: 9, maxDigits: 9, searchAliases: ['dublin']),
    CountryDialInfo(isoCode: 'IL', name: 'Israel', dialCode: '+972', currencyCode: 'ILS', sampleLocalNumber: '502345678', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'IT', name: 'Italy', dialCode: '+39', currencyCode: 'EUR', sampleLocalNumber: '3123456789', minDigits: 9, maxDigits: 11, searchAliases: ['rome', 'milan']),
    CountryDialInfo(isoCode: 'JM', name: 'Jamaica', dialCode: '+1876', currencyCode: 'JMD', sampleLocalNumber: '2101234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'JO', name: 'Jordan', dialCode: '+962', currencyCode: 'JOD', sampleLocalNumber: '790123456', minDigits: 9, maxDigits: 9, searchAliases: ['amman']),
    CountryDialInfo(isoCode: 'KZ', name: 'Kazakhstan', dialCode: '+7', currencyCode: 'KZT', sampleLocalNumber: '7710009998', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'KW', name: 'Kuwait', dialCode: '+965', currencyCode: 'KWD', sampleLocalNumber: '50012345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'KG', name: 'Kyrgyzstan', dialCode: '+996', currencyCode: 'KGS', sampleLocalNumber: '700123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'LA', name: 'Laos', dialCode: '+856', currencyCode: 'LAK', sampleLocalNumber: '2023123456', minDigits: 8, maxDigits: 10),
    CountryDialInfo(isoCode: 'LV', name: 'Latvia', dialCode: '+371', currencyCode: 'EUR', sampleLocalNumber: '21234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'LB', name: 'Lebanon', dialCode: '+961', currencyCode: 'LBP', sampleLocalNumber: '71123456', minDigits: 7, maxDigits: 8, searchAliases: ['beirut']),
    CountryDialInfo(isoCode: 'LS', name: 'Lesotho', dialCode: '+266', currencyCode: 'LSL', sampleLocalNumber: '50123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'LR', name: 'Liberia', dialCode: '+231', currencyCode: 'LRD', sampleLocalNumber: '770123456', minDigits: 7, maxDigits: 9),
    CountryDialInfo(isoCode: 'LY', name: 'Libya', dialCode: '+218', currencyCode: 'LYD', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 9, searchAliases: ['tripoli']),
    CountryDialInfo(isoCode: 'LT', name: 'Lithuania', dialCode: '+370', currencyCode: 'EUR', sampleLocalNumber: '61234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'LU', name: 'Luxembourg', dialCode: '+352', currencyCode: 'EUR', sampleLocalNumber: '628123456', minDigits: 8, maxDigits: 11),
    CountryDialInfo(isoCode: 'MG', name: 'Madagascar', dialCode: '+261', currencyCode: 'MGA', sampleLocalNumber: '321234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'MW', name: 'Malawi', dialCode: '+265', currencyCode: 'MWK', sampleLocalNumber: '991234567', minDigits: 9, maxDigits: 9, searchAliases: ['lilongwe']),
    CountryDialInfo(isoCode: 'MY', name: 'Malaysia', dialCode: '+60', currencyCode: 'MYR', sampleLocalNumber: '123456789', minDigits: 9, maxDigits: 10, searchAliases: ['kuala lumpur']),
    CountryDialInfo(isoCode: 'MV', name: 'Maldives', dialCode: '+960', currencyCode: 'MVR', sampleLocalNumber: '7712345', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'ML', name: 'Mali', dialCode: '+223', currencyCode: 'XOF', sampleLocalNumber: '65012345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MT', name: 'Malta', dialCode: '+356', currencyCode: 'EUR', sampleLocalNumber: '96961234', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MR', name: 'Mauritania', dialCode: '+222', currencyCode: 'MRU', sampleLocalNumber: '22123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MU', name: 'Mauritius', dialCode: '+230', currencyCode: 'MUR', sampleLocalNumber: '52512345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MX', name: 'Mexico', dialCode: '+52', currencyCode: 'MXN', sampleLocalNumber: '5512345678', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'MD', name: 'Moldova', dialCode: '+373', currencyCode: 'MDL', sampleLocalNumber: '62112345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MC', name: 'Monaco', dialCode: '+377', currencyCode: 'EUR', sampleLocalNumber: '61234567', minDigits: 8, maxDigits: 9),
    CountryDialInfo(isoCode: 'MN', name: 'Mongolia', dialCode: '+976', currencyCode: 'MNT', sampleLocalNumber: '88123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'ME', name: 'Montenegro', dialCode: '+382', currencyCode: 'EUR', sampleLocalNumber: '67622901', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MA', name: 'Morocco', dialCode: '+212', currencyCode: 'MAD', sampleLocalNumber: '650123456', minDigits: 9, maxDigits: 9, searchAliases: ['casablanca', 'rabat']),
    CountryDialInfo(isoCode: 'MZ', name: 'Mozambique', dialCode: '+258', currencyCode: 'MZN', sampleLocalNumber: '821234567', minDigits: 9, maxDigits: 9, searchAliases: ['maputo']),
    CountryDialInfo(isoCode: 'MM', name: 'Myanmar', dialCode: '+95', currencyCode: 'MMK', sampleLocalNumber: '921234567', minDigits: 8, maxDigits: 10),
    CountryDialInfo(isoCode: 'NA', name: 'Namibia', dialCode: '+264', currencyCode: 'NAD', sampleLocalNumber: '811234567', minDigits: 9, maxDigits: 9, searchAliases: ['windhoek']),
    CountryDialInfo(isoCode: 'NP', name: 'Nepal', dialCode: '+977', currencyCode: 'NPR', sampleLocalNumber: '9841234567', minDigits: 10, maxDigits: 10, searchAliases: ['kathmandu']),
    CountryDialInfo(isoCode: 'NL', name: 'Netherlands', dialCode: '+31', currencyCode: 'EUR', sampleLocalNumber: '612345678', minDigits: 9, maxDigits: 9, searchAliases: ['holland', 'amsterdam']),
    CountryDialInfo(isoCode: 'NZ', name: 'New Zealand', dialCode: '+64', currencyCode: 'NZD', sampleLocalNumber: '211234567', minDigits: 8, maxDigits: 10, searchAliases: ['auckland']),
    CountryDialInfo(isoCode: 'NI', name: 'Nicaragua', dialCode: '+505', currencyCode: 'NIO', sampleLocalNumber: '81234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'NE', name: 'Niger', dialCode: '+227', currencyCode: 'XOF', sampleLocalNumber: '93123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'MK', name: 'North Macedonia', dialCode: '+389', currencyCode: 'MKD', sampleLocalNumber: '72345678', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'NO', name: 'Norway', dialCode: '+47', currencyCode: 'NOK', sampleLocalNumber: '40612345', minDigits: 8, maxDigits: 8, searchAliases: ['oslo']),
    CountryDialInfo(isoCode: 'OM', name: 'Oman', dialCode: '+968', currencyCode: 'OMR', sampleLocalNumber: '92123456', minDigits: 8, maxDigits: 8, searchAliases: ['muscat']),
    CountryDialInfo(isoCode: 'PK', name: 'Pakistan', dialCode: '+92', currencyCode: 'PKR', sampleLocalNumber: '3012345678', minDigits: 10, maxDigits: 10, searchAliases: ['karachi', 'lahore', 'islamabad']),
    CountryDialInfo(isoCode: 'PS', name: 'Palestine', dialCode: '+970', currencyCode: 'ILS', sampleLocalNumber: '599123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'PA', name: 'Panama', dialCode: '+507', currencyCode: 'PAB', sampleLocalNumber: '61234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'PG', name: 'Papua New Guinea', dialCode: '+675', currencyCode: 'PGK', sampleLocalNumber: '70123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'PY', name: 'Paraguay', dialCode: '+595', currencyCode: 'PYG', sampleLocalNumber: '961456789', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'PE', name: 'Peru', dialCode: '+51', currencyCode: 'PEN', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'PH', name: 'Philippines', dialCode: '+63', currencyCode: 'PHP', sampleLocalNumber: '9051234567', minDigits: 10, maxDigits: 10, searchAliases: ['manila']),
    CountryDialInfo(isoCode: 'PL', name: 'Poland', dialCode: '+48', currencyCode: 'PLN', sampleLocalNumber: '512345678', minDigits: 9, maxDigits: 9, searchAliases: ['warsaw']),
    CountryDialInfo(isoCode: 'PT', name: 'Portugal', dialCode: '+351', currencyCode: 'EUR', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 9, searchAliases: ['lisbon']),
    CountryDialInfo(isoCode: 'RO', name: 'Romania', dialCode: '+40', currencyCode: 'RON', sampleLocalNumber: '712034567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'RU', name: 'Russia', dialCode: '+7', currencyCode: 'RUB', sampleLocalNumber: '9123456789', minDigits: 10, maxDigits: 10, searchAliases: ['moscow']),
    CountryDialInfo(isoCode: 'SN', name: 'Senegal', dialCode: '+221', currencyCode: 'XOF', sampleLocalNumber: '701234567', minDigits: 9, maxDigits: 9, searchAliases: ['dakar']),
    CountryDialInfo(isoCode: 'RS', name: 'Serbia', dialCode: '+381', currencyCode: 'RSD', sampleLocalNumber: '601234567', minDigits: 8, maxDigits: 9),
    CountryDialInfo(isoCode: 'SC', name: 'Seychelles', dialCode: '+248', currencyCode: 'SCR', sampleLocalNumber: '2510123', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'SL', name: 'Sierra Leone', dialCode: '+232', currencyCode: 'SLE', sampleLocalNumber: '25123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'SG', name: 'Singapore', dialCode: '+65', currencyCode: 'SGD', sampleLocalNumber: '81234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'SK', name: 'Slovakia', dialCode: '+421', currencyCode: 'EUR', sampleLocalNumber: '912123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'SI', name: 'Slovenia', dialCode: '+386', currencyCode: 'EUR', sampleLocalNumber: '31234567', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'SO', name: 'Somalia', dialCode: '+252', currencyCode: 'SOS', sampleLocalNumber: '615123456', minDigits: 8, maxDigits: 9, searchAliases: ['mogadishu']),
    CountryDialInfo(isoCode: 'KR', name: 'South Korea', dialCode: '+82', currencyCode: 'KRW', sampleLocalNumber: '1020000000', minDigits: 9, maxDigits: 10, searchAliases: ['seoul', 'korea']),
    CountryDialInfo(isoCode: 'ES', name: 'Spain', dialCode: '+34', currencyCode: 'EUR', sampleLocalNumber: '612345678', minDigits: 9, maxDigits: 9, searchAliases: ['madrid', 'barcelona']),
    CountryDialInfo(isoCode: 'LK', name: 'Sri Lanka', dialCode: '+94', currencyCode: 'LKR', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, searchAliases: ['colombo']),
    CountryDialInfo(isoCode: 'SD', name: 'Sudan', dialCode: '+249', currencyCode: 'SDG', sampleLocalNumber: '911231234', minDigits: 9, maxDigits: 9, searchAliases: ['khartoum']),
    CountryDialInfo(isoCode: 'SR', name: 'Suriname', dialCode: '+597', currencyCode: 'SRD', sampleLocalNumber: '7412345', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'SE', name: 'Sweden', dialCode: '+46', currencyCode: 'SEK', sampleLocalNumber: '701234567', minDigits: 9, maxDigits: 9, searchAliases: ['stockholm']),
    CountryDialInfo(isoCode: 'CH', name: 'Switzerland', dialCode: '+41', currencyCode: 'CHF', sampleLocalNumber: '781234567', minDigits: 9, maxDigits: 9, searchAliases: ['zurich', 'geneva']),
    CountryDialInfo(isoCode: 'SY', name: 'Syria', dialCode: '+963', currencyCode: 'SYP', sampleLocalNumber: '944567890', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'TW', name: 'Taiwan', dialCode: '+886', currencyCode: 'TWD', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'TJ', name: 'Tajikistan', dialCode: '+992', currencyCode: 'TJS', sampleLocalNumber: '917123456', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'TH', name: 'Thailand', dialCode: '+66', currencyCode: 'THB', sampleLocalNumber: '812345678', minDigits: 9, maxDigits: 9, searchAliases: ['bangkok']),
    CountryDialInfo(isoCode: 'TG', name: 'Togo', dialCode: '+228', currencyCode: 'XOF', sampleLocalNumber: '90112345', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'TT', name: 'Trinidad and Tobago', dialCode: '+1868', currencyCode: 'TTD', sampleLocalNumber: '2911234', minDigits: 7, maxDigits: 7),
    CountryDialInfo(isoCode: 'TN', name: 'Tunisia', dialCode: '+216', currencyCode: 'TND', sampleLocalNumber: '20123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'TR', name: 'Turkey', dialCode: '+90', currencyCode: 'TRY', sampleLocalNumber: '5012345678', minDigits: 10, maxDigits: 10, searchAliases: ['t�rkiye', 'istanbul', 'ankara']),
    CountryDialInfo(isoCode: 'TM', name: 'Turkmenistan', dialCode: '+993', currencyCode: 'TMT', sampleLocalNumber: '66123456', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'UA', name: 'Ukraine', dialCode: '+380', currencyCode: 'UAH', sampleLocalNumber: '501234567', minDigits: 9, maxDigits: 9, searchAliases: ['kyiv']),
    CountryDialInfo(isoCode: 'UY', name: 'Uruguay', dialCode: '+598', currencyCode: 'UYU', sampleLocalNumber: '94231234', minDigits: 8, maxDigits: 8),
    CountryDialInfo(isoCode: 'UZ', name: 'Uzbekistan', dialCode: '+998', currencyCode: 'UZS', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'VE', name: 'Venezuela', dialCode: '+58', currencyCode: 'VES', sampleLocalNumber: '4121234567', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'VN', name: 'Vietnam', dialCode: '+84', currencyCode: 'VND', sampleLocalNumber: '912345678', minDigits: 9, maxDigits: 10, searchAliases: ['hanoi', 'ho chi minh']),
    CountryDialInfo(isoCode: 'YE', name: 'Yemen', dialCode: '+967', currencyCode: 'YER', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, searchAliases: ['sanaa']),
    CountryDialInfo(isoCode: 'ZM', name: 'Zambia', dialCode: '+260', currencyCode: 'ZMW', sampleLocalNumber: '955123456', minDigits: 9, maxDigits: 9, searchAliases: ['lusaka']),
    CountryDialInfo(isoCode: 'ZW', name: 'Zimbabwe', dialCode: '+263', currencyCode: 'USD', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, searchAliases: ['harare']),
  ];

  static CountryDialInfo customDialCountry(String dialCode) {
    final normalized = dialCode.startsWith('+') ? dialCode : '+$dialCode';
    return CountryDialInfo(
      isoCode: 'WW',
      name: 'International ($normalized)',
      dialCode: normalized,
      currencyCode: 'USD',
      sampleLocalNumber: '701234567',
      minDigits: 6,
      maxDigits: 14,
    );
  }

  static CountryDialInfo fromMarket(TmgMarket market, {String? preferredCurrency}) {
    if (preferredCurrency != null && preferredCurrency.trim().isNotEmpty) {
      return byCurrency(preferredCurrency);
    }
    return market == TmgMarket.uganda ? byIso('UG') : byIso('US');
  }

  static CountryDialInfo byIso(String isoCode) {
    final clean = isoCode.trim().toUpperCase();
    return countries.firstWhere((c) => c.isoCode == clean, orElse: () => countries.first);
  }

  static CountryDialInfo byDialCode(String dialCode) {
    final clean = dialCode.trim();
    final exact = countries.where((c) => c.dialCode == clean);
    if (exact.isNotEmpty) return exact.first;
    if (RegExp(r'^\+[1-9][0-9]{0,3}$').hasMatch(clean)) {
      return customDialCountry(clean);
    }
    return countries.first;
  }

  static CountryDialInfo? matchLeadingDialCode(String input) {
    var normalized = input.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (normalized.startsWith('00')) {
      normalized = '+${normalized.substring(2)}';
    }
    if (!normalized.startsWith('+')) return null;
    CountryDialInfo? best;
    for (final c in countries) {
      if (normalized.startsWith(c.dialCode) && (best == null || c.dialCode.length > best.dialCode.length)) {
        best = c;
      }
    }
    return best;
  }

  static CountryDialInfo byCurrency(String currencyCode) {
    final clean = currencyCode.trim().toUpperCase();
    if (clean == 'USD') return byIso('US');
    return countries.firstWhere((c) => c.currencyCode == clean, orElse: () => countries.first);
  }

  static CountryDialInfo detectDefaultCountry(MarketConfig market) {
    final deviceIso = (ui.PlatformDispatcher.instance.locale.countryCode ?? '').toUpperCase();
    if (deviceIso.isNotEmpty) {
      final matched = countries.where((c) => c.isoCode == deviceIso);
      if (matched.isNotEmpty) {
        if (market.isUganda && deviceIso == 'UG') return matched.first;
        if (market.isGlobal && deviceIso != 'UG') return matched.first;
      }
    }
    final tz = DateTime.now().timeZoneName.toUpperCase();
    if (tz.contains('QATAR') || tz.contains('AST')) return byIso('QA');
    if (tz.contains('EAT') || tz.contains('KAMPALA')) return byIso('UG');
    if (tz.contains('DUBAI') || tz.contains('GST')) return byIso('AE');
    return market.isGlobal ? byIso('QA') : byIso('UG');
  }

  static String formatFullPhone(String dialCode, String rawLocal) {
    var trimmed = rawLocal.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('+')) return trimmed;
    if (trimmed.startsWith('0')) {
      trimmed = trimmed.substring(1);
    }
    return '$dialCode$trimmed';
  }

  static String? validatePhone(String fullOrLocalPhone, {String? dialCodeHint}) {
    final raw = fullOrLocalPhone.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (raw.isEmpty) return 'Phone number is required.';
    CountryDialInfo country = dialCodeHint != null ? byDialCode(dialCodeHint) : countries.first;
    String localDigits = raw;
    if (raw.startsWith('+')) {
      final matched = matchLeadingDialCode(raw);
      if (matched != null) {
        country = matched;
        localDigits = raw.substring(matched.dialCode.length);
      } else if (dialCodeHint != null && raw.startsWith(dialCodeHint) && RegExp(r'^\+[1-9][0-9]{0,3}$').hasMatch(dialCodeHint)) {
        country = customDialCountry(dialCodeHint);
        localDigits = raw.substring(dialCodeHint.length);
      } else {
        return 'Unsupported country dial code. Select a valid code from the picker.';
      }
    }
    if (localDigits.startsWith('0') && localDigits.length > 1) {
      localDigits = localDigits.substring(1);
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(localDigits)) {
      return 'Phone number must contain digits only.';
    }
    if (localDigits.length < country.minDigits || localDigits.length > country.maxDigits) {
      final reqLen = country.minDigits == country.maxDigits
          ? '${country.minDigits} digits'
          : '${country.minDigits}-${country.maxDigits} digits';
      return 'Invalid ${country.name} (${country.dialCode}) number: enter $reqLen (e.g. ${country.sampleLocalNumber}).';
    }
    if (RegExp(r'^(\d)\1+$').hasMatch(localDigits)) {
      return 'Invalid phone number: repeated digits like $localDigits are not allowed.';
    }
    if ('0123456789012345'.contains(localDigits) || '9876543210987654'.contains(localDigits)) {
      return 'Invalid phone number: sequential test digits are not allowed.';
    }
    if (country.allowedStarts.isNotEmpty && !country.allowedStarts.any((p) => localDigits.startsWith(p))) {
      return 'Invalid ${country.name} (${country.dialCode}) mobile prefix (e.g. ${country.sampleLocalNumber}).';
    }
    return null;
  }
}