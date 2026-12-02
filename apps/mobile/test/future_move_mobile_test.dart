// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/presentation/prototype/future_move_widgets.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, drag, button;

void finish(HarborSession session, GameCommandResult? result) {
  expect(
    result?.isApplied,
    isTrue,
    reason: '${result?.issue}/${result?.transfer?.issue}',
  );
  session.finishAnimation(session.transition!.serial);
}

void main() {
  test('GC-10 development proof includes cancellation, reservations and a real win', () {
    final level = FutureMoveDevelopmentLevel.build();
    final session = HarborSession(configuration: level.configuration);
    addTearDown(session.dispose);
    final first = level.walkthrough.first;
    finish(
      session,
      session.move(session.select(first.$1)!, CargoDestination.ship(first.$2)),
    );
    finish(
      session,
      session.cancelFutureMove(session.state.futureMoves.pending.single.id),
    );
    expect(session.view.futureMove.cancellationsRemaining, 1);
    final events = <GameEvent>[];
    for (final (cargo, ship) in level.walkthrough) {
      while (!session.state.transfer.locate(cargo)!.isAccessible ||
          session.state.futureMoves.isLocked(cargo)) {
        expect(session.view.futureMove.canWait, isTrue);
        final result = session.waitFutureMove(untilNext: true)!;
        events.addAll(result.events);
        finish(session, result);
      }
      final result = session.move(
        session.select(cargo)!,
        CargoDestination.ship(ship),
      )!;
      events.addAll(result.events);
      finish(session, result);
      if (session.state.turn == 6) {
        // red-a has five real units and its last unit is reserved. Another
        // accessible red load fits the physical hull but cannot take that unit.
        final extra = DenseArenaExamples.cargoId(ArenaExample.medium, 2, 0);
        final before = session.state;
        final rejected = session.move(
          session.select(extra)!,
          CargoDestination.ship(EntityId('red-a')),
        )!;
        expect(rejected.isApplied, isFalse);
        expect(session.state, same(before));
        expect(
          rejected.transfer!.acceptance!.issues,
          contains(CargoAcceptanceIssue.insufficientCapacity),
        );
      }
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
    expect(session.outcome.kind, GameOutcomeKind.won);
    expect(session.outcome.shippedCargoCount, 24);
    expect(session.state.futureMoves.pending, isEmpty);
    expect(session.state.futureMoves.reservations, isEmpty);
    expect(events.where((e) => e.kind == GameEventKind.gameWon).length, 1);
    expect(
      session.state.futureMoves.operations
          .where((p) => p.status == PendingTransferStatus.cancelled)
          .length,
      1,
    );
    expect(
      session.state.futureMoves.operations
          .where((p) => p.status == PendingTransferStatus.completed)
          .length,
      3,
    );
  });

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets(
      'Future controls, pending drag lock and cancellation fit $size',
      (t) async {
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
        final level = FutureMoveDevelopmentLevel.build();
        final session = HarborSession(configuration: level.configuration);
        addTearDown(session.dispose);
        await pump(t, level, session, language: 'tr');
        expect(find.byType(FutureMoveControls), findsOneWidget);
        final cargo = level.walkthrough.first.$1;
        await reveal(t, level, cargo);
        await drag(t, cargo, find.byKey(const ValueKey('dense-dock-dock-a')));
        expect(session.state.turn, 1);
        expect(
          session.state.transfer.locate(cargo)!.kind,
          CargoLocationKind.activeWagon,
        );
        expect(session.view.activeShips.first.reservedCapacity, 1);
        expect(
          find.byKey(ValueKey('future-cargo-${cargo.value}')),
          findsOneWidget,
        );
        final state = session.state;
        await reveal(t, level, cargo);
        await drag(t, cargo, find.byKey(const ValueKey('dense-dock-dock-b')));
        expect(session.state, same(state));
        await button(t, 'future-wait');
        expect(session.state.turn, 2);
        await button(t, 'future-cancel');
        await t.tap(find.byType(PopupMenuItem<EntityId>).first);
        await t.pumpAndSettle();
        expect(session.view.futureMove.pending, isEmpty);
        expect(session.state.turn, 3);
        expect(session.view.futureMove.cancellationsRemaining, 1);
        expect(session.view.activeShips.first.reservedCapacity, 0);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Next-completion control loads real cargo and re-enables its source',
    (t) async {
      final level = FutureMoveDevelopmentLevel.build();
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      await pump(t, level, session);
      final cargo = level.walkthrough.first.$1;
      await reveal(t, level, cargo);
      await drag(t, cargo, find.byKey(const ValueKey('dense-dock-dock-a')));
      await button(t, 'future-next');
      expect(session.state.turn, 4);
      expect(
        session.state.transfer.locate(cargo)!.kind,
        CargoLocationKind.activeShip,
      );
      expect(session.view.activeShips.first.loadedCargo.single.id, cargo);
      expect(session.view.futureMove.canWait, isFalse);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Ordinary arenas hide future controls and development picker opens GC-10',
    (t) async {
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      await pump(t, level, session);
      expect(find.byType(FutureMoveControls), findsNothing);
      expect(find.byKey(const ValueKey('future-wait')), findsNothing);
      await button(t, 'dense-pause');
      await button(t, 'level-future');
      expect(find.byType(FutureMoveControls), findsOneWidget);
      expect(find.textContaining('GC-10'), findsOneWidget);
    },
  );
}
