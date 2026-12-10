// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/app.dart' show WelcomeScreen;
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/widgets/premium_ui.dart';
import 'package:mobile/presentation/widgets/welcome_landing.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(844, 390),
  ]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('Welcome controls fit $size at text scale $scale', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(
          MaterialApp(
            locale: const Locale('tr'),
            theme: PremiumTheme.data,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WelcomeScreen(onGuest: () async {}),
            routes: {
              '/onboarding': (_) => const Scaffold(body: Text('guide-route')),
              '/settings': (_) => const Scaffold(body: Text('settings-route')),
            },
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(WelcomeLanding), findsOneWidget);
        final art = t.widget<Image>(
          find.byKey(const ValueKey('full-bleed-harbor-art')),
        );
        expect(art.fit, BoxFit.cover);
        expect(
          find.byWidgetPredicate((w) => w is FilledButton),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate((w) => w is OutlinedButton),
          findsNWidgets(3),
        );
        final l10n = AppLocalizations.of(
          t.element(find.byType(WelcomeLanding)),
        );
        expect(find.text(l10n.welcomeAccountNotice), findsNothing);
        expect(find.text('Hesap sistemi yakında'), findsNothing);
        for (final label in [
          l10n.continueGuest,
          l10n.signIn,
          l10n.createAccount,
          l10n.harborGuide,
        ]) {
          final target = find.text(label);
          expect(target, findsOneWidget);
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          expect(target.hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
        }
        await t.tap(find.text(l10n.harborGuide));
        await t.pumpAndSettle();
        expect(find.text('guide-route'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        final settings = find.byTooltip(l10n.settings);
        await t.ensureVisible(settings);
        await t.pumpAndSettle();
        await t.tap(settings);
        await t.pumpAndSettle();
        expect(find.text('settings-route'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}
