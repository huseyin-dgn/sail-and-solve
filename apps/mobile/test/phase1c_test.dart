import 'dart:convert';
import 'dart:io';

// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_info.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/mode_screens.dart';

import 'foundation_test.dart' show start, tapText;
import 'player_features_test.dart' show restart, tapTooltip;
import 'test_store.dart';

TestStore guestStore(AppLanguage language) => TestStore()
  ..value = LocalAppData(
    isGuest: true,
    profile: PlayerProfile.create().copyWith(name: 'Deniz'),
    preferences: AppPreferences(language: language),
  ).encode();

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  test(
    'Translation catalogs cover the same complete set and preserve characters',
    () {
      final tr =
          jsonDecode(File('lib/l10n/app_tr.arb').readAsStringSync()) as Map;
      final en =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
      final keys = tr.keys.where((key) => !key.startsWith('@')).toSet();
      expect(keys.length, greaterThan(130));
      expect(en.keys.where((key) => !key.startsWith('@')).toSet(), keys);
      for (final key in keys) {
        expect(en[key], isNotEmpty, reason: key);
        expect(tr[key], isNotEmpty, reason: key);
        expect(en[key], isNot(contains('\uFFFD')));
        expect(tr[key], isNot(contains('\uFFFD')));
      }
      expect(tr['languageTurkish'], 'Türkçe');
      expect(tr['avatarAnchor'], 'Çapa');
      expect(tr['password'], 'Şifre');
      expect(en['passwordMismatch'], 'Passwords do not match.');
    },
  );

  test(
    'Version and brand are consistent across project and platform metadata',
    () {
      expect(
        RegExp(
          r'^version:\s*(\S+)',
          multiLine: true,
        ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1),
        AppInfo.version,
      );
      expect(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android:label="Sail &amp; Solve"'),
      );
      expect(
        File('ios/Runner/Info.plist').readAsStringSync(),
        contains('<string>Sail &amp; Solve</string>'),
      );
      final manifest = jsonDecode(File('web/manifest.json').readAsStringSync());
      expect(manifest['name'], AppInfo.name);
      expect(manifest['description'], isNot(contains('Flutter project')));
      expect(
        File('web/index.html').readAsStringSync(),
        contains('<title>Sail &amp; Solve</title>'),
      );
      for (final icon in manifest['icons']) {
        final bytes = File('web/${icon['src']}').readAsBytesSync();
        expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      }
    },
  );

  testWidgets(
    'Device locale selects Turkish or English; unsupported locale falls back to English',
    (tester) async {
      for (final (locale, label) in [
        (const Locale('tr', 'TR'), 'Misafir olarak devam et'),
        (const Locale('en', 'GB'), 'Continue as guest'),
        (const Locale('de', 'DE'), 'Continue as guest'),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await start(tester, locale: locale);
        expect(find.text(label), findsOneWidget);
      }
    },
  );

  testWidgets(
    'Switching language is immediate, survives restart, and can return to device language',
    (tester) async {
      final store = guestStore(AppLanguage.system);
      await start(tester, store: store);
      await tapTooltip(tester, 'Ayarlar');
      Future<void> select(String label) async {
        final field = find.byType(DropdownButtonFormField<AppLanguage>);
        if (field.evaluate().isEmpty) {
          final section = find.byKey(const PageStorageKey('support-language'));
          await tester.ensureVisible(section);
          await tester.pumpAndSettle();
          await tester.tap(section);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tapText(tester, label);
      }

      await select('English');
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Ayarlar'), findsNothing);
      await restart(tester, store);
      await tapTooltip(tester, 'Settings');
      expect(find.text('Settings'), findsOneWidget);
      await select('Türkçe');
      expect(find.text('Ayarlar'), findsOneWidget);
      await select('Cihaz dili');
      expect(
        LocalAppData.decode(store.value).preferences.language,
        AppLanguage.system,
      );
      tester.platformDispatcher.localesTestValue = [const Locale('fr')];
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(LocalAppData.decode(store.value).profile!.name, 'Deniz');
    },
  );

  testWidgets(
    'English forms validate and update existing errors after a device-language change',
    (tester) async {
      await start(tester);
      await tapText(tester, 'Giriş yap');
      await tester.enterText(find.byType(TextFormField).first, 'invalid');
      await tester.enterText(find.byType(TextFormField).last, 'short');
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta adresi yazın.'), findsOneWidget);
      tester.platformDispatcher.localesTestValue = [const Locale('en')];
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(
        find.text('Passwords must contain at least 8 characters.'),
        findsOneWidget,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tapText(tester, 'Create account');
      await tester.enterText(find.byType(TextFormField).at(0), 'a');
      await tester.enterText(find.byType(TextFormField).at(2), 'long-enough');
      await tester.enterText(find.byType(TextFormField).at(3), 'different');
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a player name with at least 2 characters.'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match.'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );

  for (final language in [AppLanguage.turkish, AppLanguage.english]) {
    testWidgets(
      'Direct modes, help and about work without the retired guide in ${language.name}',
      (tester) async {
        final s = await AppLocalizations.delegate.load(
          language == AppLanguage.turkish
              ? const Locale('tr')
              : const Locale('en'),
        );
        await start(tester, store: guestStore(language));
        expect(find.text(s.harborGuide), findsNothing);
        expect(find.text(s.artNotice), findsNothing);
        await tapText(tester, 'Journey');
        expect(find.byKey(const ValueKey('premium-journey')), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapText(tester, 'Endless');
        expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapTooltip(tester, s.settings);
        await tapText(tester, s.helpCenter);
        expect(find.text(s.storageAnswer), findsNothing);
        await tapText(tester, s.storageQuestion);
        expect(find.text(s.storageAnswer), findsOneWidget);
        await tapText(tester, s.storageQuestion);
        expect(find.text(s.storageAnswer), findsNothing);
        expect(find.text(s.harborGuide), findsNothing);
        expect(find.text(s.helpCenter), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapText(tester, s.about);
        expect(find.text(s.versionLabel(AppInfo.version)), findsOneWidget);
        await tapText(tester, s.licenses);
        expect(find.byType(LicensePage), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text(s.about), findsOneWidget);
      },
    );
  }

  testWidgets(
    'Chapter cards render supplied metadata without enabling gameplay',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: ChapterSelectionScreen(
            chapters: [
              ChapterSummary(
                id: 'test-only',
                title: 'Test chapter metadata',
                description: 'Fixture content only',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Test chapter metadata'), findsOneWidget);
      expect(find.text('Fixture content only'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );

  for (final language in [AppLanguage.turkish, AppLanguage.english]) {
    for (final size in [const Size(320, 568), const Size(390, 844)]) {
      testWidgets(
        'New screens fit ${language.name} $size with large text and SafeArea',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          tester.view.padding = const FakeViewPadding(top: 30, bottom: 20);
          tester.platformDispatcher.textScaleFactorTestValue = size.width == 320
              ? 2
              : 1.5;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPadding);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final s = await AppLocalizations.delegate.load(
            language == AppLanguage.turkish
                ? const Locale('tr')
                : const Locale('en'),
          );
          await start(tester, store: guestStore(language));
          await tapText(tester, 'Journey');
          expect(
            find.byKey(const ValueKey('journey-region-summary')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tapText(tester, 'Endless');
          expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tapTooltip(tester, s.settings);
          await tapText(tester, s.helpCenter);
          await tapText(tester, s.resetQuestion);
          expect(tester.takeException(), isNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tapText(tester, s.about);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
