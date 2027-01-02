// F5 family: docs/families/F5.md
import '../../services/security/tmg_workspace_authorization_service.dart';
import '../../core/utils/country_dial_service.dart';
import '../../widgets/country_phone_field.dart';
import '../../services/pos/pos_receipt_security_service.dart';
import '../../services/pos/pos_held_order_store.dart';
import '../../core/utils/product_photo_helper.dart';
import '../../services/analytics/dashboard_intelligence_engine.dart';
import '../../services/enterprise/enterprise_p2_engine.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/business_types.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tmg_breakpoints.dart';
import '../../core/widgets/tmg_state_views.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_en.dart';
import '../../models/business_model.dart';
import '../../models/message_model.dart';
import '../../models/pos_receipt_model.dart';
import '../../services/offline/tmg_store.dart';
import '../../widgets/barcode_scanner_sheet.dart';
import '../../widgets/receipt_preview_sheet.dart';
import '../../widgets/tmg_chat_box.dart';
import '../../widgets/tmg_messenger.dart';
import '../device_intelligence/widgets/repair_job_ticket_sheet.dart';
import '../telecom_counter/telecom_counter_service.dart';
import '../telecom_counter/telecom_counter_sheet.dart';
import '../../widgets/tmg_ai_copilot_sheet.dart';
import '../sectors/agriculture_workspace_screen.dart';
import '../sectors/fuel_workspace_screen.dart';
import '../sectors/logistics_workspace_screen.dart';
import '../sectors/pharmacy_workspace_screen.dart';
import '../sectors/restaurant_workspace_screen.dart';
import '../sectors/school_workspace_screen.dart';
import '../sectors/service_workspace_screen.dart';
import '../sectors/trade_workspace_screen.dart';
import '../sacco/sacco_management_screen.dart';
import '../rentals/rental_management_screen.dart';
import '../water/water_collector_sheet_screen.dart';
import '../water/water_meter_scanner_screen.dart';
import '../water/water_repair_tickets_screen.dart';
import 'pos_receipts_customers_sheet.dart';

enum _TerminalOperation {
  receipts,
  repairJobs,
  telecomCounter,
  signDocument,
  shiftTools,
}

AppLocalizations _terminalLocalizations(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    AppLocalizationsEn();

class WorkerTerminalScreen extends StatefulWidget {
  final TmgStore store;
  const WorkerTerminalScreen({super.key, required this.store});
  @override
  State<WorkerTerminalScreen> createState() => _WorkerTerminalScreenState();
}

class _WorkerTerminalScreenState extends State<WorkerTerminalScreen> {
  String _branchId = '';
  final _pinCtrl = TextEditingController();
  final _pinFocusNode = FocusNode();
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _scrollCtrl = ScrollController();
  final List<Map<String, dynamic>> _heldOrders = [];
  final _expCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  final _discountLabelCtrl = TextEditingController();
  final _taxRateCtrl = TextEditingController();
  String? _posCustomerCountryIso;
  bool _taxInclusive = false;
  final _customerNameCtrl = TextEditingController();
  final _customerPhoneCtrl = TextEditingController();
  String _selectedCategory = 'ALL';
  String _discountType = 'UGX';
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  bool _splitPayment = false;
  PaymentMethod _splitMethod = PaymentMethod.mtnMomo;
  final _splitAmountCtrl = TextEditingController();
  final _tenderedCtrl = TextEditingController();
  bool _unlocked = false;
  bool _revealPosUnlockPin = false;
  String _workerName = '';
  String _workerId = '';
  final DateTime _terminalOpenedAt = DateTime.now();
  @override
  void initState() {
    super.initState();
    final branches = widget.store.activeBusiness.branches;
    final sessionBranchId = widget.store.loggedInBranchId?.trim() ?? '';
    if (sessionBranchId.isNotEmpty &&
        branches.any((branch) => branch.id == sessionBranchId)) {
      _branchId = sessionBranchId;
    } else if (branches.length == 1) {
      _branchId = branches.single.id;
    }
    if (_branchId.isNotEmpty) {
      PosHeldOrderStore.load(widget.store.activeBusiness.id, _branchId).then((
        orders,
      ) {
        if (mounted && orders.isNotEmpty) {
          setState(() => _heldOrders.addAll(orders));
        }
      });
    }
  }

  void _persistHeld() => PosHeldOrderStore.save(
    widget.store.activeBusiness.id,
    _branchId,
    _heldOrders,
  );
  bool _loggedTerminalOpen = false;
  @override
  void dispose() {
    DashboardTelemetryEngine.recordSessionDuration(
      businessId: widget.store.activeBusiness.id,
      branchId: _branchId,
      actorRole: 'WORKER',
      durationMs: DateTime.now().difference(_terminalOpenedAt).inMilliseconds,
      interactionsCount: 1,
    );
    _pinCtrl.dispose();
    _pinFocusNode.dispose();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _scrollCtrl.dispose();
    _expCtrl.dispose();
    _discountCtrl.dispose();
    _discountLabelCtrl.dispose();
    _taxRateCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    super.dispose();
  }

  bool _isCheckingOut = false;

  Future<void> _handleTerminalOperation(
    BuildContext context,
    _TerminalOperation operation,
    BranchModel branch,
    BusinessModel biz,
  ) async {
    switch (operation) {
      case _TerminalOperation.receipts:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => PosReceiptsAndCustomersSheet(
            store: widget.store,
            branchId: branch.id,
          ),
        );
        break;
      case _TerminalOperation.repairJobs:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) =>
              RepairJobTicketSheet(store: widget.store, branchId: branch.id),
        );
        break;
      case _TerminalOperation.telecomCounter:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => TelecomCounterSheet(
            store: widget.store,
            branchId: branch.id,
            onAddToPosCart: (item) => widget.store.addToCart(item, 1),
          ),
        );
        break;
      case _TerminalOperation.signDocument:
        _showSignAndRouteDialog(context, biz);
        break;
      case _TerminalOperation.shiftTools:
        _openPosShiftMenu(context, branch, biz);
        break;
    }
  }

  void _showSignAndRouteDialog(BuildContext context, BusinessModel biz) {
    final titleCtrl = TextEditingController(
      text: 'Shift Handover & Cash Reconciliation',
    );
    final sigCtrl = TextEditingController(text: _workerName);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Worker Digital Signature & Approval Routing'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Document Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: sigCtrl,
              decoration: const InputDecoration(
                labelText: 'Digital Signature / Full Name',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              EnterpriseP2Engine.submitSignedDocumentFromWorker(
                businessId: biz.id,
                title: titleCtrl.text.trim().isEmpty
                    ? 'Branch Shift Report'
                    : titleCtrl.text.trim(),
                category: 'Branch Operations',
                workerName: _workerName.isEmpty ? 'Branch Worker' : _workerName,
                signatureText: sigCtrl.text.trim().isEmpty
                    ? 'PIN-Verified'
                    : sigCtrl.text.trim(),
              );
              Navigator.pop(ctx);
              TmgMessenger.info(
                context,
                'Signed document routed to Business Owner approval queue!',
              );
            },
            child: const Text('Sign & Route'),
          ),
        ],
      ),
    );
  }

  Future<void> _openSectorQuickAction(
    BuildContext context,
    BusinessTypeConfig config,
    BranchModel branch,
    String action,
  ) async {
    final type = widget.store.activeBusiness.businessType;
    final normalizedAction = action.toLowerCase();
    if (type == BusinessType.retail || type == BusinessType.custom) {
      if (normalizedAction.contains('receipt') ||
          normalizedAction.contains('statement')) {
        await _handleTerminalOperation(
          context,
          _TerminalOperation.receipts,
          branch,
          widget.store.activeBusiness,
        );
        return;
      }
      if (normalizedAction.contains('shift')) {
        _openPosShiftMenu(context, branch, widget.store.activeBusiness);
        return;
      }
      if (normalizedAction.contains('held')) {
        if (_scrollCtrl.hasClients) {
          await _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
        return;
      }
      if (normalizedAction.contains('barcode')) {
        _searchFocusNode.requestFocus();
        return;
      }
      TmgMessenger.error(
        context,
        _terminalLocalizations(context)
            .posActionUnavailable(config.terminalName),
      );
      return;
    }

    final Widget destination = switch (type) {
      BusinessType.pharmacy => PharmacyWorkspaceScreen(store: widget.store),
      BusinessType.restaurant => RestaurantWorkspaceScreen(store: widget.store),
      BusinessType.hardware => TradeWorkspaceScreen(
        store: widget.store,
        title: config.terminalName,
      ),
      BusinessType.service => ServiceWorkspaceScreen(store: widget.store),
      BusinessType.water =>
        normalizedAction.contains('meter')
            ? WaterMeterScannerScreen(store: widget.store)
            : normalizedAction.contains('repair')
            ? WaterRepairTicketsScreen(store: widget.store)
            : WaterCollectorSheetScreen(store: widget.store),
      BusinessType.rentals => RentalManagementScreen(store: widget.store),
      BusinessType.sacco => SaccoManagementScreen(store: widget.store),
      BusinessType.school => SchoolWorkspaceScreen(store: widget.store),
      BusinessType.fuel => FuelWorkspaceScreen(store: widget.store),
      BusinessType.agriculture => AgricultureWorkspaceScreen(
        store: widget.store,
      ),
      BusinessType.logistics => LogisticsWorkspaceScreen(store: widget.store),
      BusinessType.retail || BusinessType.custom => throw StateError(
        'Retail and custom actions must be handled above.',
      ),
    };
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => destination));
  }

  Future<void> _executeVerifiedCheckout({
    required BuildContext context,
    required BusinessModel biz,
    required BranchModel branch,
    required double finalPayable,
    required double discountUGX,
    required double rawDiscountVal,
    required double taxRatePercent,
    bool refocusSearchAfter = false,
  }) async {
    if (_isCheckingOut) return;
    if (biz.isBlocked || biz.isViewOnlyLocked) {
      if (context.mounted) {
        TmgMessenger.error(
          context,
          'Checkout unavailable: Workspace is suspended or view-only locked.',
        );
      }
      return;
    }

    setState(() => _isCheckingOut = true);
    try {
      if (_paymentMethod.isCredit) {
        String? approvalPin;
        if (finalPayable > widget.store.creditApprovalLimit &&
            widget.store.currentUserRole == 'WORKER') {
          final pinCtrl = TextEditingController();
          try {
            approvalPin = await showDialog<String>(
              context: context,
              builder: (dCtx) => AlertDialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 18,
                ),
                title: const Text('Supervisor / Owner Credit Approval'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Credit total (${widget.store.formatMoney(finalPayable)}) exceeds limit (${widget.store.formatMoney(widget.store.creditApprovalLimit)}). Enter Supervisor or Owner 4-digit PIN:',
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('pos_credit_approval_pin_field'),
                        controller: pinCtrl,
                        autofocus: true,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        obscureText: true,
                        onSubmitted: (_) =>
                            Navigator.pop(dCtx, pinCtrl.text.trim()),
                        decoration: const InputDecoration(
                          labelText: '4-Digit Approval PIN *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(dCtx, pinCtrl.text.trim()),
                    child: const Text('Approve'),
                  ),
                ],
              ),
            );
          } finally {
            pinCtrl.dispose();
          }
          if (!context.mounted) return;
        }
        final creditErr = widget.store.validateCreditCheckout(
          branchId: branch.id,
          amount: finalPayable,
          customerName: _customerNameCtrl.text,
          customerPhone: _customerPhoneCtrl.text,
          approvalPin: approvalPin,
        );
        if (creditErr != null) {
          TmgMessenger.error(context, creditErr);
          return;
        }
      }

      final tenderedCash = double.tryParse(_tenderedCtrl.text) ?? 0;
      final splitSecond = double.tryParse(_splitAmountCtrl.text) ?? 0;
      final cashDue = _splitPayment
          ? (_paymentMethod == PaymentMethod.cash
                ? finalPayable - splitSecond
                : (_splitMethod == PaymentMethod.cash ? splitSecond : 0.0))
          : (_paymentMethod == PaymentMethod.cash ? finalPayable : 0.0);
      if (cashDue > 0 &&
          _tenderedCtrl.text.trim().isNotEmpty &&
          tenderedCash < cashDue) {
        if (context.mounted) {
          TmgMessenger.error(
            context,
            'Cash tendered is less than cash due (${widget.store.formatMoney(cashDue)}).',
          );
        }
        return;
      }
      List<PaymentTender> tenders = const [];
      if (_splitPayment) {
        final second = double.tryParse(_splitAmountCtrl.text) ?? 0;
        if (_paymentMethod.isCredit ||
            _splitMethod.isCredit ||
            _splitMethod == _paymentMethod ||
            second <= 0 ||
            second >= finalPayable) {
          if (context.mounted) {
            TmgMessenger.error(
              context,
              'Split: pick two different non-credit methods and enter the second amount (less than total).',
            );
          }
          return;
        }
        tenders = [
          PaymentTender(method: _paymentMethod, amount: finalPayable - second),
          PaymentTender(method: _splitMethod, amount: second),
        ];
      }
      final exp = double.tryParse(_expCtrl.text) ?? 0;
      final receipt = widget.store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: _workerName,
        cashierUserId: _workerId.isEmpty ? null : _workerId,
        cashierEmployeeId: _workerId.isEmpty ? null : _workerId,
        paymentMethod: _paymentMethod,
        paymentTenders: tenders,
        customerName: _customerNameCtrl.text.trim().isEmpty
            ? 'Walk-in ${(BusinessTypeConfig.configs[biz.businessType] ?? BusinessTypeConfig.configs[BusinessType.retail]!).customerLabel}'
            : _customerNameCtrl.text.trim(),
        customerPhone: _customerPhoneCtrl.text.trim(),
        discountUGX: discountUGX,
        discountLabel: _discountLabelCtrl.text.trim().isEmpty
            ? (_discountType == 'PERCENT' && rawDiscountVal > 0
                  ? '${rawDiscountVal.toStringAsFixed(0)}% Off'
                  : 'Promo')
            : _discountLabelCtrl.text.trim(),
        expensesUGX: exp,
        taxRatePercent: taxRatePercent,
        taxInclusive: _taxInclusive,
      );

      if (receipt == null) {
        final decision = TmgWorkspaceAuthorizationService.evaluateWorkspace(
          biz,
        );
        final reason = !decision.canCreateTransactions
            ? (decision.denialReason.isNotEmpty
                  ? decision.denialReason
                  : 'Workspace license requires renewal.')
            : (widget.store.cart.isEmpty
                  ? 'Cart is empty.'
                  : 'Checkout could not be completed. Check stock and workspace status.');
        if (context.mounted) {
          TmgMessenger.error(context, 'Checkout unavailable: $reason');
        }
        return;
      }

      _expCtrl.clear();
      _discountCtrl.clear();
      _discountLabelCtrl.clear();
      _customerNameCtrl.clear();
      _customerPhoneCtrl.clear();
      _splitAmountCtrl.clear();
      _tenderedCtrl.clear();
      setState(() {
        _paymentMethod = PaymentMethod.cash;
        _splitPayment = false;
      });
      if (refocusSearchAfter) {
        _searchFocusNode.requestFocus();
      }
      if (context.mounted && widget.store.autoShowReceiptAfterSale) {
        showReceiptPreviewSheet(context, widget.store, receipt);
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingOut = false);
      } else {
        _isCheckingOut = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    if (!_loggedTerminalOpen) {
      _loggedTerminalOpen = true;
      DashboardTelemetryEngine.recordDashboardOpen(
        businessId: biz.id,
        branchId: _branchId,
        actorRole: 'WORKER',
        sector: biz.businessType.name,
      );
    }
    final config =
        (BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!);
    BranchModel? resolvedBranch;
    for (final candidate in biz.branches) {
      if (candidate.id == _branchId) {
        resolvedBranch = candidate;
        break;
      }
    }
    if (resolvedBranch == null) {
      final l10n = _terminalLocalizations(context);
      return Center(
        child: TmgPermissionDeniedState(
          title: config.branchLabel,
          message: l10n.posNoAssignedBranch,
        ),
      );
    }
    final branch = resolvedBranch;
    if (!_unlocked) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${config.terminalName} \u2022 ${config.title.toUpperCase()}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            'Enter your 4-digit PIN to begin at ${branch.name}.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('pos_unlock_pin_field'),
            controller: _pinCtrl,
            focusNode: _pinFocusNode,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 4,
            obscureText: !_revealPosUnlockPin,
            onSubmitted: (_) {
              final entered = _pinCtrl.text.trim();
              final w = branch.workers.where((x) => x.verifyPin(entered));
              if (w.isEmpty) {
                TmgMessenger.error(context, 'Wrong PIN for ${branch.name}!');
                _pinFocusNode.requestFocus();
                return;
              }
              setState(() {
                _unlocked = true;
                _workerName = w.first.name;
                _workerId = w.first.id;
                _pinCtrl.clear();
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _unlocked) {
                  _searchFocusNode.requestFocus();
                }
              });
            },
            decoration: InputDecoration(
              labelText: '${config.staffLabel} 4-Digit PIN',
              counterText: '',
              suffixIcon: IconButton(
                tooltip: _revealPosUnlockPin
                    ? _terminalLocalizations(context).posHidePin
                    : _terminalLocalizations(context).posShowPin,
                icon: Icon(
                  _revealPosUnlockPin ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  setState(() => _revealPosUnlockPin = !_revealPosUnlockPin);
                  _pinFocusNode.requestFocus();
                },
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            key: const Key('pos_unlock_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            onPressed: () {
              final entered = _pinCtrl.text.trim();
              final w = branch.workers.where((x) => x.verifyPin(entered));
              if (w.isEmpty) {
                TmgMessenger.error(context, 'Wrong PIN for ${branch.name}!');
                _pinFocusNode.requestFocus();
                return;
              }
              setState(() {
                _unlocked = true;
                _workerName = w.first.name;
                _workerId = w.first.id;
                _pinCtrl.clear();
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _unlocked) {
                  _searchFocusNode.requestFocus();
                }
              });
            },
            icon: const Icon(Icons.lock_open),
            label: Text('Unlock ${config.terminalName}'),
          ),
        ],
      );
    }
    final branchItems = widget.store.itemsForBranch(branch.id);
    final categories = {'ALL', ...branchItems.map((i) => i.category)};
    final activeCategory = categories.contains(_selectedCategory)
        ? _selectedCategory
        : 'ALL';
    final visibleItems = branchItems.where((it) {
      if (activeCategory != 'ALL' && it.category != activeCategory) {
        return false;
      }
      final q = _searchCtrl.text.trim().toLowerCase();
      if (q.isNotEmpty) {
        return it.name.toLowerCase().contains(q) ||
            (it.barcode ?? '').toLowerCase().contains(q) ||
            it.category.toLowerCase().contains(q);
      }
      return true;
    }).toList();
    final cartItems = widget.store.cart;
    final subtotal = widget.store.cartTotal;
    final rawDiscountVal = double.tryParse(_discountCtrl.text) ?? 0;
    final discountUGX = widget.store.calculateDiscountForCart(
      type: _discountType,
      value: rawDiscountVal,
    );
    final taxRatePercent = (double.tryParse(_taxRateCtrl.text.trim()) ?? 0.0)
        .clamp(0.0, 100.0);
    final taxBreakdown = PosReceiptSecurityService.calculateTaxBreakdown(
      netAfterDiscount: (subtotal - discountUGX).clamp(0.0, double.infinity),
      taxRatePercent: taxRatePercent,
      taxInclusive: _taxInclusive,
    );
    final finalPayable = taxBreakdown.grossTotal;
    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = _terminalLocalizations(context);
        final scheme = Theme.of(context).colorScheme;
        final wide = constraints.maxWidth >= TmgBreakpoints.expanded;
        final isPhone = constraints.maxWidth < TmgBreakpoints.medium;
        final headerChildren = <Widget>[
          if (isPhone)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${biz.businessName} \u2022 ${branch.name} \u2022 ${config.staffLabel}: $_workerName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  '${config.terminalName} \u2022 ${widget.store.isCloudConnected ? 'Online' : 'Offline'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!isPhone)
                SizedBox(
                  width: (constraints.maxWidth * 0.42).clamp(240.0, 520.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${biz.businessName} \u2022 ${branch.name} \u2022 ${config.staffLabel}: $_workerName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        '${config.terminalName} \u2022 ${config.title} (${branch.openTime} - ${branch.closeTime}) \u2022 ${widget.store.isCloudConnected ? 'Online' : 'Offline'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              PopupMenuButton<_TerminalOperation>(
                tooltip: 'Shift & ${config.branchLabel} Tools',
                onSelected: (operation) =>
                    _handleTerminalOperation(context, operation, branch, biz),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _TerminalOperation.receipts,
                    child: Text(
                      '${config.invoiceLabel}s & ${config.customerLabel} History',
                    ),
                  ),
                  if (config.supportsRepairJobs)
                    const PopupMenuItem(
                      value: _TerminalOperation.repairJobs,
                      child: Text('Repair Job Tickets & Spare Parts'),
                    ),
                  if (TelecomCounterService.isEnabledForBusiness(
                    businessId: widget.store.activeBusiness.id,
                    businessType: widget.store.activeBusiness.businessType,
                  ))
                    const PopupMenuItem(
                      value: _TerminalOperation.telecomCounter,
                      child: Text('Airtime, Data Combos & Roaming'),
                    ),
                  const PopupMenuItem(
                    value: _TerminalOperation.signDocument,
                    child: Text('Sign & Route Document'),
                  ),
                  PopupMenuItem(
                    value: _TerminalOperation.shiftTools,
                    child: Text('Shift & ${config.branchLabel} Tools'),
                  ),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.more_horiz),
                ),
              ),
              TextButton.icon(
                key: const Key('pos_ai_assistant_button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
                icon: const Icon(Icons.auto_awesome),
                label: Text(l10n.shellAiCopilot),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => TmgAiCopilotSheet(store: widget.store),
                ),
              ),
              TextButton.icon(
                key: const Key('pos_worker_account_button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
                icon: const Icon(Icons.manage_accounts_outlined),
                label: Text('${config.staffLabel} ${l10n.shellSettings}'),
                onPressed: () => _openWorkerAccountSettingsSheet(
                  context,
                  branch,
                  biz,
                  config,
                ),
              ),
              TextButton.icon(
                key: const Key('pos_lock_terminal_button'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
                onPressed: () {
                  setState(() {
                    _unlocked = false;
                    _workerName = '';
                    _workerId = '';
                  });
                },
                icon: const Icon(Icons.lock, size: 16),
                label: const Text('Lock'),
              ),
            ],
          ),
          if (config.sectorQuickActions.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (index, action)
                    in config.sectorQuickActions.take(3).indexed)
                  ActionChip(
                    key: Key('pos_sector_action_$index'),
                    avatar: const Icon(Icons.bolt_outlined, size: 18),
                    label: Text(action),
                    onPressed: () =>
                        _openSectorQuickAction(context, config, branch, action),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final scanned = await showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const BarcodeScannerSheet(),
                    );
                    if (scanned == null ||
                        scanned.isEmpty ||
                        !context.mounted) {
                      return;
                    }
                    final found = widget.store.findByBarcodeForBranch(
                      scanned,
                      branch.id,
                    );
                    if (found == null) {
                      TmgMessenger.error(
                        context,
                        'Barcode "$scanned" not found in ${branch.name}. Use Quick Add ${config.itemLabel} below!',
                      );
                      return;
                    }
                    if (found.isOutOfStock) {
                      TmgMessenger.error(
                        context,
                        '${found.name} is OUT OF STOCK!',
                      );
                      return;
                    }
                    widget.store.addToCart(found, 1);
                  },
                  icon: const Icon(Icons.qr_code_scanner, size: 20),
                  label: Text('Scan ${config.itemLabel} barcode'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () =>
                      _showQuickCustomSaleDialog(context, branch, config),
                  icon: const Icon(Icons.edit_note, size: 20),
                  label: Text('+ Quick Add ${config.itemLabel}'),
                ),
              ),
            ],
          ),
        ];
        final searchChildren = <Widget>[
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              hintText:
                  'Type ${config.itemLabel.toLowerCase()} name or barcode to filter...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: l10n.posClearSearch,
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _searchCtrl.clear()),
                    )
                  : null,
              filled: true,
              fillColor: scheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.primary, width: 1.5),
              ),
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (raw) {
              final code = raw.trim();
              if (code.isEmpty) return;
              final found = widget.store.findByBarcodeForBranch(
                code,
                branch.id,
              );
              if (found != null && !found.isOutOfStock) {
                widget.store.addToCart(found, 1);
                _searchCtrl.clear();
                setState(() {});
                _searchFocusNode.requestFocus();
                TmgMessenger.success(context, 'Scanned +1 ${found.name}');
              }
            },
          ),
          if (categories.length > 2) ...[
            const SizedBox(height: 8),
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  TmgColors.transparent,
                  TmgColors.textPrimary,
                  TmgColors.textPrimary,
                  TmgColors.transparent,
                ],
                stops: [0.0, 0.02, 0.98, 1.0],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: categories.map((cat) {
                    final sel = activeCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        selectedColor: scheme.primary,
                        label: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: sel
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        selected: sel,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ];
        final gridChildren = <Widget>[
          const SizedBox(height: 10),
          if (visibleItems.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'No ${config.itemLabel} matches your search in ${branch.name}. Tap "+ Quick Add ${config.itemLabel}" above to record one manually.',
                ),
              ),
            )
          else
            GridView.builder(
              key: const Key('pos_catalog_grid'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleItems.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                mainAxisExtent: 242,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final item = visibleItems[index];
                final out = item.isOutOfStock;
                final low = item.trackStock && item.isLowStock && !out;
                final inCartQty = cartItems
                    .where((c) => c.item.id == item.id)
                    .fold<int>(0, (s, c) => s + c.quantity);
                final badgeLabel = out
                    ? 'OUT OF ${config.stockLabel.toUpperCase()}'
                    : low
                    ? '${config.stockLabel.toUpperCase()} LOW: ${item.stockQty}'
                    : item.trackStock
                    ? '${item.stockQty} ${config.stockLabel.toUpperCase()}'
                    : 'SERVICE';
                final badgeColor = out
                    ? TmgColors.statusRed
                    : low
                    ? TmgColors.warning
                    : item.trackStock
                    ? TmgColors.statusGreen
                    : TmgColors.info;
                return Card(
                  color: scheme.surface,
                  elevation: 2,
                  shadowColor: scheme.shadow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: inCartQty > 0
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: inCartQty > 0 ? 1.5 : 1.0,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: out ? null : () => widget.store.addToCart(item, 1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Stack(
                          children: [
                            Container(
                              height: 84,
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(14),
                                ),
                              ),
                              child: Center(
                                child: ProductPhotoHelper.buildThumbnail(
                                  item.imageUrl,
                                  size: 68,
                                  itemName: item.name,
                                  category: item.category,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surface,
                                  border: Border.all(
                                    color: badgeColor.withValues(alpha: 0.5),
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: badgeColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  item.category.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurfaceVariant,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    height: 1.15,
                                  ),
                                ),
                                const Spacer(),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    widget.store.formatMoney(
                                      item.sellingPriceUGX,
                                    ),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (inCartQty == 0)
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: scheme.primary,
                                      foregroundColor: scheme.onPrimary,
                                      minimumSize: const Size(48, 48),
                                      padding: EdgeInsets.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: out
                                        ? null
                                        : () => widget.store.addToCart(item, 1),
                                    child: Text(
                                      out
                                          ? 'Out of ${config.stockLabel}'
                                          : '+ Add ${config.itemLabel}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: scheme.primary,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: InkWell(
                                            onTap: () => widget.store
                                                .removeFromCart(item.id),
                                            child: Semantics(
                                              button: true,
                                              label: l10n.posDecreaseQuantity,
                                              child: SizedBox(
                                                height: 48,
                                                child: Icon(
                                                  Icons.remove,
                                                  color: scheme.onPrimary,
                                                  size: 20,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 36,
                                          child: Text(
                                            '$inCartQty',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: scheme.onPrimary,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: InkWell(
                                            onTap:
                                                item.trackStock &&
                                                    inCartQty >= item.stockQty
                                                ? null
                                                : () => widget.store.addToCart(
                                                    item,
                                                    1,
                                                  ),
                                            child: Semantics(
                                              button: true,
                                              label: l10n.posIncreaseQuantity,
                                              child: SizedBox(
                                                height: 48,
                                                child: Icon(
                                                  Icons.add,
                                                  color: scheme.onPrimary,
                                                  size: 20,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ];
        final cartChildren = <Widget>[
          Card(
            color: scheme.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Text(
                        '${config.terminalName.toUpperCase()} CART (${cartItems.length})',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (_heldOrders.isNotEmpty)
                        ActionChip(
                          avatar: Icon(
                            Icons.play_arrow,
                            size: 16,
                            color: scheme.onSurface,
                          ),
                          label: Text(
                            'Recall Held (${_heldOrders.length})',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () async {
                            final picked = await showDialog<int>(
                              context: context,
                              builder: (dCtx) => StatefulBuilder(
                                builder: (dCtx, setD) => AlertDialog(
                                  title: const Text('Held Orders'),
                                  content: SizedBox(
                                    width: 360,
                                    child: _heldOrders.isEmpty
                                        ? const Text('No held orders.')
                                        : ListView.builder(
                                            shrinkWrap: true,
                                            itemCount: _heldOrders.length,
                                            itemBuilder: (_, i) {
                                              final h = _heldOrders[i];
                                              final items =
                                                  (h['items'] as List? ?? []);
                                              final qty = items.fold<int>(
                                                0,
                                                (s, e) =>
                                                    s +
                                                    (((e as Map)['quantity']
                                                                as num?)
                                                            ?.toInt() ??
                                                        0),
                                              );
                                              final name =
                                                  (h['customerName']
                                                      as String?) ??
                                                  '';
                                              return ListTile(
                                                key: Key('pos_held_order_$i'),
                                                title: Text(
                                                  name.isEmpty
                                                      ? 'Walk-in ${config.customerLabel}'
                                                      : name,
                                                ),
                                                subtitle: Text(
                                                  '$qty item(s) - ${(h['createdAt'] as String?) ?? ''}',
                                                ),
                                                trailing: IconButton(
                                                  tooltip:
                                                      l10n.posDeleteHeldOrder,
                                                  icon: Icon(
                                                    Icons.delete_outline,
                                                    color: TmgColors.negative,
                                                  ),
                                                  onPressed: () {
                                                    setState(
                                                      () => _heldOrders
                                                          .removeAt(i),
                                                    );
                                                    _persistHeld();
                                                    setD(() {});
                                                  },
                                                ),
                                                onTap: () =>
                                                    Navigator.pop(dCtx, i),
                                              );
                                            },
                                          ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(dCtx),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                            if (picked == null ||
                                picked >= _heldOrders.length) {
                              return;
                            }
                            final last = _heldOrders.removeAt(picked);
                            _persistHeld();
                            widget.store.clearCart();
                            for (final e in (last['items'] as List? ?? [])) {
                              final m = Map<String, dynamic>.from(e as Map);
                              final match = widget.store.catalogItems.where(
                                (i) => i.id == m['itemId'],
                              );
                              if (match.isNotEmpty) {
                                widget.store.addToCart(
                                  match.first,
                                  (m['quantity'] as num?)?.toInt() ?? 1,
                                );
                              }
                            }
                            setState(() {
                              _customerNameCtrl.text =
                                  (last['customerName'] as String?) ?? '';
                              _customerPhoneCtrl.text =
                                  (last['customerPhone'] as String?) ?? '';
                              _discountCtrl.text =
                                  (last['discount'] as String?) ?? '';
                              _discountLabelCtrl.text =
                                  (last['discountLabel'] as String?) ?? '';
                              _discountType =
                                  (last['discountType'] as String?) ?? 'UGX';
                              _taxRateCtrl.text =
                                  (last['taxRate'] as String?) ?? '';
                              _taxInclusive = last['taxInclusive'] == true;
                            });
                          },
                        ),
                      if (cartItems.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            _heldOrders.add({
                              'id': DateTime.now().millisecondsSinceEpoch
                                  .toString(),
                              'branchId': _branchId,
                              'workerId': _workerId,
                              'createdAt': DateTime.now().toIso8601String(),
                              'items': cartItems
                                  .map(
                                    (e) => {
                                      'itemId': e.item.id,
                                      'quantity': e.quantity,
                                    },
                                  )
                                  .toList(),
                              'customerName': _customerNameCtrl.text.trim(),
                              'customerPhone': _customerPhoneCtrl.text.trim(),
                              'discount': _discountCtrl.text.trim(),
                              'discountLabel': _discountLabelCtrl.text.trim(),
                              'discountType': _discountType,
                              'taxRate': _taxRateCtrl.text.trim(),
                              'taxInclusive': _taxInclusive,
                            });
                            _persistHeld();
                            widget.store.clearCart();
                            setState(() {
                              _discountCtrl.clear();
                              _discountLabelCtrl.clear();
                              _customerNameCtrl.clear();
                              _customerPhoneCtrl.clear();
                            });
                            TmgMessenger.info(
                              context,
                              'Order parked! Tap "Recall Held" anytime to resume.',
                            );
                          },
                          icon: Icon(
                            Icons.pause_circle_outline,
                            size: 16,
                            color: scheme.primary,
                          ),
                          label: const Text(
                            'Hold',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if (cartItems.isNotEmpty)
                        TextButton(
                          onPressed: () async {
                            final ok = await showTmgConfirm(
                              context,
                              title: 'Clear cart?',
                              message: 'Remove all items from this cart?',
                              confirmLabel: 'Clear',
                              destructive: true,
                            );
                            if (!ok || !context.mounted) return;
                            widget.store.clearCart();
                            setState(() {
                              _discountCtrl.clear();
                              _discountLabelCtrl.clear();
                            });
                          },
                          child: Text(
                            'Clear',
                            style: TextStyle(color: scheme.error, fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  if (cartItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.shopping_cart_outlined,
                              size: 44,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Cart is empty',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap a ${config.itemLabel.toLowerCase()} to add it here.',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...cartItems.map(
                      (c) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            ProductPhotoHelper.buildThumbnail(
                              c.item.imageUrl,
                              size: 44,
                              itemName: c.item.name,
                              category: c.item.category,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    widget.store.formatMoney(
                                      c.item.sellingPriceUGX,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: scheme.outlineVariant,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      children: [
                                        IconButton(
                                          tooltip: l10n.posDecreaseQuantity,
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          icon: const Icon(
                                            Icons.remove,
                                            size: 16,
                                          ),
                                          onPressed: () => widget.store
                                              .removeFromCart(c.item.id),
                                        ),
                                        Text(
                                          '${c.quantity}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: l10n.posIncreaseQuantity,
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          icon: const Icon(Icons.add, size: 16),
                                          onPressed:
                                              c.item.trackStock &&
                                                  c.quantity >= c.item.stockQty
                                              ? null
                                              : () => widget.store.addToCart(
                                                  c.item,
                                                  1,
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.store.formatMoney(c.total),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (cartItems.isNotEmpty) ...[
                    const Divider(),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _discountCtrl,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: _discountType == 'PERCENT'
                                  ? 'Discount (%)'
                                  : 'Discount (${widget.store.currencyCode})',
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        DropdownButton<String>(
                          value: _discountType,
                          items: [
                            DropdownMenuItem(
                              value: 'UGX',
                              child: Text(widget.store.currencyCode),
                            ),
                            const DropdownMenuItem(
                              value: 'PERCENT',
                              child: Text('% Off'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _discountType = v);
                          },
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _discountLabelCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Promo / Reason',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('pos_pick_customer_button'),
                        icon: const Icon(Icons.person_search, size: 16),
                        label: Text('Pick ${config.customerLabel}'),
                        onPressed: () async {
                          var q = '';
                          final picked = await showDialog<CustomerModel>(
                            context: context,
                            builder: (ctx) => StatefulBuilder(
                              builder: (ctx, setD) {
                                final list =
                                    widget.store.customers
                                        .where(
                                          (cu) =>
                                              q.isEmpty ||
                                              cu.name.toLowerCase().contains(
                                                q,
                                              ) ||
                                              cu.phone.contains(q),
                                        )
                                        .toList()
                                      ..sort(
                                        (a, b) => b.lastVisitAt.compareTo(
                                          a.lastVisitAt,
                                        ),
                                      );
                                return AlertDialog(
                                  title: Text('${config.customerLabel}s'),
                                  content: SizedBox(
                                    width: 420,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextField(
                                          key: const Key(
                                            'pos_customer_search_field',
                                          ),
                                          autofocus: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Search name or phone',
                                            prefixIcon: Icon(Icons.search),
                                            border: OutlineInputBorder(),
                                            isDense: true,
                                          ),
                                          onChanged: (v) => setD(
                                            () => q = v.trim().toLowerCase(),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Flexible(
                                          child: list.isEmpty
                                              ? Text(
                                                  'No ${config.customerLabel.toLowerCase()}s found.',
                                                )
                                              : ListView.builder(
                                                  shrinkWrap: true,
                                                  itemCount: list.length > 30
                                                      ? 30
                                                      : list.length,
                                                  itemBuilder: (_, i) {
                                                    final cu = list[i];
                                                    return ListTile(
                                                      dense: true,
                                                      title: Text(cu.name),
                                                      subtitle: Text(
                                                        '${cu.phone}${cu.creditBalanceUGX > 0 ? ' \u2022 Owes ${widget.store.formatMoney(cu.creditBalanceUGX)}' : ''}',
                                                      ),
                                                      onTap: () =>
                                                          Navigator.pop(
                                                            ctx,
                                                            cu,
                                                          ),
                                                    );
                                                  },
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
                                  ],
                                );
                              },
                            ),
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _customerNameCtrl.text = picked.name;
                              _customerPhoneCtrl.text = picked.phone;
                            });
                          }
                        },
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customerNameCtrl,
                            decoration: InputDecoration(
                              labelText: _paymentMethod.isCredit
                                  ? '${config.customerLabel} Name *'
                                  : '${config.customerLabel} Name (Optional)',
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Builder(
                            builder: (ctx) {
                              final defaultIso =
                                  biz.countryCode.trim().isNotEmpty
                                  ? biz.countryCode.trim().toUpperCase()
                                  : CountryDialService.byCurrency(
                                      biz.currencyCode,
                                    ).isoCode;
                              final selectedCountry = CountryDialService.byIso(
                                _posCustomerCountryIso ?? defaultIso,
                              );
                              return TextField(
                                controller: _customerPhoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  labelText: _paymentMethod.isCredit
                                      ? '${config.customerLabel} Phone *'
                                      : 'Phone (Optional)',
                                  hintText: selectedCountry.sampleLocalNumber,
                                  prefixIcon: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () async {
                                      final picked =
                                          await showEnterpriseCountryPicker(
                                            context: ctx,
                                            selectedCountry: selectedCountry,
                                          );
                                      if (picked != null && mounted) {
                                        setState(() {
                                          _posCustomerCountryIso =
                                              picked.isoCode;
                                        });
                                      }
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Wrap(
                                        spacing: 4,
                                        runSpacing: 2,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            selectedCountry.flagEmoji,
                                            style: TextStyle(fontSize: 16),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            selectedCountry.dialCode,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: scheme.primary,
                                            ),
                                          ),
                                          Icon(Icons.arrow_drop_down, size: 16),
                                        ],
                                      ),
                                    ),
                                  ),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Payment method',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          TmgColors.transparent,
                          TmgColors.textPrimary,
                          TmgColors.textPrimary,
                          TmgColors.transparent,
                        ],
                        stops: [0.0, 0.02, 0.98, 1.0],
                      ).createShader(bounds),
                      blendMode: BlendMode.dstIn,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: PaymentMethod.values.map((pm) {
                            final sel = _paymentMethod == pm;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                selectedColor: scheme.primary,
                                avatar: Icon(
                                  switch (pm) {
                                    PaymentMethod.cash => Icons.payments,
                                    PaymentMethod.mtnMomo =>
                                      Icons.phone_android,
                                    PaymentMethod.airtelMoney =>
                                      Icons.phone_iphone,
                                    PaymentMethod.bankCard => Icons.credit_card,
                                    PaymentMethod.creditPayLater =>
                                      Icons.schedule,
                                  },
                                  size: 16,
                                  color: sel
                                      ? scheme.onPrimary
                                      : scheme.onSurfaceVariant,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                label: Text(
                                  pm.displayName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: sel
                                        ? scheme.onPrimary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                                selected: sel,
                                onSelected: (_) =>
                                    setState(() => _paymentMethod = pm),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      key: const Key('pos_split_payment_toggle'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Split payment',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      value: _splitPayment,
                      onChanged: (v) => setState(() => _splitPayment = v),
                    ),
                    if (_splitPayment) ...[
                      Wrap(
                        spacing: 6,
                        children: PaymentMethod.values
                            .where((pm) => !pm.isCredit && pm != _paymentMethod)
                            .map(
                              (pm) => ChoiceChip(
                                label: Text(
                                  pm.displayName,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                selected: _splitMethod == pm,
                                onSelected: (_) =>
                                    setState(() => _splitMethod = pm),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('pos_split_amount_input'),
                        controller: _splitAmountCtrl,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              'Amount via ${_splitMethod.displayName} (rest via ${_paymentMethod.displayName})',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 4),
                    ],
                    const Divider(),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      runAlignment: WrapAlignment.center,
                      children: [
                        const Text('Subtotal:', style: TextStyle(fontSize: 12)),
                        Text(
                          widget.store.formatMoney(subtotal),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    if (discountUGX > 0)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Discount:',
                            style: TextStyle(
                              fontSize: 12,
                              color: TmgColors.warning,
                            ),
                          ),
                          Text(
                            '-${widget.store.formatMoney(discountUGX)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: TmgColors.warning,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            key: const Key('pos_vat_rate_input'),
                            controller: _taxRateCtrl,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'VAT / Tax (%)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          key: const Key('pos_tax_inclusive_chip'),
                          label: Text(
                            _taxInclusive ? 'Tax Incl.' : 'Tax Excl.',
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: _taxInclusive,
                          onSelected: (v) => setState(() => _taxInclusive = v),
                        ),
                      ],
                    ),
                    if (taxBreakdown.taxAmount > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'VAT / Tax (${taxBreakdown.taxRatePercent.toStringAsFixed(1)}%${_taxInclusive ? " incl." : ""}):',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.store.formatMoney(taxBreakdown.taxAmount),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'TOTAL TO PAY:\n${_paymentMethod.displayName}',
                            style: TextStyle(
                              color: scheme.onPrimary.withValues(alpha: 0.78),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                            ),
                          ),
                          Text(
                            widget.store.formatMoney(finalPayable),
                            style: TextStyle(
                              color: scheme.onPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                            ),
                            textAlign: TextAlign.end,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_paymentMethod == PaymentMethod.cash ||
                        (_splitPayment &&
                            _splitMethod == PaymentMethod.cash)) ...[
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('pos_cash_tendered_input'),
                        controller: _tenderedCtrl,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Cash tendered',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      Builder(
                        builder: (_) {
                          final second =
                              double.tryParse(_splitAmountCtrl.text) ?? 0;
                          final due = _splitPayment
                              ? (_paymentMethod == PaymentMethod.cash
                                    ? finalPayable - second
                                    : second)
                              : finalPayable;
                          final tendered =
                              double.tryParse(_tenderedCtrl.text) ?? 0;
                          if (_tenderedCtrl.text.trim().isEmpty) {
                            return const SizedBox.shrink();
                          }
                          final diff = tendered - due;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              diff >= 0
                                  ? 'CHANGE DUE: ${widget.store.formatMoney(diff)}'
                                  : 'STILL OWED: ${widget.store.formatMoney(-diff)}',
                              key: const Key('pos_change_due_text'),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: diff >= 0
                                    ? TmgColors.statusGreen
                                    : TmgColors.statusRed,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _expCtrl,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText:
                            'Shift Expenses (${widget.store.currencyCode.trim().isEmpty ? 'USD' : widget.store.currencyCode.trim()}) - Optional',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        key: const Key('pos_complete_sale_button'),
                        onPressed:
                            biz.isBlocked || cartItems.isEmpty || _isCheckingOut
                            ? null
                            : () => _executeVerifiedCheckout(
                                context: context,
                                biz: biz,
                                branch: branch,
                                finalPayable: finalPayable,
                                discountUGX: discountUGX,
                                rawDiscountVal: rawDiscountVal,
                                taxRatePercent: taxRatePercent,
                              ),
                        icon: _isCheckingOut
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: TmgColors.onBrand,
                                ),
                              )
                            : const Icon(Icons.receipt_long),
                        label: Text(
                          biz.isBlocked
                              ? '${config.terminalName} is unavailable'
                              : _isCheckingOut
                              ? 'Processing...'
                              : '${config.checkoutVerb} ${widget.store.formatMoney(finalPayable)}',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: biz.isBlocked
                      ? null
                      : () => _showShiftReconciliationDialog(
                          context,
                          branch,
                          _workerName,
                        ),
                  icon: const Icon(Icons.point_of_sale, size: 16),
                  label: Text(
                    'Close ${config.terminalName} shift & reconcile',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TmgColors.statusRed,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: biz.isBlocked
                      ? null
                      : () => _showClosedReasonDialog(
                          context,
                          branch,
                          _workerName,
                        ),
                  icon: const Icon(Icons.lock_clock, size: 16),
                  label: Text(
                    '${config.branchLabel} closed',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TmgChatBox(
            store: widget.store,
            channel: MessageChannel.bossToWorker,
            branchId: branch.id,
            currentRole: 'WORKER',
            currentSenderName: _workerName,
            title: 'Message owner',
          ),
        ];
        final cartSummary = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${cartItems.fold<int>(0, (s, c) => s + c.quantity)} item(s) in cart',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                widget.store.formatMoney(finalPayable),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        );
        final cartButton = OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: scheme.onPrimaryContainer,
            side: BorderSide(color: scheme.onPrimaryContainer),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () {
            if (_scrollCtrl.hasClients) {
              _scrollCtrl.animateTo(
                _scrollCtrl.position.maxScrollExtent,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOut,
              );
            }
          },
          child: const Text(
            'Cart',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        );
        final quickCheckoutButton = ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          key: const Key('pos_fast_pay_button'),
          onPressed:
              biz.isBlocked ||
                  _paymentMethod.isCredit ||
                  cartItems.isEmpty ||
                  _isCheckingOut
              ? null
              : () => _executeVerifiedCheckout(
                  context: context,
                  biz: biz,
                  branch: branch,
                  finalPayable: finalPayable,
                  discountUGX: discountUGX,
                  rawDiscountVal: rawDiscountVal,
                  taxRatePercent: taxRatePercent,
                  refocusSearchAfter: true,
                ),
          icon: const Icon(Icons.flash_on, size: 20),
          label: Text(
            '${config.checkoutVerb} ${widget.store.formatMoney(finalPayable)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        );
        return Column(
          children: [
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ListView(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.all(16),
                            children: [
                              ...headerChildren,
                              ...searchChildren,
                              ...gridChildren,
                            ],
                          ),
                        ),
                        SizedBox(
                          width: TmgBreakpoints.fixedPaneWidth(
                            constraints.maxWidth,
                          ),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                            children: cartChildren,
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      controller: _scrollCtrl,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: Column(children: headerChildren),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                          child: Column(children: searchChildren),
                        ),
                        ...gridChildren,
                        const SizedBox(height: 12),
                        ...cartChildren,
                      ],
                    ),
            ),
            if (cartItems.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: isPhone
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(child: cartSummary),
                              cartButton,
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: quickCheckoutButton,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: cartSummary),
                          cartButton,
                          const SizedBox(width: 8),
                          quickCheckoutButton,
                        ],
                      ),
              ),
          ],
        );
      },
    );
  }

  void _showQuickCustomSaleDialog(
    BuildContext context,
    BranchModel branch,
    BusinessTypeConfig config,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    String photoData = '';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: Text('+ QUICK CUSTOM ${config.itemLabel.toUpperCase()}'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Record any unlisted item or custom service directly into the cart without needing a barcode:',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ProductPhotoHelper.buildThumbnail(photoData, size: 42),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked =
                            await ProductPhotoHelper.pickCompressedPhoto();
                        if (picked != null) {
                          setD(() => photoData = picked);
                        }
                      },
                      icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                      label: Text(
                        photoData.isEmpty
                            ? 'Add Photo (Optional)'
                            : 'Change Photo',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '${config.itemLabel} Description *',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Unit Price (${widget.store.currencyCode}) *',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: '${config.unitLabel} quantity',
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
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
              ),
              onPressed: () {
                final price = double.tryParse(priceCtrl.text) ?? 0;
                final qty = int.tryParse(qtyCtrl.text) ?? 1;
                if (nameCtrl.text.trim().isEmpty || price <= 0 || qty <= 0) {
                  return;
                }
                widget.store.addCustomSaleToCart(
                  branchId: branch.id,
                  name: nameCtrl.text.trim(),
                  priceUGX: price,
                  quantity: qty,
                  imageUrl: photoData.isEmpty ? null : photoData,
                );
                Navigator.pop(ctx);
              },
              child: const Text('Add to Cart'),
            ),
          ],
        ),
      ),
    );
  }

  void _showClosedReasonDialog(
    BuildContext context,
    BranchModel branch,
    String workerName,
  ) {
    final config =
        BusinessTypeConfig.configs[widget.store.activeBusiness.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final reasonCtrl = TextEditingController();
    String quickChoice = 'Sunday';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('WHY IS ${config.branchLabel} closed? (24H RULE)'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'If you do not type a reason within 24 hours, day turns RED = MISSING.',
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: quickChoice,
              items: [
                'Sunday',
                'Holiday',
                'Funeral',
                'Sick',
                'No Stock',
                'Other',
              ].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) {
                if (v != null) quickChoice = v;
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Explain details to Owner',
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
            onPressed: () {
              final finalReason = reasonCtrl.text.trim().isEmpty
                  ? quickChoice
                  : '$quickChoice: ${reasonCtrl.text.trim()}';
              widget.store.recordClosedDay(
                branchId: branch.id,
                reason: finalReason,
                workerName: workerName,
              );
              Navigator.pop(ctx);
              TmgMessenger.info(
                context,
                'Day marked GREY = CLOSED by $workerName with valid reason.',
              );
            },
            child: const Text('Confirm Closed Reason'),
          ),
        ],
      ),
    );
  }

  void _showShiftReconciliationDialog(
    BuildContext context,
    BranchModel branch,
    String workerName,
  ) {
    final expected = widget.store.expectedShiftCashForBranch(branch.id);
    final countedCtrl = TextEditingController();
    final supPinCtrl = TextEditingController();
    String? errText;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final countedParsed = double.tryParse(countedCtrl.text.trim());
          final counted = countedParsed ?? 0;
          final variance = counted - expected;
          final needsSup =
              countedParsed != null &&
              variance.abs() > widget.store.shiftVarianceTolerance &&
              widget.store.currentUserRole == 'WORKER';

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            title: Text('Close Shift \u2022 ${branch.name}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    countedParsed == null
                        ? 'Count the drawer cash, then enter the actual amount.'
                        : 'Expected Drawer Cash: ${widget.store.formatMoney(expected)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (errText != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        errText!,
                        style: const TextStyle(
                          color: TmgColors.statusRed,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  TextField(
                    key: const Key('pos_counted_cash_field'),
                    controller: countedCtrl,
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setD(() {}),
                    decoration: InputDecoration(
                      labelText:
                          'Actual Counted Cash (${widget.store.currencyCode}) *',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    countedParsed == null
                        ? 'Variance: hidden until counted cash is entered'
                        : 'Variance: ${widget.store.formatMoney(variance)} (${variance == 0 ? "BALANCED" : (variance < 0 ? "SHORTAGE" : "OVERAGE")})',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: variance == 0
                          ? TmgColors.statusGreen
                          : TmgColors.statusRed,
                    ),
                  ),
                  if (countedParsed != null) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Z-Summary (today)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'Receipts: ${widget.store.shiftReceiptCountForBranch(branch.id)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    ...widget.store
                        .shiftTenderSummaryForBranch(branch.id)
                        .entries
                        .map(
                          (e) => Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                e.key.displayName,
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                widget.store.formatMoney(e.value),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                  if (needsSup) ...[
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('pos_supervisor_approval_pin_field'),
                      controller: supPinCtrl,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText:
                            'Supervisor / Owner 4-Digit PIN (Large Variance) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.executiveGreen,
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: countedParsed == null
                    ? null
                    : () {
                        final res = widget.store.closeShiftWithReconciliation(
                          branchId: branch.id,
                          workerName: workerName,
                          actualCashCounted: counted,
                          supervisorPin: supPinCtrl.text.trim(),
                        );
                        if (res.error != null) {
                          setD(() => errText = res.error);
                          return;
                        }
                        Navigator.pop(ctx);
                        TmgMessenger.info(
                          context,
                          'Shift reconciled (${res.entry!.status}) \u2022 Variance: ${widget.store.formatMoney(res.entry!.variance)}',
                        );
                      },
                child: const Text('Confirm Shift Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openPosShiftMenu(
    BuildContext context,
    BranchModel branch,
    BusinessModel biz,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final config =
        BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SHIFT & ${config.branchLabel.toUpperCase()} OPERATIONS \u2022 ${branch.name.toUpperCase()}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                leading: Icon(Icons.inventory_outlined, color: scheme.primary),
                title: Text(
                  'Request ${config.branchLabel} ${config.stockLabel} Replenishment',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  final items = widget.store.itemsForBranch(branch.id);
                  if (items.isEmpty) return;
                  final first = items.first;
                  widget.store.submitWorkerStockRequest(
                    itemId: first.id,
                    requestedQty: 10,
                    notes: 'Requested from ${config.terminalName}',
                  );
                  TmgMessenger.info(
                    context,
                    'Restock request sent to Owner for ${first.name} (+10).',
                  );
                },
              ),
              ListTile(
                dense: true,
                leading: Icon(Icons.point_of_sale, color: scheme.primary),
                title: const Text(
                  'Close Shift & Reconcile Cash',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: biz.isBlocked
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _showShiftReconciliationDialog(
                          context,
                          branch,
                          _workerName,
                        );
                      },
              ),
              ListTile(
                dense: true,
                leading: Icon(Icons.lock_clock, color: scheme.error),
                title: Text(
                  'Record ${config.branchLabel} Closed Reason (24h Rule)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: biz.isBlocked
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _showClosedReasonDialog(context, branch, _workerName);
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openWorkerAccountSettingsSheet(
    BuildContext context,
    BranchModel branch,
    BusinessModel biz,
    BusinessTypeConfig config,
  ) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${config.staffLabel} Account & Terminal Settings',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.badge_outlined),
                  title: Text(
                    _workerName.isEmpty ? config.staffLabel : _workerName,
                  ),
                  subtitle: Text(
                    '${biz.businessName} \u2022 ${branch.name} (${config.shortLabel})',
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Auto-preview ${config.invoiceLabel} after checkout',
                  ),
                  value: widget.store.autoShowReceiptAfterSale,
                  onChanged: (v) {
                    widget.store.autoShowReceiptAfterSale = v;
                    setSheet(() {});
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _unlocked = false;
                      _workerName = '';
                      _workerId = '';
                    });
                  },
                  icon: const Icon(Icons.lock_outline),
                  label: Text('Lock ${config.terminalName}'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
