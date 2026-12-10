// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/app.dart' show WelcomeScreen;
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/info_screens.dart';
import 'package:mobile/presentation/screens/menu_screens.dart';
import 'package:mobile/presentation/screens/settings_screen.dart';

import 'foundation_test.dart' show start, tapText;

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  for (final locale in [const Locale('tr'), const Locale('en')]) {
    testWidgets('Retired harbor guide is absent in ${locale.languageCode}', (
      tester,
    ) async {
      await start(tester, locale: locale);
      final welcome = find.byType(WelcomeScreen);
      final s = tester.element(welcome).l10n;
      expect(find.text(s.harborGuide), findsNothing);
      expect(find.text(s.signIn), findsOneWidget);
      expect(find.text(s.createAccount), findsOneWidget);

      // Old bookmarks must not recreate the retired guide.
      Navigator.of(tester.element(welcome)).pushNamed('/onboarding');
      await tester.pumpAndSettle();
      expect(welcome, findsOneWidget);
      expect(find.byType(PageView), findsNothing);
      expect(find.text(s.onboardingTrainTitle), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tapText(tester, s.continueGuest);
      final menu = find.byType(MainMenu);
      expect(menu, findsOneWidget);
      expect(find.text(s.harborGuide), findsNothing);
      expect(find.text(s.artNotice), findsNothing);
      expect(find.byKey(const ValueKey('premium-journey')), findsOneWidget);
      expect(find.byKey(const ValueKey('premium-endless')), findsOneWidget);
      expect(find.text(s.endGuest), findsOneWidget);

      Navigator.of(tester.element(menu)).pushNamed('/onboarding');
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget);
      expect(find.byType(PageView), findsNothing);
      expect(find.text(s.onboardingTrainTitle), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tapText(tester, s.helpCenter);
      expect(find.byType(HelpCenterScreen), findsOneWidget);
      expect(find.text(s.harborGuide), findsNothing);
      await tapText(tester, s.storageQuestion);
      expect(find.text(s.storageAnswer), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tapText(tester, s.about);
      expect(find.byType(AboutScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final settings = find.byTooltip(s.settings);
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      expect(settings.hitTestable(), findsOneWidget);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text(s.harborGuide), findsNothing);
      expect(find.text(s.helpCenter), findsOneWidget);
      expect(find.text(s.about), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
