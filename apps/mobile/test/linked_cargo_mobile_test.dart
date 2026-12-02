// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/presentation/prototype/future_move_widgets.dart';
import 'package:mobile/presentation/prototype/linked_cargo_widgets.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, drag;
import 'future_move_mobile_test.dart' show finish;

void main() {
  for (final consequence in [false, true]) {
    test('Linked development real-command win, consequence=$consequence', () {
      final level = LinkedCargoDevelopmentLevel.build(consequence: consequence);
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      final events = <GameEvent>[];
      void apply(GameCommandResult? result) {
        events.addAll(result!.events);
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
        if (consequence) {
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
      expect(
        events.where((e) => e.kind == GameEventKind.gameWon),
        hasLength(1),
      );
      expect(session.state.futureMoves.reservations, isEmpty);
    });
  }

  test('Drag rejects partial, depot, blocked and stale group operations', () {
    final level = LinkedCargoDevelopmentLevel.build();
    final session = HarborSession(configuration: level.configuration);
    final controller = HarborDragController(session);
    addTearDown(controller.dispose);
    addTearDown(session.dispose);
    final group = level.configuration.linkedCargo!.groups.first;
    final red = level.configuration.linkedCargo!.groups.firstWhere(
      (g) => g.id == EntityId('linked-red'),
    );
    final blue = level.configuration.linkedCargo!.groups.firstWhere(
      (g) => g.id == EntityId('linked-blue'),
    );
    expect(controller.begin(blue.memberIds.first), isNull);
    final ticket = controller.begin(red.memberIds.last)!;
    final before = session.state;
    expect(
      controller.accepts(
        ticket,
        CargoDestination.storage(session.view.storage.id),
      ),
      isFalse,
    );
    final drop = controller.prepare(
      ticket,
      CargoDestination.ship(EntityId('red-a')),
    )!;
    expect(drop.groupDistributions, hasLength(2));
    expect(controller.commit(drop), isNull);
    expect(session.state, same(before));
    final again = controller.begin(red.memberIds.first)!;
    final stale = controller.prepare(
      again,
      CargoDestination.ship(EntityId('red-a')),
    )!;
    session.restart();
    expect(
      controller.commit(stale, distribution: stale.groupDistributions.first),
      isNull,
    );
    expect(
      session.state.transfer.cargoIds,
      level.configuration.initialCargoIds,
    );
    expect(group.memberIds, hasLength(2));
  });

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets('Group picker, cancel, drag and atomic flights fit $size', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = size.width == 320
          ? 2
          : 1.2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final level = LinkedCargoDevelopmentLevel.build();
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      final red = level.configuration.linkedCargo!.groups.firstWhere(
        (g) => g.id == EntityId('linked-red'),
      );
      final id = red.memberIds.first;
      await pump(t, level, session);
      await reveal(t, level, id);
      final before = session.state;
      expect(find.byType(LinkedCargoBadge), findsNWidgets(4));
      await t.tap(find.byKey(ValueKey('arena-${id.value}')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('linked-distribution-3')),
        findsOneWidget,
      );
      expect(session.state, same(before));
      await t.tap(find.text('Cancel').last);
      await t.pumpAndSettle();
      expect(session.state, same(before));
      await drag(t, id, find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(
        find.byKey(const ValueKey('linked-distribution-1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('linked-distribution-2')), findsNothing);
      expect(session.state, same(before));
      await t.ensureVisible(
        find.byKey(const ValueKey('linked-distribution-0')),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('linked-distribution-0')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      for (final member in red.memberIds) {
        expect(
          session.state.transfer.locate(member)!.kind,
          CargoLocationKind.activeShip,
        );
        expect(
          find.byKey(ValueKey('linked-flight-${member.value}')),
          findsOneWidget,
        );
      }
      expect(session.state.movesUsed, 1);
      await t.pumpAndSettle();
      expect(session.canInteract, isTrue);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Delayed members share clock, locks and atomic cancellation', (
    t,
  ) async {
    final level = LinkedCargoDevelopmentLevel.build();
    final session = HarborSession(configuration: level.configuration);
    addTearDown(session.dispose);
    for (final index in [0, 3]) {
      final id = DenseArenaExamples.cargoId(ArenaExample.medium, 1, index);
      finish(
        session,
        session.move(
          session.select(id)!,
          CargoDestination.ship(EntityId('red-a')),
        ),
      );
    }
    final blue = level.configuration.linkedCargo!.groups.firstWhere(
      (g) => g.id == EntityId('linked-blue'),
    );
    final selection = session.select(blue.memberIds.first)!;
    finish(
      session,
      session.moveGroup(selection, selection.linkedGroup!.distributions.single),
    );
    await pump(t, level, session);
    final operation = session.state.futureMoves.pending.single;
    expect(operation.members, hasLength(2));
    for (final id in blue.memberIds) {
      expect(session.view.futureMove.isLocked(id), isTrue);
      expect(find.byKey(ValueKey('future-cargo-${id.value}')), findsOneWidget);
    }
    final badges = t
        .widgetList<FutureCargoBadge>(find.byType(FutureCargoBadge))
        .where((badge) => blue.memberIds.contains(badge.cargoId));
    expect(badges, hasLength(2));
    finish(session, session.cancelFutureMove(operation.id));
    expect(session.state.futureMoves.pending, isEmpty);
    expect(session.state.futureMoves.reservations, isEmpty);
    for (final id in blue.memberIds) {
      expect(
        session.state.transfer.locate(id)!.kind,
        CargoLocationKind.activeWagon,
      );
    }
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
