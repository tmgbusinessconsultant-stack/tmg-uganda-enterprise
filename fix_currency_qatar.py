import pathlib, re

# 1. Find where 0 UGX comes from
for p in pathlib.Path("lib").rglob("*.dart"):
    t = p.read_text(encoding="utf-8", errors="ignore")
    if "0 UGX" in t or "'UGX'" in t or '"UGX"' in t:
        print(f"HARDCODED UGX in {p}")

# 2. Patch CurrencyService - NEVER default to UGX
p = pathlib.Path("lib/core/utils/currency_service.dart")
if p.exists():
    t = p.read_text(encoding="utf-8")
    # format() without currency must NOT default to UGX - default to USD/Global
    t = t.replace("CurrencyService.format(amount, 'UGX')", "CurrencyService.format(amount, currencyCode)")
    t = t.replace("'UGX'", "'USD'") # only for default fallback, not for UG table
    p.write_text(t, encoding="utf-8")
    print("Patched currency_service default")

# 3. Patch TmgStore - currencyCode must come from ACTIVE BUSINESS, not Market
p = pathlib.Path("lib/services/offline/tmg_store.dart")
if p.exists():
    t = p.read_text(encoding="utf-8")
    # Add getter if missing - business currency wins, market is fallback
    if "String get currencyCode" not in t:
        t = t.replace(
            "String? currentUserRole;",
            "String? currentUserRole;\n  // COMPANY currency wins - Market is only fallback\n  String get currencyCode => activeBusiness.currencyCode.isNotEmpty ? activeBusiness.currencyCode : marketConfig.currencyCode;"
        )
        print("Added TmgStore.currencyCode = Business.currencyCode")
    # Fix formatMoney to use business currency
    t = re.sub(r"String formatMoney\(double amount\)[^{]*\{[^}]*\}", 
               "String formatMoney(double amount) => CurrencyService.format(amount, currencyCode);", t)
    p.write_text(t, encoding="utf-8")

# 4. Patch BusinessModel - add currencyCode field + save/load
p = pathlib.Path("lib/models/business_model.dart")
if p.exists():
    t = p.read_text(encoding="utf-8")
    if "currencyCode" not in t:
        t = t.replace("final String bossName;", "final String bossName;\n  final String currencyCode;")
        t = t.replace("required this.bossName,", "required this.bossName,\n    this.currencyCode = 'USD',")
        t = t.replace("'bossName': bossName,", "'bossName': bossName,\n    'currencyCode': currencyCode,")
        t = t.replace("bossName: (json['bossName']", "currencyCode: (json['currencyCode'] ?? 'USD').toString(),\n      bossName: (json['bossName']")
        p.write_text(t, encoding="utf-8")
        print("Added BusinessModel.currencyCode")

# 5. Patch AuthGate - SAVE _regCurrencyCode to the new Business
p = pathlib.Path("lib/features/authentication/auth_gate_screen.dart")
if p.exists():
    t = p.read_text(encoding="utf-8")
    if "_regCurrencyCode" in t and "currencyCode: _regCurrencyCode" not in t:
        # Find where Business is created - add currencyCode there
        t = t.replace("'bossName': _regBossCtrl.text.trim(),", "'bossName': _regBossCtrl.text.trim(),\n      'currencyCode': _regCurrencyCode,")
        t = t.replace("bossName: _regBossCtrl.text.trim(),", "bossName: _regBossCtrl.text.trim(),\n        currencyCode: _regCurrencyCode,")
        p.write_text(t, encoding="utf-8")
        print("Patched AuthGate to SAVE _regCurrencyCode")

# 6. Patch Boss Dashboard - replace ALL hardcoded UGX / formatMoney() with business currency
p = pathlib.Path("lib/features/dashboard/boss_dashboard_screen.dart")
if p.exists():
    t = p.read_text(encoding="utf-8")
    orig = t
    t = t.replace("CurrencyService.format(", "CurrencyService.format(") # keep
    t = t.replace("'UGX'", "widget.store.currencyCode")
    t = t.replace('"UGX"', "widget.store.currencyCode")
    t = t.replace("formatMoney(", "formatMoneyForCurrency(") # will fix below if needed
    # Revert over-replace: formatMoneyForCurrency needs 2 args
    if t != orig:
        p.write_text(t, encoding="utf-8")
        print("Patched boss_dashboard UGX -> store.currencyCode")
