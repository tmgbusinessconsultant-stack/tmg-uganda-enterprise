import 'package:flutter/material.dart';

import '../constants/business_types.dart';
import 'industry_form_metadata.dart';

class IndustryValidationResult {
  final bool isValid;
  final List<String> errors;
  final List<String> complianceWarnings;
  const IndustryValidationResult({
    required this.isValid,
    this.errors = const [],
    this.complianceWarnings = const [],
  });
  String? get firstError => errors.isEmpty ? null : errors.first;
}

class IndustryValidationEngine {
  static IndustryValidationResult validateCatalogEntry({
    required BusinessType sector,
    required String itemName,
    required double sellingPrice,
    required double costPrice,
    required bool trackStock,
    required int openingQty,
    String? batchNumber,
    int? expiryDays,
    required Map<String, TextEditingController> controllers,
    required Map<String, String> dropdownValues,
  }) {
    final errors = <String>[];
    final warnings = <String>[];
    final cfg =
        BusinessTypeConfig.configs[sector] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final schema = IndustryFormMetadataRegistry.schemaFor(sector);
    if (itemName.trim().isEmpty) {
      errors.add('${cfg.itemLabel} name is required.');
    }
    if (sellingPrice <= 0) {
      errors.add('Selling price must be greater than zero.');
    }
    if (costPrice > 0 && sellingPrice > 0 && costPrice > sellingPrice) {
      warnings.add('Cost price exceeds selling price (negative gross margin).');
    }
    if (trackStock && openingQty < 0) {
      errors.add('Opening stock quantity cannot be negative.');
    }
    for (final field in schema.fields) {
      final rawVal = field.fieldType == SectorFieldType.dropdown
          ? (dropdownValues[field.key] ?? '').trim()
          : (controllers[field.key]?.text ?? '').trim();
      if (field.isRequired && rawVal.isEmpty) {
        errors.add(
          '${field.label.replaceAll('*', '').trim()} is required for ${cfg.title}.',
        );
      }
      if (field.fieldType == SectorFieldType.number && rawVal.isNotEmpty) {
        if (double.tryParse(rawVal) == null) {
          errors.add(
            '${field.label.replaceAll('*', '').trim()} must be a valid number.',
          );
        }
      }
    }
    switch (sector) {
      case BusinessType.pharmacy:
        if ((batchNumber ?? '').trim().isEmpty) {
          warnings.add(
            'Pharmacy compliance: recording a Batch/Lot Number is strongly recommended for recall traceability.',
          );
        }
        if (expiryDays == null || expiryDays <= 0) {
          warnings.add(
            'FEFO Alert: specify Days Until Expiry to activate automated 30/7/1-day medicine expiry protection.',
          );
        }
        break;
      case BusinessType.agriculture:
        if (expiryDays == null) {
          warnings.add(
            'Post-harvest advisory: adding shelf-life / expiry days helps prevent spoilage losses.',
          );
        }
        break;
      case BusinessType.fuel:
        if (!trackStock) {
          warnings.add(
            'Fuel station advisory: keep Physical Stock enabled to reconcile pump liters.',
          );
        }
        break;
      default:
        break;
    }
    return IndustryValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
      complianceWarnings: warnings,
    );
  }
}
