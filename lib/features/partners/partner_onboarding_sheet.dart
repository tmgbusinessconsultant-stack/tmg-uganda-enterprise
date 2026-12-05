import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_profile.dart';
import '../../services/partners/partner_trust_service.dart';

class PartnerOnboardingSheet extends StatefulWidget {
  final ValueChanged<PartnerProfile> onSubmitted;
  final String defaultCountryCode;
  final String defaultCurrencyCode;

  const PartnerOnboardingSheet({
    super.key,
    required this.onSubmitted,
    this.defaultCountryCode = 'QA',
    this.defaultCurrencyCode = 'QAR',
  });

  @override
  State<PartnerOnboardingSheet> createState() => _PartnerOnboardingSheetState();
}

class _PartnerOnboardingSheetState extends State<PartnerOnboardingSheet> {
  int _step = 0;
  PartnerType _selectedType = PartnerType.deliveryRider;
  String _vehicleType = 'Motorcycle';
  final _skillsCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _nationalIdCtrl = TextEditingController();
  final _licenseCtrl = TextEditingController();
  String _payoutMethod = 'Mobile Money';
  final _payoutAccountCtrl = TextEditingController();
  late String _countryCode;
  late String _currencyCode;

  @override
  void initState() {
    super.initState();
    _countryCode = widget.defaultCountryCode;
    _currencyCode = widget.defaultCurrencyCode;
  }

  @override
  void dispose() {
    _skillsCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _cityCtrl.dispose();
    _pinCtrl.dispose();
    _nationalIdCtrl.dispose();
    _licenseCtrl.dispose();
    _payoutAccountCtrl.dispose();
    super.dispose();
  }

  void _nextOrSubmit() {
    if (_step == 1) {
      if (_nameCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().isEmpty || _pinCtrl.text.trim().length < 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter your full name, phone number, and a 4-digit PIN.')),
        );
        return;
      }
    }
    if (_step == 2 && _nationalIdCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your National ID or Passport number for KYC verification.')),
      );
      return;
    }
    if (_step < 3) {
      setState(() => _step++);
      return;
    }
    if (_payoutAccountCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your Mobile Money, Bank, or Wallet payout account.')),
      );
      return;
    }
    final skills = _skillsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final baseProfile = PartnerProfile(
      partnerId: 'ptn_${DateTime.now().microsecondsSinceEpoch}',
      type: _selectedType,
      fullName: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      countryCode: _countryCode,
      city: _cityCtrl.text.trim(),
      currencyCode: _currencyCode,
      accessPin: _pinCtrl.text.trim(),
      verificationStatus: PartnerVerificationStatus.pendingVerification,
      nationalIdRef: _nationalIdCtrl.text.trim(),
      licenseOrRegRef: _licenseCtrl.text.trim().isEmpty ? null : _licenseCtrl.text.trim(),
      vehicleType: _selectedType == PartnerType.deliveryRider ? _vehicleType : null,
      skillsOrCategories: skills,
      payoutMethod: _payoutMethod,
      payoutAccount: _payoutAccountCtrl.text.trim(),
      createdAt: DateTime.now(),
    );
    final scoredProfile = baseProfile.copyWith(
      trustScore: PartnerTrustService.calculateTrustScore(baseProfile),
    );
    widget.onSubmitted(scoredProfile);
    Navigator.of(context).pop(scoredProfile);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.handshake_outlined, color: TmgColors.primaryNavy),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Join TMG Partner Network',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Chip(
                    label: Text('Step ${_step + 1} of 4', style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Earn income delivering orders, supplying stock, or offering skilled services.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 14),
              if (_step == 0) ...[
                const Text('1. Select Your Earning Role', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ...PartnerType.values.map(
                  (role) => RadioListTile<PartnerType>(
                    dense: true,
                    value: role,
                    groupValue: _selectedType,
                    title: Text(role.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(role.subtitle, style: const TextStyle(fontSize: 12)),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedType = val);
                    },
                  ),
                ),
                if (_selectedType == PartnerType.deliveryRider) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _vehicleType,
                    decoration: const InputDecoration(
                      labelText: 'Vehicle Type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const ['Bicycle', 'Motorcycle', 'Pickup', 'Van', 'Truck']
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _vehicleType = v);
                    },
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _skillsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Skills / Supply Categories (comma separated)',
                      hintText: 'e.g. Produce, Electrician, Plumbing, Graphic Design',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ] else if (_step == 1) ...[
                const Text('2. Personal Details & Security PIN', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number *', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (Optional)', border: OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _countryCode,
                        decoration: const InputDecoration(labelText: 'Country', border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'QA', child: Text('Qatar (QAR)')),
                          DropdownMenuItem(value: 'UG', child: Text('Uganda (UGX)')),
                          DropdownMenuItem(value: 'KE', child: Text('Kenya (KES)')),
                          DropdownMenuItem(value: 'AE', child: Text('UAE (AED)')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _countryCode = v;
                              _currencyCode = v == 'QA'
                                  ? 'QAR'
                                  : v == 'UG'
                                      ? 'UGX'
                                      : v == 'KE'
                                          ? 'KES'
                                          : 'AED';
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _cityCtrl,
                        decoration: const InputDecoration(labelText: 'City / Area', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Create 4-Digit Login PIN *',
                    counterText: '',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ] else if (_step == 2) ...[
                const Text('3. KYC & Verification Documents', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: _nationalIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'National ID / Passport Number *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _licenseCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Driving License / Trade Reg No. (Optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                const Card(
                  color: Color(0xFFF4F7FB),
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: Text(
                      'Your profile will be submitted with status PENDING_VERIFICATION. Once verified by TMG Admin, you can claim paid jobs immediately.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ] else ...[
                const Text('4. Payout Destination', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _payoutMethod,
                  decoration: const InputDecoration(labelText: 'Payout Method', border: OutlineInputBorder(), isDense: true),
                  items: const ['Mobile Money', 'Bank Account', 'TMG Wallet']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _payoutMethod = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _payoutAccountCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Money Number / IBAN / Wallet ID *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _step--),
                        child: const Text('Back'),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TmgColors.statusGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: _nextOrSubmit,
                      child: Text(_step < 3 ? 'Continue' : 'Submit Partner Application'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}