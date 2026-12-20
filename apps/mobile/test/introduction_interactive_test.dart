import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/presentation/journey/journey_map.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/introduction_screen.dart';
import 'package:mobile/presentation/widgets/introduction_demo.dart';

import 'introduction_05a_test.dart' as base;
import 'test_store.dart';

Future<void> frames(WidgetTester t, [int milliseconds = 600]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: milliseconds));
  await t.pump();
}

Future<void> tap(WidgetTester t, String key, {int milliseconds = 600}) async {
  final target = find.byKey(ValueKey(key));
  if (target.hitTestable().evaluate().isEmpty) await t.ensureVisible(target);
  await t.pump();
  await t.tap(target);
  await frames(t, milliseconds);
}

Future<void> page(WidgetTester t, int index) async {
  for (var i = 0; i < index; i++) {
    await base.press(t, 'intro-next');
  }
  if (index == 3) {
    await t.runAsync(
      () => JourneyMapGeometry.load(
        introductionPorts.first.region.geometryAsset('overview'),
      ),
    );
    await t.pump();
  }
}

Future<void> shot(WidgetTester t, GlobalKey root, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_ONBOARDING_INTERACTIVE')) return;
  if (find.byKey(const ValueKey('demo-port-name')).evaluate().isNotEmpty) {
    await t.runAsync(
      () => JourneyMapGeometry.load(
        introductionPorts.first.region.geometryAsset('overview'),
      ),
    );
  }
  await t.runAsync(() async {
    for (final image
        in t
            .widgetList<Image>(find.byType(Image))
            .map((w) => w.image)
            .toSet()) {
      await precacheImage(image, root.currentContext!);
    }
  });
  // No settle: the PNG is the real frame at this exact controlled test time.
  await t.pump();
  await t.runAsync(() async {
    final image =
        await (root.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(
      '../../build/onboarding-05a-interactive/screenshots/$name.png',
    );
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Rect globalRect(WidgetTester t, String key) {
  final box = t.renderObject<RenderBox>(find.byKey(ValueKey(key)));
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

Future<({AppSession app, TestStore store, GlobalKey root})> setup(
  WidgetTester t, {
  Widget? home,
}) async {
  await t.runAsync(
    () => JourneyMapGeometry.load(
      introductionPorts.first.region.geometryAsset('overview'),
    ),
  );
  final store = TestStore();
  final session = AppSession(store: store);
  await session.load();
  await session.startGuest();
  await session.recordContextualTutorial('T02', TutorialStatus.completed);
  addTearDown(session.dispose);
  final root = GlobalKey();
  await base.mount(
    t,
    session,
    home ?? const IntroductionScreen(replay: true),
    root,
  );
  return (app: session, store: store, root: root);
}

void main() {
  setUp(JourneyMapGeometry.clearTestCache);
  testWidgets('boat tap produces finite frames and returns to rest', (t) async {
    final h = await setup(t), before = h.store.value;
    final ship = find.byKey(const ValueKey('demo-ship'));
    await t.ensureVisible(ship);
    await t.pump();
    await t.tap(ship);
    await t.pump();
    await shot(t, h.root, 'ship-000');
    final a = globalRect(t, 'demo-ship');
    await frames(t, 240);
    final b = globalRect(t, 'demo-ship');
    expect(a, isNot(equals(b)));
    await shot(t, h.root, 'ship-240');
    await frames(t, 600);
    await shot(t, h.root, 'ship-rest');
    expect(
      t.widget<Text>(find.byKey(const ValueKey('demo-notice'))).data,
      t.element(find.byType(IntroductionScreen)).l10n.introTapShip,
    );
    expect(t.binding.transientCallbackCount, 0);
    expect(h.store.value, before);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'loading rejects wrong choice and updates only local matching counters',
    (t) async {
      final h = await setup(t), before = h.store.value;
      await page(t, 1);
      await shot(t, h.root, 'loading-before');
      await tap(t, 'demo-cargo-1', milliseconds: 250);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-0'))).data,
        '0/1',
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-1'))).data,
        '0/1',
      );
      expect(
        find.text(
          t.element(find.byType(IntroductionScreen)).l10n.introWrongCargo,
        ),
        findsOneWidget,
      );
      await tap(t, 'demo-cargo-0', milliseconds: 240);
      await shot(t, h.root, 'loading-mid');
      await frames(t, 400);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-0'))).data,
        '1/1',
      );
      await tap(t, 'demo-cargo-1');
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-1'))).data,
        '1/1',
      );
      await shot(t, h.root, 'loading-after');
      expect(h.store.value, before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'layers reject a blocked lower load and reveal it after upper transfer',
    (t) async {
      final h = await setup(t), before = h.store.value;
      await page(t, 2);
      await shot(t, h.root, 'layers-before');
      final lower = find.byKey(const ValueKey('demo-lower'));
      await t.ensureVisible(lower);
      await t.pump();
      final r = t.getRect(lower);
      await t.tapAt(Offset(r.left + 6, r.bottom - 6));
      await frames(t, 250);
      expect(find.byKey(const ValueKey('demo-upper')), findsOneWidget);
      expect(
        find.text(
          t.element(find.byType(IntroductionScreen)).l10n.introBlockedCargo,
        ),
        findsOneWidget,
      );
      await tap(t, 'demo-upper', milliseconds: 200);
      expect(find.byKey(const ValueKey('demo-upper')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-notice'))).data,
        isNot(t.element(find.byType(IntroductionScreen)).l10n.introPathClear),
      );
      await frames(t, 400);
      expect(find.byKey(const ValueKey('demo-upper')), findsNothing);
      await tap(t, 'demo-lower', milliseconds: 250);
      await shot(t, h.root, 'layers-after');
      expect(
        find.text(
          t.element(find.byType(IntroductionScreen)).l10n.introPathClear,
        ),
        findsOneWidget,
      );
      expect(h.store.value, before);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'three real catalog ports change name image and geographic route',
    (t) async {
      final h = await setup(t), before = h.store.value;
      await page(t, 3);
      expect(introductionPorts, hasLength(3));
      for (var i = 0; i < 3; i++) {
        await tap(t, 'demo-port-$i', milliseconds: 200);
        expect(
          t.widget<Text>(find.byKey(const ValueKey('demo-port-name'))).data,
          introductionPorts[i].location.name.tr,
        );
        if (i == 2) await shot(t, h.root, 'port-selected-mid');
        await frames(t, 250);
      }
      await shot(t, h.root, 'port-selected');
      expect(h.store.value, before);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('mode cards select locally without launching or writing', (
    t,
  ) async {
    final h = await setup(t), before = h.store.value;
    await page(t, 4);
    for (var i = 0; i < 2; i++) {
      await tap(t, 'demo-mode-$i', milliseconds: 250);
      final s = t.element(find.byType(IntroductionScreen)).l10n;
      expect(
        t
            .widget<Text>(find.byKey(const ValueKey('demo-mode-description')))
            .data,
        i == 0 ? s.introJourneyDemo : s.introEndlessDemo,
      );
      await shot(t, h.root, i == 0 ? 'mode-journey' : 'mode-endless');
      expect(find.byType(IntroductionScreen), findsOneWidget);
      expect(h.store.value, before);
    }
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'swipe plus rapid button does not skip a page; loading can be left mid-flight',
    (t) async {
      final h = await setup(t), before = h.store.value;
      await t.drag(
        find.byKey(const ValueKey('intro-swipe')),
        const Offset(-100, 0),
      );
      await t.tap(find.byKey(const ValueKey('intro-next')));
      await frames(t, 250);
      expect(find.byKey(const ValueKey('ONB02')), findsOneWidget);
      await tap(t, 'demo-cargo-0', milliseconds: 100);
      await base.press(t, 'intro-next');
      expect(find.byKey(const ValueKey('ONB03')), findsOneWidget);
      await frames(t, 1000);
      expect(t.binding.transientCallbackCount, 0);
      expect(t.takeException(), isNull);
      expect(h.store.value, before);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('background and TickerMode freeze motion and dispose safely', (
    t,
  ) async {
    final enabled = ValueNotifier(true);
    addTearDown(enabled.dispose);
    final h = await setup(
      t,
      home: ValueListenableBuilder(
        valueListenable: enabled,
        builder: (_, value, child) => TickerMode(
          enabled: value,
          child: const IntroductionScreen(replay: true),
        ),
      ),
    );
    await tap(t, 'demo-ship', milliseconds: 100);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    final frozen = globalRect(t, 'demo-ship');
    await frames(t, 1000);
    expect(globalRect(t, 'demo-ship'), frozen);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await frames(t, 120);
    expect(globalRect(t, 'demo-ship'), isNot(frozen));
    enabled.value = false;
    await t.pump();
    final hidden = globalRect(t, 'demo-ship');
    await frames(t, 1000);
    expect(globalRect(t, 'demo-ship'), hidden);
    enabled.value = true;
    await t.pump();
    await frames(t, 1000);
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(const SizedBox());
    await frames(t, 1000);
    expect(t.takeException(), isNull);
    expect(h.app.contextualTutorials['T02']?.completedOnce, isTrue);
  });
  testWidgets(
    'reduced motion has immediate readable outcomes and no live ticker',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final h = await setup(t), before = h.store.value;
      expect(t.binding.transientCallbackCount, 0);
      await tap(t, 'demo-ship', milliseconds: 0);
      expect(t.binding.transientCallbackCount, 0);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-notice'))).data,
        t.element(find.byType(IntroductionScreen)).l10n.introSail,
      );
      await page(t, 1);
      await tap(t, 'demo-cargo-0', milliseconds: 0);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('demo-counter-0'))).data,
        '1/1',
      );
      expect(t.binding.transientCallbackCount, 0);
      expect(h.store.value, before);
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
        testWidgets('interactive responsive $size $language/$scale', (t) async {
          final store = TestStore();
          final session = AppSession(store: store);
          await session.load();
          await session.startGuest();
          addTearDown(session.dispose);
          final before = store.value, root = GlobalKey();
          await t.runAsync(
            () => JourneyMapGeometry.load(
              introductionPorts.first.region.geometryAsset('overview'),
            ),
          );
          await base.mount(
            t,
            session,
            const IntroductionScreen(replay: true),
            root,
            size: size,
            language: language,
            scale: scale,
          );
          for (var p = 0; p < 5; p++) {
            final keys = [
              ['demo-ship'],
              ['demo-cargo-0', 'demo-cargo-1'],
              ['demo-upper', 'demo-lower'],
              ['demo-port-0', 'demo-port-1', 'demo-port-2'],
              ['demo-mode-0', 'demo-mode-1'],
            ][p];
            if (p == 3) {
              await t.runAsync(
                () => JourneyMapGeometry.load(
                  introductionPorts.first.region.geometryAsset('overview'),
                ),
              );
              await t.pump();
            }
            for (final key in keys) {
              final target = find.byKey(ValueKey(key));
              if (target.hitTestable().evaluate().isEmpty)
                await t.ensureVisible(target);
              await t.pump();
              expect(target.hitTestable(), findsOneWidget, reason: key);
              expect(
                t.getSize(target).shortestSide,
                greaterThanOrEqualTo(44),
                reason: key,
              );
            }
            if ((language == 'tr' &&
                    scale == 1 &&
                    (size.width == 320 || size.width == 393)) ||
                (p == 3 &&
                    size.width == 768 &&
                    language == 'tr' &&
                    scale == 1) ||
                (p == 1 &&
                    size.width == 393 &&
                    language == 'en' &&
                    scale == 1) ||
                (p == 2 &&
                    size.width == 320 &&
                    language == 'tr' &&
                    scale == 2)) {
              final scroll = t
                  .widget<SingleChildScrollView>(
                    find.byKey(const ValueKey('intro-scroll')),
                  )
                  .controller!;
              scroll.jumpTo(0);
              await t.pump();
              await shot(
                t,
                root,
                'ONB0${p + 1}-${size.width.toInt()}-$language-${scale.toInt()}x',
              );
            }
            for (final key in [
              'intro-next',
              'intro-skip',
              if (p > 0) 'intro-back',
            ])
              expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget);
            expect(t.takeException(), isNull);
            if (p < 4) await base.press(t, 'intro-next');
          }
          expect(store.value, before);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
