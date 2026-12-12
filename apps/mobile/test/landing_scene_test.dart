// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'foundation_test.dart' show start, tapText;
import 'player_features_test.dart' show tapTooltip;

void main() {
  for (final size in [const Size(390, 844), const Size(1037, 703)]) {
    testWidgets('Full bleed harbor on $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await start(tester);
      final stage = find.byKey(const ValueKey('harbor-portrait-stage'));
      final art = find.byKey(const ValueKey('full-bleed-harbor-art'));
      expect(stage, findsOneWidget);
      expect(art, findsOneWidget);
      expect(tester.widget<Image>(art).fit, BoxFit.cover);
      expect(
        tester.getCenter(art).dx,
        closeTo(tester.getCenter(stage).dx, .01),
      );
      expect(tester.getSize(art).width, tester.getSize(stage).width);
      if (size.width > 600) {
        expect(tester.getSize(stage).width, lessThanOrEqualTo(560));
      }
      await tapTooltip(tester, 'Ayarlar');
      expect(find.text('Ayarlar'), findsOneWidget);
      expect(find.text('Hesap yönetimi'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, 'Misafir olarak devam et');
      expect(art, findsOneWidget);
      expect(find.byKey(const ValueKey('premium-journey')), findsOneWidget);
      expect(find.byKey(const ValueKey('premium-endless')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
