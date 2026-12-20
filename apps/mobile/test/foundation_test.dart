// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/form_rules.dart';
import 'package:mobile/infrastructure/unavailable_auth_service.dart';
import 'package:mobile/main.dart';
import 'package:mobile/presentation/screens/introduction_screen.dart';

import 'test_store.dart';

Future<void> tapText(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> start(
  WidgetTester tester, {
  TestStore? store,
  Locale locale = const Locale('tr'),
}) async {
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(SailAndSolveApp(store: store ?? TestStore()));
  await tester.pumpAndSettle();
  // Unrelated flows begin after the new first-launch introduction. Exercise
  // the real persisted Skip action rather than bypassing the production gate.
  if (find.byType(IntroductionScreen).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('intro-skip')));
    await tester.pumpAndSettle();
  }
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  test('Guest sessions start and end without account credentials', () async {
    final session = AppSession(store: TestStore());
    expect(session.isGuest, isFalse);
    await session.startGuest();
    expect(session.isGuest, isTrue);
    await session.endGuest();
    expect(session.isGuest, isFalse);
    session.dispose();
  });

  test('Account adapter refuses every operation without a provider', () async {
    const service = UnavailableAuthService();
    expect(service.isAvailable, isFalse);
    await expectLater(
      service.signIn('a@b.com', 'password'),
      throwsUnsupportedError,
    );
    await expectLater(
      service.register('Captain', 'a@b.com', 'password'),
      throwsUnsupportedError,
    );
    await expectLater(service.resetPassword('a@b.com'), throwsUnsupportedError);
  });

  test('Forms reject empty, malformed and mismatched input', () {
    expect(FormRules.name(' '), isNotNull);
    expect(FormRules.name('Ada'), isNull);
    for (final value in ['', 'test', 'a@b', 'a b@c.com']) {
      expect(FormRules.email(value), isNotNull);
    }
    expect(FormRules.email(' ada@example.com '), isNull);
    expect(FormRules.password('short'), isNotNull);
    expect(FormRules.password('long-enough'), isNull);
    expect(FormRules.confirmation('other', 'password'), isNotNull);
    expect(FormRules.confirmation('password', 'password'), isNull);
  });

  testWidgets(
    'Guest reaches menu, mode destination and returns; logout clears stack',
    (tester) async {
      await start(tester);
      await tapText(tester, 'Misafir olarak devam et');
      expect(find.text('Journey'), findsOneWidget);
      expect(find.text('Endless'), findsOneWidget);
      await tapText(tester, 'Journey');
      expect(find.byKey(const ValueKey('premium-journey')), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Journey'), findsOneWidget);
      await tapText(tester, 'Endless');
      expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, 'Misafir oturumunu sonlandır');
      await tapText(tester, 'Oturumu kapat');
      expect(find.text('Misafir olarak devam et'), findsOneWidget);
      expect(find.text('Journey'), findsNothing);
      expect(
        Navigator.of(tester.element(find.text('Misafir olarak devam et')))
            .canPop(),
        isFalse,
      );
    },
  );

  testWidgets(
    'Login validates, toggles password and never submits without service',
    (tester) async {
      await start(tester);
      await tapText(tester, 'Giriş yap');
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextFormField).first, 'bad');
      await tester.enterText(find.byType(TextFormField).last, 'short');
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta adresi yazın.'), findsOneWidget);
      expect(find.text('Şifre en az 8 karakter olmalı.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );
      await tester.ensureVisible(find.byTooltip('Şifreyi göster'));
      await tester.tap(find.byTooltip('Şifreyi göster'));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );
      await tester.enterText(
        find.byType(TextFormField).first,
        'ada@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'long-enough');
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.text('Journey'), findsNothing);
      await tapText(tester, 'Misafir olarak devam et');
      expect(find.text('Journey'), findsOneWidget);
    },
  );

  testWidgets('Registration confirms password and remains unavailable', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Hesap oluştur');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ada');
    await tester.enterText(fields.at(1), 'ada@example.com');
    await tester.enterText(fields.at(2), 'long-enough');
    await tester.enterText(fields.at(3), 'different');
    await tester.pumpAndSettle();
    expect(find.text('Şifreler eşleşmiyor.'), findsOneWidget);
    await tester.enterText(fields.at(3), 'long-enough');
    await tester.pumpAndSettle();
    expect(find.text('Şifreler eşleşmiyor.'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.text('Journey'), findsNothing);
  });

  testWidgets(
    'Password reset validates email without sending or claiming success',
    (tester) async {
      await start(tester);
      await tapText(tester, 'Giriş yap');
      await tapText(tester, 'Şifremi unuttum');
      await tester.enterText(find.byType(TextFormField), 'invalid');
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta adresi yazın.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'ada@example.com');
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.textContaining('e-posta gönderilmez'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Geri dön'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Geri dön'));
      await tester.pumpAndSettle();
      expect(find.text('Giriş yap'), findsWidgets);
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(412, 915),
  ]) {
    testWidgets(
      'All foundation screens fit $size with large text and keyboard',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await start(tester);
        expect(tester.takeException(), isNull);
        await tapText(tester, 'Hesap oluştur');
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(TextFormField).last);
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tapText(tester, 'Zaten hesabın var mı? Giriş yap');
        expect(tester.takeException(), isNull);
        await tapText(tester, 'Şifremi unuttum');
        expect(tester.takeException(), isNull);
        await tapText(tester, 'Misafir olarak devam et');
        expect(tester.takeException(), isNull);
        for (final tooltip in ['Oyuncu profili', 'Ayarlar']) {
          await tester.ensureVisible(find.byTooltip(tooltip));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip(tooltip));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        await tapText(tester, 'Journey');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
