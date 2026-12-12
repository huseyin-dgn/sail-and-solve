// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/mode_screens.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  testWidgets('Voyage assets are bundled', (tester) async {
    await tester.runAsync(() async {
      for (final name in [
        'auth_v4_header',
        'register_v4_header',
        'voyage_panorama',
        'voyage_water',
        'port_scene_1',
        'port_scene_2',
        'port_scene_3',
        'port_scene_4',
      ]) {
        expect(
          (await rootBundle.load('assets/art/$name.webp')).lengthInBytes,
          greaterThan(0),
        );
      }
    });
  });

  testWidgets('Route shows only supplied chapter metadata', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: ChapterSelectionScreen(
          chapters: [
            ChapterSummary(
              id: 'fixture-a',
              title: 'Fixture A',
              description: 'Example only',
            ),
            ChapterSummary(
              id: 'fixture-b',
              title: 'Fixture B',
              description: 'Example only',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChapterCard), findsNWidgets(2));
    expect(find.text('Fixture A'), findsOneWidget);
    expect(find.text('Fixture B'), findsOneWidget);
    expect(
      tester
          .widgetList<FilledButton>(find.byType(FilledButton))
          .every((button) => button.onPressed == null),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets('Voyage auth and mode pages at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = size.width == 320
          ? 2
          : 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      final local = tester
          .element(find.byKey(const ValueKey('harbor-portrait-stage')))
          .l10n;
      await tapText(tester, local.signIn);
      const pageKey = ValueKey('minimal-auth-page');
      const submitKey = ValueKey('minimal-auth-submit');
      expect(find.byKey(pageKey), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        tester.widget<FilledButton>(find.byKey(submitKey)).onPressed,
        isNull,
      );
      await tapText(tester, local.createAccount);
      expect(find.byKey(pageKey), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(
        tester.widget<FilledButton>(find.byKey(submitKey)).onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
