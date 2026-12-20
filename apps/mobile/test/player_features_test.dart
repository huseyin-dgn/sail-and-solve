// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/main.dart';
import 'package:mobile/presentation/widgets/components.dart';

import 'foundation_test.dart' show start, tapText;
import 'test_store.dart';

Future<void> tapTooltip(WidgetTester tester, String label) async {
  final target = find.byTooltip(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> restart(WidgetTester tester, TestStore store) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
  await tester.pumpWidget(SailAndSolveApp(store: store));
  await tester.pumpAndSettle();
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('Profile validates, saves, selects avatar and restores in menu', (
    tester,
  ) async {
    final store = TestStore();
    await start(tester, store: store);
    await tapText(tester, 'Misafir olarak devam et');
    final id = LocalAppData.decode(store.value).profile!.id;
    await tapTooltip(tester, 'Oyuncu profili');
    await tapText(tester, 'Adı düzenle');
    await tester.enterText(find.byType(TextFormField), 'a');
    await tapText(tester, 'Adı kaydet');
    expect(
      find.text('En az 2 karakterlik bir kullanıcı adı yazın.'),
      findsOneWidget,
    );
    expect(LocalAppData.decode(store.value).profile!.name, 'Kaptan');
    await tester.enterText(find.byType(TextFormField), 'Deniz');
    await tapText(tester, 'Adı kaydet');
    await tapText(tester, 'Avatar seç');
    await tapText(tester, 'Pusula');
    expect(
      LocalAppData.decode(store.value).profile!.avatar,
      PlayerAvatar.captain,
    );
    await tapText(tester, 'Avatarı seç');
    await tapText(tester, 'Ana menüye dön');
    expect(find.text('Deniz\nMisafir oyuncu'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ProfileAvatar && widget.avatar == PlayerAvatar.compass,
      ),
      findsOneWidget,
    );
    await restart(tester, store);
    expect(find.text('Deniz\nMisafir oyuncu'), findsOneWidget);
    expect(LocalAppData.decode(store.value).profile!.id, id);
    expect(
      LocalAppData.decode(store.value).profile!.avatar,
      PlayerAvatar.compass,
    );
  });

  testWidgets('Settings controls persist, and reduced motion takes effect', (
    tester,
  ) async {
    final store = TestStore();
    await start(tester, store: store);
    await tapText(tester, 'Misafir olarak devam et');
    await tapTooltip(tester, 'Ayarlar');
    expect(find.byType(Slider), findsNothing);
    await tapText(tester, 'Ses tercihleri');
    expect(find.byType(Slider), findsNWidgets(2));
    final slider = find.byType(Slider).first;
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(slider));
    await tester.pumpAndSettle();
    expect(LocalAppData.decode(store.value).preferences.musicVolume, .5);
    await tapText(tester, 'Müzik');
    await tapText(tester, 'Ses efektleri');
    await tapText(tester, 'Ses tercihleri');
    expect(find.byType(Slider), findsNothing);
    await tapText(tester, 'Ses tercihleri');
    expect(tester.widget<Slider>(find.byType(Slider).first).value, .5);
    expect(tester.widget<Slider>(find.byType(Slider).first).onChanged, isNull);
    await tapText(tester, 'Ses tercihleri');
    await tapText(tester, 'Kontroller');
    await tapText(tester, 'Titreşim');
    await tapText(tester, 'Animasyonları azalt');
    expect(
      MediaQuery.disableAnimationsOf(tester.element(find.text('Ayarlar'))),
      isTrue,
    );
    await tapText(tester, 'Dil tercihi');
    final dropdown = find.byType(DropdownButtonFormField<AppLanguage>);
    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tapText(tester, 'English');
    await restart(tester, store);
    await tapTooltip(tester, 'Settings');
    final prefs = LocalAppData.decode(store.value).preferences;
    expect(prefs.music, isFalse);
    expect(prefs.effects, isFalse);
    expect(prefs.vibration, isFalse);
    expect(prefs.reduceAnimations, isTrue);
    expect(prefs.language, AppLanguage.english);
    await tapText(tester, 'Language preference');
    expect(find.text('English'), findsOneWidget);
  });

  testWidgets(
    'All destructive actions cancel unchanged, then apply separately',
    (tester) async {
      final store = TestStore()
        ..value = LocalAppData(
          profile: PlayerProfile.create().copyWith(
            name: 'Deniz',
            avatar: PlayerAvatar.ship,
          ),
          isGuest: true,
          onboardingComplete: true,
          preferences: const AppPreferences(music: false),
        ).encode();
      await start(tester, store: store);
      await tapTooltip(tester, 'Ayarlar');
      final before = store.value;
      for (final label in [
        'Ayarları sıfırla',
        'Yerel profili sıfırla',
        'Tüm yerel verileri temizle',
      ]) {
        await tapText(tester, label);
        await tapText(tester, 'İptal');
        expect(store.value, before);
      }
      await tapText(tester, 'Ayarları sıfırla');
      await tapText(tester, 'Sıfırla');
      expect(LocalAppData.decode(store.value).preferences.music, isTrue);
      expect(LocalAppData.decode(store.value).profile!.name, 'Deniz');
      await tapText(tester, 'Yerel profili sıfırla');
      await tapText(tester, 'Sıfırla');
      expect(LocalAppData.decode(store.value).profile!.name, 'Kaptan');
      expect(LocalAppData.decode(store.value).onboardingComplete, isTrue);
      await tapText(tester, 'Tüm yerel verileri temizle');
      await tapText(tester, 'Sıfırla');
      expect(store.value, isNull);
      expect(find.text('Misafir olarak devam et'), findsOneWidget);
      await restart(tester, store);
      expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('intro-skip')));
      await tester.pumpAndSettle();
      expect(find.text('Misafir olarak devam et'), findsOneWidget);
    },
  );

  testWidgets(
    'Account keeps auth unavailable; logout confirms and preserves profile',
    (tester) async {
      final store = TestStore()
        ..value = LocalAppData(
          profile: PlayerProfile.create().copyWith(name: 'Deniz'),
          isGuest: true,
        ).encode();
      await start(tester, store: store);
      await tapTooltip(tester, 'Oyuncu profili');
      await tapText(tester, 'Hesap yönetimi');
      await tapText(tester, 'Hesap oluştur');
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, 'Giriş yap');
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, 'Oturumu kapat');
      await tapText(tester, 'İptal');
      expect(LocalAppData.decode(store.value).isGuest, isTrue);
      await tapText(tester, 'Oturumu kapat');
      await tapText(tester, 'Oturumu kapat');
      expect(LocalAppData.decode(store.value).isGuest, isFalse);
      expect(LocalAppData.decode(store.value).profile!.name, 'Deniz');
      await restart(tester, store);
      expect(find.text('Misafir olarak devam et'), findsOneWidget);
      await tapText(tester, 'Misafir olarak devam et');
      expect(find.text('Deniz\nMisafir oyuncu'), findsOneWidget);
    },
  );

  testWidgets('Retiring the guide preserves existing completion data', (
    tester,
  ) async {
    final store = TestStore()
      ..value = const LocalAppData(onboardingComplete: true).encode();
    await start(tester, store: store);
    expect(find.text('Limanı keşfet'), findsNothing);
    await tapText(tester, 'Misafir olarak devam et');
    expect(LocalAppData.decode(store.value).onboardingComplete, isTrue);
    await restart(tester, store);
    expect(LocalAppData.decode(store.value).onboardingComplete, isTrue);
    expect(find.text('Limanı keşfet'), findsNothing);
  });

  testWidgets(
    'Storage failures offer retry and do not claim successful saves',
    (tester) async {
      final store = TestStore()
        ..value = const LocalAppData().encode()
        ..failRead = true;
      await start(tester, store: store);
      expect(find.text('Tekrar dene'), findsOneWidget);
      store.failRead = false;
      await tapText(tester, 'Tekrar dene');
      await tapText(tester, 'Misafir olarak devam et');
      await tapTooltip(tester, 'Oyuncu profili');
      await tapText(tester, 'Adı düzenle');
      store.failWrite = true;
      await tester.enterText(find.byType(TextFormField), 'Lost');
      await tapText(tester, 'Adı kaydet');
      expect(find.text('Değişiklik kaydedilemedi'), findsOneWidget);
      expect(LocalAppData.decode(store.value).profile!.name, 'Kaptan');
      await tapText(tester, 'Tamam');
      store.failWrite = false;
      await tapText(tester, 'Adı kaydet');
      expect(LocalAppData.decode(store.value).profile!.name, 'Lost');
    },
  );

  for (final scale in [1.5, 2.0]) {
    testWidgets(
      'New screens and mode titles fit 320x568 at text scale $scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await start(tester);
        await tapText(tester, 'Misafir olarak devam et');
        await tapTooltip(tester, 'Oyuncu profili');
        await tapText(tester, 'Adı düzenle');
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.ensureVisible(find.byType(TextFormField));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField),
          'LongPlayerNameTwentyFour',
        );
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tapText(tester, 'Avatar seç');
        await tapText(tester, 'Deniz feneri');
        await tapText(tester, 'Avatarı seç');
        expect(tester.takeException(), isNull);
        await tapText(tester, 'Hesap yönetimi');
        await tapText(tester, 'Ana menüye dön');
        expect(tester.takeException(), isNull);
        await tapTooltip(tester, 'Ayarlar');
        await tapText(tester, 'Tüm yerel verileri temizle');
        expect(tester.takeException(), isNull);
        await tapText(tester, 'İptal');
        await tapText(tester, 'Ana menüye dön');
        for (final title in ['Journey', 'Endless']) {
          final finder = find.text(title);
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          final paragraph = tester.renderObject<RenderParagraph>(finder);
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(finder.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
