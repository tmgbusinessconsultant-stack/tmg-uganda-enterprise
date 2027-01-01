import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/features/partners/partner_admin_oversight_card.dart';
import 'package:tmg_app/features/partners/partner_hub_screen.dart';
import 'package:tmg_app/features/partners/post_partner_job_sheet.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() {
    tempHiveDir = Directory.systemTemp.createTempSync('tmg_partner_e2e_');
    Hive.init(tempHiveDir.path);
    final proof = File('${tempHiveDir.path}/proof.png')
      ..writeAsBytesSync([137, 80, 78, 71]);
    FilePickerPlatform.instance = _FakeFilePicker(proof.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempHiveDir.existsSync()) {
      try {
        tempHiveDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets(
    'Phase 2B Sprint 2 E2E: Register -> Admin Verify KYC -> Branch Post Job -> Partner Accept & Earn Payout',
    (tester) async {
      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      final activeIdx = store.businesses.indexWhere(
        (b) => b.id == store.activeBusiness.id,
      );
      if (activeIdx >= 0) {
        store.businesses[activeIdx] = store.activeBusiness.copyWith(
          currencyCode: 'QAR',
        );
      }

      // 1. Job-seeker registers as Delivery Rider (starts PENDING_VERIFICATION)
      final registered = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'draft_ashok',
          type: PartnerType.deliveryRider,
          fullName: 'Ashok Rider',
          phone: '+97455001122',
          countryCode: 'QA',
          currencyCode: 'QAR',
          accessPin: '1234',
          nationalIdRef: 'QID-29512345678',
          vehicleType: 'Motorcycle',
          payoutMethod: 'Mobile Money',
          payoutAccount: '+97455001122',
          createdAt: DateTime(2026, 12, 5),
        ),
      );
      expect(registered.isVerified, isFalse);

      // 2. Branch Manager posts an open delivery job (QAR 60) via PostPartnerJobSheet modal
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => PostPartnerJobSheet(store: store),
                ),
                child: const Text('Open Post Job'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Post Job'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).at(0),
        'Deliver 20 crates of water to West Bay Branch',
      );
      await tester.enterText(
        find.byType(TextField).at(1),
        'Industrial Area Warehouse',
      );
      await tester.tap(find.text('Publish Job to Partner Network'));
      await tester.pumpAndSettle();

      expect(store.allPartnerJobs.length, 1);
      final job = store.allPartnerJobs.first;
      expect(job.rewardAmount, 60.0);
      expect(job.currencyCode, 'QAR');

      // 3. Unverified partner cannot accept job yet
      final blockedErr = store.acceptPartnerJob(
        jobId: job.jobId,
        partnerId: registered.partnerId,
      );
      expect(blockedErr, isNotNull);

      // 4. TMG Admin approves KYC in PartnerAdminOversightCard
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(children: [PartnerAdminOversightCard(store: store)]),
          ),
        ),
      );
      await tester.ensureVisible(find.text('Approve KYC'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve KYC'));
      await tester.pumpAndSettle();

      final verifiedPartner = store.allPartners.firstWhere(
        (p) => p.partnerId == registered.partnerId,
      );
      expect(verifiedPartner.isVerified, isTrue);

      // 5. Verified Partner opens PartnerHubScreen, accepts job, completes delivery, and gets paid QAR 60
      await tester.pumpWidget(
        MaterialApp(
          home: PartnerHubScreen(
            store: store,
            partner: verifiedPartner,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Accept Job'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Complete & Get Paid'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      final wallet = store.allPartnerWallets[verifiedPartner.partnerId]!;
      expect(wallet.availableBalance, 60.0);
      expect(wallet.lifetimeEarnings, 60.0);
      expect(find.text('QAR 60.00'), findsOneWidget);
    },
  );
}

base class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile(this._path);
  final String _path;
  @override
  String get name => 'proof.png';
  @override
  Uri get uri => Uri.file(_path);
  @override
  XFile get xFile => XFile(_path);
  @override
  int? lengthSync() => 4;
  @override
  Future<int?> length() async => 4;
  @override
  Future<Uint8List> readAsBytes() async =>
      Uint8List.fromList([137, 80, 78, 71]);
  @override
  Stream<Uint8List> readAsByteStream() async* {
    yield await readAsBytes();
  }
}

class _FakeFilePicker extends FilePickerPlatform {
  _FakeFilePicker(this._path);
  final String _path;
  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => [_FakePlatformFile(_path)];
}
