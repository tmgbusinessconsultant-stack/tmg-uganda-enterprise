// F5 family: docs/families/F5.md
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_profile.dart';
import '../../services/offline/tmg_store.dart';

import '../../widgets/tmg_messenger.dart';

class PostPartnerJobSheet extends StatefulWidget {
  final TmgStore store;
  final String? defaultBranchId;
  final bool applyDefaultPlatformFee;

  const PostPartnerJobSheet({
    super.key,
    required this.store,
    this.defaultBranchId,
    this.applyDefaultPlatformFee = false,
  });

  @override
  State<PostPartnerJobSheet> createState() => _PostPartnerJobSheetState();
}

class _PostPartnerJobSheetState extends State<PostPartnerJobSheet> {
  final _titleCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();
  final _dropoffCtrl = TextEditingController();
  final _rewardCtrl = TextEditingController(text: '60');
  final _descCtrl = TextEditingController();
  PartnerJobCategory _category = PartnerJobCategory.stockDelivery;
  PartnerType _partnerType = PartnerType.deliveryRider;
  late String _branchId;

  @override
  void initState() {
    super.initState();
    final branches = widget.store.activeBusiness.branches;
    _branchId =
        widget.defaultBranchId ??
        (branches.isNotEmpty ? branches.first.id : 'br_1');
    if (branches.isNotEmpty) {
      final br = branches.firstWhere(
        (b) => b.id == _branchId,
        orElse: () => branches.first,
      );
      _dropoffCtrl.text = br.name;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _rewardCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _submitJob() {
    final title = _titleCtrl.text.trim();
    final pickup = _pickupCtrl.text.trim();
    final dropoff = _dropoffCtrl.text.trim();
    final reward = double.tryParse(_rewardCtrl.text.trim()) ?? 0.0;

    if (title.isEmpty || pickup.isEmpty || dropoff.isEmpty || reward <= 0) {
      TmgMessenger.info(
        context,
        'Enter job title, pickup, dropoff, and a positive payout reward.',
      );
      return;
    }

    final biz = widget.store.activeBusiness;
    final feePercent = widget.applyDefaultPlatformFee
        ? widget.store.defaultMarketplaceFeePercent
        : 0.0;
    final job = PartnerJob(
      jobId: 'job_${DateTime.now().microsecondsSinceEpoch}',
      businessId: biz.id,
      branchId: _branchId,
      category: _category,
      requiredPartnerType: _partnerType,
      title: title,
      description: _descCtrl.text.trim(),
      pickupLocation: pickup,
      dropoffLocation: dropoff,
      rewardAmount: reward,
      platformFeePercent: feePercent,
      currencyCode: biz.currencyCode,
      createdAt: DateTime.now(),
    );

    final created = widget.store.createPartnerJob(job);
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final biz = widget.store.activeBusiness;
    final previewReward = double.tryParse(_rewardCtrl.text.trim()) ?? 0.0;
    final feePercent = widget.applyDefaultPlatformFee
        ? widget.store.defaultMarketplaceFeePercent
        : 0.0;
    final feeAmt = previewReward * (feePercent / 100.0);
    final netAmt = previewReward - feeAmt;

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
              const Row(
                children: [
                  Icon(Icons.add_task_rounded, color: TmgColors.primaryNavy),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Post Open Partner Job',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Publish a delivery, custom supply, or service task to verified TMG Partners.',
                style: TextStyle(fontSize: 12, color: TmgColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (biz.branches.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: _branchId,
                  decoration: const InputDecoration(
                    labelText: 'Requesting Branch',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: biz.branches
                      .map(
                        (b) => DropdownMenuItem<String>(
                          value: b.id,
                          child: Text(b.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _branchId = v);
                  },
                ),
                const SizedBox(height: 8),
              ],
              DropdownButtonFormField<PartnerType>(
                initialValue: _partnerType,
                decoration: const InputDecoration(
                  labelText: 'Partner Role Needed',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: PartnerType.values
                    .map(
                      (t) => DropdownMenuItem<PartnerType>(
                        value: t,
                        child: Text(t.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _partnerType = v;
                      if (v == PartnerType.supplier) {
                        _category = PartnerJobCategory.supplierRfq;
                      }
                      if (v == PartnerType.serviceProvider) {
                        _category = PartnerJobCategory.fieldService;
                      }
                      if (v == PartnerType.freelancer) {
                        _category = PartnerJobCategory.freelanceTask;
                      }
                      if (v == PartnerType.salesAgent) {
                        _category = PartnerJobCategory.salesCommission;
                      }
                    });
                  }
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Job Title *',
                  hintText:
                      'e.g. Deliver 20 crates of water to West Bay Branch',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pickupCtrl,
                decoration: const InputDecoration(
                  labelText: 'Pickup / Sourcing Location *',
                  hintText: 'e.g. Industrial Area Warehouse',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _dropoffCtrl,
                decoration: const InputDecoration(
                  labelText: 'Dropoff / Service Location *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _rewardCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Gross Job Reward (${biz.currencyCode}) *',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              if (feePercent > 0 && previewReward > 0) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: TmgColors.bgLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Escrow Split: Partner Net ${biz.currencyCode} ${netAmt.toStringAsFixed(2)} • Platform Fee (${feePercent.toStringAsFixed(0)}%) ${biz.currencyCode} ${feeAmt.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: TmgColors.primaryNavy,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Instructions / Notes (Optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: TmgColors.statusGreen,
                  foregroundColor: TmgColors.onBrand,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: _submitJob,
                icon: const Icon(Icons.publish_rounded),
                label: const Text('Publish Job to Partner Network'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
