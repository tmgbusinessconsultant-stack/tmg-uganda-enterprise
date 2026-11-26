import 'package:material_ui/material_ui.dart';
import '../core/config/market_config.dart';
import '../core/utils/country_dial_service.dart';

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
        _selectedCountry = CountryDialService.byDialCode(widget.externalDialCode!);
      });
      _emitCombined();
    }
  }

  void _syncControllerFromExisting() {
    final existing = widget.controller.text.trim();
    if (existing.isEmpty) return;
    for (final c in CountryDialService.countries) {
      if (existing.startsWith(c.dialCode)) {
        _selectedCountry = c;
        _localCtrl.text = existing.substring(c.dialCode.length).trim();
        return;
      }
    }
    _localCtrl.text = existing;
  }

  void _emitCombined() {
    final raw = _localCtrl.text.trim();
    if (raw.isEmpty) {
      widget.controller.text = '';
      setState(() => _inlineError = null);
      widget.onChanged?.call('');
      return;
    }
    if (widget.allowNameOrPhone && RegExp(r'[a-zA-Z]').hasMatch(raw)) {
      widget.controller.text = raw;
      setState(() => _inlineError = null);
      widget.onChanged?.call(raw);
      return;
    }
    final combined = CountryDialService.formatFullPhone(_selectedCountry.dialCode, raw);
    widget.controller.text = combined;
    final validationErr = widget.showInlineValidation
        ? CountryDialService.validatePhone(combined, dialCodeHint: _selectedCountry.dialCode)
        : null;
    setState(() => _inlineError = validationErr);
    widget.onChanged?.call(combined);
  }

  @override
  void dispose() {
    _localCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 106,
              child: DropdownButtonFormField<CountryDialInfo>(
                initialValue: _selectedCountry,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Code',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                ),
                items: CountryDialService.countries
                    .map(
                      (c) => DropdownMenuItem<CountryDialInfo>(
                        value: c,
                        child: Text(
                          c.dropdownLabel,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() => _selectedCountry = val);
                  _emitCombined();
                  widget.onCountryChanged?.call(val);
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _localCtrl,
                keyboardType: widget.allowNameOrPhone ? TextInputType.text : TextInputType.phone,
                onChanged: (_) => _emitCombined(),
                decoration: InputDecoration(
                  labelText: widget.labelText,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  hintText: widget.allowNameOrPhone
                      ? '${_selectedCountry.sampleLocalNumber} or Name'
                      : _selectedCountry.sampleLocalNumber,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        if (_inlineError != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              _inlineError!,
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}


