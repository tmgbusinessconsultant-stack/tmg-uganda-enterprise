// F7 family: docs/families/F7.md
import 'package:flutter/material.dart';

import '../../core/forms/responsive_form_framework.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_dial_service.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class BossProfileEditorScreen extends StatefulWidget {
  final TmgStore store;
  const BossProfileEditorScreen({super.key, required this.store});
  @override
  State<BossProfileEditorScreen> createState() =>
      _BossProfileEditorScreenState();
}

class _BossProfileEditorScreenState extends State<BossProfileEditorScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _regCtrl;
  late final TextEditingController _vatCtrl;
  late String _fiscalYearStart;
  late String _accountingMethod;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final biz = widget.store.activeBusiness;
    _nameCtrl = TextEditingController(text: biz.bossName);
    _phoneCtrl = TextEditingController(text: biz.phone);
    _emailCtrl = TextEditingController(text: biz.email);
    _addressCtrl = TextEditingController(text: biz.address);
    _websiteCtrl = TextEditingController(text: biz.website);
    _taxCtrl = TextEditingController(text: biz.taxNumber);
    _regCtrl = TextEditingController(text: biz.registrationNumber);
    _vatCtrl = TextEditingController(text: biz.vatNumber);
    const months = ['January', 'April', 'July', 'October'];
    _fiscalYearStart = months.contains(biz.fiscalYearStart)
        ? biz.fiscalYearStart
        : 'January';
    const methods = ['Accrual', 'Cash'];
    _accountingMethod = methods.contains(biz.accountingMethod)
        ? biz.accountingMethod
        : 'Accrual';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _websiteCtrl.dispose();
    _taxCtrl.dispose();
    _regCtrl.dispose();
    _vatCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final cleanName = _nameCtrl.text.trim();
    if (cleanName.length < 2) {
      TmgMessenger.error(context, 'Business / Owner name is required.');
      return;
    }
    final biz = widget.store.activeBusiness;
    final phoneErr = CountryDialService.validatePhone(
      _phoneCtrl.text.trim(),
      dialCodeHint: biz.dialCode,
    );
    if (phoneErr != null) {
      TmgMessenger.error(context, phoneErr);
      return;
    }
    final email = _emailCtrl.text.trim();
    // FIX: Escaped dot in email regex
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      TmgMessenger.error(context, 'Enter a valid business email address.');
      return;
    }
    setState(() => _saving = true);
    try {
      // NOTE: Verify BusinessModel.copyWith has ALL these params + TmgStore.updateBusinessProfile exists
      final updated = biz.copyWith(
        bossName: cleanName,
        phone: _phoneCtrl.text.trim(),
        email: email,
        address: _addressCtrl.text.trim(),
        website: _websiteCtrl.text.trim(),
        taxNumber: _taxCtrl.text.trim(),
        registrationNumber: _regCtrl.text.trim(),
        vatNumber: _vatCtrl.text.trim(),
        fiscalYearStart: _fiscalYearStart,
        accountingMethod: _accountingMethod,
      );
      await widget.store.updateBusinessProfile(updated);
      if (!mounted) return;
      TmgMessenger.success(context, 'Business profile saved & audited!');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      TmgMessenger.error(context, 'Save failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: const Text(
          'Business Profile & Tax Identity',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ResponsiveFormSection(
                title: 'GROUP A • BUSINESS & CONTACT IDENTITY',
                subtitle:
                    'Displayed on customer receipts, invoices & statements',
                icon: Icons.storefront_outlined,
                child: ResponsiveFormGrid(
                  maxColumns: 2,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Business / Owner Name *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Business Phone Number *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Business Email',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: _websiteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Website',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Physical / Invoice Address',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              ResponsiveFormSection(
                title: 'GROUP B • TAX & STATUTORY COMPLIANCE (AUDITED)',
                subtitle:
                    'Logged in immutable governance trail on every update',
                icon: Icons.verified_user_outlined,
                child: ResponsiveFormGrid(
                  maxColumns: 3,
                  children: [
                    TextField(
                      controller: _taxCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tax Identification Number (TIN)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: _regCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company Registration Number',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: _vatCtrl,
                      decoration: const InputDecoration(
                        labelText: 'VAT Number',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              ResponsiveFormSection(
                title: 'GROUP C • ACCOUNTING & FISCAL CONTROLS',
                subtitle:
                    'Governs P&L reporting periods and revenue recognition',
                icon: Icons.account_balance_outlined,
                accentColor: TmgColors.statusRed,
                child: ResponsiveFormGrid(
                  maxColumns: 2,
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _fiscalYearStart,
                      decoration: const InputDecoration(
                        labelText: 'Fiscal Year Start',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'January',
                          child: Text('January'),
                        ),
                        DropdownMenuItem(value: 'April', child: Text('April')),
                        DropdownMenuItem(value: 'July', child: Text('July')),
                        DropdownMenuItem(
                          value: 'October',
                          child: Text('October'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _fiscalYearStart = v);
                      },
                    ),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _accountingMethod,
                      decoration: const InputDecoration(
                        labelText: 'Accounting Method',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Accrual',
                          child: Text('Accrual'),
                        ),
                        DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _accountingMethod = v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.primaryNavy,
                  foregroundColor: TmgColors.onBrand,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save),
                label: const Text(
                  'SAVE BUSINESS PROFILE',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
