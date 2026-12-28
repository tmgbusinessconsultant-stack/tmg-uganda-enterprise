import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/customers/customer_service_hub_engine.dart';
import '../../widgets/receipt_preview_sheet.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/pos_receipt_model.dart';
import '../../services/exports/receipt_print_service.dart';
import '../../services/offline/tmg_store.dart';

class PosReceiptsAndCustomersSheet extends StatefulWidget {
  final TmgStore store;
  final String branchId;
  final int initialTab;
  final String initialSegment;
  const PosReceiptsAndCustomersSheet({
    super.key,
    required this.store,
    required this.branchId,
    this.initialTab = 0,
    this.initialSegment = 'ALL',
  });
  @override
  State<PosReceiptsAndCustomersSheet> createState() =>
      _PosReceiptsAndCustomersSheetState();
}

class _PosReceiptsAndCustomersSheetState
    extends State<PosReceiptsAndCustomersSheet> {
  late int _tab;
  late String _segment;
  String _search = '';
  String? _selectedCustomerId;
  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _segment = widget.initialSegment;
  }

  int _daysOutstanding(CustomerModel c) {
    if (c.creditBalanceUGX <= 0) return 0;
    final days = DateTime.now().difference(c.lastVisitAt).inDays;
    return days < 0 ? 0 : days;
  }

  void _showReturnDialog(PosReceiptModel r) {
    if (r.items.isEmpty) return;
    var item = r.items.first;
    final qtyCtrl = TextEditingController(text: '1');
    final amtCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    var restockable = true;
    String? err;
    final opId = 'ui_${r.id}_${DateTime.now().microsecondsSinceEpoch}';
    void syncAmt() {
      final q = int.tryParse(qtyCtrl.text.trim()) ?? 0;
      final ratio = r.subtotal > 0 ? r.finalTotal / r.subtotal : 1.0;
      amtCtrl.text = (item.unitPrice * q * ratio).toStringAsFixed(2);
    }

    syncAmt();
    showDialog<void>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setD) => AlertDialog(
          title: Text('Return / Refund - ${r.receiptNumber}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<ReceiptLineItem>(
                  key: const Key('return_item_dropdown'),
                  value: item,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Item',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: r.items
                      .map(
                        (e) => DropdownMenuItem(
                          value: e,
                          child: Text(
                            '${e.name} x${e.quantity}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setD(() {
                    if (v != null) {
                      item = v;
                      syncAmt();
                    }
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('return_qty_field'),
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantity Returned *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => syncAmt(),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('return_amount_field'),
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Refund Amount (${r.currencyCode}) *',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Restockable (back to shelf)'),
                  value: restockable,
                  onChanged: (v) => setD(() => restockable = v),
                ),
                TextField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (widget.store.currentUserRole == 'WORKER') ...[
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('return_pin_field'),
                    controller: pinCtrl,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Supervisor / Owner PIN *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
                if (err != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    err!,
                    style: const TextStyle(
                      color: TmgColors.statusRed,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_return_btn'),
              onPressed: () {
                final res = widget.store.processReceiptReturn(
                  receiptId: r.id,
                  itemName: item.name,
                  quantityReturned: int.tryParse(qtyCtrl.text.trim()) ?? 0,
                  refundAmountUGX: double.tryParse(amtCtrl.text.trim()) ?? -1,
                  isRestockable: restockable,
                  reason: reasonCtrl.text.trim(),
                  supervisorPin: pinCtrl.text.trim(),
                  operationId: opId,
                );
                if (res != null) {
                  setD(() => err = res);
                  return;
                }
                Navigator.pop(dCtx);
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Return processed for ${r.receiptNumber}.'),
                  ),
                );
              },
              child: const Text('Confirm Return'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBrandInteractionPolicyDialog() {
    final biz = widget.store.activeBusiness;
    final policy = CustomerServiceHubEngine.policyForBusiness(biz);
    final brandCtrl = TextEditingController(text: policy.brandDisplayName);
    final greetingCtrl = TextEditingController(text: policy.greetingTemplate);
    final footerCtrl = TextEditingController(text: policy.receiptFooter);
    final reminderCtrl = TextEditingController(
      text: policy.paymentReminderTemplate,
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Customize Brand & Customer Wording'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: brandCtrl,
                decoration: const InputDecoration(
                  labelText:
                      'Brand Display Name (shown on receipts & WhatsApp)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: greetingCtrl,
                decoration: const InputDecoration(
                  labelText: 'Customer Greeting ({customer}, {brand})',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: footerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Receipt Thank-You Footer',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reminderCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Payment Reminder Template ({amount}, {ref})',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TmgColors.primaryNavy,
            ),
            onPressed: () {
              CustomerServiceHubEngine.updatePolicyForBusiness(
                biz: biz,
                brandDisplayName: brandCtrl.text,
                greetingTemplate: greetingCtrl.text,
                receiptFooter: footerCtrl.text,
                paymentReminderTemplate: reminderCtrl.text,
              );
              Navigator.pop(ctx);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Brand & customer message templates updated!'),
                ),
              );
            },
            child: const Text('Save Wording'),
          ),
        ],
      ),
    );
  }

  void _showAiCustomerReplyCopilotDialog() {
    final biz = widget.store.activeBusiness;
    final nameCtrl = TextEditingController(
      text: widget.store.customers.isNotEmpty
          ? widget.store.customers.first.name
          : 'Valued Customer',
    );
    final phoneCtrl = TextEditingController(
      text: widget.store.customers.isNotEmpty
          ? widget.store.customers.first.phone
          : '',
    );
    final inputCtrl = TextEditingController(text: 'Where is my order?');
    String mode = 'REPLY';
    String complaintCategory = 'Damaged Goods';
    AiCustomerMessageDraft currentDraft =
        AiCustomerCommunicationAssistant.draftCustomerReply(
          biz: biz,
          customerName: nameCtrl.text,
          customerPhone: phoneCtrl.text,
          customerInquiry: inputCtrl.text,
        );
    final draftEditCtrl = TextEditingController(text: currentDraft.draftBody);
    void regenerate(void Function(void Function()) setDlg) {
      setDlg(() {
        final cname = nameCtrl.text.trim().isEmpty
            ? 'Customer'
            : nameCtrl.text.trim();
        final cphone = phoneCtrl.text.trim();
        if (mode == 'COMPLAINT') {
          currentDraft =
              AiCustomerCommunicationAssistant.draftComplaintResolution(
                biz: biz,
                customerName: cname,
                customerPhone: cphone,
                complaintCategory: complaintCategory,
                complaintDetails: inputCtrl.text.trim(),
              );
        } else if (mode == 'REFUND_GUIDANCE') {
          currentDraft = AiCustomerCommunicationAssistant.draftRefundGuidance(
            biz: biz,
            customerName: cname,
            customerPhone: cphone,
          );
        } else if (mode == 'FOLLOWUP') {
          currentDraft =
              AiCustomerCommunicationAssistant.draftRetentionFollowUp(
                biz: biz,
                customerName: cname,
                customerPhone: cphone,
                segment: 'Repeat Customer',
              );
        } else if (mode == 'VIP') {
          currentDraft = AiCustomerCommunicationAssistant.draftVipAppreciation(
            biz: biz,
            customerName: cname,
            customerPhone: cphone,
          );
        } else {
          currentDraft = AiCustomerCommunicationAssistant.draftCustomerReply(
            biz: biz,
            customerName: cname,
            customerPhone: cphone,
            customerInquiry: inputCtrl.text.trim().isEmpty
                ? 'Where is my order?'
                : inputCtrl.text.trim(),
          );
        }
        draftEditCtrl.text = currentDraft.draftBody;
      });
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 16,
          ),
          title: const Text('AI Customer Reply Copilot (Human Review)'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Builder(
              builder: (context) {
                final isCompact =
                    MediaQuery.sizeOf(context).width < 480 ||
                    MediaQuery.textScalerOf(context).scale(1.0) > 1.25;
                final nameField = TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Customer Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                );
                final phoneField = TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Phone (+974 / +256 / +254)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                );
                final contextField = TextField(
                  controller: inputCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Customer Message / Context',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                );
                final draftBtn = SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => regenerate(setDlg),
                    child: const Text('Draft'),
                  ),
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: mode,
                      decoration: const InputDecoration(
                        labelText: 'Assistant Mode',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'REPLY',
                          child: Text('1. AI Reply Assistant'),
                        ),
                        DropdownMenuItem(
                          value: 'COMPLAINT',
                          child: Text('2. Complaint Resolution Drafter'),
                        ),
                        DropdownMenuItem(
                          value: 'REFUND_GUIDANCE',
                          child: Text('3. Refund Policy Guidance (Draft Only)'),
                        ),
                        DropdownMenuItem(
                          value: 'FOLLOWUP',
                          child: Text('4. Retention Follow-Up Composer'),
                        ),
                        DropdownMenuItem(
                          value: 'VIP',
                          child: Text('5. VIP Appreciation Composer'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          mode = v;
                          regenerate(setDlg);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    if (isCompact) ...[
                      nameField,
                      const SizedBox(height: 8),
                      phoneField,
                    ] else
                      Row(
                        children: [
                          Expanded(child: nameField),
                          const SizedBox(width: 8),
                          Expanded(child: phoneField),
                        ],
                      ),
                    if (mode == 'COMPLAINT') ...[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: complaintCategory,
                        decoration: const InputDecoration(
                          labelText: 'Complaint Category',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Damaged Goods',
                            child: Text('Damaged Goods'),
                          ),
                          DropdownMenuItem(
                            value: 'Late Delivery',
                            child: Text('Late Delivery'),
                          ),
                          DropdownMenuItem(
                            value: 'Wrong Item',
                            child: Text('Wrong Item'),
                          ),
                          DropdownMenuItem(
                            value: 'Refund Request',
                            child: Text('Refund Request'),
                          ),
                          DropdownMenuItem(
                            value: 'Missing Items',
                            child: Text('Missing Items'),
                          ),
                          DropdownMenuItem(
                            value: 'Poor Service',
                            child: Text('Poor Service'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            complaintCategory = v;
                            regenerate(setDlg);
                          }
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (isCompact) ...[
                      contextField,
                      const SizedBox(height: 8),
                      draftBtn,
                    ] else
                      Row(
                        children: [
                          Expanded(child: contextField),
                          const SizedBox(width: 6),
                          draftBtn,
                        ],
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: draftEditCtrl,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'AI Draft (Review & Edit Before Sending)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.statusGreen,
              ),
              icon: const Icon(Icons.check_circle, size: 16),
              label: const Text('Approve & Send WhatsApp'),
              onPressed: () {
                final approvedText = draftEditCtrl.text.trim();
                AiCustomerCommunicationAssistant.approveAndDispatchDraft(
                  draft: currentDraft,
                  finalApprovedText: approvedText,
                  approvedByName: widget.store.loggedInUserName,
                  approvedByRole: widget.store.currentUserRole ?? 'WORKER',
                  branchId: widget.branchId,
                );
                final uri = GlobalPhoneNormalizationEngine.buildWhatsAppUri(
                  phoneCtrl.text.trim(),
                  approvedText,
                  currencyCode: biz.currencyCode,
                );
                Navigator.pop(ctx);
                setState(() {});
                launchUrl(
                  uri,
                  mode: kIsWeb
                      ? LaunchMode.platformDefault
                      : LaunchMode.externalApplication,
                  webOnlyWindowName: '_blank',
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _riskLabel(CustomerModel c) {
    if (c.creditBalanceUGX <= 0) return 'Settled';
    final d = _daysOutstanding(c);
    if (d > 90) return 'High Risk (>90d)';
    if (d > 30) return 'Medium Risk (>30d)';
    return 'Low Risk';
  }

  void _showCollectCreditDialog(CustomerModel cust) {
    final amountCtrl = TextEditingController(
      text: cust.creditBalanceUGX.toStringAsFixed(0),
    );
    String? inlineError;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: Text('Collect Credit \u2022 ${cust.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Outstanding Credit Balance: ${widget.store.formatMoney(cust.creditBalanceUGX)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.deepOrange,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Days Outstanding: ${_daysOutstanding(cust)}d \u2022 Risk: ${_riskLabel(cust)}',
                style: const TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount Paid Now (${widget.store.currencyCode})',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (inlineError != null) ...[
                const SizedBox(height: 8),
                Text(
                  inlineError!,
                  style: const TextStyle(
                    color: TmgColors.statusRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.executiveGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                final err = widget.store.recordCreditRepayment(
                  customerId: cust.id,
                  amountUGX: amt,
                  branchId: widget.branchId,
                  collectedBy: widget.store.loggedInUserName,
                );
                if (err != null) {
                  setDialogState(() => inlineError = err);
                  return;
                }
                final receipt = widget.store.lastCreditCollectionReceipt;
                Navigator.pop(ctx);
                setState(() {});
                if (receipt != null) {
                  showReceiptPreviewSheet(context, widget.store, receipt);
                }
              },
              child: const Text('Confirm & Issue Receipt'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentRole = (widget.store.currentUserRole ?? '')
        .trim()
        .toUpperCase();
    final isBossOrManager = const {
      'ADMIN',
      'BOSS',
      'OWNER',
      'MANAGER',
      'SUPERVISOR',
    }.contains(currentRole);
    final effectiveTab = (!isBossOrManager && _tab > 1) ? 0 : _tab;
    final receipts = widget.store.receiptsForBranch(widget.branchId).where((r) {
      if (_selectedCustomerId != null && r.customerId != _selectedCustomerId) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return r.receiptNumber.toLowerCase().contains(q) ||
          r.customerName.toLowerCase().contains(q) ||
          (r.customerPhone ?? '').toLowerCase().contains(q);
    }).toList();
    final baseCustomers = widget.branchId == 'ALL'
        ? widget.store.customers
        : widget.store.customers.where((c) {
            final branchCustIds = widget.store
                .receiptsForBranch(widget.branchId)
                .map((r) => r.customerId)
                .whereType<String>()
                .toSet();
            return branchCustIds.contains(c.id) ||
                widget.store.receiptsForCustomer(c.id).isEmpty;
          }).toList();
    final customers = baseCustomers.where((c) {
      if (_segment == 'DUE' && c.creditBalanceUGX <= 0) return false;
      if (_segment == 'HIGH_RISK' &&
          (c.creditBalanceUGX <= 0 || _daysOutstanding(c) <= 30)) {
        return false;
      }
      if (_segment == 'OVERDUE_90' &&
          (c.creditBalanceUGX <= 0 || _daysOutstanding(c) <= 90)) {
        return false;
      }
      if (_segment == 'VIP' && c.visitCount < 5) return false;
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q);
    }).toList();
    final debtorCount = baseCustomers
        .where((c) => c.creditBalanceUGX > 0)
        .length;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'RECEIPTS & CUSTOMER CREDIT',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _showAiCustomerReplyCopilotDialog,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text(
                    'AI Reply',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
                if (isBossOrManager)
                  TextButton.icon(
                    onPressed: _showBrandInteractionPolicyDialog,
                    icon: const Icon(Icons.edit_note, size: 17),
                    label: const Text(
                      'Brand Wording',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.receipt, size: 16),
                    label: Text(
                      'Receipts (${receipts.length})',
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.people, size: 16),
                    label: Text(
                      'Customers & Credit ($debtorCount due)',
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  if (isBossOrManager)
                    const ButtonSegment(
                      value: 2,
                      icon: Icon(Icons.send_time_extension, size: 16),
                      label: Text(
                        'Delivery Center',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                ],
                selected: {effectiveTab},
                onSelectionChanged: (s) => setState(() {
                  _tab = s.first;
                  if (_tab == 1) _selectedCustomerId = null;
                }),
              ),
            ),
            if (effectiveTab != 2) ...[
              const SizedBox(height: 10),
              TextField(
                decoration: InputDecoration(
                  hintText: effectiveTab == 0
                      ? 'Search receipt #, customer or phone...'
                      : 'Search customer name or phone...',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ],
            if (effectiveTab == 1) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final seg in [
                      ['ALL', 'All Customers'],
                      ['DUE', 'Credit Due ($debtorCount)'],
                      ['HIGH_RISK', 'High Risk (>30d)'],
                      ['OVERDUE_90', 'Overdue (>90d)'],
                      ['VIP', 'VIP Customers'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selected: _segment == seg[0],
                          label: Text(
                            seg[1],
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onSelected: (_) => setState(() => _segment = seg[0]),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (_selectedCustomerId != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ActionChip(
                  avatar: const Icon(Icons.filter_alt_off, size: 16),
                  label: const Text('Clear Customer Filter'),
                  onPressed: () => setState(() => _selectedCustomerId = null),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: effectiveTab == 0
                  ? (receipts.isEmpty
                        ? const Center(
                            child: Text('No POS receipts recorded yet.'),
                          )
                        : ListView.builder(
                            itemCount: receipts.length,
                            itemBuilder: (context, i) {
                              final r = receipts[i];
                              return Card(
                                child: ListTile(
                                  title: Text(
                                    '${r.receiptNumber} \u2022 ${widget.store.formatMoney(r.finalTotalUGX)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${r.customerName} \u2022 ${r.paymentMethod.displayName} \u2022 ${DateFormat('dd MMM HH:mm').format(r.createdAt)}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.print,
                                          color: TmgColors.primaryNavy,
                                        ),
                                        tooltip: 'Print Receipt',
                                        onPressed: () {
                                          CustomerDeliveryIntelligenceEngine.recordOutboundDelivery(
                                            businessId:
                                                widget.store.activeBusiness.id,
                                            branchId: r.branchId,
                                            customerId: r.customerId ?? 'GUEST',
                                            recipient: r.customerName,
                                            channel: 'PDF',
                                            templateUsed: 'RECEIPT',
                                            actorRole:
                                                widget.store.currentUserRole ??
                                                'WORKER',
                                            actorName: r.cashierName,
                                            customAuditEvent:
                                                'CUSTOMER_RECEIPT_PRINTED',
                                          );
                                          ReceiptPrintService.printReceiptPdf(
                                            business:
                                                widget.store.activeBusiness,
                                            receipt: r,
                                          );
                                        },
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.visibility,
                                          color: TmgColors.statusGreen,
                                        ),
                                        tooltip: 'View Receipt',
                                        onPressed: () =>
                                            showReceiptPreviewSheet(
                                              context,
                                              widget.store,
                                              r,
                                            ),
                                      ),
                                      if (r.status == ReceiptStatus.completed)
                                        IconButton(
                                          key: Key(
                                            'return_receipt_btn_${r.id}',
                                          ),
                                          icon: const Icon(
                                            Icons.assignment_return,
                                            color: TmgColors.executiveGreen,
                                          ),
                                          tooltip: 'Return / Refund',
                                          onPressed: () => _showReturnDialog(r),
                                        ),
                                      if (r.status == ReceiptStatus.completed)
                                        IconButton(
                                          key: Key('void_receipt_btn_${r.id}'),
                                          icon: const Icon(
                                            Icons.block,
                                            color: TmgColors.statusRed,
                                          ),
                                          tooltip: 'Void Receipt',
                                          onPressed: () {
                                            final reasonCtrl =
                                                TextEditingController();
                                            final pinCtrl =
                                                TextEditingController();
                                            String? err;
                                            showDialog<void>(
                                              context: context,
                                              builder: (dCtx) => StatefulBuilder(
                                                builder: (dCtx, setD) => AlertDialog(
                                                  title: Text(
                                                    'Void Receipt • ${r.receiptNumber}',
                                                  ),
                                                  content: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      TextField(
                                                        controller: reasonCtrl,
                                                        decoration:
                                                            const InputDecoration(
                                                              labelText: 'Void Reason *',
                                                              border:
                                                                  OutlineInputBorder(),
                                                              isDense: true,
                                                            ),
                                                      ),
                                                      if (widget
                                                              .store
                                                              .currentUserRole ==
                                                          'WORKER') ...[
                                                        const SizedBox(
                                                          height: 8,
                                                        ),
                                                        TextField(
                                                          controller: pinCtrl,
                                                          maxLength: 4,
                                                          keyboardType:
                                                              TextInputType
                                                                  .number,
                                                          obscureText: true,
                                                          decoration:
                                                              const InputDecoration(
                                                                labelText: 'Supervisor / Owner PIN *',
                                                                border:
                                                                    OutlineInputBorder(),
                                                                isDense: true,
                                                              ),
                                                        ),
                                                      ],
                                                      if (err != null) ...[
                                                        const SizedBox(
                                                          height: 6,
                                                        ),
                                                        Text(
                                                          err!,
                                                          style:
                                                              const TextStyle(
                                                                color: TmgColors
                                                                    .statusRed,
                                                                fontSize: 12,
                                                              ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(dCtx),
                                                      child: const Text(
                                                        'Cancel',
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      style:
                                                          FilledButton.styleFrom(
                                                            backgroundColor:
                                                                TmgColors
                                                                    .statusRed,
                                                          ),
                                                      onPressed: () {
                                                        if (reasonCtrl.text
                                                            .trim()
                                                            .isEmpty) {
                                                          setD(
                                                            () => err = 'Void reason is required.',
                                                          );
                                                          return;
                                                        }
                                                        final res = widget.store
                                                            .voidPosReceipt(
                                                              receiptId: r.id,
                                                              reason: reasonCtrl
                                                                  .text
                                                                  .trim(),
                                                              supervisorPin:
                                                                  pinCtrl.text
                                                                      .trim(),
                                                            );
                                                        if (res != null) {
                                                          setD(() => err = res);
                                                          return;
                                                        }
                                                        Navigator.pop(dCtx);
                                                        setState(() {});
                                                        ScaffoldMessenger.of(
                                                          context,
                                                        ).showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              'Receipt ${r.receiptNumber} voided.',
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                      child: const Text(
                                                        'Confirm Void',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        )
                                      else
                                        Chip(
                                          label: Text(
                                            r.status.name.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                  onTap: () => showReceiptPreviewSheet(
                                    context,
                                    widget.store,
                                    r,
                                  ),
                                ),
                              );
                            },
                          ))
                  : (effectiveTab == 1
                        ? (customers.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No matching customers in this filter.',
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: customers.length,
                                  itemBuilder: (context, i) {
                                    final c = customers[i];
                                    final daysOut = _daysOutstanding(c);
                                    final risk = _riskLabel(c);
                                    return Card(
                                      color: c.creditBalanceUGX > 0
                                          ? const Color(0xFFFFF8E1)
                                          : null,
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor:
                                              c.creditBalanceUGX > 0
                                              ? Colors.deepOrange
                                              : TmgColors.primaryNavy,
                                          child: Text(
                                            c.name.isNotEmpty
                                                ? c.name[0].toUpperCase()
                                                : 'C',
                                            style: const TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          '${c.name}${c.phone.isNotEmpty ? " (${c.phone})" : ""}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Text(
                                          c.creditBalanceUGX > 0
                                              ? 'Balance: ${widget.store.formatMoney(c.creditBalanceUGX)} \u2022 Outstanding: ${daysOut}d \u2022 Risk: $risk\nLast Visit: ${DateFormat('dd MMM yyyy').format(c.lastVisitAt)} \u2022 Total Paid: ${widget.store.formatMoney(c.totalSpentUGX)}'
                                              : 'Visits: ${c.visitCount} \u2022 Total Paid: ${widget.store.formatMoney(c.totalSpentUGX)} \u2022 Status: Settled',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: c.creditBalanceUGX > 0
                                                ? Colors.deepOrange.shade900
                                                : Colors.black87,
                                            fontWeight: c.creditBalanceUGX > 0
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                          ),
                                        ),
                                        isThreeLine: c.creditBalanceUGX > 0,
                                        trailing: c.creditBalanceUGX > 0
                                            ? ElevatedButton.icon(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      TmgColors.executiveGreen,
                                                  foregroundColor: Colors.white,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 6,
                                                      ),
                                                ),
                                                onPressed: () =>
                                                    _showCollectCreditDialog(c),
                                                icon: const Icon(
                                                  Icons.payments,
                                                  size: 15,
                                                ),
                                                label: const Text(
                                                  'Collect',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              )
                                            : const Icon(Icons.history),
                                        onTap: () => setState(() {
                                          _selectedCustomerId = c.id;
                                          _tab = 0;
                                        }),
                                      ),
                                    );
                                  },
                                ))
                        : Builder(
                            builder: (context) {
                              final bizId = widget.store.activeBusiness.id;
                              final stats =
                                  CustomerDeliveryIntelligenceEngine.deliveryAnalyticsForBusiness(
                                    bizId,
                                  );
                              final entries =
                                  CustomerDeliveryIntelligenceEngine.ledgerForBusiness(
                                    bizId,
                                  );
                              return ListView(
                                children: [
                                  Card(
                                    color: TmgColors.primaryNavy,
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'CUSTOMER ACTION LOG - DELIVERY NOT CONFIRMED',
                                            style: TextStyle(
                                              color: TmgColors.accentGold,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 12,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 12,
                                            runSpacing: 6,
                                            children: [
                                              Text(
                                                'Actions Today: ${stats['messagesToday']}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                'WhatsApp Actions: ${stats['whatsappSent']}',
                                                style: const TextStyle(
                                                  color: Colors.greenAccent,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                'SMS Actions: ${stats['smsSent']}',
                                                style: const TextStyle(
                                                  color: Colors.cyanAccent,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                'PDF Actions: ${stats['pdfReceipts']}',
                                                style: const TextStyle(
                                                  color: Colors.amberAccent,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                'Logged Failure Rate: ${stats['failedDeliveryPercent']}%',
                                                style: const TextStyle(
                                                  color: Colors.orangeAccent,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                'Synthetic Latency (demo): ${stats['avgDeliveryMs']}ms',
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          const Text(
                                            'Local action records only. WhatsApp/SMS delivery is not confirmed; latency is simulated.',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (entries.isEmpty)
                                    const Card(
                                      child: Padding(
                                        padding: EdgeInsets.all(14),
                                        child: Text(
                                          'No local customer action records yet. External delivery confirmation is not connected.',
                                        ),
                                      ),
                                    )
                                  else
                                    ...entries
                                        .take(25)
                                        .map(
                                          (m) => Card(
                                            child: ListTile(
                                              dense: true,
                                              leading: Icon(
                                                m.channel == 'WHATSAPP'
                                                    ? Icons.chat
                                                    : (m.channel == 'PDF'
                                                          ? Icons.picture_as_pdf
                                                          : Icons.sms),
                                                color: m.status == 'FAILED'
                                                    ? TmgColors.statusRed
                                                    : TmgColors.primaryNavy,
                                                size: 18,
                                              ),
                                              title: Text(
                                                '${m.channel} \u2022 ${m.templateUsed} -> ${m.recipient}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              subtitle: Text(
                                                "Device: ${m.device} \u2022 By: ${m.actorName} (${m.actorRole}) \u2022 Status: ${m.status == 'FAILED' ? 'ACTION FAILED' : 'ACTION LOGGED - DELIVERY NOT CONFIRMED'} • Synthetic latency: ${m.latencyMs}ms",
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                ],
                              );
                            },
                          )),
            ),
          ],
        ),
      ),
    );
  }
}
