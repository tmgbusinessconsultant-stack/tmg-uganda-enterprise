import 'package:material_ui/material_ui.dart';
import '../core/config/market_config.dart';
import '../core/utils/country_dial_service.dart';

class CountryPhoneField extends StatefulWidget {
  final TextEditingController controller;
  final MarketConfig marketConfig;
  final String labelText;
  final String? initialDialCode;
  final ValueChanged<CountryDialInfo>? onCountryChanged;

  const CountryPhoneField({
    super.key,
    required this.controller,
    required this.marketConfig,
    this.labelText = 'Phone / WhatsApp *',
    this.initialDialCode,
    this.onCountryChanged,
  });

  @override
  State<CountryPhoneField> createState() => _CountryPhoneFieldState();
}

class _CountryPhoneFieldState extends State<CountryPhoneField> {
  late CountryDialInfo _selectedCountry;
  final TextEditingController _localCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedCountry = widget.initialDialCode != null
        ? CountryDialService.byDialCode(widget.initialDialCode!)
        : CountryDialService.detectDefaultCountry(widget.marketConfig);
    _syncControllerFromExisting();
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
    widget.controller.text = CountryDialService.formatFullPhone(
      _selectedCountry.dialCode,
      _localCtrl.text,
    );
  }

  @override
  void dispose() {
    _localCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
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
            keyboardType: TextInputType.phone,
            onChanged: (_) => _emitCombined(),
            decoration: InputDecoration(
              labelText: widget.labelText,
              hintText: _selectedCountry.sampleLocalNumber,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
      ],
    );
  }
}

