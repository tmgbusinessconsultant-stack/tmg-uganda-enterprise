import pathlib
p = pathlib.Path("lib/core/config/market_config.dart")
t = p.read_text(encoding="utf-8")
# 1. Fix mojibake - UTF-8 read as Windows-1252
t = t.replace("â€”", "—").replace("â€¢", "•").replace("â€™", "'").replace("â€œ", '"').replace("â€", '"')
# 2. Price labels - remove hardcoded strings, make them getters
# Keep const constructor working: turn fields into getters below
t = t.replace("    starterPriceLabel: '20,000 UGX / month',\n", "")
t = t.replace("    businessPriceLabel: '50,000 UGX / month',\n", "")
t = t.replace("    starterPriceLabel: '\$9 / month',\n", "")
t = t.replace("    businessPriceLabel: '\$19 / month',\n", "")
# Remove field declarations if they exist
t = t.replace("  final String starterPriceLabel;\n", "")
t = t.replace("  final String businessPriceLabel;\n", "")
t = t.replace("    required this.starterPriceLabel,\n", "")
t = t.replace("    required this.businessPriceLabel,\n", "")
# Add auto getters after formatPrice
old = "  String formatPrice(double amount) => CurrencyService.format(amount, currencyCode);"
new = """  String formatPrice(double amount) => CurrencyService.format(amount, currencyCode);
  // Auto price labels - follow company/market currencyCode, not hardcoded UGX/USD
  String get starterPriceLabel => '${formatPrice(_starterPriceFor(currencyCode))} / month';
  String get businessPriceLabel => '${formatPrice(_businessPriceFor(currencyCode))} / month';
  String get enterprisePriceLabel => '${formatPrice(_enterprisePriceFor(currencyCode))} / month';
  static double _starterPriceFor(String code) => switch (code) {
    'USD' => 9, 'QAR' => 33, 'AED' => 33, 'SAR' => 34, 'GBP' => 7, 'EUR' => 8,
    'KES' => 1200, 'TZS' => 24000, 'RWF' => 13000, 'SSP' => 12000, _ => 20000, // UGX default
  };
  static double _businessPriceFor(String code) => switch (code) {
    'USD' => 19, 'QAR' => 69, 'AED' => 70, 'SAR' => 71, 'GBP' => 15, 'EUR' => 17,
    'KES' => 2500, 'TZS' => 50000, 'RWF' => 27000, 'SSP' => 25000, _ => 50000,
  };
  static double _enterprisePriceFor(String code) => switch (code) {
    'USD' => 49, 'QAR' => 179, 'AED' => 180, 'SAR' => 184, 'GBP' => 39, 'EUR' => 45,
    'KES' => 6500, 'TZS' => 130000, 'RWF' => 70000, 'SSP' => 65000, _ => 150000,
  };"""
if old in t:
    t = t.replace(old, new)
    print("Added auto price getters")
else:
    print("WARNING: formatPrice line not found - paste lines 40-50")
p.write_text(t, encoding="utf-8")
print("Done market_config")
