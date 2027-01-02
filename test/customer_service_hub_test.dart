import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group(
    'Priority 3: Omnichannel Customer Service Hub (East Africa, GCC & India)',
    () {
      test('1. Normalizes E.164 phone digits accurately for Qatar (+974), India (+91) & East Africa (+256/+254)', () {
        expect(
          CustomerServiceHubEngine.normalizePhoneDigits(
            '7045 4450',
            currencyCode: 'QAR',
          ),
          equals('97470454450'),
        );
        expect(
          CustomerServiceHubEngine.normalizePhoneDigits(
            '98765 43210',
            currencyCode: 'INR',
          ),
          equals('919876543210'),
        );
        expect(
          CustomerServiceHubEngine.normalizePhoneDigits(
            '0772 123 456',
            currencyCode: 'UGX',
          ),
          equals('256772123456'),
        );
        expect(
          CustomerServiceHubEngine.normalizePhoneDigits(
            '0712 345 678',
            currencyCode: 'KES',
          ),
          equals('254712345678'),
        );
      });

      test('2. Composes region-localized WhatsApp & SMS messages (India UPI/GST, Qatar QAR, Uganda MoMo)', () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        store.updateCompanyCurrency('INR');
        final indiaCustomer = CustomerModel(
          id: 'cust_in_01',
          businessId: store.activeBusiness.id,
          name: 'Aarav Sharma',
          phone: '9876543210',
          creditBalanceUGX: 4500,
          lastVisitAt: DateTime.now(),
        );
        final indiaMsg = CustomerServiceHubEngine.composeMessage(
          store: store,
          customer: indiaCustomer,
          templateType: 'payment_reminder',
          channel: 'whatsapp',
        );
        expect(indiaMsg.normalizedPhone, equals('919876543210'));
        expect(indiaMsg.messageBody, contains('UPI'));
        expect(indiaMsg.messageBody, contains('GST'));
        expect(indiaMsg.launchUri.toString(), startsWith('https://wa.me'));
        store.updateCompanyCurrency('QAR');
        final qatarCustomer = CustomerModel(
          id: 'cust_qa_01',
          businessId: store.activeBusiness.id,
          name: 'Tariq Al-Mansoori',
          phone: '70454450',
          creditBalanceUGX: 1200,
          lastVisitAt: DateTime.now(),
        );
        final qatarSms = CustomerServiceHubEngine.composeMessage(
          store: store,
          customer: qatarCustomer,
          templateType: 'order_update',
          channel: 'sms',
        );
        expect(qatarSms.normalizedPhone, equals('97470454450'));
        expect(qatarSms.launchUri.toString(), startsWith('sms:+97470454450'));
      });
      test(
        '3. Builds 360 Customer Profile & tracks Support Tickets end-to-end',
        () {
          final store = TmgStore();
          store.enterDemoWorkspace(role: 'BOSS');
          final biz = store.activeBusiness;
          final vip = CustomerModel(
            id: 'cust_vip_01',
            businessId: biz.id,
            name: 'Grace Namukasa',
            phone: '+256772555111',
            totalSpentUGX: 950000,
            creditBalanceUGX: 150000,
            visitCount: 7,
            lastVisitAt: DateTime.now(),
          );
          final ticket = CustomerServiceHubEngine.createTicket(
            businessId: biz.id,
            customerId: vip.id,
            customerName: vip.name,
            customerPhone: vip.phone,
            subject: 'Requesting GST/TIN tax invoice copy for last delivery',
          );
          expect(ticket.status, equals(SupportTicketStatus.open));
          final profile = CustomerServiceHubEngine.build360Profile(store, vip);
          expect(profile.loyaltyTier, equals('VIP'));
          expect(profile.tickets.length, equals(1));
          expect(profile.aiSummary, contains('VIP client'));
          expect(profile.aiSummary, contains('1 open ticket'));
          CustomerServiceHubEngine.resolveTicket(
            ticket.id,
            note: 'PDF Invoice sent on WhatsApp',
          );
          expect(
            CustomerServiceHubEngine.ticketsForBusiness(biz.id).first.status,
            equals(SupportTicketStatus.resolved),
          );
        },
      );
    },
  );
}
