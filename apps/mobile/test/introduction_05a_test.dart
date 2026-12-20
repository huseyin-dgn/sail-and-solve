import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/presentation/app.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/info_screens.dart';
import 'package:mobile/presentation/screens/introduction_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'journey_widget_test.dart' as fonts;
import 'test_store.dart';

Future<void> press(WidgetTester t, String key) async {
  await t.tap(find.byKey(ValueKey(key)));
  await t.pump(const Duration(milliseconds: 250));
  await t.pumpAndSettle();
}

Future<void> capture(WidgetTester t, GlobalKey root, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_ONBOARDING_05A')) return;
  // The unchanged welcome buttons intentionally use the platform default
  // family. Flutter tester substitutes Ahem for a null family. Normalize only
  // that capture fallback to the already loaded SDK Roboto, retaining the
  // production render tree, text, sizes, layout and callbacks.
  if (name == 'normal-entry-after-introduction') {
    for (final element in find.byType(RichText).evaluate()) {
      final paragraph = element.renderObject;
      if (paragraph is! RenderParagraph) continue;
      final span = paragraph.text;
      if (span is TextSpan) {
        if (span.style?.fontFamily == null) {
          paragraph.text = TextSpan(
            text: span.text,
            children: span.children,
            style: (span.style ?? const TextStyle()).copyWith(
              fontFamily: 'Roboto',
            ),
          );
        }
      }
    }
  }
  final context = root.currentContext!;
  await t.runAsync(() async {
    for (final provider
        in t
            .widgetList<Image>(find.byType(Image))
            .map((w) => w.image)
            .toSet()) {
      await precacheImage(provider, context);
    }
  });
  await t.pumpAndSettle();
  await t.runAsync(() async {
    final image =
        await (root.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('../../build/onboarding-05a/screenshots/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> mount(
  WidgetTester t,
  AppSession app,
  Widget home,
  GlobalKey root, {
  Size size = const Size(393, 852),
  String language = 'tr',
  double scale = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
  await fonts.fonts(t);
  await t.pumpWidget(
    RepaintBoundary(
      key: root,
      child: AppScope(
        session: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('fresh, pending, completed and old installation migration use one local document', () async {
    final store = TestStore();
    final fresh = AppSession(store: store);
    await fresh.load();
    expect(fresh.introductionRequired, isTrue);
    await fresh.beginIntroduction();
    fresh.dispose();
    final pending = AppSession(store: store);
    await pending.load();
    expect(pending.introductionRequired, isTrue);
    await pending.startGuest();
    await pending.recordContextualTutorial('T03', TutorialStatus.completed);
    final before = jsonDecode(store.value!) as Map;
    await pending.completeOnboarding();
    pending.dispose();
    final after = jsonDecode(store.value!) as Map;
    for (final key in [
      'profile',
      'playerProfiles',
      'journeyProfiles',
      'endlessProfiles',
      'dailyProfiles',
    ])
      expect(after[key], before[key]);
    expect(after['introduction'], {'version': 1, 'completed': true});
    final reloaded = AppSession(store: store);
    await reloaded.load();
    expect(reloaded.introductionRequired, isFalse);
    expect(reloaded.contextualTutorials['T03']?.completedOnce, isTrue);
    reloaded.dispose();
    for (final raw in [
      const LocalAppData().encode(),
      LocalAppData(profile: PlayerProfile.create(), isGuest: true).encode(),
      const LocalAppData(onboardingComplete: true).encode(),
    ]) {
      final oldStore = TestStore()..value = raw;
      final old = AppSession(store: oldStore);
      await old.load();
      expect(old.introductionRequired, isFalse);
      expect(oldStore.value, raw);
      expect(oldStore.writes, 0);
      old.dispose();
    }
  });
  testWidgets(
    'first launch can skip, persists, and keeps the normal entry screen',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPadding);
      final store = TestStore();
      await fonts.fonts(t);
      final root = GlobalKey();
      t.platformDispatcher.localesTestValue = [const Locale('tr')];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await t.pumpWidget(
        RepaintBoundary(
          key: root,
          child: SailAndSolveApp(store: store),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
      await press(t, 'intro-skip');
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await capture(t, root, 'normal-entry-after-introduction');
      expect(jsonDecode(store.value!)['onboardingComplete'], isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await t.pumpWidget(SailAndSolveApp(store: store));
      await t.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(IntroductionScreen), findsNothing);
    },
  );
  testWidgets(
    'five pages, back, rapid taps, lifecycle and Get started persist once',
    (t) async {
      final store = TestStore();
      await t.pumpWidget(SailAndSolveApp(store: store));
      await t.pumpAndSettle();
      for (var i = 0; i < 3; i++)
        await t.tap(find.byKey(const ValueKey('intro-next')));
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ONB02')), findsOneWidget);
      await press(t, 'intro-back');
      expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      for (var i = 1; i < 5; i++) {
        await press(t, 'intro-next');
        expect(find.byKey(ValueKey('ONB0${i + 1}')), findsOneWidget);
      }
      await press(t, 'intro-next');
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(jsonDecode(store.value!)['onboardingComplete'], isTrue);
      expect(find.byKey(const ValueKey('premium-journey')), findsNothing);
    },
  );
  testWidgets(
    'interruption and system back never mark an unfinished introduction complete',
    (t) async {
      final store = TestStore();
      await t.pumpWidget(SailAndSolveApp(store: store));
      await t.pumpAndSettle();
      await press(t, 'intro-next');
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
      await press(t, 'intro-next');
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(jsonDecode(store.value!)['onboardingComplete'], isFalse);
      await t.pumpWidget(SailAndSolveApp(store: store));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
    },
  );
  testWidgets(
    'failed completion retains the page and retry commits before navigating',
    (t) async {
      final store = TestStore();
      await t.pumpWidget(SailAndSolveApp(store: store));
      await t.pumpAndSettle();
      store.failWrite = true;
      await press(t, 'intro-skip');
      expect(find.byKey(const ValueKey('intro-save-error')), findsOneWidget);
      expect(jsonDecode(store.value!)['onboardingComplete'], isFalse);
      expect(find.byType(WelcomeScreen), findsNothing);
      store.failWrite = false;
      await press(t, 'intro-skip');
      expect(find.byType(WelcomeScreen), findsOneWidget);
    },
  );
  testWidgets(
    'help replay returns to Help without changing any saved player or tutorial data',
    (t) async {
      final store = TestStore();
      final app = AppSession(store: store);
      await app.load();
      await app.startGuest();
      await app.recordContextualTutorial('T02', TutorialStatus.completed);
      addTearDown(app.dispose);
      final before = store.value;
      final root = GlobalKey();
      await mount(t, app, const HelpCenterScreen(), root);
      final entry = find.byKey(const ValueKey('help-game-introduction'));
      expect(entry.hitTestable(), findsOneWidget);
      await capture(t, root, 'help-game-introduction');
      await t.tap(entry);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ONB01')), findsOneWidget);
      for (var i = 1; i < 5; i++) await press(t, 'intro-next');
      await press(t, 'intro-next');
      expect(find.byType(HelpCenterScreen), findsOneWidget);
      expect(store.value, before);
      await t.tap(entry);
      await t.pumpAndSettle();
      await press(t, 'intro-skip');
      expect(find.byType(HelpCenterScreen), findsOneWidget);
      expect(store.value, before);
      await t.tap(entry);
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(HelpCenterScreen), findsOneWidget);
      expect(store.value, before);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(375, 667),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
  ]) {
    for (final language in ['tr', 'en']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('five real introduction pages $size $language/$scale', (
          t,
        ) async {
          final app = AppSession(store: TestStore());
          await app.load();
          addTearDown(app.dispose);
          final root = GlobalKey();
          await mount(
            t,
            app,
            const IntroductionScreen(replay: true),
            root,
            size: size,
            language: language,
            scale: scale,
          );
          for (var page = 0; page < 5; page++) {
            expect(find.byKey(ValueKey('ONB0${page + 1}')), findsOneWidget);
            final scroller = t
                .widget<SingleChildScrollView>(
                  find.byKey(const ValueKey('intro-scroll')),
                )
                .controller!;
            expect(
              scroller.offset,
              0,
              reason: 'Each page starts at its title after the previous page was scrolled',
            );
            expect(
              find.byKey(const ValueKey('intro-progress')),
              findsOneWidget,
            );
            for (final key in [
              'intro-next',
              'intro-skip',
              if (page > 0) 'intro-back',
            ]) {
              final control = find.byKey(ValueKey(key));
              expect(control.hitTestable(), findsOneWidget);
              final rect = t.getRect(control);
              expect(rect.width, greaterThanOrEqualTo(44));
              expect(rect.height, greaterThanOrEqualTo(44));
              expect(rect.top, greaterThanOrEqualTo(24));
              expect(rect.bottom, lessThanOrEqualTo(size.height - 16));
            }
            if ((language == 'tr' &&
                    scale == 1 &&
                    (size.width == 320 || size.width == 393)) ||
                (page == 0 &&
                    ((language == 'tr' && scale == 1) ||
                        (language == 'en' && scale == 1 && size.width == 393) ||
                        (language == 'tr' &&
                            scale == 2 &&
                            size.width == 320)))) {
              await capture(
                t,
                root,
                'ONB0${page + 1}-${size.width.toInt()}-$language-${scale.toInt()}x',
              );
            }
            expect(t.takeException(), isNull);
            if (scroller.position.maxScrollExtent > 0) {
              await t.drag(
                find.byKey(const ValueKey('intro-scroll')),
                const Offset(0, -300),
              );
              await t.pumpAndSettle();
              expect(scroller.offset, greaterThan(0));
              expect(
                find.byKey(const ValueKey('intro-next')).hitTestable(),
                findsOneWidget,
              );
            }
            if (page < 4) await press(t, 'intro-next');
          }
          expect(app.onboardingComplete, isFalse);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
