import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/presentation/widgets/marketing_media_studio_screen.dart';

void main() {
  testWidgets('Studio shell matches video order and layout', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: MarketingMediaStudioScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Studio'), findsOneWidget);
    expect(find.text('CONVERT & COMPRESS'), findsOneWidget);
    expect(find.text('Compress'), findsWidgets);
    expect(find.text('Convert'), findsOneWidget);
    expect(find.text('AUDIO'), findsOneWidget);
    expect(find.text('Remove noise'), findsOneWidget);
    expect(find.text('1  Source file'), findsOneWidget);
    expect(find.text('2  Configure'), findsOneWidget);
    expect(find.text('3  Recent'), findsOneWidget);
    expect(find.text('Choose file'), findsOneWidget);
    expect(find.text('From Home'), findsOneWidget);

    await tester.tap(find.byKey(const Key('studio_library_tab')));
    await tester.pumpAndSettle();
    expect(find.text('All 0'), findsOneWidget);
    expect(find.text('Completed 0'), findsOneWidget);
    expect(find.text('Failed 0'), findsOneWidget);
    expect(find.text('No files yet'), findsOneWidget);
  });

  testWidgets('Studio shell fits mobile width', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: MarketingMediaStudioScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Studio'), findsOneWidget);
    expect(find.text('1  Source file'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
