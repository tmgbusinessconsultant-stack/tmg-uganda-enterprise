import 'package:flutter/material.dart';

import '../core/utils/currency_service.dart';

class CurrencyPickerDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String labelText;

  const CurrencyPickerDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.labelText = 'Select Your Currency *',
  });

  @override
  Widget build(BuildContext context) {
    final normalized =
        CurrencyService.allCurrencies.any((c) => c.code == value.toUpperCase())
        ? value.toUpperCase()
        : 'USD';

    return DropdownButtonFormField<String>(
      initialValue: normalized,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: labelText,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      items: CurrencyService.allCurrencies
          .map(
            (c) => DropdownMenuItem<String>(
              value: c.code,
              child: Text(
                c.dropdownLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
