import 'package:flutter/foundation.dart';

class BiFilterContext extends ChangeNotifier {
  String _timeframe = 'WEEK';
  String? _selectedBranch;
  String? _selectedCategory;
  String? _selectedProduct;
  String? _selectedStaff;
  String? _selectedPaymentMethod;
  bool _comparePreviousPeriod = true;

  String get timeframe => _timeframe;
  String? get selectedBranch => _selectedBranch;
  String? get selectedCategory => _selectedCategory;
  String? get selectedProduct => _selectedProduct;
  String? get selectedStaff => _selectedStaff;
  String? get selectedPaymentMethod => _selectedPaymentMethod;
  bool get comparePreviousPeriod => _comparePreviousPeriod;

  bool get hasActiveSlicers =>
      _selectedBranch != null ||
      _selectedCategory != null ||
      _selectedProduct != null ||
      _selectedStaff != null ||
      _selectedPaymentMethod != null;

  void setTimeframe(String tf) {
    if (_timeframe == tf) return;
    _timeframe = tf;
    notifyListeners();
  }

  void toggleBranch(String branch) {
    _selectedBranch = _selectedBranch == branch ? null : branch;
    notifyListeners();
  }

  void toggleCategory(String category) {
    _selectedCategory = _selectedCategory == category ? null : category;
    notifyListeners();
  }

  void toggleProduct(String product) {
    _selectedProduct = _selectedProduct == product ? null : product;
    notifyListeners();
  }

  void toggleStaff(String staff) {
    _selectedStaff = _selectedStaff == staff ? null : staff;
    notifyListeners();
  }

  void togglePaymentMethod(String method) {
    _selectedPaymentMethod = _selectedPaymentMethod == method ? null : method;
    notifyListeners();
  }

  void setComparePreviousPeriod(bool val) {
    if (_comparePreviousPeriod == val) return;
    _comparePreviousPeriod = val;
    notifyListeners();
  }

  void clearAllSlicers() {
    _selectedBranch = null;
    _selectedCategory = null;
    _selectedProduct = null;
    _selectedStaff = null;
    _selectedPaymentMethod = null;
    notifyListeners();
  }

  List applyTo(List records) {
    return records.where((r) {
      if (_selectedBranch != null && (r.branch ?? '') != _selectedBranch) {
        return false;
      }
      if (_selectedCategory != null &&
          (r.category ?? '') != _selectedCategory) {
        return false;
      }
      if (_selectedProduct != null && (r.product ?? '') != _selectedProduct) {
        return false;
      }
      if (_selectedStaff != null && (r.employee ?? '') != _selectedStaff) {
        return false;
      }
      if (_selectedPaymentMethod != null &&
          (r.paymentMethod ?? '') != _selectedPaymentMethod) {
        return false;
      }
      return true;
    }).toList();
  }
}
