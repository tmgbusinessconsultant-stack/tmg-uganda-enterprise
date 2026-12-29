// F8 family: docs/families/F8.md
import 'package:flutter/material.dart';

import '../../core/forms/responsive_form_framework.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_dial_service.dart';
import '../../models/partners/partner_profile.dart';
import '../../services/partners/partner_trust_service.dart';

import '../../widgets/tmg_messenger.dart';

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
  final _addressProofCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _nationalIdCtrl = TextEditingController();
  final _licenseCtrl = TextEditingController();
  String _payoutMethod = 'Mobile Money';
  final _payoutAccountCtrl = TextEditingController();
  bool _acceptedPartnerTerms = false;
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
    _addressProofCtrl.dispose();
    _pinCtrl.dispose();
    _nationalIdCtrl.dispose();
    _licenseCtrl.dispose();
    _payoutAccountCtrl.dispose();
    super.dispose();
  }

  void _nextOrSubmit() {
    if (_step == 1) {
      if (_nameCtrl.text.trim().isEmpty ||
          _phoneCtrl.text.trim().isEmpty ||
          _pinCtrl.text.trim().length < 4) {
        TmgMessenger.info(
          context,
          'Enter your full name, phone number, and a 4-digit PIN.',
        );
        return;
      }
      final dialHint = _countryCode == 'QA'
          ? '+974'
          : _countryCode == 'UG'
          ? '+256'
          : _countryCode == 'KE'
          ? '+254'
          : '+971';
      final phoneErr = CountryDialService.validatePhone(
        _phoneCtrl.text.trim(),
        dialCodeHint: dialHint,
      );
      if (phoneErr != null) {
        TmgMessenger.error(context, phoneErr);
        return;
      }
    }
    if (_step == 2) {
      if (_nationalIdCtrl.text.trim().isEmpty ||
          _addressProofCtrl.text.trim().isEmpty) {
        TmgMessenger.info(
          context,
          'Enter your National ID / Passport and Proof of Address / Base Location for KYC verification.',
        );
        return;
      }
    }
    if (_step < 3) {
      setState(() => _step++);
      return;
    }
    if (_payoutAccountCtrl.text.trim().isEmpty) {
      TmgMessenger.info(
        context,
        'Enter your Mobile Money, Bank, or Wallet payout account.',
      );
      return;
    }
    if (!_acceptedPartnerTerms) {
      TmgMessenger.error(
        context,
        'Please accept the TMG Partner Compliance & SLA Agreement to submit.',
      );
      return;
    }
    final skills = [
      ..._skillsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty),
      // FIX 2: _addressProofCtrl, not addressProofCtrl
      if (_addressProofCtrl.text.trim().isNotEmpty)
        'Base: ${_addressProofCtrl.text.trim()}',
    ];
    final baseProfile = PartnerProfile(
      partnerId: 'ptn${DateTime.now().microsecondsSinceEpoch}',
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
      licenseOrRegRef: _licenseCtrl.text.trim().isEmpty
          ? null
          : _licenseCtrl.text.trim(),
      vehicleType: _selectedType == PartnerType.deliveryRider
          ? _vehicleType
          : null,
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
                  const Icon(
                    Icons.handshake_outlined,
                    color: TmgColors.primaryNavy,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Join TMG Partner Network',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Chip(
                    label: Text(
                      'Step ${_step + 1} of 4',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Earn income delivering orders, supplying stock, or offering skilled services.',
                style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
              ),
              const SizedBox(height: 14),
              if (_step == 0) ...[
                ResponsiveFormSection(
                  title: '1. Select Your Earning Role',
                  icon: Icons.work_outline,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...PartnerType.values.map(
                        (role) => RadioListTile<PartnerType>(
                          dense: true,
                          value: role,
                          groupValue: _selectedType,
                          title: Text(
                            role.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            role.subtitle,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedType = val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_selectedType == PartnerType.deliveryRider)
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _vehicleType,
                          decoration: const InputDecoration(
                            labelText: 'Vehicle Type',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items:
                              const [
                                    'Bicycle',
                                    'Motorcycle',
                                    'Pickup',
                                    'Van',
                                    'Truck',
                                  ]
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(v),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _vehicleType = v);
                          },
                        )
                      else
                        TextField(
                          controller: _skillsCtrl,
                          decoration: const InputDecoration(
                            labelText:
                                'Skills / Supply Categories (comma separated)',
                            hintText: 'e.g. Produce, Electrician, Plumbing, Graphic Design',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                    ],
                  ),
                ),
              ] else if (_step == 1) ...[
                ResponsiveFormSection(
                  title: '2. Personal Details & Security PIN',
                  icon: Icons.person_outline,
                  child: ResponsiveFormGrid(
                    maxColumns: 2,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email (Optional)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: _countryCode,
                        decoration: const InputDecoration(
                          labelText: 'Country & Currency *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'QA',
                            child: Text('Qatar (QAR)'),
                          ),
                          DropdownMenuItem(
                            value: 'UG',
                            child: Text('Uganda (UGX)'),
                          ),
                          DropdownMenuItem(
                            value: 'KE',
                            child: Text('Kenya (KES)'),
                          ),
                          DropdownMenuItem(
                            value: 'AE',
                            child: Text('United Arab Emirates (AED)'),
                          ),
                          DropdownMenuItem(
                            value: 'SA',
                            child: Text('Saudi Arabia (SAR)'),
                          ),
                          DropdownMenuItem(
                            value: 'TZ',
                            child: Text('Tanzania (TZS)'),
                          ),
                          DropdownMenuItem(
                            value: 'RW',
                            child: Text('Rwanda (RWF)'),
                          ),
                          DropdownMenuItem(
                            value: 'SS',
                            child: Text('South Sudan (SSP)'),
                          ),
                          DropdownMenuItem(
                            value: 'ZA',
                            child: Text('South Africa (ZAR)'),
                          ),
                          DropdownMenuItem(
                            value: 'NG',
                            child: Text('Nigeria (NGN)'),
                          ),
                          DropdownMenuItem(
                            value: 'IN',
                            child: Text('India (INR)'),
                          ),
                          DropdownMenuItem(
                            value: 'GB',
                            child: Text('United Kingdom (GBP)'),
                          ),
                          DropdownMenuItem(
                            value: 'EU',
                            child: Text('European Union (EUR)'),
                          ),
                          DropdownMenuItem(
                            value: 'US',
                            child: Text('United States (USD)'),
                          ),
                          DropdownMenuItem(
                            value: 'CA',
                            child: Text('Canada (CAD)'),
                          ),
                          DropdownMenuItem(
                            value: 'AU',
                            child: Text('Australia (AUD)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            const map = <String, String>{
                              'QA': 'QAR',
                              'UG': 'UGX',
                              'KE': 'KES',
                              'AE': 'AED',
                              'SA': 'SAR',
                              'TZ': 'TZS',
                              'RW': 'RWF',
                              'SS': 'SSP',
                              'ZA': 'ZAR',
                              'NG': 'NGN',
                              'IN': 'INR',
                              'GB': 'GBP',
                              'EU': 'EUR',
                              'US': 'USD',
                              'CA': 'CAD',
                              'AU': 'AUD',
                            };
                            setState(() {
                              _countryCode = v;
                              _currencyCode = map[v] ?? 'USD';
                            });
                          }
                        },
                      ),
                      TextField(
                        controller: _cityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'City / Operating Zone',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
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
                    ],
                  ),
                ),
              ] else if (_step == 2) ...[
                ResponsiveFormSection(
                  title: '3. KYC, Address & Compliance Verification',
                  icon: Icons.verified_user_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ResponsiveFormGrid(
                        maxColumns: 2,
                        children: [
                          TextField(
                            controller: _nationalIdCtrl,
                            decoration: const InputDecoration(
                              labelText: 'National ID / Passport Number *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          TextField(
                            controller: _licenseCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Driving License / Trade Reg No. (Optional)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          TextField(
                            controller: _addressProofCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Proof of Address / Physical Base *',
                              hintText: 'e.g. Street / Building / Utility Ref',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Card(
                        color: Color(0xFFF4F7FB),
                        child: Padding(
                          padding: EdgeInsets.all(10),
                          child: Text(
                            'Your profile is submitted under PENDING_VERIFICATION. Once verified by TMG Compliance Admin, you can claim paid jobs immediately.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ResponsiveFormSection(
                  title: '4. Payout Destination & Partner Agreement',
                  icon: Icons.account_balance_wallet_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ResponsiveFormGrid(
                        maxColumns: 2,
                        children: [
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _payoutMethod,
                            decoration: const InputDecoration(
                              labelText: 'Payout Method',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items:
                                const [
                                      'Mobile Money',
                                      'Bank Account',
                                      'TMG Wallet',
                                    ]
                                    .map(
                                      (m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(m),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _payoutMethod = v);
                            },
                          ),
                          TextField(
                            controller: _payoutAccountCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Mobile Money Number / IBAN / Wallet ID *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: _acceptedPartnerTerms,
                        onChanged: (v) =>
                            setState(() => _acceptedPartnerTerms = v == true),
                        title: const Text(
                          'I accept the TMG Partner Compliance, Escrow & SLA Terms *',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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
                        foregroundColor: TmgColors.onBrand,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: _nextOrSubmit,
                      child: Text(
                        _step < 3 ? 'Continue' : 'Submit Partner Application',
                      ),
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
