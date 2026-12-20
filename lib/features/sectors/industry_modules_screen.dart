import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../models/v4_sectors_model.dart';
import '../../services/offline/tmg_store.dart';

class IndustryModulesScreen extends StatefulWidget {
  final TmgStore store;
  const IndustryModulesScreen({super.key, required this.store});

  @override
  State<IndustryModulesScreen> createState() => _IndustryModulesScreenState();
}

class _IndustryModulesScreenState extends State<IndustryModulesScreen> {
  late int _tab = _initialTabForSector();

  int _initialTabForSector() {
    final t = widget.store.activeBusiness.businessType;
    if (t == BusinessType.pharmacy) return 0;
    if (t.name.contains('school') || t.name.contains('edu')) return 1;
    if (t == BusinessType.restaurant) return 2;
    return 0;
  }

  Future<void> _notifyParentWhatsApp(dynamic s) async {
    final digits = s.guardianPhone.toString().replaceAll(RegExp(r'[^0-9]'), '');
    final msg =
        'TMG School Fee Statement\n'
        'Student: ${s.studentName} (${s.admissionNumber})\n'
        'Class: ${s.className}\n'
        'Term Billed: ${widget.store.formatMoney(s.termFeesBilledUGX)}\n'
        'Paid: ${widget.store.formatMoney(s.termFeesPaidUGX)}\n'
        'Balance Due: ${widget.store.formatMoney(s.feeBalanceUGX)}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: digits.isEmpty ? '' : '/$digits',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Prepared parent fee notice for ${s.studentName}'),
        ),
      );
    }
  }

  Future<void> _notifyOrderCustomerWhatsApp(dynamic o) async {
    final msg =
        'TMG Restaurant & Kitchen Update\n'
        'Order: ${o.orderNumber} (${o.orderType})\n'
        'Customer / Table: ${o.tableOrCustomer}\n'
        'Items: ${o.itemsSummary}\n'
        'Total: ${widget.store.formatMoney(o.totalUGX)}\n'
        'Status: ${o.status.toUpperCase()}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Prepared order alert for ${o.orderNumber} (${o.tableOrCustomer})',
          ),
        ),
      );
    }
  }

  Future<void> _notifyPatientWhatsApp(dynamic rx) async {
    final msg =
        'TMG Pharmacy & Clinic Notice\n'
        'Patient: ${rx.patientName}\n'
        'Medication: ${rx.medicinesSummary}\n'
        'Dosage: ${rx.dosageInstructions}\n'
        'Status: ${rx.isDispensed ? "Dispensed & Ready" : "In Preparation"}';
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      queryParameters: {'text': msg},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Prepared patient notice for ${rx.patientName}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSector = widget.store.activeBusiness.businessType;
    final isCustomMulti = activeSector == BusinessType.custom;
    final rxList = widget.store.prescriptions;
    final students = widget.store.schoolStudents;
    final orders = widget.store.restaurantOrders;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: Colors.white,
        title: Text(
          activeSector == BusinessType.pharmacy
              ? 'Pharmacy & Clinic Operations'
              : activeSector == BusinessType.school
              ? 'School Fees & Admissions'
              : activeSector == BusinessType.restaurant
              ? 'Restaurant & Kitchen Operations'
              : 'Sector Modules: Pharmacy, School & Kitchen',
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          if (isCustomMulti)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(10),
              child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.local_pharmacy, size: 16),
                    label: Text('Pharmacy (${rxList.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.school, size: 16),
                    label: Text('School (${students.length})'),
                  ),
                  ButtonSegment(
                    value: 2,
                    icon: const Icon(Icons.restaurant, size: 16),
                    label: Text('Kitchen (${orders.length})'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              )),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                // =============================================================
                // TAB 0: PHARMACY & CLINIC PRESCRIPTIONS
                // =============================================================
                if (_tab == 0) ...[
                  Card(
                    color: Colors.teal.shade50,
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
                                  'PHARMACY & CLINIC DISPENSING',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${rxList.where((r) => !r.isDispensed).length} Pending \u2022 ${rxList.where((r) => r.isDispensed).length} Dispensed',
                                  style: const TextStyle(
                                    fontSize: 15,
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
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () =>
                                _showNewPrescriptionDialog(context),
                            icon: const Icon(Icons.medical_services, size: 18),
                            label: const Text('New Rx'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (rxList.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No patient prescriptions logged yet. Tap "+ New Rx" to record patient details, allergies, dosage & dispensing status.',
                        ),
                      ),
                    )
                  else
                    ...rxList.map(
                      (rx) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    rx.isDispensed
                                        ? Icons.check_circle
                                        : Icons.medication,
                                    color: rx.isDispensed
                                        ? TmgColors.statusGreen
                                        : Colors.orange,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${rx.patientName} \u2022 ${rx.medicinesSummary}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Dosage: ${rx.dosageInstructions} \u2022 Dr. ${rx.doctorName}\n'
                                'Fee: ${widget.store.formatMoney(rx.totalFeeUGX)}${rx.allergiesOrNotes.isNotEmpty ? " \u2022 Notes: ${rx.allergiesOrNotes}" : ""}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (rx.isDispensed)
                                    const Chip(
                                      label: Text(
                                        'DISPENSED',
                                        style: TextStyle(fontSize: 10),
                                      ),
                                    )
                                  else
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TmgColors.statusGreen,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        widget.store.dispensePrescription(
                                          rx.id,
                                        );
                                        setState(() {});
                                      },
                                      child: const Text(
                                        'Dispense',
                                        style: TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                  OutlinedButton.icon(
                                    onPressed: () => _notifyPatientWhatsApp(rx),
                                    icon: const Icon(
                                      Icons.chat,
                                      size: 15,
                                      color: TmgColors.statusGreen,
                                    ),
                                    label: const Text(
                                      'Notify Patient',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],

                // =============================================================
                // TAB 1: SCHOOL STUDENTS & TERM FEES
                // =============================================================
                if (_tab == 1) ...[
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
                                  'TERM FEES COLLECTED / UNPAID BALANCE',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Paid: ${widget.store.formatMoney(widget.store.totalSchoolFeesCollectedUGX)} \u2022 Bal: ${widget.store.formatMoney(widget.store.totalSchoolFeesBalanceUGX)}',
                                  style: const TextStyle(
                                    fontSize: 14.5,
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
                              backgroundColor: TmgColors.primaryNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => _showAddStudentDialog(context),
                            icon: const Icon(Icons.person_add, size: 18),
                            label: const Text('Admit Student'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (students.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No students admitted yet. Tap "+ Admit Student" to enroll students and track school fees & parent balances.',
                        ),
                      ),
                    )
                  else
                    ...students.map(
                      (s) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: TmgColors.primaryNavy,
                                    child: Text(
                                      s.className,
                                      style: const TextStyle(
                                        color: TmgColors.accentGold,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${s.studentName} (${s.admissionNumber})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Parent: ${s.guardianPhone.isEmpty ? "N/A" : s.guardianPhone}\n'
                                'Billed: ${widget.store.formatMoney(s.termFeesBilledUGX)} \u2022 Paid: ${widget.store.formatMoney(s.termFeesPaidUGX)} \u2022 Balance: ${widget.store.formatMoney(s.feeBalanceUGX)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: s.feeBalanceUGX > 0
                                      ? TmgColors.statusRed
                                      : TmgColors.statusGreen,
                                  fontWeight: s.feeBalanceUGX > 0
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TmgColors.statusGreen,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () =>
                                        _showPaySchoolFeeDialog(context, s),
                                    icon: const Icon(Icons.payments, size: 15),
                                    label: const Text(
                                      'Record Fee',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _notifyParentWhatsApp(s),
                                    icon: const Icon(
                                      Icons.chat,
                                      size: 15,
                                      color: TmgColors.statusGreen,
                                    ),
                                    label: const Text(
                                      'Notify Parent',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                // =============================================================
                // TAB 2: RESTAURANT & CAFE KITCHEN QUEUE
                // =============================================================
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
                                  'LIVE KITCHEN & TABLE ORDERS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${orders.where((o) => o.status != "Served").length} Active Tickets \u2022 ${orders.length} Total',
                                  style: const TextStyle(
                                    fontSize: 15,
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
                            onPressed: () => _showNewOrderDialog(context),
                            icon: const Icon(Icons.add_shopping_cart, size: 18),
                            label: const Text('New Order'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (orders.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No kitchen tickets yet. Tap "+ New Order" to send Dine-In, Takeaway, or Delivery tickets to the kitchen.',
                        ),
                      ),
                    )
                  else
                    ...orders.map(
                      (o) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: o.status == 'Served'
                                        ? TmgColors.statusGreen
                                        : (o.status == 'Ready'
                                              ? Colors.blue
                                              : Colors.orange),
                                    child: const Icon(
                                      Icons.restaurant_menu,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${o.orderNumber} \u2022 ${o.orderType} (${o.tableOrCustomer})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Items: ${o.itemsSummary}\n'
                                'Total: ${widget.store.formatMoney(o.totalUGX)} \u2022 Status: ${o.status.toUpperCase()}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (o.status == 'Served')
                                    const Chip(
                                      label: Text(
                                        'SERVED',
                                        style: TextStyle(fontSize: 10),
                                      ),
                                    )
                                  else
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: TmgColors.primaryNavy,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        widget.store
                                            .advanceRestaurantOrderStatus(o.id);
                                        setState(() {});
                                      },
                                      child: const Text(
                                        'Next Stage',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _notifyOrderCustomerWhatsApp(o),
                                    icon: const Icon(
                                      Icons.chat,
                                      size: 15,
                                      color: TmgColors.statusGreen,
                                    ),
                                    label: const Text(
                                      'Order Ready Alert',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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

  void _showNewPrescriptionDialog(BuildContext context) {
    final patCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final docCtrl = TextEditingController(text: 'Duty Clinician');
    final medsCtrl = TextEditingController();
    final doseCtrl = TextEditingController(text: '1x2 for 5 days');
    final noteCtrl = TextEditingController();
    final feeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('+ New Patient Prescription'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: patCtrl,
              decoration: const InputDecoration(
                labelText: 'Patient Full Name *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Patient Phone (...)',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: medsCtrl,
              decoration: const InputDecoration(
                labelText: 'Medicines Prescribed *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: doseCtrl,
              decoration: const InputDecoration(
                labelText: 'Dosage Instructions',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: docCtrl,
              decoration: const InputDecoration(
                labelText: 'Prescribing Doctor',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Allergies / Clinical Notes',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total Bill (UGX)',
                border: OutlineInputBorder(),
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
              if (patCtrl.text.trim().isEmpty || medsCtrl.text.trim().isEmpty) {
                return;
              }
              widget.store.addPharmacyPrescription(
                patientName: patCtrl.text,
                patientPhone: phoneCtrl.text,
                doctorName: docCtrl.text,
                medicinesSummary: medsCtrl.text,
                dosageInstructions: doseCtrl.text,
                allergiesOrNotes: noteCtrl.text,
                totalFeeUGX: double.tryParse(feeCtrl.text) ?? 0,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Save Rx'),
          ),
        ],
      ),
    );
  }

  void _showAddStudentDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final classCtrl = TextEditingController(text: 'P.5');
    final phoneCtrl = TextEditingController();
    final billCtrl = TextEditingController();
    final paidCtrl = TextEditingController(text: '0');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('+ Admit Student'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Student Full Name *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: classCtrl,
              decoration: const InputDecoration(
                labelText: 'Class / Grade (e.g. P.5, S.2) *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Guardian Phone (...)',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: billCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Term School Fees Billed (UGX) *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: paidCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Initial Fees Paid (UGX)',
                border: OutlineInputBorder(),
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
              final bill = double.tryParse(billCtrl.text) ?? 0;
              if (nameCtrl.text.trim().isEmpty || bill <= 0) return;
              widget.store.addSchoolStudent(
                studentName: nameCtrl.text,
                className: classCtrl.text,
                guardianPhone: phoneCtrl.text,
                termFeesBilledUGX: bill,
                initialPaidUGX: double.tryParse(paidCtrl.text) ?? 0,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Enroll Student'),
          ),
        ],
      ),
    );
  }

  void _showPaySchoolFeeDialog(
    BuildContext context,
    SchoolStudentModel student,
  ) {
    final payCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: Text('School Fees: ${student.studentName}'),
        content: TextField(
          controller: payCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Fee Payment Amount (${widget.store.currencyCode}) *',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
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
              final err = widget.store.recordSchoolFeePayment(
                studentId: student.id,
                paymentUGX: double.tryParse(payCtrl.text) ?? 0,
              );
              if (err != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: TmgColors.statusRed,
                    content: Text(err),
                  ),
                );
                return;
              }
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Record Payment'),
          ),
        ],
      ),
    );
  }

  void _showNewOrderDialog(BuildContext context) {
    String orderType = 'Dine In';
    final tableCtrl = TextEditingController(text: 'Table 4');
    final itemsCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        scrollable: true,
        title: const Text('+ Send Order to Kitchen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField(
              isExpanded: true,
              initialValue: orderType,
              decoration: const InputDecoration(
                labelText: 'Order Type',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                'Dine In',
                'Takeaway',
                'Delivery',
              ].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) {
                if (v != null) orderType = v;
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: tableCtrl,
              decoration: const InputDecoration(
                labelText: 'Table # or Customer Name *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: itemsCtrl,
              decoration: const InputDecoration(
                labelText: 'Order Items (e.g. 2x Tilapia + Chips) *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: totalCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Order Total (${widget.store.currencyCode}) *',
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
              final total = double.tryParse(totalCtrl.text) ?? 0;
              if (itemsCtrl.text.trim().isEmpty || total <= 0) return;
              widget.store.createRestaurantOrder(
                orderType: orderType,
                tableOrCustomer: tableCtrl.text,
                itemsSummary: itemsCtrl.text,
                totalUGX: total,
              );
              setState(() {});
              Navigator.pop(ctx);
            },
            child: const Text('Send to Kitchen'),
          ),
        ],
      ),
    );
  }
}
