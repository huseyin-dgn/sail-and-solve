import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/prototype/cargo_balance_widgets.dart';
import 'package:mobile/presentation/prototype/future_move_widgets.dart';
import 'package:mobile/presentation/prototype/harbor_game_art.dart';
import 'package:mobile/presentation/prototype/linked_cargo_widgets.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, drag, button;
import 'future_move_mobile_test.dart' show finish;

EntityId cid(int w, int i) =>
    DenseArenaExamples.cargoId(ArenaExample.medium, w, i);
void apply(HarborSession session, GameCommandResult? result) {
  finish(session, result);
  expect(
    session.state.transfer.cargoIds,
    session.configuration.initialCargoIds,
  );
}

void load(HarborSession session, int w, int i, String ship) => apply(
  session,
  session.move(
    session.select(cid(w, i))!,
    CargoDestination.ship(EntityId(ship)),
  ),
);

void main() {
  for (final combined in [false, true]) {
    test('GC-13 real engine 24 cargo solution combined=$combined', () {
      final level = CargoBalanceDevelopmentLevel.build(combined: combined);
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      void apply(GameCommandResult? result) {
        finish(session, result);
        expect(
          session.state.transfer.cargoIds,
          level.configuration.initialCargoIds,
        );
      }

      for (final (id, ship) in level.walkthrough) {
        var location = session.state.transfer.locate(id)!;
        if (location.isShipped || location.kind == CargoLocationKind.activeShip)
          continue;
        if (session.state.futureMoves.isLocked(id)) continue;
        while (!session.state.transfer.locate(id)!.isAccessible) {
          apply(session.waitFutureMove(untilNext: true));
        }
        location = session.state.transfer.locate(id)!;
        if (combined) {
          final areas = session.configuration
              .transfersFor(session.state)
              .sourceAreas(session.state.transfer, location);
          session.setInteractionArea(areas.single.id);
        }
        var selection = session.select(id)!;
        if (selection.linkedGroup != null) {
          final options = selection.linkedGroup!;
          expect(options.canMove, isTrue, reason: '${options.issue}');
          final distribution = options.distributions.firstWhere(
            (d) => d.assignments.values.every((target) => target == ship),
          );
          apply(session.moveGroup(selection, distribution));
        } else {
          if (!selection.options.targets.any((t) => t.shipId == ship)) {
            final dock = session.state.transfer.fleet.pointForShip(ship)!;
            final crossing = selection.options.areaTargets.firstWhere(
              (target) => session.configuration.consequence!
                  .area(target.targetAreaId)!
                  .loadingPointIds
                  .contains(dock.id),
            );
            apply(session.move(selection, crossing.destination));
            session.setInteractionArea(crossing.targetAreaId);
            selection = session.select(id)!;
          }
          apply(session.move(selection, CargoDestination.ship(ship)));
        }
      }
      while (session.view.futureMove.canWait) {
        apply(session.waitFutureMove(untilNext: true));
      }

      expect(session.outcome.kind, GameOutcomeKind.won);
      expect(session.outcome.shippedCargoCount, 24);
      expect(session.state.transfer.fleet.departedShips, hasLength(6));
      expect(
        session.state.transfer.fleet.departedShips.every(
          (s) => s.balance!.isBalanced,
        ),
        isTrue,
      );
      expect(session.state.futureMoves.pending, isEmpty);
    });
  }
  test(
    'Authored wrong order holds full ship and two retrievals recover departure',
    () {
      final level = CargoBalanceDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      for (final p in [(0, 0), (1, 0), (0, 3), (1, 3)]) {
        load(s, p.$1, p.$2, 'red-a');
      }
      final held = s.view.activeShips.firstWhere((v) => v.id.value == 'red-a');
      expect(held.departureBlockedByBalance, isTrue);
      expect(s.outcome.isTerminal, isFalse);
      expect(s.outcome.legalMoves.shipToStorage, greaterThan(0));
      for (final i in [0, 3]) {
        apply(
          s,
          s.move(
            s.select(cid(1, i))!,
            CargoDestination.storage(s.view.storage.id),
          ),
        );
        load(s, 1, i, 'red-a');
      }
      expect(s.state.transfer.fleet.departedShips.single.id.value, 'red-a');
      expect(s.view.activeShips.any((v) => v.id.value == 'gold-a'), isTrue);
      final arrived = s.view.activeShips.firstWhere(
        (v) => v.id.value == 'gold-a',
      );
      expect(arrived.balance!.left, 0);
      expect(arrived.reservedCapacity, 0);
    },
  );
  test('Move exhausted balance development reports a real loss', () {
    final level = CargoBalanceDevelopmentLevel.build(
      moveLimit: 1,
      undoLimit: 0,
    );
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    load(s, 0, 0, 'red-a');
    expect(s.outcome.kind, GameOutcomeKind.lost);
  });
  test('Drag preview is read-only, invalid drop releases ticket and stale drop rejects', () {
    final s = HarborSession(
      configuration: CargoBalanceDevelopmentLevel.build().configuration,
    );
    final d = HarborDragController(s);
    addTearDown(d.dispose);
    addTearDown(s.dispose);
    final before = s.state;
    final ticket = d.begin(cid(0, 0))!;
    expect(d.balancePreviews[EntityId('red-a')]!.front, 1);
    expect(s.state, same(before));
    expect(
      d.prepare(ticket, CargoDestination.ship(EntityId('blue-a'))),
      isNull,
    );
    d.cancel(ticket);
    expect(d.canBegin, isTrue);
    final next = d.begin(cid(0, 0))!;
    s.restart();
    expect(d.accepts(next, CargoDestination.ship(EntityId('red-a'))), isFalse);
    expect(d.balancePreviews, isEmpty);
  });
  test('Combined delayed group preview and independent retrieval guard', () {
    final s = HarborSession(
      configuration: CargoBalanceDevelopmentLevel.build(combined: true)
          .configuration,
    );
    final d = HarborDragController(s);
    addTearDown(d.dispose);
    addTearDown(s.dispose);
    final selected = s.select(cid(0, 0))!;
    final distribution = selected.linkedGroup!.distributions.firstWhere(
      (v) => v.assignments.values.every((id) => id.value == 'red-a'),
    );
    final preview = HarborSession.queries.previewBalance(
      s.state,
      distribution.assignments,
      areaId: s.interactionAreaId,
      groupId: selected.linkedGroup!.group!.id,
    );
    expect(preview[EntityId('red-a')]!.isBalanced, isTrue);
    apply(s, s.moveGroup(selected, distribution));
    expect(
      s.select(cid(0, 0))!.options.issue,
      CargoTransferIssue.linkedCargoNotRetrievable,
    );
  });
  testWidgets('Ordinary levels show no balance or weight controls', (t) async {
    final level = DenseArenaExamples.build(ArenaExample.medium);
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    await pump(t, level, s);
    expect(find.byType(CargoWeightBadge), findsNothing);
    expect(find.byType(ShipBalanceIndicator), findsNothing);
    expect(find.byType(BalancedShipMotion), findsNWidgets(3));
  });
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    for (final language in ['en', 'tr']) {
      testWidgets('Balance indicators and overlays $size $language', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final fontDir = Platform.environment['PROTOTYPE_FONT_DIR'];
        if (fontDir != null) {
          await t.runAsync(() async {
            for (final family in ['Roboto', 'Ahem']) {
              final text = FontLoader(family)
                ..addFont(
                  File('$fontDir/roboto-regular.ttf')
                      .readAsBytes()
                      .then(ByteData.sublistView),
                );
              await text.load();
            }
            final icons = FontLoader('MaterialIcons')
              ..addFont(
                File('$fontDir/materialicons-regular.otf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              );
            await icons.load();
          });
        }
        final level = CargoBalanceDevelopmentLevel.build(combined: true);
        final s = HarborSession(configuration: level.configuration);
        addTearDown(s.dispose);
        await pump(t, level, s, language: language);
        expect(find.byType(ShipBalanceIndicator), findsNWidgets(3));
        expect(find.byType(CargoWeightBadge), findsWidgets);
        expect(find.byType(LinkedCargoBadge), findsWidgets);
        expect(find.byType(FutureCargoBadge), findsWidgets);
        expect(t.takeException(), isNull);
        if (language == 'en') {
          await t.runAsync(() async {
            final boundary = t.renderObject<RenderRepaintBoundary>(
              find.byType(RepaintBoundary).first,
            );
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File('build/gc13/balance-${size.width.toInt()}.png');
            file.parent.createSync(recursive: true);
            file.writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await button(t, 'dense-pause');
        expect(find.byKey(const ValueKey('level-balance')), findsOneWidget);
        await button(t, 'dense-resume');
        expect(t.takeException(), isNull);
      });
    }
  }
  testWidgets(
    'Ship retrieval gesture updates original region and FIFO departure animates',
    (t) async {
      final level = CargoBalanceDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      void wrongOrder() {
        for (final p in [(0, 0), (1, 0), (0, 3), (1, 3)]) {
          load(s, p.$1, p.$2, 'red-a');
        }
      }

      wrongOrder();
      await pump(t, level, s);
      final dock = find.byKey(const ValueKey('dense-dock-dock-a'));
      final gesture = await t.startGesture(t.getCenter(dock));
      await t.pump(const Duration(milliseconds: 230));
      await gesture.moveTo(
        t.getCenter(find.byKey(const ValueKey('dense-storage'))),
      );
      await t.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await t.pumpAndSettle();
      expect(s.view.storage.top!.id, cid(1, 3));
      expect(s.view.activeShips.first.balance!.left, 1);
      // Restart restores the fixture's two retrieval rights for the full recovery.
      s.restart();
      wrongOrder();
      apply(
        s,
        s.move(
          s.select(cid(1, 0))!,
          CargoDestination.storage(s.view.storage.id),
        ),
      );
      load(s, 1, 0, 'red-a');
      apply(
        s,
        s.move(
          s.select(cid(1, 3))!,
          CargoDestination.storage(s.view.storage.id),
        ),
      );
      await t.pumpAndSettle();
      await drag(t, cid(1, 3), dock, settle: false);
      expect(s.busy, isTrue);
      expect(
        s.transition!.result.events.any(
          (e) => e.kind == GameEventKind.shipDeparted,
        ),
        isTrue,
      );
      await t.pumpAndSettle();
      expect(s.view.activeShips.first.id.value, 'gold-a');
      expect(s.view.activeShips.first.balance!.front, 0);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Pending group shows actual and reserved forecast through completion',
    (t) async {
      final level = CargoBalanceDevelopmentLevel.build(combined: true);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      s.setInteractionArea(EntityId('area-b'));
      for (final i in [0, 3]) {
        load(s, 2, i, 'red-b');
      }
      final group = s.select(cid(2, 1))!;
      final distribution = group.linkedGroup!.distributions.firstWhere(
        (d) => d.assignments.values.every((id) => id.value == 'blue-a'),
      );
      apply(s, s.moveGroup(group, distribution));
      await pump(t, level, s);
      final ship = s.view.activeShips.firstWhere((v) => v.id.value == 'blue-a');
      expect(ship.totalWeight, 0);
      expect(ship.reservedWeight, 2);
      expect(ship.balance!.front, 0);
      expect(ship.projectedBalance!.front, 1);
      final indicator = t.widget<ShipBalanceIndicator>(
        find.byKey(const ValueKey('balance-blue-a')),
      );
      expect(indicator.ship.reservedCapacity, 3);
      expect(find.byType(FutureCargoBadge), findsWidgets);
      apply(s, s.waitFutureMove(untilNext: true));
      await t.pumpAndSettle();
      final loaded = s.view.activeShips.firstWhere(
        (v) => v.id.value == 'blue-a',
      );
      expect(loaded.totalWeight, 2);
      expect(loaded.reservedWeight, 0);
      expect(loaded.balance!.front, ship.projectedBalance!.front);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Hull and deck tilt together and respect reduced motion', (
    t,
  ) async {
    final level = CargoBalanceDevelopmentLevel.build();
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    load(s, 1, 0, 'red-a');
    await pump(t, level, s);
    final hull = find.byType(BalancedShipMotion).first;
    expect(
      find.descendant(of: hull, matching: find.byType(HarborShipArt)),
      findsOneWidget,
    );
    final transform = t.widget<Transform>(
      find.descendant(of: hull, matching: find.byType(Transform)).first,
    );
    expect(transform.transform.storage[1], isNot(0));
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpAndSettle();
    final reduced = t.widget<Transform>(
      find.descendant(of: hull, matching: find.byType(Transform)).first,
    );
    expect(reduced.transform.storage[1], 0);
  });
  testWidgets(
    'Invalid gesture leaves balance intact then valid load updates hull',
    (t) async {
      final level = CargoBalanceDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      await reveal(t, level, cid(0, 0));
      final before = s.state;
      await drag(t, cid(0, 0), find.byKey(const ValueKey('dense-dock-dock-c')));
      expect(s.state, same(before));
      await drag(t, cid(0, 0), find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(s.view.activeShips.first.balance!.front, 1);
      expect(t.takeException(), isNull);
    },
  );
}
