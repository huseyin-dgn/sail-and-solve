// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

Future<void> pump(
  WidgetTester t,
  DenseArenaLevel level,
  HarborSession s, {
  String language = 'en',
}) async {
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routes: {'/menu': (_) => const Scaffold(body: Text('MENU'))},
      home: DenseHarborScreen(level: level, session: s, developmentTools: true),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> reveal(WidgetTester t, DenseArenaLevel level, EntityId id) async {
  final p = level.layout.byId[id]!;
  final size = t.getSize(find.byKey(const ValueKey('dense-arena')));
  final camera = t
      .widget<InteractiveViewer>(find.byKey(const ValueKey('arena-camera')))
      .transformationController!;
  camera.value = Matrix4.identity()
    ..setTranslationRaw(
      size.width / 2 - p.x - p.width / 2,
      size.height / 2 - p.y - p.height / 2,
      0,
    );
  await t.pumpAndSettle();
}

Future<void> drag(
  WidgetTester t,
  EntityId id,
  Finder target, {
  bool settle = true,
}) async {
  final gesture = await t.startGesture(
    t.getCenter(find.byKey(ValueKey('arena-${id.value}'))),
  );
  await t.pump(const Duration(milliseconds: 230));
  await gesture.moveTo(t.getCenter(target));
  await t.pump(const Duration(milliseconds: 60));
  await gesture.up();
  if (settle)
    await t.pumpAndSettle();
  else
    await t.pump();
}

Future<void> button(WidgetTester t, String key) async {
  final finder = find.byKey(ValueKey(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void send(HarborSession s, EntityId id, String ship) {
  final r = s.move(s.select(id)!, CargoDestination.ship(EntityId(ship)))!;
  expect(r.isApplied, isTrue);
  s.finishAnimation(s.transition!.serial);
}

EntityId cid(ArenaExample e, int w, int i) =>
    DenseArenaExamples.cargoId(e, w, i);
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    // Landscape phones are covered by phone_orientation_policy_test.dart.
    // Keep all real arena/depot/drag assertions on a supported landscape tablet.
    const Size(1366, 768),
  ]) {
    testWidgets('Dense arena, fixed docks and depot remain usable at $size', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      t.platformDispatcher.textScaleFactorTestValue = size.width == 320
          ? 2
          : 1.2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPadding);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s, language: 'tr');
      expect(
        t.getRect(find.byKey(const ValueKey('dense-dock-dock-a'))).top,
        greaterThanOrEqualTo(24),
      );
      expect(
        t.getRect(find.byKey(const ValueKey('dense-storage'))).bottom,
        lessThanOrEqualTo(size.height - 16),
      );
      expect(
        t.getSize(find.byKey(const ValueKey('dense-arena'))).height,
        greaterThan(70),
      );
      final id = cid(ArenaExample.simple, 0, 0);
      await reveal(t, level, id);
      await drag(t, id, find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(s.state.movesUsed, 1);
      expect(s.state.transfer.locate(id)!.kind, CargoLocationKind.activeShip);
      expect(find.byKey(const ValueKey('zoom-in')), findsNothing);
      if (size.width == 320) {
        await button(t, 'dense-pause');
        await button(t, 'level-hard');
        expect(
          t.widget<Text>(find.byKey(const ValueKey('dense-level-status'))).data,
          contains('Zor'),
        );
      }
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'Invalid drop and pointer cancellation preserve exact Core snapshot',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final id = cid(ArenaExample.simple, 0, 0), before = s.state;
      await reveal(t, level, id);
      await drag(t, id, find.byKey(const ValueKey('dense-dock-dock-c')));
      expect(s.state, same(before));
      expect(s.state.undoRemaining, 3);
      await reveal(t, level, id);
      final g = await t.startGesture(
        t.getCenter(find.byKey(ValueKey('arena-${id.value}'))),
      );
      await t.pump(const Duration(milliseconds: 230));
      await g.cancel();
      await t.pumpAndSettle();
      expect(s.state, same(before));
    },
  );
  testWidgets(
    'Blocked cargo cannot start a gesture; top overlapping cargo wins hit testing',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final bottom = cid(ArenaExample.simple, 0, 1);
      await reveal(t, level, bottom);
      final before = s.state;
      await drag(t, bottom, find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(s.state, same(before));
      final top = cid(ArenaExample.simple, 0, 0);
      await reveal(t, level, top);
      final world = t.renderObject<RenderBox>(find.byType(DenseArenaCanvas));
      final p = level.layout.byId[top]!;
      // Inside both authored overlapping rectangles and the new sprite hull.
      await t.tapAt(
        world.localToGlobal(Offset(p.x + p.width * .65, p.y + p.height * .80)),
      );
      await t.pumpAndSettle();
      expect(s.state, same(before));
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        t
            .widget<ArenaCargoToken>(
              find.ancestor(
                of: find.byKey(ValueKey('arena-${top.value}')),
                matching: find.byType(ArenaCargoToken),
              ),
            )
            .highlight,
        isTrue,
      );
      expect(s.state.movesUsed, 0);
    },
  );
  testWidgets(
    'Camera zoom and pan affect only presentation; silhouette excludes empty corners',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.medium);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final camera = t
          .widget<InteractiveViewer>(find.byKey(const ValueKey('arena-camera')))
          .transformationController!;
      final before = s.state;
      expect(find.byKey(const ValueKey('zoom-in')), findsNothing);
      final viewer = t.widget<InteractiveViewer>(
        find.byKey(const ValueKey('arena-camera')),
      );
      expect(viewer.panEnabled, isTrue);
      expect(viewer.scaleEnabled, isTrue);
      final hull = cargoHull(const Size(100, 60), 12);
      expect(hull.contains(const Offset(0, 0)), isFalse);
      expect(hull.contains(const Offset(50, 30)), isTrue);
      final old = List<double>.of(camera.value.storage);
      await t.drag(
        find.byKey(const ValueKey('dense-arena')),
        const Offset(40, 15),
      );
      await t.pumpAndSettle();
      expect(camera.value.storage, isNot(equals(old)));
      expect(s.state, same(before));
    },
  );
  testWidgets(
    'Storage drop waits for confirmation; top cargo can later be dragged to the replacement ship',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      send(s, cid(ArenaExample.simple, 0, 0), 'red-a');
      send(s, cid(ArenaExample.simple, 0, 1), 'blue-a');
      await pump(t, level, s);
      final gold = cid(ArenaExample.simple, 0, 2);
      await reveal(t, level, gold);
      await drag(t, gold, find.byKey(const ValueKey('dense-storage')));
      expect(s.state.movesUsed, 2);
      await button(t, 'confirm-storage');
      expect(s.state.movesUsed, 3);
      expect(s.state.transfer.storage.top!.id, gold);
      for (final (w, i) in [(0, 3), (1, 0), (1, 3)])
        send(s, cid(ArenaExample.simple, w, i), 'red-a');
      await t.pumpAndSettle();
      expect(
        s.state.transfer.fleet.pointById(EntityId('dock-a'))!.ship!.id,
        EntityId('gold-a'),
      );
      await drag(t, gold, find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(s.state.transfer.storage.isEmpty, isTrue);
      expect(s.state.transfer.locate(gold)!.kind, CargoLocationKind.activeShip);
    },
  );
  testWidgets('A drop confirmation can be cancelled without consumption', (
    t,
  ) async {
    final level = DenseArenaExamples.build(ArenaExample.simple);
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    send(s, cid(ArenaExample.simple, 0, 0), 'red-a');
    send(s, cid(ArenaExample.simple, 0, 1), 'blue-a');
    await pump(t, level, s);
    final before = s.state, gold = cid(ArenaExample.simple, 0, 2);
    await reveal(t, level, gold);
    await drag(t, gold, find.byKey(const ValueKey('dense-storage')));
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(s.state, same(before));
  });
  testWidgets(
    'Dragging from a ship to depot uses a separate retrieval allowance',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      final id = cid(ArenaExample.simple, 0, 0);
      send(s, id, 'red-a');
      await pump(t, level, s);
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(const ValueKey('dense-dock-dock-a'))),
      );
      await t.pump(const Duration(milliseconds: 230));
      await gesture.moveTo(
        t.getCenter(find.byKey(const ValueKey('dense-storage'))),
      );
      await t.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await t.pumpAndSettle();
      expect(s.state.transfer.storage.top!.id, id);
      expect(s.state.transfer.remainingRetrievals, 1);
      expect(s.state.undoRemaining, 3);
    },
  );
  testWidgets(
    'Undo restores multi-blocker occlusion at the exact authored placement',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.hard);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      for (final i in [0, 3]) {
        final id = cid(ArenaExample.hard, 0, i);
        await reveal(t, level, id);
        await drag(t, id, find.byKey(const ValueKey('dense-dock-dock-a')));
      }
      expect(
        s.state.transfer.locate(cid(ArenaExample.hard, 0, 1))!.isAccessible,
        isTrue,
      );
      await button(t, 'dense-undo');
      expect(
        s.state.transfer.locate(cid(ArenaExample.hard, 0, 1))!.isAccessible,
        isFalse,
      );
      expect(
        s.state.transfer.locate(cid(ArenaExample.hard, 0, 3))!.kind,
        CargoLocationKind.activeWagon,
      );
      expect(s.state.undoRemaining, 2);
      expect(
        find.byKey(ValueKey('arena-${cid(ArenaExample.hard, 0, 3).value}')),
        findsOneWidget,
      );
    },
  );
  testWidgets('A stale gesture after restart cannot act on the current dock', (
    t,
  ) async {
    final level = DenseArenaExamples.build(ArenaExample.simple);
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    await pump(t, level, s);
    final id = cid(ArenaExample.simple, 0, 0);
    await reveal(t, level, id);
    final g = await t.startGesture(
      t.getCenter(find.byKey(ValueKey('arena-${id.value}'))),
    );
    await t.pump(const Duration(milliseconds: 230));
    s.restart();
    await t.pump();
    await g.moveTo(
      t.getCenter(find.byKey(const ValueKey('dense-dock-dock-a'))),
    );
    await t.pump(const Duration(milliseconds: 60));
    await g.up();
    await t.pumpAndSettle();
    expect(s.state.movesUsed, 0);
    expect(s.state.transfer.cargoIds.length, 12);
  });
  testWidgets(
    'Tap selection remains an accessible alternative for multiple targets',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final id = cid(ArenaExample.simple, 0, 0);
      await reveal(t, level, id);
      await button(t, 'arena-${id.value}');
      expect(s.state.movesUsed, 0);
      expect(find.byType(AlertDialog), findsNothing);
      await button(t, 'dense-dock-dock-b');
      expect(s.state.transfer.locate(id)!.address.ownerId, EntityId('red-b'));
    },
  );
  testWidgets(
    'Compact pause panel selects examples and offers restart and menu',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s, language: 'tr');
      await button(t, 'dense-pause');
      expect(s.state.status, GameSessionStatus.paused);
      await button(t, 'level-hard');
      expect(
        t.widget<Text>(find.byKey(const ValueKey('dense-level-status'))).data,
        contains('Zor'),
      );
      await button(t, 'dense-pause');
      await button(t, 'dense-restart');
      expect(find.byKey(const ValueKey('dense-arena')), findsOneWidget);
      await button(t, 'dense-pause');
      await button(t, 'dense-menu');
      expect(find.text('MENU'), findsOneWidget);
    },
  );
  testWidgets(
    'A complete drag-only walkthrough wins, with FIFO and one terminal event',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      for (final (id, ship) in level.walkthrough) {
        await reveal(t, level, id);
        final point = s.state.transfer.fleet.pointForShip(ship)!;
        await drag(t, id, find.byKey(ValueKey('dense-dock-${point.id.value}')));
        expect(t.takeException(), isNull);
      }
      expect(s.outcome.kind, GameOutcomeKind.won);
      expect(s.outcome.shippedCargoCount, 12);
      expect(s.outcome.departedShipCount, 3);
      expect(find.text('Harbor complete!'), findsOneWidget);
      expect(s.state.movesUsed, 12);
    },
  );
  testWidgets(
    'Reduced motion and returning to menu leave no animation callbacks',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final id = cid(ArenaExample.simple, 0, 0);
      await reveal(t, level, id);
      await drag(t, id, find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(s.busy, isFalse);
      await button(t, 'dense-pause');
      await button(t, 'dense-menu');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'A second touch during an active drag cannot start a competing move',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final id = cid(ArenaExample.simple, 0, 0);
      await reveal(t, level, id);
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(ValueKey('arena-${id.value}'))),
      );
      await t.pump(const Duration(milliseconds: 230));
      await t.tap(
        find.byKey(ValueKey('arena-${cid(ArenaExample.simple, 0, 3).value}')),
      );
      await t.pump();
      expect(s.state.movesUsed, 0);
      await gesture.moveTo(
        t.getCenter(find.byKey(const ValueKey('dense-dock-dock-a'))),
      );
      await t.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await t.pumpAndSettle();
      expect(s.state.movesUsed, 1);
      expect(s.state.transfer.cargoIds.length, 12);
    },
  );
  testWidgets(
    'Dense outcome UI offers recovery before showing actual exhaustion loss',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple, moveLimit: 1);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      final id = cid(ArenaExample.simple, 0, 0);
      send(s, id, 'red-a');
      await pump(t, level, s);
      expect(find.byKey(const ValueKey('dense-result')), findsNothing);
      expect(s.outcome.kind, GameOutcomeKind.recoveryAvailable);
      for (var i = 0; i < 3; i++) {
        s.undo();
        s.finishAnimation(s.transition!.serial);
        send(s, id, 'red-a');
      }
      await t.pumpAndSettle();
      expect(s.outcome.kind, GameOutcomeKind.lost);
      expect(find.text('The move allowance is exhausted.'), findsOneWidget);
      expect(
        t
            .widget<IconButton>(find.byKey(const ValueKey('dense-undo')))
            .onPressed,
        isNull,
      );
    },
  );
}
