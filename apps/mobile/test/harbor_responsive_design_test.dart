// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'dart:ui' as ui;

// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';
import 'package:mobile/presentation/widgets/harbor_stage.dart';

import 'foundation_test.dart' show start, tapText;
import 'player_features_test.dart' show tapTooltip;

void main() {
  test('Portrait stage is bounded for phones, tablets and landscape', () {
    for (final size in [
      const Size(320, 568),
      const Size(393, 852),
      const Size(430, 932),
      const Size(768, 1024),
      const Size(852, 393),
      const Size(1440, 900),
    ]) {
      final width = harborStageWidth(BoxConstraints.tight(size));
      expect(width, greaterThan(0));
      expect(width, lessThanOrEqualTo(size.width));
      if (size.width <= 600)
        expect(width, size.width);
      else
        expect(width, lessThanOrEqualTo(560));
    }
  });

  testWidgets('All new art decodes without a missing asset', (tester) async {
    await tester.runAsync(() async {
      for (final name in [
        'page_harbor',
        'journey_coast',
        'endless_ship',
        'guide_train',
        'guide_storage',
      ]) {
        final bytes = await rootBundle.load('assets/art/$name.webp');
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0));
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }
    });
  });

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets('Landing, settings and auth adapt to $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 22, bottom: 16);
      tester.platformDispatcher.textScaleFactorTestValue = size.width == 320
          ? 2
          : 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      final stage = find.byKey(const ValueKey('harbor-portrait-stage'));
      expect(stage, findsOneWidget);
      expect(tester.getSize(stage).width, lessThanOrEqualTo(size.width));
      final local = tester.element(stage).l10n;
      expect(find.text(local.tagline), findsNothing);
      await tapTooltip(tester, local.settings);
      expect(find.byKey(const ValueKey('harbor-page-stage')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, local.signIn);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, local.continueGuest);
      await tapText(tester, 'Journey');
      expect(find.byType(JourneyMapScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('journey-region-summary')),
        findsOneWidget,
      );
      final region = find.byKey(const ValueKey('journey-region-turkey'));
      final action = find.descendant(
        of: region,
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.widget<FilledButton>(action).onPressed, isNotNull);
      expect(find.text(local.noChaptersTitle), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
