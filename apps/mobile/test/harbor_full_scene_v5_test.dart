// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/widgets/harbor_illustration.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  testWidgets('Full scene art is bundled', (tester) async {
    await tester.runAsync(() async {
      for (final name in [
        'guide_train_scene', 'guide_storage_scene', 'guide_ship_scene',
        'guide_route_scene', 'auth_full_scene', 'register_full_scene',
        'voyage_full_scene', 'journey_full_scene',
      ]) {
        final data = await rootBundle.load('assets/art/$name.webp');
        expect(data.lengthInBytes, greaterThan(0));
      }
    });
  });

  for (final size in [const Size(360, 800), const Size(320, 568),
      const Size(852, 393)]) {
    testWidgets('Guide uses a single scene per step at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue =
          size.width == 320 ? 2 : 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await tapText(tester, 'Limanı keşfet');
      for (var index = 0; index < 4; index++) {
        expect(find.byKey(ValueKey('guide-scene-$index')), findsOneWidget);
        expect(find.byType(HarborIllustration), findsNothing);
        expect(tester.takeException(), isNull);
        await tapText(tester, index == 3 ? 'Hazırım, devam et' : 'Devam et');
      }
      expect(find.text('Misafir olarak devam et'), findsOneWidget);
    });
  }

  testWidgets('Account pages switch full background without enabling auth',
      (tester) async {
    await start(tester);
    await tapText(tester, 'Giriş yap');
    final background = find.byKey(const ValueKey('voyage-full-background'));
    expect(tester.widget<Image>(background).image,
        const AssetImage('assets/art/auth_full_scene.webp'));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    await tapText(tester, 'Hesap oluştur');
    expect(tester.widget<Image>(background).image,
        const AssetImage('assets/art/register_full_scene.webp'));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(tester.takeException(), isNull);
  });
}
