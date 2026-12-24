import 'package:tmg_app/models/message_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('P0-01: Newly registered client starts with 100% empty financial, inventory, customer & water workspaces', () {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Doha Fresh Mart',
      bossName: 'Tariq Al-Mansoori',
      bossPin: '4829',
      phone: '+97455123456',
      type: BusinessType.retail,
      planName: 'Enterprise Plan',
      feeUGX: 50000,
      branchName: 'West Bay Main',
      openTime: '08:00',
      closeTime: '22:00',
      managerName: 'Nadia',
      managerPin: '7391',
      currencyCode: 'QAR',
      countryCode: 'QA',
      dialCode: '+974',
    );

    final newBizId = store.activeBusiness.id;
    expect(newBizId.startsWith('biz_'), isTrue);
    expect(newBizId, isNot('biz_001'));
    expect(newBizId, isNot('biz_002'));
    expect(store.activeBusiness.isDemo, isFalse);

    // Zero pre-populated financial, sales, expense, inventory, POS, customer or water meter readings
    expect(store.records, isEmpty);
    expect(store.catalogItems, isEmpty);
    expect(store.allReceipts.where((r) => r.businessId == newBizId), isEmpty);
    expect(store.allCustomers.where((c) => c.businessId == newBizId), isEmpty);
    expect(store.activeBusiness.momoPayments, isEmpty);
    expect(store.waterCustomersForActiveCompany(), isEmpty);
    expect(
      store.allWaterReadings.where((r) => r.companyId == newBizId),
      isEmpty,
    );
  });

  test('P0-02: Both online and offline client registrations appear in Platform Admin liveBusinesses without duplicates', () {
    final store = TmgStore();

    // 1. Online client registration
    store.isCloudConnected = true;
    store.registerNewClient(
      businessName: 'Online Client Alpha',
      bossName: 'Alpha Owner',
      bossPin: '2580',
      phone: '+256771000111',
      type: BusinessType.retail,
      planName: 'Business Plan',
      feeUGX: 30000,
      branchName: 'Kampala Central',
      openTime: '08:00',
      closeTime: '21:00',
      managerPin: '3690',
    );
    final alphaId = store.activeBusiness.id;

    // 2. Offline client registration
    store.isCloudConnected = false;
    store.registerNewClient(
      businessName: 'Offline Client Beta',
      bossName: 'Beta Owner',
      bossPin: '1470',
      phone: '+256772000222',
      type: BusinessType.pharmacy,
      planName: 'Enterprise Plan',
      feeUGX: 50000,
      branchName: 'Entebbe Road',
      openTime: '08:00',
      closeTime: '22:00',
      managerPin: '9510',
    );
    final betaId = store.activeBusiness.id;
    expect(store.pendingSyncCount, greaterThan(0));

    // Reconnect and verify Platform Admin sees both live tenants without demo pollution or duplicates
    store.isCloudConnected = true;
    store.currentUserRole = 'ADMIN';
    store.setShowDemoClientsInAdmin(false);

    final visibleIds = store.adminVisibleBusinesses.map((b) => b.id).toList();
    expect(visibleIds, contains(alphaId));
    expect(visibleIds, contains(betaId));
    expect(visibleIds, isNot(contains('biz_001')));
    expect(visibleIds.where((id) => id == alphaId).length, 1);
    expect(visibleIds.where((id) => id == betaId).length, 1);
  });

  test('P0-03: Complete financial, inventory & customer recovery across Device A logout and Device B hydration', () {
    // Device A: register client and create real inventory, customer, and daily sales/expense record
    final deviceA = TmgStore();
    deviceA.registerNewClient(
      businessName: 'CrossDevice Logistics Ltd',
      bossName: 'Kato David',
      bossPin: '6428',
      phone: '+256700112233',
      type: BusinessType.retail,
      planName: 'Enterprise Plan',
      feeUGX: 50000,
      branchName: 'Industrial Area',
      openTime: '08:00',
      closeTime: '20:00',
      managerPin: '8246',
    );
    final bizId = deviceA.activeBusiness.id;
    final branchId = deviceA.activeBusiness.branches.first.id;

    final addErr = deviceA.addCatalogItem(
      CatalogItemModel(
        id: 'itm_cross_1',
        businessId: bizId,
        branchId: branchId,
        name: 'Solar Inverter 5kW',
        category: 'Energy',
        costPriceUGX: 1200000,
        sellingPriceUGX: 1650000,
        stockQty: 4,
        reorderLevel: 2,
      ),
    );
    expect(addErr, isNull);

    final customer = deviceA.findOrCreateCustomer(
      name: 'Nakasero Clinic',
      phone: '+256777999888',
    );
    deviceA.allRecords.add(
      DailyRecordModel(
        id: 'rec_cross_1',
        businessId: bizId,
        branchId: branchId,
        date: DateTime.now(),
        totalSalesUGX: 1650000,
        totalExpensesUGX: 150000,
        recordedByWorkerName: 'Kato David',
      ),
    );

    final cloudSnapshot = <String, dynamic>{
      'id': bizId,
      'bossName': 'Kato David',
      'phone': '+256700112233',
      'planName': 'Enterprise Plan',
      'currencyCode': 'UGX',
      'countryCode': 'UG',
      'branches': [
        {
          'id': branchId,
          'name': 'Industrial Area',
          'openTime': '08:00',
          'closeTime': '20:00',
        },
      ],
      'products': deviceA.catalogItems
          .map(
            (p) => {
              'id': p.id,
              'businessId': p.businessId,
              'branchId': p.branchId,
              'name': p.name,
              'category': p.category,
              'costPriceUGX': p.costPriceUGX,
              'sellingPriceUGX': p.sellingPriceUGX,
              'stockQty': p.stockQty,
              'reorderLevel': p.reorderLevel,
            },
          )
          .toList(),
      'customers': [
        {
          'id': customer.id,
          'businessId': bizId,
          'name': customer.name,
          'phone': customer.phone,
          'lastVisitAt': customer.lastVisitAt.toIso8601String(),
        },
      ],
      'records': deviceA.records
          .map(
            (r) => {
              'id': r.id,
              'businessId': r.businessId,
              'branchId': r.branchId,
              'date': r.date.toIso8601String(),
              'totalSalesUGX': r.totalSalesUGX,
              'totalExpensesUGX': r.totalExpensesUGX,
              'recordedByWorkerName': r.recordedByWorkerName,
            },
          )
          .toList(),
    };

    // Device A signs out
    deviceA.logout();
    expect(deviceA.currentUserRole, isNull);

    // Device B (fresh instance) hydrates tenant from cloud (even if a skeleton entry already existed)
    final deviceB = TmgStore();
    deviceB.hydrateCloudTenantToSession({
      'id': bizId,
      'bossName': 'Kato David',
    });
    deviceB.hydrateCloudTenantToSession(cloudSnapshot);

    expect(deviceB.activeBusiness.id, bizId);
    expect(deviceB.catalogItems.length, 1);
    expect(deviceB.catalogItems.first.name, 'Solar Inverter 5kW');
    expect(deviceB.allCustomers.where((c) => c.businessId == bizId).length, 1);
    expect(deviceB.records.length, 1);
    expect(deviceB.records.first.totalSalesUGX, 1650000);
    expect(deviceB.records.first.totalExpensesUGX, 150000);
  });

  test('P0-04: Cross-dashboard Boss <-> Worker messaging, offline delivery sync & read receipts', () {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Kampala Express',
      bossName: 'Sarah Boss',
      bossPin: '3579',
      phone: '+256701234567',
      type: BusinessType.retail,
      planName: 'Enterprise Plan',
      feeUGX: 50000,
      branchName: 'Acacia Mall',
      openTime: '08:00',
      closeTime: '22:00',
      managerName: 'Brian Worker',
      managerPin: '9753',
    );
    final bizId = store.activeBusiness.id;
    final branch = store.activeBusiness.branches.first;
    final worker = branch.workers.first;

    // 1. Boss sends message while offline -> queued in 'pending' state (not falsely 'delivered')
    store.isCloudConnected = false;
    store.sendMessage(
      channel: MessageChannel.bossToWorker,
      branchId: branch.id,
      senderRole: 'BOSS',
      senderName: 'Sarah Boss',
      text: 'Please verify evening cash float before closing.',
    );
    final pendingMsg = store.allMessages.lastWhere(
      (m) => m.businessId == bizId,
    );
    expect(pendingMsg.deliveryState, MessageDeliveryState.pending);
    expect(pendingMsg.deliveredAt, isNull);

    // 2. Cloud reconnects -> server accepts message ('sent'), still awaiting recipient acknowledgment
    store.isCloudConnected = true;
    final promoted = store.syncMessageDeliveryReceipts();
    expect(promoted, greaterThanOrEqualTo(1));
    final serverAcceptedMsg = store.allMessages.lastWhere(
      (m) => m.businessId == bizId,
    );
    expect(serverAcceptedMsg.deliveryState, MessageDeliveryState.sent);
    expect(serverAcceptedMsg.deliveredAt, isNull);

    // 3. Recipient Worker device acknowledges receipt -> transitions to 'delivered' with deliveredAt timestamp
    final acked = store.acknowledgeMessageDelivery(
      messageId: serverAcceptedMsg.id,
      recipientRole: 'WORKER',
      recipientName: worker.name,
    );
    expect(acked, isTrue);
    final deliveredMsg = store.allMessages.lastWhere(
      (m) => m.businessId == bizId,
    );
    expect(deliveredMsg.deliveryState, MessageDeliveryState.delivered);
    expect(deliveredMsg.deliveredAt, isNotNull);

    // 4. Worker opens thread on Branch dashboard -> marks message 'read' with readAt timestamp
    store.currentUserRole = 'WORKER';
    store.activeWorkerId = worker.id;
    store.loggedInBranchId = branch.id;
    store.loggedInUserName = worker.name;

    final markedRead = store.markThreadMessagesRead(
      channel: MessageChannel.bossToWorker,
      branchId: branch.id,
      readerRole: 'WORKER',
      readerName: worker.name,
    );
    expect(markedRead, 1);
    final readMsg = store.allMessages.lastWhere((m) => m.businessId == bizId);
    expect(readMsg.deliveryState, MessageDeliveryState.read);
    expect(readMsg.readAt, isNotNull);
  });
}
