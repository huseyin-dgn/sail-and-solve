import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/main.dart';
import 'package:mobile/presentation/app.dart' show WelcomeScreen;
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/splash_screen.dart';
import 'package:mobile/presentation/widgets/premium_ui.dart';

import 'test_store.dart';

class _DelayedStore extends TestStore {
  final pending = Completer<String?>();
  @override
  Future<String?> read() => pending.future;
}

class _ArtworkBundle extends CachingAssetBundle {
  _ArtworkBundle({required this.fail});
  final bool fail;
  final pending = Completer<ByteData>();
  @override
  Future<ByteData> load(String key) {
    if (key == SplashScreen.artwork) {
      if (fail) return Future.error(FlutterError('Test artwork load failure'));
      return pending.future;
    }
    return rootBundle.load(key);
  }
}

void main() {
  for (final size in [
    const Size(80, 60),
    const Size(320, 568),
    const Size(800, 360),
    const Size(768, 1024),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final fail in [false, true]) {
        testWidgets('Splash artwork fallback $size text $scale failure $fail', (
          t,
        ) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final reports = <bool>[];
          await t.pumpWidget(
            MaterialApp(
              theme: PremiumTheme.data,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: DefaultAssetBundle(
                bundle: _ArtworkBundle(fail: fail),
                child: SplashScreen(
                  localReady: false,
                  failed: false,
                  reduceAnimations: true,
                  onRetry: () {},
                  onArtworkPresented: reports.add,
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(reports, fail ? [false] : isEmpty);
          expect(find.byType(PremiumBrand), findsOneWidget);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
  testWidgets('Transient tiny browser viewport recovers without overflow', (
    t,
  ) async {
    t.view.physicalSize = const Size(1, 1);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: PremiumTheme.data,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashScreen(
          localReady: false,
          failed: false,
          reduceAnimations: true,
          onRetry: () {},
          onArtworkPresented: (_) {},
        ),
      ),
    );
    await t.pump();
    expect(t.takeException(), isNull);
    t.view.physicalSize = const Size(320, 568);
    await t.pump();
    expect(find.byKey(const ValueKey('splash-stage')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Slow read caps splash until real data arrives', (t) async {
    final store = _DelayedStore();
    await t.pumpWidget(
      SailAndSolveApp(
        store: store,
        splashMinimumDuration: const Duration(milliseconds: 2500),
      ),
    );
    await t.pump();
    t.widget<SplashScreen>(find.byType(SplashScreen)).onArtworkPresented(false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 2500));
    final bar = find.byKey(const ValueKey('splash-loading-progress'));
    expect(t.widget<LinearProgressIndicator>(bar).value, .66);
    expect(find.byType(WelcomeScreen), findsNothing);
    store.pending.complete(const LocalAppData().encode());
    // A completed future can schedule the next frame after the first pump.
    await t.pump();
    await t.pump();
    expect(t.widget<LinearProgressIndicator>(bar).value, 1.0);
    expect(find.byType(WelcomeScreen), findsNothing);
    await t.pump(const Duration(milliseconds: 99));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(t.widget<LinearProgressIndicator>(bar).value, 1.0);
    await t.pump(const Duration(milliseconds: 1));
    await t.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(store.writes, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('Splash precedes welcome and reflects actual local read', (
    t,
  ) async {
    final store = _DelayedStore();
    await t.pumpWidget(
      SailAndSolveApp(
        store: store,
        splashMinimumDuration: const Duration(milliseconds: 2500),
      ),
    );
    await t.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-artwork')), findsOneWidget);
    expect(find.byKey(const ValueKey('premium-journey')), findsNothing);
    final bar = find.byKey(const ValueKey('splash-loading-progress'));
    expect(t.widget<LinearProgressIndicator>(bar).value, 0.0);
    // Start the intro deterministically; do not depend on test image decoding.
    t.widget<SplashScreen>(find.byType(SplashScreen)).onArtworkPresented(false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 1000));
    expect(t.widget<LinearProgressIndicator>(bar).value, .33);
    store.pending.complete(const LocalAppData().encode());
    await t.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1000));
    expect(t.widget<LinearProgressIndicator>(bar).value, .66);
    expect(find.byType(WelcomeScreen), findsNothing);
    await t.pump(const Duration(milliseconds: 500));
    expect(t.widget<LinearProgressIndicator>(bar).value, 1.0);
    expect(find.byType(SplashScreen), findsOneWidget);
    await t.pump(const Duration(milliseconds: 100));
    await t.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(store.writes, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('Read failure retains data and retries instead of opening menu', (
    t,
  ) async {
    final store = TestStore()
      ..value = const LocalAppData().encode()
      ..failRead = true;
    await t.pumpWidget(SailAndSolveApp(store: store));
    await t.pumpAndSettle();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-loading-progress')), findsNothing);
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(store.writes, 0);
    store.failRead = false;
    await t.tap(find.byKey(const ValueKey('splash-retry')));
    await t.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(store.writes, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Existing guest still reaches main menu without losing progress',
    (t) async {
      final saved = LocalAppData(
        isGuest: true,
        profile: PlayerProfile.create(),
      ).encode();
      final store = TestStore()..value = saved;
      await t.pumpWidget(SailAndSolveApp(store: store));
      await t.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byKey(const ValueKey('premium-journey')), findsOneWidget);
      expect(store.value, saved);
      expect(store.writes, 0);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Reduced motion and compact viewport use static loading status', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: PremiumTheme.data,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashScreen(
          localReady: false,
          failed: false,
          reduceAnimations: true,
          onRetry: () {},
          onArtworkPresented: (_) {},
        ),
      ),
    );
    await t.pump();
    expect(
      t.getSize(find.byKey(const ValueKey('splash-stage'))),
      const Size(320, 568),
    );
    expect(
      t
          .widget<LinearProgressIndicator>(
            find.byKey(const ValueKey('splash-loading-progress')),
          )
          .value,
      0.0,
    );
    expect(t.takeException(), isNull);
  });
}
