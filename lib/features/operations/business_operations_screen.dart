import '../../services/auth/supplier_auth_service.dart';
import 'supplier_orders_view.dart';
import '../../widgets/country_phone_field.dart';

import 'package:flutter/material.dart';

import '../../services/exports/voucher_print_service.dart';

import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/supplier_model.dart';
import '../../services/offline/tmg_store.dart';

class BusinessOperationsScreen extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final int initialTab;
  final String? initialItemName;

  const BusinessOperationsScreen({
    super.key,
    required this.store,
    required this.branchId,
    this.initialTab = 0,
    this.initialItemName,
  });

  @override
  State<BusinessOperationsScreen> createState() =>
      _BusinessOperationsScreenState();
}

class _BusinessOperationsScreenState extends State<BusinessOperationsScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_US');
    final biz = widget.store.activeBusiness;
    final suppliers = widget.store.suppliers;
    final orders = widget.store.supplierOrders;
    final expenses = widget.store.expenses;
    final attendance = widget.store.attendanceRecords;
    final payslips = widget.store.payslips;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Operations: Suppliers, Expenses & Payroll',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in [
                    (
                      0,
                      Icons.local_shipping,
                      'Suppliers (${suppliers.length})',
                    ),
                    (1, Icons.shopping_bag, 'Orders (${orders.length})'),
                    (2, Icons.receipt, 'Expenses (${expenses.length})'),
                    (3, Icons.badge, 'Payroll (${payslips.length})'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: _tab == item.$1,
                        avatar: Icon(
                          item.$2,
                          size: 15,
                          color: _tab == item.$1
                              ? Colors.white
                              : TmgColors.primaryNavy,
                        ),
                        label: Text(
                          item.$3,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: _tab == item.$1
                                ? Colors.white
                                : TmgColors.primaryNavy,
                          ),
                        ),
                        selectedColor: TmgColors.primaryNavy,
                        onSelected: (_) => setState(() => _tab = item.$1),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                // =============================================================
                // TAB 0: SUPPLIERS & SUPPLIER DEBT TRACKING
                // =============================================================
                if (_tab == 0) ...[
                  Card(
                    color: Colors.indigo.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TOTAL SUPPLIER DEBT OWED',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.store.formatMoney(
                                    widget.store.totalSupplierDebtUGX,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: TmgColors.statusRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => _showAddSupplierDialog(context),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Supplier'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (suppliers.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No suppliers recorded yet. Tap "+ Add Supplier" to track wholesale purchases and supplier balances.',
                        ),
                      ),
                    )
                  else
                    ...suppliers.map(
                      (sup) => Card(
                        child: ListTile(
                          title: Text(
                            '${sup.name} \u2022 ${sup.category}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            'Phone: ${sup.phone.isEmpty ? "N/A" : sup.phone}\n'
                            'Billed: ${widget.store.formatMoney(sup.totalPurchasedUGX)} \u2022 Paid: ${widget.store.formatMoney(sup.totalPaidUGX)}\n'
                            'Balance Owed: ${widget.store.formatMoney(sup.balanceOwedUGX)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: sup.balanceOwedUGX > 0
                                  ? Colors.deepOrange.shade800
                                  : TmgColors.statusGreen,
                              fontWeight: sup.balanceOwedUGX > 0
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          isThreeLine: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Set / Reset 6-Digit Supplier PIN',
                                icon: const Icon(
                                  Icons.vpn_key,
                                  color: TmgColors.primaryNavy,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  final pinCtrl = TextEditingController();
                                  final newPin = await showDialog<String>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      insetPadding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 18,
                                      ),
                                      title: Text(
                                        'Reset PIN \u2022 ${sup.supplierCode}',
                                      ),
                                      content: TextField(
                                        controller: pinCtrl,
                                        keyboardType: TextInputType.number,
                                        maxLength: 6,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'New Temporary 6-Digit PIN *',
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: const Text('Cancel'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () => Navigator.pop(
                                            ctx,
                                            pinCtrl.text.trim(),
                                          ),
                                          child: const Text('Save PIN'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (newPin != null && newPin.isNotEmpty) {
                                    final err = widget.store.resetSupplierPin(
                                      supplierId: sup.id,
                                      temporarySixDigitPin: newPin,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          backgroundColor: err != null
                                              ? TmgColors.statusRed
                                              : TmgColors.executiveGreen,
                                          content: Text(
                                            err ??
                                                'PIN reset for ${sup.supplierCode}. Supplier must change PIN on next login.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: sup.status == 'Active'
                                    ? 'Suspend Supplier Login'
                                    : 'Activate Supplier Login',
                                icon: Icon(
                                  sup.status == 'Active'
                                      ? Icons.block
                                      : Icons.check_circle,
                                  color: sup.status == 'Active'
                                      ? Colors.deepOrange
                                      : TmgColors.executiveGreen,
                                  size: 20,
                                ),
                                onPressed: () {
                                  final nextStatus = sup.status == 'Active'
                                      ? 'Suspended'
                                      : 'Active';
                                  widget.store.setSupplierAccountStatus(
                                    supplierId: sup.id,
                                    status: nextStatus,
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '${sup.supplierCode} (${sup.name}) is now $nextStatus.',
                                      ),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                tooltip:
                                    'Share Supplier Voucher PDF (WhatsApp)',
                                icon: const Icon(
                                  Icons.picture_as_pdf,
                                  color: TmgColors.statusGreen,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    VoucherPrintService.showVoucherPreviewSheet(
                                      context: context,
                                      business: biz,
                                      voucherTitle:
                                          'Supplier Payment Statement',
                                      referenceCode:
                                          'SUP-${sup.id.substring(0, sup.id.length > 6 ? 6 : sup.id.length).toUpperCase()}',
                                      partyLabel: 'Supplier',
                                      partyName:
                                          '${sup.name} (${sup.category})',
                                      partyPhone: sup.phone,
                                      lineItems: {
                                        'Total Stock Billed': widget.store
                                            .formatMoney(sup.totalPurchasedUGX),
                                        'Total Amount Paid': widget.store
                                            .formatMoney(sup.totalPaidUGX),
                                      },
                                      totalLabel: 'BALANCE OWED:',
                                      totalAmountUGX: sup.balanceOwedUGX,
                                      footerNote:
                                          'Official Supplier Ledger Voucher \u2022 ${biz.bossName}',
                                    ),
                              ),
                              IconButton(
                                tooltip: 'Record Purchase or Payment',
                                icon: const Icon(
                                  Icons.payments,
                                  color: TmgColors.primaryNavy,
                                ),
                                onPressed: () =>
                                    _showSupplierLedgerDialog(context, sup),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],

                // =============================================================
                // TAB 1: CATEGORIZED OPERATING EXPENSES
                // =============================================================
                if (_tab == 1) ...[
                  SupplierOrdersView(
                    store: widget.store,
                    defaultBranchId: widget.branchId,
                    initialItemName: widget.initialItemName,
                  ),
                ],
                if (_tab == 2) ...[
                  Card(
                    color: Colors.amber.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TOTAL LOGGED EXPENSES',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.store.formatMoney(
                                    widget.store.totalCategorizedExpensesUGX,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: TmgColors.primaryNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.statusGreen,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => _showAddExpenseDialog(context),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Log Expense'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (expenses.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No categorized expenses recorded yet. Log Rent, Electricity, Water, Fuel, Internet, Maintenance, or Salaries.',
                        ),
                      ),
                    )
                  else
                    ...expenses.map(
                      (e) => Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: TmgColors.primaryNavy,
                            child: Text(
                              e.category[0],
                              style: const TextStyle(
                                color: TmgColors.accentGold,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            '${e.category}: ${e.description}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${e.paymentMethod} \u2022 By ${e.recordedBy} \u2022 ${DateFormat('dd MMM yyyy HH:mm').format(e.date)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Text(
                            '-${widget.store.formatMoney(e.amountUGX)}',
                            style: const TextStyle(
                              color: TmgColors.statusRed,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],

                // =============================================================
                // TAB 2: STAFF ATTENDANCE & PAYROLL / PAYSLIPS
                // =============================================================
                if (_tab == 3) ...[
                  Card(
                    color: Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TOTAL PAYROLL DISBURSED',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.store.formatMoney(
                                    widget.store.totalPayrollPaidUGX,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: TmgColors.statusGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () =>
                                _showGeneratePayslipDialog(context),
                            icon: const Icon(Icons.payments, size: 18),
                            label: const Text('Run Payslip'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'GENERATED PAYSLIPS',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (payslips.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No payslips generated yet for ${biz.bossName}. Tap "Run Payslip" to pay staff and auto-log salary expenses.',
                        ),
                      ),
                    )
                  else
                    ...payslips.map(
                      (p) => Card(
                        child: ListTile(
                          title: Text(
                            '${p.workerName} \u2022 ${p.monthLabel}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            'Base: ${fmt.format(p.baseSalaryUGX)} + Allow: ${fmt.format(p.allowancesUGX)} - Ded: ${widget.store.formatMoney(p.advancesDeductedUGX + p.otherDeductionsUGX)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Text(
                            widget.store.formatMoney(p.netPayUGX),
                            style: const TextStyle(
                              color: TmgColors.statusGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  const Text(
                    'STAFF ATTENDANCE CLOCK-IN LOG',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (attendance.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'No attendance clock-ins yet. Workers can clock in directly from their POS Terminal header.',
                        ),
                      ),
                    )
                  else
                    ...attendance
                        .take(20)
                        .map(
                          (a) => Card(
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                a.clockOut == null
                                    ? Icons.access_time_filled
                                    : Icons.check_circle,
                                color: a.clockOut == null
                                    ? Colors.orange
                                    : TmgColors.statusGreen,
                              ),
                              title: Text(
                                a.workerName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'In: ${DateFormat('dd MMM HH:mm').format(a.clockIn)} \u2022 '
                                '${a.clockOut == null ? "Active Shift" : "Out: ${DateFormat('HH:mm').format(a.clockOut!)} (${a.hoursWorked.toStringAsFixed(1)}h)"}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddSupplierDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'General Wholesale');
    final purchaseCtrl = TextEditingController();
    final paidCtrl = TextEditingController();
    final generatedPin = SupplierAuthService.generateTemporaryPin();
    final pinCtrl = TextEditingController(text: generatedPin);
    var obscurePin = true;
    String? pinValidationError;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          scrollable: true,
          title: const Text('+ Add Supplier'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Supplier / Distributor Name *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              CountryPhoneField(
                controller: phoneCtrl,
                marketConfig: widget.store.marketConfig,
                initialDialCode: widget.store.activeBusiness.dialCode,
                labelText: 'Supplier Phone (Optional)',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: purchaseCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText:
                      'Initial Stock Billed (${widget.store.currencyCode})',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: paidCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount Paid Now (${widget.store.currencyCode})',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('add_supplier_pin_field'),
                controller: pinCtrl,
                obscureText: obscurePin,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Temporary 6-Digit Supplier Login PIN *',
                  helperText: 'Reveal to share securely in person; supplier must change PIN on first login.',
                  errorText: pinValidationError,
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: IconButton(
                    key: const Key('toggle_supplier_pin_visibility'),
                    tooltip: obscurePin
                        ? 'Show temporary PIN'
                        : 'Hide temporary PIN',
                    icon: Icon(
                      obscurePin ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscurePin = !obscurePin),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('save_supplier_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                final cleanPin = pinCtrl.text.trim();
                final pinError = !RegExp(r'^[0-9]{6}$').hasMatch(cleanPin)
                    ? 'Enter a valid 6-digit numeric temporary PIN for the supplier.'
                    : SupplierAuthService.validateNewPin(
                        cleanPin,
                        supplierPhone: phoneCtrl.text,
                      );
                if (pinError != null) {
                  setDialogState(() => pinValidationError = pinError);
                  return;
                }
                try {
                  widget.store.addSupplier(
                    name: nameCtrl.text,
                    phone: phoneCtrl.text,
                    category: catCtrl.text,
                    branchId: widget.branchId,
                    initialPurchaseUGX: double.tryParse(purchaseCtrl.text) ?? 0,
                    initialPaidUGX: double.tryParse(paidCtrl.text) ?? 0,
                    initialPin: cleanPin,
                  );
                } on ArgumentError catch (e) {
                  setDialogState(
                    () => pinValidationError = e.message.toString(),
                  );
                  return;
                }
                final created = widget.store.suppliers.last;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: TmgColors.executiveGreen,
                    content: Text(
                      'Added ${created.name} (${created.supplierCode}). Supplier must change their temporary PIN on first login.',
                    ),
                  ),
                );
                setState(() {});
                Navigator.pop(ctx);
              },
              child: const Text('Save Supplier'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSupplierLedgerDialog(BuildContext context, SupplierModel sup) {
    final buyCtrl = TextEditingController();
    final payCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: Text('Update Ledger: ${sup.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: buyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'New Purchase Billed ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: payCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Payment Made to Supplier ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.statusGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              widget.store.recordSupplierPurchaseOrPayment(
                supplierId: sup.id,
                newPurchaseUGX: double.tryParse(buyCtrl.text) ?? 0,
                paymentMadeUGX: double.tryParse(payCtrl.text) ?? 0,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Update Balance'),
          ),
        ],
      ),
    );
  }

  void _showAddExpenseDialog(BuildContext context) {
    const categories = [
      'Rent',
      'Salaries',
      'Electricity',
      'Water',
      'Fuel',
      'Internet',
      'Maintenance',
      'Custom',
    ];
    const methods = ['Cash', 'MTN MoMo', 'Airtel Money', 'Bank'];
    String selectedCat = 'Electricity';
    String selectedMethod = 'Cash';
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('+ Log Categorized Expense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField(
              isExpanded: true,
              initialValue: selectedCat,
              decoration: const InputDecoration(
                labelText: 'Expense Category',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) selectedCat = v;
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description / Receipt Note',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Amount (${widget.store.currencyCode}) *',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField(
              isExpanded: true,
              initialValue: selectedMethod,
              decoration: const InputDecoration(
                labelText: 'Paid Via',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: methods
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) {
                if (v != null) selectedMethod = v;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.statusGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final amt = double.tryParse(amountCtrl.text) ?? 0;
              if (amt <= 0) return;
              widget.store.addCategorizedExpense(
                branchId: widget.branchId == 'ALL'
                    ? widget.store.activeBusiness.branches.first.id
                    : widget.branchId,
                category: selectedCat,
                description: descCtrl.text,
                amountUGX: amt,
                paymentMethod: selectedMethod,
                recordedBy: widget.store.loggedInUserName.isEmpty
                    ? 'Owner'
                    : widget.store.loggedInUserName,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Save Expense'),
          ),
        ],
      ),
    );
  }

  void _showGeneratePayslipDialog(BuildContext context) {
    final workers = widget.store.activeBusiness.branches
        .expand((b) => b.workers)
        .toList();
    if (workers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one worker in Branches & Team first.'),
        ),
      );
      return;
    }
    var selectedWorker = workers.first;
    final monthCtrl = TextEditingController(
      text: DateFormat('MMMM yyyy').format(DateTime.now()),
    );
    final baseCtrl = TextEditingController();
    final allowCtrl = TextEditingController(text: '0');
    final advCtrl = TextEditingController(text: '0');
    final dedCtrl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('Generate Staff Payslip'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField(
              isExpanded: true,
              initialValue: selectedWorker,
              decoration: const InputDecoration(
                labelText: 'Select Staff Member',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: workers
                  .map((w) => DropdownMenuItem(value: w, child: Text(w.name)))
                  .toList(),
              onChanged: (v) {
                if (v != null) selectedWorker = v;
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: monthCtrl,
              decoration: const InputDecoration(
                labelText: 'Pay Period (e.g. November 2026)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: baseCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Base Salary () *',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: allowCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Allowances ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: advCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Salary Advances Deducted ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: dedCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Other Deductions ()',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final base = double.tryParse(baseCtrl.text) ?? 0;
              if (base <= 0) return;
              widget.store.generatePayslip(
                branchId: selectedWorker.branchId,
                workerId: selectedWorker.id,
                workerName: selectedWorker.name,
                monthLabel: monthCtrl.text.trim(),
                baseSalaryUGX: base,
                allowancesUGX: double.tryParse(allowCtrl.text) ?? 0,
                advancesDeductedUGX: double.tryParse(advCtrl.text) ?? 0,
                otherDeductionsUGX: double.tryParse(dedCtrl.text) ?? 0,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Issue & Pay Slip'),
          ),
        ],
      ),
    );
  }
}
