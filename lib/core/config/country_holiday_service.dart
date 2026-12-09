import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

class CountryHolidayEntry {
  const CountryHolidayEntry({
    required this.countryCode,
    required this.title,
    required this.subtitle,
    required this.date,
  });

  final String countryCode;
  final String title;
  final String subtitle;
  final DateTime date;

  Map<String, dynamic> toJson() => {
    'countryCode': countryCode,
    'title': title,
    'subtitle': subtitle,
    'date': date.toIso8601String(),
  };

  factory CountryHolidayEntry.fromJson(Map<String, dynamic> map) {
    return CountryHolidayEntry(
      countryCode: (map['countryCode'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      subtitle: (map['subtitle'] ?? 'Public Holiday').toString(),
      date: DateTime.tryParse((map['date'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

class CountryHolidayService {
  static const String _boxName = 'tmg_country_holidays_v1';
  static final Map<String, List<CountryHolidayEntry>> _memoryCache =
      <String, List<CountryHolidayEntry>>{};
  static final Set<String> _inFlight = <String>{};

  static const Map<String, String> _currencyToIsoCountry = <String, String>{
    'QAR': 'QA',
    'AED': 'AE',
    'SAR': 'SA',
    'KWD': 'KW',
    'BHD': 'BH',
    'OMR': 'OM',
    'UGX': 'UG',
    'KES': 'KE',
    'TZS': 'TZ',
    'RWF': 'RW',
    'INR': 'IN',
    'GBP': 'GB',
    'EUR': 'DE',
    'USD': 'US',
    'ZAR': 'ZA',
    'NGN': 'NG',
    'GHS': 'GH',
  };

  /// Data-driven regional holiday definitions (month, day, title, subtitle)
  /// used when offline or for countries not yet covered by Nager.Date REST API.
  static const Map<String, List<(int, int, String, String)>> _regionalSeeds =
      <String, List<(int, int, String, String)>>{
        'QA': [
          (1, 1, "New Year's Day", 'Public & Banking Holiday'),
          (
            2,
            10,
            'Qatar National Sport Day',
            'State of Qatar Official Holiday',
          ),
          (12, 18, 'Qatar National Day', 'State of Qatar Official Holiday'),
        ],
        'AE': [
          (1, 1, "New Year's Day", 'UAE Public Holiday'),
          (12, 2, 'UAE National Day (Eid Al Etihad)', 'UAE Official Holiday'),
        ],
        'SA': [
          (2, 22, 'Saudi Founding Day', 'Kingdom of Saudi Arabia Holiday'),
          (9, 23, 'Saudi National Day', 'Kingdom of Saudi Arabia Holiday'),
        ],
        'UG': [
          (1, 1, "New Year's Day", 'Public Holiday'),
          (1, 26, 'NRM Liberation Day', 'Republic of Uganda Holiday'),
          (6, 3, "Uganda Martyrs' Day", 'Republic of Uganda Holiday'),
          (6, 9, 'National Heroes Day', 'Republic of Uganda Holiday'),
          (10, 9, 'Uganda Independence Day', 'Republic of Uganda Holiday'),
          (12, 25, 'Christmas Day', 'Public Holiday'),
        ],
        'KE': [
          (1, 1, "New Year's Day", 'Public Holiday'),
          (6, 1, 'Madaraka Day', 'Republic of Kenya Holiday'),
          (10, 20, 'Mashujaa Day', 'Republic of Kenya Holiday'),
          (12, 12, 'Jamhuri Day', 'Republic of Kenya Holiday'),
          (12, 25, 'Christmas Day', 'Public Holiday'),
        ],
        'TZ': [
          (1, 12, 'Zanzibar Revolution Day', 'Tanzania Public Holiday'),
          (4, 26, 'Union Day', 'Tanzania Public Holiday'),
          (12, 9, 'Tanzania Independence Day', 'Tanzania Public Holiday'),
          (12, 25, 'Christmas Day', 'Public Holiday'),
        ],
        'RW': [
          (2, 1, 'National Heroes Day', 'Republic of Rwanda Holiday'),
          (7, 1, 'Independence Day', 'Republic of Rwanda Holiday'),
          (7, 4, 'Liberation Day', 'Republic of Rwanda Holiday'),
          (12, 25, 'Christmas Day', 'Public Holiday'),
        ],
        'IN': [
          (1, 26, 'Republic Day', 'India National Holiday'),
          (8, 15, 'Independence Day', 'India National Holiday'),
          (10, 2, 'Gandhi Jayanti', 'India National Holiday'),
        ],
      };

  static String resolveCountryCode(String currencyCode) {
    final upper = currencyCode.trim().toUpperCase();
    return _currencyToIsoCountry[upper] ?? 'US';
  }

  static List<CountryHolidayEntry> getHolidaysForCurrencyYear({
    required String currencyCode,
    required int year,
  }) {
    final iso = resolveCountryCode(currencyCode);
    final cacheKey = '${iso}_$year';
    final existing = _memoryCache[cacheKey];
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }

    // Trigger asynchronous Hive load + live Nager.Date sync in background
    _loadOrFetchAsync(iso, year);

    final seeds =
        _regionalSeeds[iso] ??
        const [
          (1, 1, "New Year's Day", 'Public Holiday'),
          (12, 25, 'Christmas Day', 'Public Holiday'),
        ];
    return seeds
        .map(
          (s) => CountryHolidayEntry(
            countryCode: iso,
            title: s.$3,
            subtitle: s.$4,
            date: DateTime(year, s.$1, s.$2),
          ),
        )
        .toList();
  }

  static Future<void> _loadOrFetchAsync(String iso, int year) async {
    final cacheKey = '${iso}_$year';
    if (_inFlight.contains(cacheKey)) {
      return;
    }
    _inFlight.add(cacheKey);
    try {
      if (!Hive.isBoxOpen(_boxName)) {
        await Hive.initFlutter();
      }
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final cachedRaw = box.get(cacheKey);
      if (cachedRaw is String && cachedRaw.isNotEmpty) {
        final decoded = jsonDecode(cachedRaw) as List<dynamic>;
        _memoryCache[cacheKey] = decoded
            .whereType<Map>()
            .map(
              (m) => CountryHolidayEntry.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList();
        return;
      }

      // Fetch live official holidays from public Nager.Date API when supported
      final uri = Uri.https(
        'date.nager.at',
        '/api/v3/PublicHolidays/$year/$iso',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200 && resp.body.trim().startsWith('[')) {
        final list = jsonDecode(resp.body) as List<dynamic>;
        final parsed = <CountryHolidayEntry>[];
        for (final item in list.whereType<Map>()) {
          final dt = DateTime.tryParse((item['date'] ?? '').toString());
          final name = (item['name'] ?? item['localName'] ?? '').toString();
          if (dt != null && name.isNotEmpty) {
            parsed.add(
              CountryHolidayEntry(
                countryCode: iso,
                title: name,
                subtitle: 'Official Public Holiday ($iso)',
                date: dt,
              ),
            );
          }
        }
        if (parsed.isNotEmpty) {
          final seen = <String>{};
          final deduped = <CountryHolidayEntry>[];
          for (final h in parsed) {
            final k =
                '${h.date.year}-${h.date.month}-${h.date.day}_${h.title.toLowerCase()}';
            if (seen.add(k)) {
              deduped.add(h);
            }
          }
          _memoryCache[cacheKey] = deduped;
          await box.put(
            cacheKey,
            jsonEncode(deduped.map((e) => e.toJson()).toList()),
          );
        }
      }
    } catch (_) {
      // Offline or country not indexed on Nager.Date; regional seed table remains active
    } finally {
      _inFlight.remove(cacheKey);
    }
  }
}
