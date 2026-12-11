// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_info.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/widgets/harbor_support_page.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  for (final size in [const Size(320, 568), const Size(844, 390)]) {
    testWidgets('Harbor support screens fit $size and return to menu', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 20, bottom: 12);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final locale = size.width == 320
          ? const Locale('tr')
          : const Locale('en');
      await start(tester, locale: locale);
      final s = tester.element(find.byType(Scaffold)).l10n;
      await tapText(tester, s.continueGuest);

      Future<void> tapTarget(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        expect(target.hitTestable(), findsOneWidget);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      void checkPage(String title) {
        expect(find.byType(HarborSupportPage), findsOneWidget);
        expect(
          find.byKey(const ValueKey('support-harbor-art')),
          findsOneWidget,
        );
        final heading = find.byKey(const ValueKey('support-page-title'));
        expect(tester.widget<Text>(heading).data, title);
        expect(tester.getSize(heading).width, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);
      }

      await tapTarget(find.byTooltip(s.settings));
      checkPage(s.settings);
      expect(find.byType(Slider), findsNothing);
      await tapText(tester, s.soundPreferences);
      await tapTarget(find.byType(Slider).first);
      expect(tester.takeException(), isNull);
      await tapText(tester, s.soundPreferences);
      expect(find.byType(Slider), findsNothing);
      await tapText(tester, s.controls);
      expect(find.text(s.reduceAnimations), findsOneWidget);
      await tapText(tester, s.controls);
      await tapText(tester, s.helpCenter);
      checkPage(s.helpCenter);
      expect(find.byType(ExpansionTile), findsNWidgets(8));
      expect(find.byKey(const ValueKey('help-tutorials')), findsOneWidget);
      await tapText(tester, s.storageQuestion);
      expect(find.text(s.storageAnswer), findsOneWidget);
      await tapText(tester, s.storageQuestion);
      expect(find.text(s.storageAnswer), findsNothing);
      await tapTarget(find.byTooltip(s.back));
      checkPage(s.settings);
      await tapText(tester, s.about);
      checkPage(s.about);
      expect(find.text(s.versionLabel(AppInfo.version)), findsOneWidget);
      await tapText(tester, s.licenses);
      expect(find.byType(LicensePage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      checkPage(s.about);
      await tapTarget(find.byTooltip(s.back));
      await tapTarget(find.byTooltip(s.back));
      expect(find.byType(HarborSupportPage), findsNothing);
      expect(find.byKey(const ValueKey('premium-journey')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
