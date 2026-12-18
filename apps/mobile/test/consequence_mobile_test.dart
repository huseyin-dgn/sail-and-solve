// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/prototype/consequence_widgets.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, drag, button;
import 'future_move_mobile_test.dart' show finish;

EntityId cargo(int wagon, int item) =>
    DenseArenaExamples.cargoId(ArenaExample.medium, wagon, item);

void openBlue(HarborSession session) {
  for (final id in [cargo(0, 0), cargo(0, 3)]) {
    finish(
      session,
      session.move(
        session.select(id)!,
        CargoDestination.ship(EntityId('red-a')),
      ),
    );
  }
  while (!session.state.transfer.locate(cargo(0, 1))!.isAccessible) {
    finish(session, session.waitFutureMove(untilNext: true));
  }
}

void main() {
  for (final variant in [
    (
      name: 'one-way/shared/future',
      shared: true,
      reverse: false,
      direct: false,
      future: true,
    ),
    (
      name: 'two-way/separate',
      shared: false,
      reverse: true,
      direct: false,
      future: false,
    ),
    (
      name: 'direct/shared',
      shared: true,
      reverse: true,
      direct: true,
      future: false,
    ),
  ]) {
    test('Real command solution ships every cargo: ${variant.name}', () {
      final level = ConsequenceDevelopmentLevel.build(
        sharedStorage: variant.shared,
        bidirectional: variant.reverse,
        direct: variant.direct,
        futureMove: variant.future,
      );
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      final events = <GameEvent>[];
      var crossings = 0;
      for (final (id, ship) in level.walkthrough) {
        while (!session.state.transfer.locate(id)!.isAccessible ||
            session.state.futureMoves.isLocked(id)) {
          final waited = session.waitFutureMove(untilNext: true)!;
          events.addAll(waited.events);
          finish(session, waited);
        }
        final source = session.state.transfer.locate(id)!;
        final areas = session.configuration
            .transfersFor(session.state)
            .sourceAreas(session.state.transfer, source);
        session.setInteractionArea(areas.single.id);
        var selected = session.select(id)!;
        if (!selected.options.targets.any((target) => target.shipId == ship)) {
          final dock = session.state.transfer.fleet.pointForShip(ship)!;
          expect(
            selected.options.areaTargets,
            isNotEmpty,
            reason:
                '$id -> $ship at turn ${session.state.turn}; ${selected.options.decision}/${selected.options.issue}; pending ${session.state.futureMoves.pending.map((p) => p.cargoId)}',
          );
          final crossing = selected.options.areaTargets.firstWhere(
            (target) =>
                session.configuration.consequence!
                    .area(target.targetAreaId)!
                    .loadingPointIds
                    .contains(dock.id) &&
                (target.shipId == null || target.shipId == ship),
          );
          final result = session.move(selected, crossing.destination)!;
          events.addAll(result.events);
          finish(session, result);
          crossings++;
          session.setInteractionArea(crossing.targetAreaId);
          if (variant.direct) continue;
          selected = session.select(id)!;
        }
        final result = session.move(selected, CargoDestination.ship(ship))!;
        events.addAll(result.events);
        finish(session, result);
        expect(
          session.state.transfer.cargoIds,
          level.configuration.initialCargoIds,
        );
      }
      while (session.view.futureMove.canWait) {
        final result = session.waitFutureMove(untilNext: true)!;
        events.addAll(result.events);
        finish(session, result);
      }
      expect(crossings, greaterThan(0));
      expect(session.outcome.kind, GameOutcomeKind.won);
      expect(session.outcome.shippedCargoCount, 24);
      expect(session.state.transfer.consequence!.cargo, isEmpty);
      expect(session.state.futureMoves.reservations, isEmpty);
      expect(
        events.where((event) => event.kind == GameEventKind.gameWon).length,
        1,
      );
    });
  }

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets('Area drag/drop, receiving cargo and Future Move fit $size', (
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
      final level = ConsequenceDevelopmentLevel.build();
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      openBlue(session);
      await pump(t, level, session, language: 'tr');
      expect(find.byType(ConsequenceControls), findsOneWidget);
      final blue = cargo(0, 1);
      await reveal(t, level, blue);
      final before = session.state;
      await drag(t, blue, find.byKey(const ValueKey('dense-dock-dock-c')));
      expect(session.state, same(before));
      await reveal(t, level, blue);
      final controls = t.widget<ConsequenceControls>(
        find.byType(ConsequenceControls),
      );
      expect(controls.drag.canBegin, isTrue);
      expect(
        find.byKey(ValueKey('arena-${blue.value}')).hitTestable(),
        findsOneWidget,
        reason:
            'Cargo ${t.getRect(find.byKey(ValueKey('arena-${blue.value}')))}, arena ${t.getRect(find.byKey(const ValueKey('dense-arena')))}, snack ${find.byType(SnackBar).evaluate().isEmpty ? 'none' : t.getRect(find.byType(SnackBar))}',
      );
      final payload = t
          .widget<LongPressDraggable<HarborDragPayload>>(
            find
                .ancestor(
                  of: find.byKey(ValueKey('arena-${blue.value}')),
                  matching: find.byType(LongPressDraggable<HarborDragPayload>),
                )
                .first,
          )
          .data!;
      // The existing landscape side panel scrolls independently of the arena.
      await t.ensureVisible(
        find.byKey(const ValueKey('consequence-transfer-bridge')),
      );
      await t.pumpAndSettle();
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(ValueKey('arena-${blue.value}'))),
      );
      await t.pump(const Duration(milliseconds: 230));
      expect(controls.drag.active, isNotNull);
      expect(
        controls.drag.active!.selection.cargoId,
        blue,
        reason: 'The visible source must win hit testing',
      );
      expect(
        payload.ticket,
        same(controls.drag.active),
        reason: 'Drag payload must retain the ticket assigned at gesture start',
      );
      expect(
        controls.drag.accepts(
          controls.drag.active,
          session.select(blue)!.options.areaTargets.single.destination,
        ),
        isTrue,
      );
      await gesture.moveTo(
        t.getCenter(find.byKey(const ValueKey('consequence-transfer-bridge'))),
      );
      await t.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await t.pumpAndSettle();
      expect(
        session.state.transfer.locate(blue)!.kind,
        CargoLocationKind.transferPoint,
        reason:
            '${session.lastResult?.issue}/${session.lastResult?.transfer?.issue}; targets ${session.select(blue)?.options.areaTargets.length}',
      );
      expect(session.state.transfer.locate(blue)!.areaId, EntityId('area-b'));
      expect(session.state.futureMoves.pending, isEmpty);
      final moved = session.state;
      await button(t, 'consequence-area-area-b');
      expect(session.state, same(moved));
      expect(find.byType(ConsequenceHoldingStrip), findsOneWidget);
      await drag(t, blue, find.byKey(const ValueKey('dense-dock-dock-c')));
      expect(session.state.futureMoves.pending.single.cargoId, blue);
      expect(
        session.state.transfer.locate(blue)!.kind,
        CargoLocationKind.transferPoint,
      );
      await button(t, 'future-next');
      expect(
        session.state.transfer.locate(blue)!.kind,
        CargoLocationKind.activeShip,
      );
      expect(session.state.transfer.consequence!.cargo, isEmpty);
      expect(session.view.activeShips.length, 3);
      expect(t.takeException(), isNull);
    });
  }

  test('Area focus invalidates an active gesture without changing the game snapshot', () {
    final session = HarborSession(
      configuration: ConsequenceDevelopmentLevel.build(futureMove: false)
          .configuration,
    );
    final controller = HarborDragController(session);
    addTearDown(session.dispose);
    addTearDown(controller.dispose);
    final ticket = controller.begin(cargo(0, 0))!;
    final target = ticket.selection.options.areaTargets.single.destination;
    expect(controller.accepts(ticket, target), isTrue);
    final before = session.state;
    session.setInteractionArea(EntityId('area-b'));
    expect(session.state, same(before));
    expect(controller.active, isNull);
    expect(controller.prepare(ticket, target), isNull);
    expect(session.isCurrent(ticket.selection), isFalse);
  });

  testWidgets('Normal scenes hide area controls and pause picker opens GC-11', (
    t,
  ) async {
    final level = DenseArenaExamples.build(ArenaExample.simple);
    final session = HarborSession(configuration: level.configuration);
    addTearDown(session.dispose);
    await pump(t, level, session);
    expect(find.byType(ConsequenceControls), findsNothing);
    await button(t, 'dense-pause');
    await button(t, 'level-consequence');
    expect(find.byType(ConsequenceControls), findsOneWidget);
    expect(find.textContaining('GC-11'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
