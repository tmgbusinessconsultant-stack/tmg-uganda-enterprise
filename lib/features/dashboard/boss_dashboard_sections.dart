part of 'boss_dashboard_screen.dart';

extension _BossSections on _BossDashboardScreenState {
  void _showReplaceOrResetWorkerDialog(
    BuildContext context,
    BranchModel branch,
    WorkerModel worker,
  ) {
    final nameCtrl = TextEditingController(text: worker.name);
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('CHANGE PIN / REPLACE (${branch.name})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter a new 4-digit PIN (and new worker name if replacing staff). The old PIN stops working immediately.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: 'Worker Full Name *'),
            ),
            const SizedBox(height: 8),
            TmgPinField(
              controller: pinCtrl,
              label: 'New 4-Digit Worker PIN *',
              maxLength: 4,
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
              foregroundColor: TmgColors.onBrand,
            ),
            onPressed: () {
              final ok = widget.store.updateWorkerCredentialsByBoss(
                branchId: branch.id,
                workerId: worker.id,
                newWorkerName: nameCtrl.text,
                newPin: pinCtrl.text,
              );
              if (!ok) return;
              Navigator.pop(ctx);
              TmgMessenger.success(
                context,
                'Updated ${nameCtrl.text.trim()} with new PIN! Old PIN is locked out.',
              );
            },
            child: const Text('Save New PIN'),
          ),
        ],
      ),
    );
  }

  void _showSubmitMoMoDialog(BuildContext context, BusinessModel biz) {
    final phoneCtrl = TextEditingController(text: biz.phone);
    String selectedTargetPlan = biz.planName;
    double selectedTargetFee = biz.monthlyFeeUGX;
    final amountCtrl = TextEditingController(
      text: biz.balanceRemainingUGX > 0
          ? biz.balanceRemainingUGX.toStringAsFixed(0)
          : biz.monthlyFeeUGX.toStringAsFixed(0),
    );
    final refCtrl = TextEditingController();

    final planOptions = <Map<String, dynamic>>[
      {
        'name': 'Starter Plan',
        'fee': CurrencyService.planFeeForCurrency('starter', biz.currencyCode),
        'desc': '1 Branch \u2022 1 Worker \u2022 Basic POS',
      },
      {
        'name': 'Business Plan',
        'fee': CurrencyService.planFeeForCurrency('business', biz.currencyCode),
        'desc': '3 Branches \u2022 3 Workers \u2022 Power BI + AI',
      },
      {
        'name': 'Enterprise Plan',
        'fee': CurrencyService.planFeeForCurrency(
          'enterprise',
          biz.currencyCode,
        ),
        'desc': 'Unlimited Branches & Workers \u2022 Priority Support',
      },
    ];

    if (!planOptions.any((p) => p['name'] == selectedTargetPlan)) {
      selectedTargetPlan = 'Business Plan';
      selectedTargetFee = CurrencyService.planFeeForCurrency(
        'business',
        biz.currencyCode,
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final currentOpt = planOptions.firstWhere(
            (p) => p['name'] == selectedTargetPlan,
          );
          final isUpgrade = selectedTargetPlan != biz.planName;
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            title: Text('PAY OR UPGRADE SUBSCRIPTION (${biz.currencyCode})'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '1. Choose your plan (keep current or upgrade).\n2. Send Mobile Money to TMG Merchant Code.\n3. Enter your MTN Transaction ID below for verification & auto-promotion:',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          showSubscriptionUpgradeDialog(
                            context: context,
                            currencyCode: biz.currencyCode,
                          );
                        },
                        icon: const Icon(Icons.flash_on, size: 16),
                        label: const Text(
                          'Instant Checkout (PayPal / MTN MoMo)',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedTargetPlan,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Select Subscription Plan',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: planOptions
                          .map(
                            (p) => DropdownMenuItem<String>(
                              value: p['name'] as String,
                              child: Text(
                                '${p['name']} - ${widget.store.formatMoney(p['fee'])}/mo',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        final picked = planOptions.firstWhere(
                          (p) => p['name'] == val,
                        );
                        setD(() {
                          selectedTargetPlan = val;
                          selectedTargetFee = (picked['fee'] as double);
                          amountCtrl.text = selectedTargetFee.toStringAsFixed(
                            0,
                          );
                        });
                      },
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isUpgrade
                            ? TmgColors.activeSurface
                            : TmgColors.infoSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${isUpgrade ? "UPGRADE INCLUDES: " : "INCLUDES: "}${currentOpt['desc']}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isUpgrade
                              ? TmgColors.statusGreen
                              : TmgColors.primaryNavy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: widget.store.isGlobalMarket
                            ? 'Payer Phone / Account'
                            : 'Sender Mobile Money Phone',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Amount Sent (${biz.currencyCode}) *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: refCtrl,
                      decoration: InputDecoration(
                        labelText: biz.currencyCode == 'UGX'
                            ? 'MTN MoMo / Airtel Transaction ID *'
                            : 'PayPal / Stripe / Card Reference ID *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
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
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () {
                  final amt = double.tryParse(amountCtrl.text) ?? 0;
                  if (amt <= 0 || refCtrl.text.trim().isEmpty) return;
                  widget.store.submitMoMoPayment(
                    payerPhone: phoneCtrl.text.trim(),
                    transactionRef: refCtrl.text.trim(),
                    amountUGX: amt,
                    requestedPlanName: selectedTargetPlan,
                    requestedPlanFeeUGX: selectedTargetFee,
                  );
                  Navigator.pop(ctx);
                  TmgMessenger.success(
                    context,
                    isUpgrade
                        ? 'Upgrade to $selectedTargetPlan submitted! Auto-activates once TMG Admin verifies Ref: ${refCtrl.text.trim().toUpperCase()}.'
                        : 'MoMo receipt submitted! Status: PENDING VERIFICATION.',
                  );
                },
                child: Text(
                  isUpgrade
                      ? 'Submit Upgrade Receipt'
                      : 'Submit Payment Receipt',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddBranchDialog(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final config =
        (BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!);
    if (biz.branches.length >= biz.maxBranchesAllowed) {
      TmgMessenger.error(
        context,
        '${biz.planName} allows max ${biz.maxBranchesAllowed} branch(es). Upgrade your plan in Chat & Billing to add more branches!',
      );
      return;
    }
    final nameCtrl = TextEditingController();
    final openCtrl = TextEditingController(text: '07:00');
    final closeCtrl = TextEditingController(text: '23:00');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        title: Text('+ ADD NEW ${config.branchLabel.toUpperCase()}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: '${config.branchLabel} Name',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: openCtrl,
              decoration: InputDecoration(labelText: 'Open Time (e.g. 07:00)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: closeCtrl,
              decoration: InputDecoration(
                labelText: 'Close Time (e.g. 23:00 or 00:00)',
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
              if (nameCtrl.text.trim().isEmpty) return;
              widget.store.addBranch(
                nameCtrl.text.trim(),
                openCtrl.text.trim(),
                closeCtrl.text.trim(),
              );
              Navigator.pop(ctx);
            },
            child: Text('Save ${config.branchLabel}'),
          ),
        ],
      ),
    );
  }

  void _showAddWorkerDialog(BuildContext context, BusinessModel biz) {
    final config =
        (BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!);
    if (biz.totalWorkerCount >= biz.maxWorkersAllowed) {
      TmgMessenger.error(
        context,
        '${biz.planName} allows max ${biz.maxWorkersAllowed} staff member(s). Upgrade your plan in Chat & Billing to hire more staff!',
      );
      return;
    }
    final nameCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String branchId = biz.branches.first.id;
    String selectedRole = 'WORKER';
    String selectedDepartment =
        EnterpriseRoleLifecycleService.standardDepartments.first;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: Text(
            '+ ADD ${config.staffLabel.toUpperCase()} & ASSIGN 4-DIGIT PIN',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: branchId,
                  decoration: InputDecoration(
                    labelText: 'Assigned ${config.branchLabel}',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: biz.branches
                      .map(
                        (b) =>
                            DropdownMenuItem(value: b.id, child: Text(b.name)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => branchId = v);
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.primaryNavy,
                      foregroundColor: TmgColors.onBrand,
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      showSubscriptionUpgradeDialog(
                        context: context,
                        currencyCode: biz.currencyCode,
                      );
                    },
                    icon: const Icon(Icons.flash_on, size: 16),
                    label: const Text('Instant Checkout (PayPal / MTN MoMo)'),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('assign_employee_department_dropdown'),
                  isExpanded: true,
                  initialValue: selectedDepartment,
                  decoration: const InputDecoration(
                    labelText: 'Department *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: EnterpriseRoleLifecycleService.standardDepartments
                      .map(
                        (dept) =>
                            DropdownMenuItem(value: dept, child: Text(dept)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => selectedDepartment = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('assign_employee_role_dropdown'),
                  isExpanded: true,
                  initialValue: selectedRole,
                  decoration: const InputDecoration(
                    labelText: 'Enterprise Role & Workplace *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: EnterpriseRoleLifecycleService.assignableEmployeeRoles
                      .map(
                        (r) => DropdownMenuItem(
                          value: r.code,
                          child: Text(r.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setD(() {
                        selectedRole = v;
                        selectedDepartment =
                            EnterpriseRoleLifecycleService.defaultDepartmentForRole(
                              EnterpriseRole.fromCode(v),
                            );
                      });
                    }
                  },
                ),
                const SizedBox(height: 8),
                Container(
                  key: const Key('assign_employee_permission_preview'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: TmgColors.primaryNavy.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: TmgColors.primaryNavy.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    EnterpriseRoleLifecycleService.previewWorkplaceAndPermissions(
                      biz.id,
                      EnterpriseRole.fromCode(selectedRole),
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Staff Full Name *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  decoration: const InputDecoration(
                    labelText: '4-Digit Branch PIN (e.g. 4321) *',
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
            ElevatedButton(
              key: const Key('confirm_assign_employee_btn'),
              onPressed: () async {
                final cleanName = nameCtrl.text.trim();
                final cleanPin = pinCtrl.text.trim();
                if (cleanName.isEmpty || cleanPin.length != 4) {
                  return;
                }
                widget.store.addWorkerToBranch(
                  branchId,
                  cleanName,
                  cleanPin,
                  role: selectedRole,
                );
                final updatedBranch = widget.store.activeBusiness.branches
                    .firstWhere((b) => b.id == branchId);
                final createdWorker = updatedBranch.workers.lastWhere(
                  (w) => w.name == cleanName,
                );
                await EnterpriseRoleLifecycleService.assignEmployeeRoleAndDepartment(
                  store: widget.store,
                  targetBusinessId: biz.id,
                  branchId: branchId,
                  workerId: createdWorker.id,
                  workerName: cleanName,
                  department: selectedDepartment,
                  role: EnterpriseRole.fromCode(selectedRole),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Assign Staff'),
            ),
          ],
        ),
      ),
    );
  }

  void _openGlobalEnterpriseSearch(BuildContext context) {
    final searchCtrl = TextEditingController();
    String filter = 'ALL';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final results = GlobalEnterpriseSearchService.search(
            store: widget.store,
            query: searchCtrl.text,
            categoryFilter: filter,
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              14,
              14,
              MediaQuery.of(ctx).viewInsets.bottom + 14,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.78,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.travel_explore,
                        color: TmgColors.primaryNavy,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Global Enterprise Search',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      hintText:
                          'Search customer, supplier, staff, SKU, receipt #...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          ('ALL', 'All'),
                          ('ENTITIES', 'People & Branches'),
                          ('PRODUCTS', 'Stock'),
                          ('FINANCE', 'Receipts & Ledger'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                entry.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: filter == entry.$1,
                              onSelected: (_) =>
                                  setModalState(() => filter = entry.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: results.isEmpty
                        ? const Center(
                            child: Text(
                              'No matching records found.',
                              style: TextStyle(color: TmgColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, idx) {
                              final hit = results[idx];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 15,
                                  backgroundColor: TmgColors.primaryNavy
                                      .withValues(alpha: 0.12),
                                  child: Text(
                                    hit.type.code.substring(0, 2),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: TmgColors.primaryNavy,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  hit.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  "${hit.type.label} \u2022 ${hit.subtitle}",
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: Text(
                                  hit.amountOrMeta,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: TmgColors.statusGreen,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openNotificationHub(BuildContext context) {
    widget.store.markAllNotificationsOpened();
    final items = widget.store.notificationOutbox
        .where((n) => n['businessId'] == widget.store.activeBusinessId)
        .toList();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.notifications_active,
                  color: TmgColors.primaryNavy,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Notification Center Outbox',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Text(
              'Local notification outbox only. WhatsApp, SMS and email delivery are not connected or confirmed.',
              style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'No notifications dispatched yet.',
                          style: TextStyle(color: TmgColors.textSecondary),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final n = items[idx];
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            n['channel'] == 'IN_APP'
                                ? Icons.notifications
                                : Icons.schedule,
                            color: n['channel'] == 'IN_APP'
                                ? TmgColors.statusGreen
                                : TmgColors.warning,
                            size: 20,
                          ),
                          title: Text(
                            "${n['title']} (${n['channel']})",
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            n['body']?.toString() ?? '',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Text(
                            n['channel'] == 'IN_APP'
                                ? (n['status']?.toString() ?? 'LOCAL')
                                : 'QUEUED \u2022 NOT CONFIRMED',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: TmgColors.warning,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _execActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: TmgColors.onBrand,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: TmgColors.textPrimary.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openSectorWorkspace(BuildContext context, BusinessModel biz) {
    final s = biz.businessType;
    if (s == BusinessType.sacco) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SaccoManagementScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.rentals) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RentalManagementScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.water) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WaterCustomerListScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.pharmacy) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PharmacyWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.restaurant) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RestaurantWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.school) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SchoolWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.fuel) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FuelWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.agriculture) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AgricultureWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.logistics) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LogisticsWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.service) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ServiceWorkspaceScreen(store: widget.store),
        ),
      );
    } else if (s == BusinessType.retail || s == BusinessType.hardware) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TradeWorkspaceScreen(
            store: widget.store,
            title: s == BusinessType.hardware
                ? 'Hardware Trade'
                : 'Retail Trade',
          ),
        ),
      );
    } else if (s == BusinessType.custom) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => IndustryModulesScreen(store: widget.store),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BusinessOperationsScreen(
            store: widget.store,
            branchId: _selectedBranchId,
          ),
        ),
      );
    }
  }

  void _openModulesAndExportsSheet(
    BuildContext context,
    BusinessModel biz,
    List<DailyRecordModel> filteredRecords,
    List<CatalogItemModel> branchItems,
  ) {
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
              const Text(
                'EXECUTIVE MODULES & CONSULTING EXPORTS',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: TmgColors.primaryNavy,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                leading: const Icon(Icons.share, color: TmgColors.statusGreen),
                title: const Text(
                  'Share WhatsApp Daily Executive Summary',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  final summary =
                      ConsultingExportService.buildWhatsAppDailySummary(
                        business: biz,
                        records: filteredRecords,
                        items: branchItems,
                        language: SupportedLanguage.fromCode(
                          widget.store.preferredLanguageCode,
                        ),
                      );
                  SharePlus.instance.share(ShareParams(text: summary));
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.picture_as_pdf,
                  color: TmgColors.negative,
                ),
                title: const Text(
                  'Export Consulting PDF Report',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ConsultingExportService.exportConsultingPdf(
                    business: biz,
                    records: filteredRecords,
                    items: branchItems,
                    language: SupportedLanguage.fromCode(
                      widget.store.preferredLanguageCode,
                    ),
                  );
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.table_chart,
                  color: TmgColors.positive,
                ),
                title: const Text(
                  'Export Excel Workbook (.xlsx)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ConsultingExportService.exportConsultingExcel(
                    business: biz,
                    records: filteredRecords,
                    items: branchItems,
                    language: SupportedLanguage.fromCode(
                      widget.store.preferredLanguageCode,
                    ),
                  );
                },
              ),
              const Divider(),
              if (BosGovernanceGuard.isModuleAllowed(biz.businessType, 'sacco'))
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.account_balance,
                    color: TmgColors.primaryNavy,
                  ),
                  title: const Text(
                    'SACCO & Microfinance Ledger',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            SaccoManagementScreen(store: widget.store),
                      ),
                    );
                  },
                ),
              if (BosGovernanceGuard.isModuleAllowed(
                biz.businessType,
                'rentals',
              ))
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.apartment, color: TmgColors.info),
                  title: const Text(
                    'Real Estate & Property Rentals',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            RentalManagementScreen(store: widget.store),
                      ),
                    );
                  },
                ),
              if (BosGovernanceGuard.isModuleAllowed(
                    biz.businessType,
                    'pharmacy',
                  ) ||
                  BosGovernanceGuard.isModuleAllowed(
                    biz.businessType,
                    'school',
                  ) ||
                  BosGovernanceGuard.isModuleAllowed(
                    biz.businessType,
                    'restaurant',
                  ))
                ListTile(
                  dense: true,
                  leading: Icon(
                    biz.businessType.name == 'school'
                        ? Icons.school
                        : biz.businessType.name == 'restaurant'
                        ? Icons.restaurant
                        : Icons.medical_services,
                    color: TmgColors.warning,
                  ),
                  title: Text(
                    '${(BusinessTypeConfig.configs[biz.businessType]?.primaryActionLabel ?? "Sector")} Module',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            IndustryModulesScreen(store: widget.store),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPersonalWorkspaceHub(
    BuildContext context,
    BusinessModel biz,
    double income,
    double expenses,
  ) {
    final netSavings = (income - expenses).clamp(0.0, double.infinity);
    final score = income <= 0
        ? 78
        : ((netSavings / income) * 100).clamp(40, 98).round();
    final ccy = biz.currencyCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0A192F),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TmgColors.accentGold, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet,
                    color: TmgColors.accentGold,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Personal Workspace \u2022 My Wallet ($ccy)',
                      style: const TextStyle(
                        color: TmgColors.onBrand,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF24A148),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Score: $score/100',
                      style: const TextStyle(
                        color: TmgColors.onBrand,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Income: ${CurrencyService.format(income, ccy)}  \u2022  Expenses: ${CurrencyService.format(expenses, ccy)}  \u2022  Net Saved: ${CurrencyService.format(netSavings, ccy)}',
                style: const TextStyle(
                  color: TmgColors.onBrandMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: TmgColors.onBrand,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: TmgColors.info.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.lock_outline, color: TmgColors.info, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Business Operations Locked (Personal Mode)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: TmgColors.primaryNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'POS Terminal, Barcode Inventory, Staff & Cashier PINs, Multi-Branch, and Marketplace Seller are locked on Personal accounts. Upgrade anytime without losing any of your data.',
                style: TextStyle(
                  fontSize: 12,
                  color: TmgColors.textSecondary,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TmgColors.primaryNavy,
                      side: const BorderSide(color: TmgColors.primaryNavy),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => showSubscriptionUpgradeDialog(
                      context: context,
                      currencyCode: biz.currencyCode,
                    ),
                    icon: const Icon(Icons.workspace_premium, size: 16),
                    label: const Text(
                      'Upgrade Personal Premium',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TmgColors.info,
                      foregroundColor: TmgColors.onBrand,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _openUpgradeToBusinessDialog(context),
                    icon: const Icon(Icons.storefront, size: 16),
                    label: const Text(
                      'Start / Convert to Business',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openUpgradeToBusinessDialog(BuildContext context) {
    final bizNameCtrl = TextEditingController();
    final branchCtrl = TextEditingController(text: 'Main Branch');
    final cashierPinCtrl = TextEditingController();
    BusinessType selectedSector = BusinessType.retail;
    String? err;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 18,
          ),
          title: const Text(
            'Upgrade Personal to Business Workspace',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: TmgColors.primaryNavy,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'All existing income, expenses, savings, and receipts stay intact on your exact same account ID and Owner PIN.',
                    style: TextStyle(
                      fontSize: 12,
                      color: TmgColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        err!,
                        style: const TextStyle(
                          color: TmgColors.statusRed,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  TextField(
                    controller: bizNameCtrl,
                    decoration: const InputDecoration(
                      labelText: '1. Business / Company Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField(
                    isExpanded: true,
                    initialValue: selectedSector,
                    decoration: const InputDecoration(
                      labelText: '2. Business Sector *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: BusinessType.values
                        .map(
                          (bt) => DropdownMenuItem(
                            value: bt,
                            child: Text(bt.name.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setD(() => selectedSector = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: branchCtrl,
                    decoration: const InputDecoration(
                      labelText: '3. Main Branch Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TmgPinField(
                    controller: cashierPinCtrl,
                    label: '4. Cashier POS 4-Digit PIN *',
                    maxLength: 4,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: TmgColors.info,
                foregroundColor: TmgColors.onBrand,
              ),
              onPressed: () {
                final res = widget.store.upgradePersonalToBusiness(
                  businessName: bizNameCtrl.text.trim(),
                  sector: selectedSector,
                  mainBranchName: branchCtrl.text.trim(),
                  cashierPin: cashierPinCtrl.text.trim(),
                );
                if (res != null) {
                  setD(() => err = res);
                } else {
                  Navigator.pop(ctx);
                  TmgMessenger.success(
                    context,
                    'Upgraded to Business Workspace! All your previous data was preserved.',
                  );
                }
              },
              child: const Text('Activate Business'),
            ),
          ],
        ),
      ),
    );
  }
}
