import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/business_types.dart';
import '../../core/forms/dynamic_industry_form_renderer.dart';
import '../../core/forms/industry_form_metadata.dart';
import '../../core/forms/industry_validation_engine.dart';
import '../../core/forms/responsive_form_framework.dart';
import '../../core/theme/app_theme.dart';
import '../../models/catalog_item_model.dart';
import '../../services/offline/tmg_store.dart';
import 'telecom_counter_service.dart';

class TelecomCounterSheet extends StatefulWidget {
  const TelecomCounterSheet({
    super.key,
    required this.store,
    required this.branchId,
    required this.onAddToPosCart,
  });
  final TmgStore store;
  final String branchId;
  final void Function(CatalogItemModel item) onAddToPosCart;
  @override
  State<TelecomCounterSheet> createState() => _TelecomCounterSheetState();
}

class _TelecomCounterSheetState extends State<TelecomCounterSheet> {
  late TelecomOperator _operator;
  TelecomBundleCategory? _categoryFilter;
  TelecomBundleOffer? _selectedOffer;
  final _phoneCtrl = TextEditingController();
  final _customAmountCtrl = TextEditingController();
  final _customLabelCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _commissionCtrl = TextEditingController();
  final _customUssdCtrl = TextEditingController();
  bool _useVoucherVault = false;
  bool _showLedgerTab = false;
  late final IndustryFormSchema _telecomSchema;
  final Map<String, TextEditingController> _sectorControllers = {};
  final Map<String, String> _sectorDropdowns = {};

  @override
  void initState() {
    super.initState();
    final biz = widget.store.activeBusiness;
    final isQatar = biz.currencyCode.toUpperCase() == 'QAR';
    _operator = isQatar ? TelecomOperator.ooredooQa : TelecomOperator.airtelUg;
    final offers = TelecomCounterService.defaultCatalogForOperator(_operator);
    if (offers.isNotEmpty) _selectedOffer = offers.first;
    _commissionCtrl.text = TelecomCounterService.getCommissionPercent(biz.id)
        .toStringAsFixed(1);
    _telecomSchema = const IndustryFormSchema(
      sector: BusinessType.service,
      sectionTitle: 'Telecom Dealer & Float Compliance Metadata',
      sectionSubtitle: 'Dealer code, float wallet & customer ID reference',
      expandComplianceByDefault: false,
      fields: [
        SectorFieldSpec(key: 'dealerCode', label: 'Dealer / Agent ID', hint: 'e.g. QAT-AGT-09'),
        SectorFieldSpec(
          key: 'floatSource',
          label: 'Float Wallet Source',
          fieldType: SectorFieldType.dropdown,
          options: ['Main Agent SIM', 'Ooredoo Money / MoMo', 'Voucher Vault Stock'],
        ),
      ],
    );
    for (final f in _telecomSchema.fields) {
      if (f.fieldType == SectorFieldType.dropdown && f.options.isNotEmpty) {
        _sectorDropdowns[f.key] = f.options.first;
      }
    }
    _initStorage();
  }

  Future<void> _initStorage() async {
    await TelecomCounterService.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _commissionCtrl.text = TelecomCounterService.getCommissionPercent(
        widget.store.activeBusiness.id,
      ).toStringAsFixed(1);
      _customUssdCtrl.text = TelecomCounterService.getCustomUssdCode(
        widget.store.activeBusiness.id,
        _operator,
      );
    });
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _customAmountCtrl.dispose();
    _customLabelCtrl.dispose();
    _newPinCtrl.dispose();
    _batchCtrl.dispose();
    _commissionCtrl.dispose();
    _customUssdCtrl.dispose();
    for (final c in _sectorControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onPhoneChanged(String val) {
    final detected = TelecomCounterService.detectOperatorFromPhone(val);
    if (detected != null && detected != _operator) {
      setState(() {
        _operator = detected;
        _customUssdCtrl.text = TelecomCounterService.getCustomUssdCode(
          widget.store.activeBusiness.id,
          _operator,
        );
        final offers = TelecomCounterService.defaultCatalogForOperator(
          _operator,
        );
        _selectedOffer = offers.isNotEmpty ? offers.first : null;
      });
    }
  }

  Future<void> _launchAgentUssd() async {
    final customAmt = double.tryParse(_customAmountCtrl.text.trim());
    final double amt = (customAmt != null && customAmt > 0)
        ? customAmt
        : (_selectedOffer?.price ?? 0);
    final rawUssd = TelecomCounterService.buildDialableUssd(
      businessId: widget.store.activeBusiness.id,
      operator: _operator,
      customerPhone: _phoneCtrl.text,
      amount: amt,
    );
    final encoded = rawUssd.replaceAll('#', '%23');
    final uri = Uri.parse('tel:$encoded');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _completeCounterSale() async {
    final biz = widget.store.activeBusiness;
    final customAmt = double.tryParse(_customAmountCtrl.text.trim());
    final double finalPrice = (customAmt != null && customAmt > 0)
        ? customAmt
        : (_selectedOffer?.price ?? 0);
    if (finalPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a bundle or enter a valid amount first.'),
        ),
      );
      return;
    }
    final phone = _phoneCtrl.text.trim();
    final baseTitle = (customAmt != null && customAmt > 0)
        ? (_customLabelCtrl.text.trim().isNotEmpty
              ? '${_operator.label} - ${_customLabelCtrl.text.trim()}'
              : '${_operator.label} Exact Top-Up (${finalPrice.toStringAsFixed(0)} ${_operator.currency})')
        : _selectedOffer!.title;
    TelecomVoucherPin? consumedPin;
    if (_useVoucherVault) {
      consumedPin = await TelecomCounterService.consumeMatchingPin(
        businessId: biz.id,
        operator: _operator,
        denomination: finalPrice,
        recipientPhone: phone,
      );
      if (!mounted) return;
      if (consumedPin == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: TmgColors.statusRed,
            content: Text(
              'No unused ${_operator.label} voucher PIN for ${finalPrice.toStringAsFixed(0)} ${_operator.currency} in Vault.',
            ),
          ),
        );
        return;
      }
    }
    final commPct = TelecomCounterService.getCommissionPercent(biz.id);
    final commissionEarned = finalPrice * (commPct / 100.0);
    final wholesaleCost = finalPrice - commissionEarned;
    final receiptVoucherLine = consumedPin != null
        ? ' | Voucher PIN: ${consumedPin.formattedPin} | Redeem: ${_operator.voucherRedeemPrefix}${consumedPin.pinCode}#'
        : ' | Agent USSD: ${TelecomCounterService.getCustomUssdCode(biz.id, _operator)}';
    final tx = TelecomTransaction(
      id: 'ttx_${DateTime.now().millisecondsSinceEpoch}',
      businessId: biz.id,
      branchId: widget.branchId,
      operator: _operator,
      phoneNumber: phone.isEmpty ? 'Counter Walk-in' : phone,
      packageName: baseTitle,
      amount: finalPrice,
      commission: commissionEarned,
      currency: _operator.currency,
      fulfillmentMethod: _useVoucherVault ? 'VOUCHER_PIN' : 'AGENT_USSD',
      cashierName: (widget.store.currentUserRole ?? '').isNotEmpty
          ? widget.store.currentUserRole!
          : 'Counter Cashier',
      timestampIso: DateTime.now().toIso8601String(),
    );
    await TelecomCounterService.recordTransaction(tx);
    if (!mounted) return;
    final validation = IndustryValidationEngine.validateCatalogEntry(
      sector: _telecomSchema.sector,
      itemName: baseTitle,
      sellingPrice: finalPrice,
      costPrice: wholesaleCost,
      trackStock: false,
      openingQty: 1,
      controllers: _sectorControllers,
      dropdownValues: _sectorDropdowns,
    );
    if (!validation.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TmgColors.statusRed,
          content: Text(validation.firstError ?? 'Invalid telecom order.'),
        ),
      );
      return;
    }
    final attrMap = <String, dynamic>{
      'operator': _operator.label,
      'fulfillmentMethod': _useVoucherVault ? 'VOUCHER_PIN' : 'AGENT_USSD',
      if (phone.isNotEmpty) 'recipientPhone': phone,
      ...DynamicIndustryFormRenderer.extractAttributeMap(
        schema: _telecomSchema,
        controllers: _sectorControllers,
        dropdownValues: _sectorDropdowns,
      ),
    };
    final serializedMeta = DynamicIndustryFormRenderer.serializeAttributes(
      schema: _telecomSchema,
      controllers: _sectorControllers,
      dropdownValues: _sectorDropdowns,
      baseNotes:
          'Operator: ${_operator.label} | Recipient: ${phone.isEmpty ? "Counter Walk-in" : phone}$receiptVoucherLine',
    );
    final posItem = CatalogItemModel(
      id: 'tcom_${DateTime.now().millisecondsSinceEpoch}',
      businessId: biz.id,
      branchId: widget.branchId,
      name: phone.isNotEmpty ? '$baseTitle [$phone]' : baseTitle,
      category: 'Airtime & Data',
      costPriceUGX: wholesaleCost,
      sellingPriceUGX: finalPrice,
      currencyCode: _operator.currency,
      stockQty: 1,
      trackStock: false,
      description: serializedMeta,
      industryAttributes: attrMap,
    );
    widget.onAddToPosCart(posItem);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: TmgColors.statusGreen,
        content: Text(
          'Added "$baseTitle" to POS Cart & QR Receipt (+${commissionEarned.toStringAsFixed(2)} ${_operator.currency} profit)!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final allOffers = TelecomCounterService.defaultCatalogForOperator(
      _operator,
    );
    final visibleOffers = _categoryFilter == null
        ? allOffers
        : allOffers.where((o) => o.category == _categoryFilter).toList();
    final availablePins = TelecomCounterService.availablePinsFor(
      businessId: biz.id,
      operator: _operator,
    );
    final summariesByCurr = TelecomCounterService.todaySummaryByCurrency(
      biz.id,
    );
    final activeCurr = _operator.currency;
    final summary =
        summariesByCurr[activeCurr] ??
        const TelecomDailySummary(
          totalSales: 0,
          totalCommission: 0,
          transactionCount: 0,
          topOperatorLabel: 'None yet',
        );
    final recentTxs = TelecomCounterService.transactionsForBusiness(biz.id);
    // NOTE: summary sums numbers across currencies - show business currency as label only
    final displayCurrency = biz.currencyCode.toUpperCase();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.cell_tower_rounded,
                    color: Color(0xFF0F766E),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Airtime, Data Combos & GCC/Dubai Roaming',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Counter Top-Up'),
                    selected: !_showLedgerTab,
                    onSelected: (_) => setState(() => _showLedgerTab = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text('Ledger & Commission (${recentTxs.length})'),
                    selected: _showLedgerTab,
                    onSelected: (_) => setState(() => _showLedgerTab = true),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_showLedgerTab) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDFA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF99F6E4)),
                  ),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _kpiBox(
                        'Sales Today',
                        '$displayCurrency ${summary.totalSales.toStringAsFixed(0)}',
                      ),
                      _kpiBox(
                        'Commission Earned',
                        '$displayCurrency ${summary.totalCommission.toStringAsFixed(2)}',
                      ),
                      _kpiBox('Top Operator', summary.topOperatorLabel),
                      _kpiBox('Transactions', '${summary.transactionCount}'),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _commissionCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Shop Agent Commission %',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        final parsed =
                            double.tryParse(_commissionCtrl.text.trim()) ?? 5.0;
                        await TelecomCounterService.setCommissionPercent(
                          biz.id,
                          parsed,
                        );
                        if (!context.mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Saved shop commission rate: ${parsed.toStringAsFixed(1)}%',
                            ),
                          ),
                        );
                      },
                      child: const Text('Save Rate'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customUssdCtrl,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: '${_operator.label} Agent USSD Code',
                          hintText: 'e.g. *140# or *126*1*{phone}*{amount}#',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        await TelecomCounterService.setCustomUssdCode(
                          biz.id,
                          _operator,
                          _customUssdCtrl.text,
                        );
                        if (!context.mounted) {
                          return;
                        }
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Saved ${_operator.label} USSD: ${TelecomCounterService.getCustomUssdCode(biz.id, _operator)}',
                            ),
                          ),
                        );
                      },
                      child: const Text('Save USSD'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (recentTxs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No airtime or data transactions recorded yet.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  )
                else
                  ...recentTxs
                      .take(15)
                      .map(
                        (tx) => Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                            dense: true,
                            title: Text(
                              '${tx.packageName} - ${tx.phoneNumber}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                            subtitle: Text(
                              '${tx.operator.label} - ${tx.fulfillmentMethod} - Profit: +${tx.commission.toStringAsFixed(2)} ${tx.currency}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: Text(
                              '${tx.amount.toStringAsFixed(0)} ${tx.currency}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: TmgColors.primaryNavy,
                              ),
                            ),
                          ),
                        ),
                      ),
              ] else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: TelecomOperator.values
                      .map(
                        (op) => ChoiceChip(
                          label: Text(
                            '${op.label} (${op.currency})',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          selected: _operator == op,
                          onSelected: (_) => setState(() {
                            _operator = op;
                            _customUssdCtrl.text =
                                TelecomCounterService.getCustomUssdCode(
                                  biz.id,
                                  op,
                                );
                            final list =
                                TelecomCounterService.defaultCatalogForOperator(
                                  op,
                                );
                            _selectedOffer = list.isNotEmpty
                                ? list.first
                                : null;
                          }),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  onChanged: _onPhoneChanged,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Customer Phone Number (Auto-Detects Network)',
                    hintText: _operator.countryCode == 'QA'
                        ? '+974 3300 0000'
                        : '+256 750 000 000',
                    prefixIcon: const Icon(Icons.phone_android, size: 18),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All Packages'),
                        selected: _categoryFilter == null,
                        onSelected: (_) =>
                            setState(() => _categoryFilter = null),
                      ),
                      const SizedBox(width: 6),
                      ...TelecomBundleCategory.values.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(cat.label),
                            selected: _categoryFilter == cat,
                            onSelected: (_) =>
                                setState(() => _categoryFilter = cat),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ...visibleOffers.map((offer) {
                  final selected =
                      _selectedOffer?.id == offer.id &&
                      _customAmountCtrl.text.trim().isEmpty;
                  return Card(
                    color: selected ? const Color(0xFFECFDF5) : null,
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      dense: true,
                      onTap: () => setState(() {
                        _selectedOffer = offer;
                        _customAmountCtrl.clear();
                      }),
                      leading: Icon(
                        offer.category == TelecomBundleCategory.roaming
                            ? Icons.flight_takeoff
                            : Icons.wifi_tethering,
                        color: const Color(0xFF0F766E),
                      ),
                      title: Text(
                        offer.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                      subtitle: Text(
                        '${offer.category.label} - ${offer.subtitle}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Text(
                        '${offer.price.toStringAsFixed(0)} ${offer.currency}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                ResponsiveFormSection(
                  title: 'Custom Top-Up & Package Note',
                  subtitle: 'Responsive 1-col mobile / 2-col desktop layout',
                  icon: Icons.tune,
                  child: ResponsiveFormGrid(
                    maxColumns: 2,
                    children: [
                      TextField(
                        controller: _customAmountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'Exact Amount (${_operator.currency})',
                          hintText: _operator.currency == 'UGX' ? '1000' : '15',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      TextField(
                        controller: _customLabelCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Custom Package Note (Optional)',
                          hintText: 'e.g. Airtel 1000 Daily / Dubai Pack',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                DynamicIndustryFormRenderer(
                  schema: _telecomSchema,
                  controllers: _sectorControllers,
                  dropdownValues: _sectorDropdowns,
                  onDropdownChanged: (key, val) {
                    setState(() => _sectorDropdowns[key] = val);
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _useVoucherVault,
                  onChanged: (v) => setState(() => _useVoucherVault = v),
                  title: Text(
                    _useVoucherVault
                        ? 'Print Voucher PIN from Shop Vault (${availablePins.length} PINs ready)'
                        : 'Fulfill via Shop Agent SIM USSD (${TelecomCounterService.getCustomUssdCode(biz.id, _operator)})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_useVoucherVault) ...[
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _newPinCtrl,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText:
                                'Import ${_operator.label} PIN (${(_selectedOffer?.price ?? 1000).toStringAsFixed(0)} ${_operator.currency})',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _batchCtrl,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Batch #',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        onPressed: () async {
                          final amt =
                              double.tryParse(_customAmountCtrl.text.trim()) ??
                              (_selectedOffer?.price ?? 1000);
                          await TelecomCounterService.addVoucherPin(
                            businessId: biz.id,
                            operator: _operator,
                            denomination: amt,
                            pinCode: _newPinCtrl.text,
                            batchNumber: _batchCtrl.text,
                          );
                          _newPinCtrl.clear();
                          if (!mounted) return;
                          setState(() {});
                        },
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _launchAgentUssd,
                      icon: const Icon(Icons.dialpad, size: 16),
                      label: Text(
                        'Dial ${TelecomCounterService.getCustomUssdCode(biz.id, _operator)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _completeCounterSale,
                        icon: const Icon(Icons.add_shopping_cart, size: 17),
                        label: const Text(
                          'Add to POS Cart & Receipt',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiBox(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Colors.black54),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
            color: TmgColors.primaryNavy,
          ),
        ),
      ],
    );
  }
}
