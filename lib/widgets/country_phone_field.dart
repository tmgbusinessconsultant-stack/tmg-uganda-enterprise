import 'package:flutter/material.dart';

import '../core/config/market_config.dart';
import '../core/utils/country_dial_service.dart';

import '../core/theme/app_theme.dart';

Future<CountryDialInfo?> showEnterpriseCountryPicker({
  required BuildContext context,
  required CountryDialInfo selectedCountry,
  CountryDialInfo? recommendedCountry,
}) {
  return showDialog<CountryDialInfo>(
    context: context,
    builder: (ctx) => _EnterpriseCountryPickerDialog(
      selectedCountry: selectedCountry,
      recommendedCountry: recommendedCountry,
    ),
  );
}

class _EnterpriseCountryPickerDialog extends StatefulWidget {
  final CountryDialInfo selectedCountry;
  final CountryDialInfo? recommendedCountry;

  const _EnterpriseCountryPickerDialog({
    required this.selectedCountry,
    this.recommendedCountry,
  });

  @override
  State<_EnterpriseCountryPickerDialog> createState() =>
      _EnterpriseCountryPickerDialogState();
}

class _EnterpriseCountryPickerDialogState
    extends State<_EnterpriseCountryPickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<CountryDialInfo> get _filteredCountries {
    final matches = CountryDialService.countries
        .where((c) => c.matchesQuery(_query))
        .toList();
    if (_query.trim().isEmpty) {
      matches.sort((a, b) {
        if (a.isoCode == widget.selectedCountry.isoCode) return -1;
        if (b.isoCode == widget.selectedCountry.isoCode) return 1;
        if (widget.recommendedCountry != null) {
          if (a.isoCode == widget.recommendedCountry!.isoCode) return -1;
          if (b.isoCode == widget.recommendedCountry!.isoCode) return 1;
        }
        return 0;
      });
    }
    return matches;
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredCountries;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 540),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.public_rounded,
                    size: 20,
                    color: Color(0xFF0F172A),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Select Country / Region',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (val) => setState(() => _query = val),
                decoration: InputDecoration(
                  hintText: 'Search country, ISO code, or +974...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(
              child: results.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No matching country or dial code found.',
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: results.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 16, endIndent: 16),
                      itemBuilder: (ctx, index) {
                        final item = results[index];
                        final isSelected =
                            item.isoCode == widget.selectedCountry.isoCode;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor: const Color(0xFFEFF6FF),
                          leading: Text(
                            item.flagEmoji,
                            style: const TextStyle(fontSize: 24),
                          ),
                          title: Text(
                            item.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          subtitle: Text(
                            '${item.isoCode} � Currency: ${item.currencyCode}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF1D4ED8)
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.dialCode,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? TmgColors.onBrand
                                        : const Color(0xFF334155),
                                  ),
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.check_circle,
                                  size: 20,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ],
                            ],
                          ),
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class CountryPhoneField extends StatefulWidget {
  final TextEditingController controller;
  final MarketConfig marketConfig;
  final String labelText;
  final String? initialDialCode;
  final String? externalDialCode;
  final bool allowNameOrPhone;
  final bool showInlineValidation;
  final ValueChanged<CountryDialInfo>? onCountryChanged;
  final ValueChanged<String>? onChanged;

  const CountryPhoneField({
    super.key,
    required this.controller,
    required this.marketConfig,
    this.labelText = 'Phone / WhatsApp *',
    this.initialDialCode,
    this.externalDialCode,
    this.allowNameOrPhone = false,
    this.showInlineValidation = true,
    this.onCountryChanged,
    this.onChanged,
  });

  @override
  State<CountryPhoneField> createState() => _CountryPhoneFieldState();
}

class _CountryPhoneFieldState extends State<CountryPhoneField> {
  late CountryDialInfo _selectedCountry;
  final TextEditingController _localCtrl = TextEditingController();
  String? _inlineError;
  bool _isValidNumber = false;

  @override
  void initState() {
    super.initState();
    final seedCode = widget.externalDialCode ?? widget.initialDialCode;
    _selectedCountry = seedCode != null
        ? CountryDialService.byDialCode(seedCode)
        : CountryDialService.detectDefaultCountry(widget.marketConfig);
    _syncControllerFromExisting();
  }

  @override
  void didUpdateWidget(covariant CountryPhoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.externalDialCode != null &&
        widget.externalDialCode != oldWidget.externalDialCode &&
        widget.externalDialCode != _selectedCountry.dialCode) {
      setState(() {
        _selectedCountry = CountryDialService.byDialCode(
          widget.externalDialCode!,
        );
      });
      _emitCombined();
    }
  }

  void _syncControllerFromExisting() {
    final existing = widget.controller.text.trim();
    if (existing.isEmpty) return;
    final matched = CountryDialService.matchLeadingDialCode(existing);
    if (matched != null) {
      _selectedCountry = matched;
      var cleaned = existing.replaceAll(RegExp(r'[\s\-\(\)]'), '');
      if (cleaned.startsWith('00')) cleaned = '+${cleaned.substring(2)}';
      _localCtrl.text = cleaned.substring(matched.dialCode.length).trim();
      return;
    }
    _localCtrl.text = existing;
  }

  void _emitCombined() {
    var raw = _localCtrl.text.trim();
    if (raw.isEmpty) {
      widget.controller.text = '';
      setState(() {
        _inlineError = null;
        _isValidNumber = false;
      });
      widget.onChanged?.call('');
      return;
    }

    if (widget.allowNameOrPhone && RegExp(r'[a-zA-Z]').hasMatch(raw)) {
      widget.controller.text = raw;
      setState(() {
        _inlineError = null;
        _isValidNumber = false;
      });
      widget.onChanged?.call(raw);
      return;
    }

    if (raw.startsWith('+') || raw.startsWith('00')) {
      final detected = CountryDialService.matchLeadingDialCode(raw);
      if (detected != null) {
        var stripped = raw.replaceAll(RegExp(r'[\s\-\(\)]'), '');
        if (stripped.startsWith('00')) stripped = '+${stripped.substring(2)}';
        stripped = stripped.substring(detected.dialCode.length);
        if (detected.isoCode != _selectedCountry.isoCode) {
          _selectedCountry = detected;
          widget.onCountryChanged?.call(detected);
        }
        _localCtrl.value = TextEditingValue(
          text: stripped,
          selection: TextSelection.collapsed(offset: stripped.length),
        );
        raw = stripped;
      }
    }

    final combined = CountryDialService.formatFullPhone(
      _selectedCountry.dialCode,
      raw,
    );
    widget.controller.text = combined;
    final validationErr = CountryDialService.validatePhone(
      combined,
      dialCodeHint: _selectedCountry.dialCode,
    );
    setState(() {
      _inlineError = widget.showInlineValidation ? validationErr : null;
      _isValidNumber = validationErr == null;
    });
    widget.onChanged?.call(combined);
  }

  Future<void> _openCountryModal() async {
    final picked = await showEnterpriseCountryPicker(
      context: context,
      selectedCountry: _selectedCountry,
      recommendedCountry: CountryDialService.detectDefaultCountry(
        widget.marketConfig,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedCountry = picked);
    _emitCombined();
    widget.onCountryChanged?.call(picked);
  }

  @override
  void dispose() {
    _localCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cleanDigits = _localCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final digitProgress = '${cleanDigits.length}/${_selectedCountry.maxDigits}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              height: 46,
              child: OutlinedButton(
                onPressed: _openCountryModal,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  side: const BorderSide(color: Color(0xFF94A3B8)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  backgroundColor: const Color(0xFFF8FAFC),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _selectedCountry.flagEmoji,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _selectedCountry.dialCode,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: Color(0xFF475569),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _localCtrl,
                keyboardType: widget.allowNameOrPhone
                    ? TextInputType.text
                    : TextInputType.phone,
                onChanged: (_) => _emitCombined(),
                decoration: InputDecoration(
                  labelText: widget.labelText,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  hintText: widget.allowNameOrPhone
                      ? '${_selectedCountry.sampleLocalNumber} or Name'
                      : _selectedCountry.sampleLocalNumber,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 13,
                  ),
                  suffixIcon: _localCtrl.text.trim().isEmpty
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isValidNumber)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF16A34A),
                                  size: 18,
                                )
                              else
                                Text(
                                  digitProgress,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                        ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_inlineError != null) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 13,
                  color: Color(0xFFB91C1C),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _inlineError!,
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
