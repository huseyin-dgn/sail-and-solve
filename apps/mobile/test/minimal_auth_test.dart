// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/infrastructure/unavailable_auth_service.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/auth_screen.dart';
import 'package:mobile/presentation/widgets/premium_ui.dart';

void main() {
  for (final kind in AuthKind.values) {
    for (final locale in [const Locale('tr'), const Locale('en')]) {
      testWidgets('Minimal $kind / $locale has no art and fits keyboard', (
        tester,
      ) async {
        tester.view.physicalSize = locale.languageCode == 'tr'
            ? const Size(320, 568)
            : const Size(844, 390);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var guestCalls = 0;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AuthScreen(
              kind: kind,
              service: const UnavailableAuthService(),
              onGuest: () async {
                guestCalls++;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        final page = find.byKey(const ValueKey('minimal-auth-page'));
        final submit = find.byKey(const ValueKey('minimal-auth-submit'));
        final scroll = find.byKey(const ValueKey('minimal-auth-scroll'));
        expect(
          tester.widget<Scaffold>(page).backgroundColor,
          PremiumPalette.background,
        );
        expect(tester.getSize(scroll).width, lessThanOrEqualTo(460));
        expect(find.byType(Image), findsNothing);
        expect(find.text('Sail & Solve'), findsOneWidget);
        final fields = find.byType(TextFormField);
        expect(
          fields,
          findsNWidgets(switch (kind) {
            AuthKind.login => 2,
            AuthKind.register => 4,
            AuthKind.reset => 1,
          }),
        );
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        final l10n = tester.element(page).l10n;
        expect(find.text(l10n.authNotice), findsOneWidget);
        await tester.ensureVisible(fields.last);
        await tester.pumpAndSettle();
        await tester.tap(fields.last);
        await tester.pumpAndSettle();
        tester.view.viewInsets = FakeViewPadding(
          bottom: locale.languageCode == 'tr' ? 240 : 150,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final guest = find.text(l10n.continueGuest);
        await tester.ensureVisible(guest);
        await tester.pumpAndSettle();
        await tester.tap(guest);
        await tester.pumpAndSettle();
        expect(guestCalls, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
