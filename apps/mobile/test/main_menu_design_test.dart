// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/menu_screens.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('Menu artwork is bundled and stays below 100 KiB', (t) async {
    await t.runAsync(() async {
      var total = 0;
      for (final file in [
        'menu_day_harbor',
        'menu_journey_coast',
        'menu_endless_cargo',
      ]) {
        final data = await rootBundle.load('assets/art/$file.webp');
        expect(data.lengthInBytes, greaterThan(0));
        total += data.lengthInBytes;
      }
      expect(total, lessThan(100 * 1024));
    });
  });

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(844, 390),
  ]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('Main menu fits $size at text scale $scale', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = const FakeViewPadding(top: 20, bottom: 12);
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPadding);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final locale = scale == 1.0 ? const Locale('tr') : const Locale('en');
        await start(t, locale: locale);
        final welcome = t.element(find.byType(Scaffold));
        await tapText(t, welcome.l10n.continueGuest);
        final menu = find.byType(MainMenu);
        expect(menu, findsOneWidget);
        final s = t.element(menu).l10n;
        final stage = find.byKey(const ValueKey('harbor-portrait-stage'));
        expect(t.getSize(stage).width, lessThanOrEqualTo(size.width));
        expect(
          find.byKey(const ValueKey('menu-profile-capsule')),
          findsOneWidget,
        );
        expect(find.text(s.harborGuide), findsNothing);
        expect(find.text(s.artNotice), findsNothing);
        expect(
          find.byKey(const ValueKey('full-bleed-harbor-art')),
          findsOneWidget,
        );
        final brand = find.byKey(const ValueKey('sail-brand-art'));
        final hero = find.byKey(const ValueKey('full-bleed-harbor-art'));
        expect(t.getCenter(brand).dx, closeTo(t.getCenter(stage).dx, 1));
        expect(
          t.getSize(hero).height,
          closeTo(t.getSize(stage).width * .40, 1),
        );
        final avatarClip = find.descendant(
          of: find.byKey(const ValueKey('menu-profile-capsule')),
          matching: find.byType(ClipOval),
        );
        expect(avatarClip, findsOneWidget);
        expect(t.getSize(avatarClip), const Size(48, 48));
        for (final mode in ['Journey', 'Endless']) {
          final subtitle = mode == 'Journey'
              ? s.journeyDescription
              : s.endlessDescription;
          expect(t.widget<Text>(find.text(mode)).textAlign, TextAlign.center);
          expect(
            t.widget<Text>(find.text(subtitle)).textAlign,
            TextAlign.center,
          );
          expect(
            t.getCenter(find.text(mode)).dx,
            closeTo(t.getCenter(find.text(subtitle)).dx, 1),
          );
        }
        final targets = [
          find.byKey(const ValueKey('menu-profile-capsule')),
          find.byTooltip(s.settings),
          find.text('Journey'),
          find.text('Endless'),
          find.text(s.helpCenter),
          find.text(s.about),
          find.text(s.endGuest),
        ];
        for (final target in targets) {
          expect(target, findsOneWidget);
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          expect(target.hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
        }
        // The whole capsule, not only the avatar, is interactive.
        final profile = targets.first;
        await t.ensureVisible(profile);
        await t.pumpAndSettle();
        await t.tap(profile);
        await t.pumpAndSettle();
        expect(menu, findsNothing);
        expect(
          find.byKey(const ValueKey('profile-avatar-picker')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('profile-header-wallet')),
          findsOneWidget,
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(menu, findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}
