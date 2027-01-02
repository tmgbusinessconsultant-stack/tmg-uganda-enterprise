import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/services/exports/consulting_export_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test('New Personal and Business accounts start in clean empty state with tenant-owned names & zero fake alerts', () {
    final store = TmgStore();

    // 1. Register a brand-new Personal account
    final pErr = store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.personal,
      bossName: 'Amina Hassan Personal',
      phone: '+97455001122',
      bossPin: '4829',
      type: BusinessType.retail,
      planName: 'Personal Free',
      feeUGX: 0,
      currencyCode: 'QAR',
      countryCode: 'QA',
      dialCode: '+974',
      branchName: '',
      openTime: '',
      closeTime: '',
      workerName: '',
      workerPin: '',
    );
    expect(pErr, isNull);
    expect(store.activeBusiness.isPersonal, isTrue);
    expect(store.activeBusiness.branches, isEmpty);
    expect(store.catalogItems, isEmpty);
    expect(store.records, isEmpty);
    expect(store.receipts, isEmpty);

    // 2. Register a brand-new Global Business account with payment receipt
    final bErr = store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.business,
      bossName: 'Al-Noor Trading Doha',
      phone: '+97455009988',
      bossPin: '5928',
      type: BusinessType.retail,
      planName: 'Business',
      feeUGX: 70,
      currencyCode: 'QAR',
      countryCode: 'QA',
      dialCode: '+974',
      branchName: 'West Bay Flagship',
      openTime: '08:00',
      closeTime: '22:00',
      workerName: 'Cashier 1',
      workerPin: '7364',
      payNowWithMoMo: true,
      momoTransactionRef: 'QAR-TXN-9001',
    );
    expect(bErr, isNull);
    expect(store.activeBusiness.isPersonal, isFalse);
    expect(store.activeBusiness.branches.length, 1);
    expect(store.activeBusiness.branches.first.name, 'West Bay Flagship');
    expect(store.catalogItems, isEmpty);
    expect(store.records, isEmpty);
    expect(store.receipts, isEmpty);

    // Payment receipt uses tenant's own business name & currency (never hardcoded UGX or TMG Uganda)
    final msgs = store.messages;
    expect(
      msgs.any(
        (m) =>
            m.text.contains('AL-NOOR TRADING DOHA') &&
            m.text.contains('QAR 70'),
      ),
      isTrue,
    );
    expect(msgs.any((m) => m.text.contains('UGX')), isFalse);

    // Consulting export uses tenant's own business name
    final summary = ConsultingExportService.buildWhatsAppDailySummary(
      business: store.activeBusiness,
      records: store.records,
      items: store.catalogItems,
    );
    expect(summary, contains('AL-NOOR TRADING DOHA'));
    expect(summary, isNot(contains('TMG UGANDA')));
  });
}
