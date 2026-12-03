// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('Welcome guide explains four concepts and returns to welcome', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Limanı keşfet');
    expect(find.text('Trenden yükleri al'), findsOneWidget);
    await tapText(tester, 'Devam et');
    expect(find.text('Geçici depoyu akıllıca kullan'), findsOneWidget);
    await tapText(tester, 'Devam et');
    expect(find.text('Gemilere doğru yükle'), findsOneWidget);
    await tapText(tester, 'Devam et');
    expect(find.text('Limanı çöz, rotayı yönet'), findsOneWidget);
    await tapText(tester, 'Hazırım, devam et');
    expect(find.text('Misafir olarak devam et'), findsOneWidget);
    expect(find.text('Oyna'), findsNothing);
  });

  testWidgets('Guest can skip and replay guide and open Endless', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Misafir olarak devam et');
    await tapText(tester, 'Limanı keşfet');
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Geçici depoyu akıllıca kullan'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Trenden yükleri al'), findsOneWidget);
    await tapText(tester, 'Atla');
    expect(find.text('Oyna'), findsOneWidget);
    await tapText(tester, 'Limanı keşfet');
    expect(find.text('Trenden yükleri al'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Oyna'), findsOneWidget);
    await tapText(tester, 'Oyna');
    expect(find.text('Journey'), findsOneWidget);
    expect(find.text('Endless'), findsOneWidget);
    expect(find.text('YAKINDA'), findsNWidgets(2));
    await tapText(tester, 'Endless');
    final startButton = find.widgetWithText(FilledButton, 'Oyunu başlat');
    expect(startButton, findsOneWidget);
    expect(tester.widget<FilledButton>(startButton).onPressed, isNotNull);
    await tester.ensureVisible(startButton);
    await tester.pumpAndSettle();
    await tester.tap(startButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
  });

  testWidgets(
    'Guide remains usable on a small screen with large text and reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await start(tester);
      await tapText(tester, 'Limanı keşfet');
      for (var index = 0; index < 4; index++) {
        await tester.drag(
          find.byType(SingleChildScrollView).hitTestable().first,
          const Offset(0, -320),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tapText(tester, index == 3 ? 'Hazırım, devam et' : 'Devam et');
      }
      expect(find.text('Misafir olarak devam et'), findsOneWidget);
    },
  );
}
