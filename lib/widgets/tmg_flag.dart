import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';

/// Real flag image (Windows cannot render flag emoji).
class TmgFlag extends StatelessWidget {
  final String isoCode;
  final double width;
  const TmgFlag({super.key, required this.isoCode, this.width = 24});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: CountryFlag.fromCountryCode(
        isoCode.toUpperCase(),
        theme: ImageTheme(height: width * 0.72, width: width),
      ),
    );
  }
}
