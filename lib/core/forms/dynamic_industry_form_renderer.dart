import 'package:flutter/material.dart';

import 'industry_form_metadata.dart';
import 'responsive_form_framework.dart';

class DynamicIndustryFormRenderer extends StatelessWidget {
  final IndustryFormSchema schema;
  final Map<String, TextEditingController> controllers;
  final Map<String, String> dropdownValues;
  final void Function(String key, String value) onDropdownChanged;
  const DynamicIndustryFormRenderer({
    super.key,
    required this.schema,
    required this.controllers,
    required this.dropdownValues,
    required this.onDropdownChanged,
  });

  /// Extracts clean key-value map for CatalogItemModel.industryAttributes
  static Map<String, dynamic> extractAttributeMap({
    required IndustryFormSchema schema,
    required Map<String, TextEditingController> controllers,
    required Map<String, String> dropdownValues,
  }) {
    final map = <String, dynamic>{};
    for (final field in schema.fields) {
      final val = field.fieldType == SectorFieldType.dropdown
          ? (dropdownValues[field.key] ?? '').trim()
          : (controllers[field.key]?.text ?? '').trim();
      if (val.isNotEmpty) {
        map[field.key] = field.fieldType == SectorFieldType.number
            ? (num.tryParse(val) ?? val)
            : val;
      }
    }
    return map;
  }

  /// Serializes filled sector attributes into a clean, human-readable metadata footer
  static String serializeAttributes({
    required IndustryFormSchema schema,
    required Map<String, TextEditingController> controllers,
    required Map<String, String> dropdownValues,
    String? baseNotes,
  }) {
    final parts = <String>[];
    for (final field in schema.fields) {
      final val = field.fieldType == SectorFieldType.dropdown
          ? (dropdownValues[field.key] ?? '').trim()
          : (controllers[field.key]?.text ?? '').trim();
      if (val.isNotEmpty) {
        final cleanLabel = field.label.replaceAll('*', '').trim();
        parts.add('$cleanLabel: $val');
      }
    }
    final cleanBase = (baseNotes ?? '').trim();
    if (parts.isEmpty) return cleanBase;
    final metaLine =
        '[${schema.sector.name.toUpperCase()}] ${parts.join(' • ')}';
    return cleanBase.isEmpty ? metaLine : '$cleanBase\n$metaLine';
  }

  static String? validateRequired({
    required IndustryFormSchema schema,
    required Map<String, TextEditingController> controllers,
    required Map<String, String> dropdownValues,
  }) {
    for (final field in schema.fields) {
      if (!field.isRequired) continue;
      final val = field.fieldType == SectorFieldType.dropdown
          ? (dropdownValues[field.key] ?? '').trim()
          : (controllers[field.key]?.text ?? '').trim();
      if (val.isEmpty) {
        return 'Please enter ${field.label.replaceAll('*', '').trim()}';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (schema.fields.isEmpty) return const SizedBox.shrink();
    return ResponsiveFormSection(
      title: schema.sectionTitle,
      subtitle: schema.sectionSubtitle,
      icon: Icons.domain_verification_outlined,
      child: ResponsiveFormGrid(
        maxColumns: 2,
        children: schema.fields.map((field) {
          if (field.fieldType == SectorFieldType.dropdown &&
              field.options.isNotEmpty) {
            final current = dropdownValues[field.key] ?? field.options.first;
            return DropdownButtonFormField<String>(
              isExpanded: true,
              value: field.options.contains(current)
                  ? current
                  : field.options.first,
              decoration: InputDecoration(
                labelText: field.label,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: field.options
                  .map(
                    (opt) => DropdownMenuItem(
                      value: opt,
                      child: Text(
                        opt,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) onDropdownChanged(field.key, v);
              },
            );
          }
          final ctrl = controllers.putIfAbsent(
            field.key,
            () => TextEditingController(),
          );
          return TextField(
            controller: ctrl,
            keyboardType: field.fieldType == SectorFieldType.number
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            decoration: InputDecoration(
              labelText: field.label,
              hintText: field.hint.isEmpty ? null : field.hint,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          );
        }).toList(),
      ),
    );
  }
}
