import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/harbor_development_level.dart';

/// Authored walkthrough, not a search algorithm. Uses only public commands.
List<(EntityId, EntityId?)> developmentWalkthrough() => [
  (HarborDevelopmentLevel.cargoId(0, 2), null),
  for (final (color, ship, first) in [
    (0, 'red-a', 0),
    (1, 'blue-a', 0),
    (2, 'gold-a', 0),
    (3, 'teal-a', 0),
    (0, 'red-b', 2),
    (1, 'blue-b', 2),
    (2, 'gold-b', 2),
    (3, 'teal-b', 2),
  ])
    for (var w = first; w < first + 2; w++)
      for (final item in [color, color + 4])
        (HarborDevelopmentLevel.cargoId(w, item), EntityId(ship)),
];
GameCommandResult move(HarborSession session, EntityId cargo, EntityId? ship) {
  final selection = session.select(cargo)!;
  final result = session.move(
    selection,
    ship == null
        ? CargoDestination.storage(session.state.transfer.storage.id)
        : CargoDestination.ship(ship),
    confirmStorage: ship == null,
  )!;
  if (session.transition case final HarborTransition t)
    session.finishAnimation(t.serial);
  return result;
}

void solve(HarborSession session, {List<GameEvent>? events}) {
  for (final (cargo, ship) in developmentWalkthrough()) {
    final before = session.state;
    final r = move(session, cargo, ship);
    expect(
      r.isApplied,
      isTrue,
      reason: '$cargo -> $ship: ${r.issue}/${r.transfer?.issue}',
    );
    expect(session.state.transfer.cargoIds, before.transfer.cargoIds);
    expect(session.state.transfer.allCargo.length, 32);
    events?.addAll(r.events);
  }
}

void main() {
  test(
    '32-container authored walkthrough wins through real GameEngine commands',
    () {
      final session = HarborSession();
      addTearDown(session.dispose);
      final initial = session.state;
      expect(initial.transfer.yard.activeTrains.single.activeWagons.length, 3);
      expect(initial.configuration.initialCargoIds.length, 32);
      final events = <GameEvent>[];
      solve(session, events: events);
      expect(session.outcome.kind, GameOutcomeKind.won);
      expect(session.outcome.shippedCargoCount, 32);
      expect(session.outcome.movesUsed, 33);
      expect(session.outcome.departedShipCount, 8);
      expect(session.state.transfer.fleet.queue.isEmpty, isTrue);
      expect(
        events.where((e) => e.kind == GameEventKind.shipDeparted).length,
        8,
      );
      expect(
        events.where((e) => e.kind == GameEventKind.shipArrived).length,
        5,
      );
      expect(
        events.where((e) => e.kind == GameEventKind.wagonDeparted).length,
        4,
      );
      expect(
        events.where((e) => e.kind == GameEventKind.wagonActivated).length,
        1,
      );
      expect(events.where((e) => e.kind == GameEventKind.gameWon).length, 1);
      expect(initial.transfer.yard.remainingCargoCount, 32);
    },
  );
  test('Development content has single and multiple targets, blockers, sizes and exact weights', () {
    final s = HarborSession();
    addTearDown(s.dispose);
    expect(
      s.select(HarborDevelopmentLevel.cargoId(0, 0))!.options.targets.length,
      2,
    );
    expect(
      s.select(HarborDevelopmentLevel.cargoId(0, 1))!.options.issue,
      CargoTransferIssue.sourceBlocked,
    );
    move(s, HarborDevelopmentLevel.cargoId(0, 0), EntityId('red-a'));
    expect(
      s.select(HarborDevelopmentLevel.cargoId(0, 1))!.options.targets.length,
      1,
    );
    expect(s.state.transfer.storage.capacity, 5);
    expect(
      s.state.configuration.initialTransfer.allCargo
          .map((c) => c.capacityUnits)
          .toSet(),
      {1, 2},
    );
    expect(
      s.state.transfer.fleet.activeShips.every(
        (ship) => ship.capacity.maxWeight == 8,
      ),
      isTrue,
    );
  });
  test(
    'Repeated touches and stale target tickets never double-consume cargo',
    () {
      final s = HarborSession();
      addTearDown(s.dispose);
      final selection = s.select(HarborDevelopmentLevel.cargoId(0, 0))!;
      final result = s.move(
        selection,
        CargoDestination.ship(EntityId('red-a')),
      )!;
      final after = s.state;
      expect(
        s.move(selection, CargoDestination.ship(EntityId('red-b'))),
        isNull,
      );
      expect(s.state, same(after));
      s.finishAnimation(s.transition!.serial);
      final stale = s.move(
        selection,
        CargoDestination.ship(EntityId('red-b')),
      )!;
      expect(stale.issue, GameCommandIssue.staleVersion);
      expect(s.state, same(after));
      expect(result.movesConsumed, 1);
      expect(s.state.transfer.cargoIds.length, 32);
    },
  );
  test('LIFO, full storage and blocked cargo rejection consume no move', () {
    final s = HarborSession();
    addTearDown(s.dispose);
    final blocked = s.select(HarborDevelopmentLevel.cargoId(0, 1))!;
    final before = s.state;
    expect(s.move(blocked, const CargoDestination.ship())!.isApplied, isFalse);
    expect(s.state, same(before));
    move(s, HarborDevelopmentLevel.cargoId(0, 2), null);
    move(s, HarborDevelopmentLevel.cargoId(0, 6), null);
    expect(
      s.select(HarborDevelopmentLevel.cargoId(0, 2))!.options.issue,
      CargoTransferIssue.storageNotTop,
    );
    move(s, HarborDevelopmentLevel.cargoId(1, 6), null);
    expect(s.state.transfer.storage.usedCapacity, 5);
    final selection = s.select(HarborDevelopmentLevel.cargoId(1, 2))!;
    final moves = s.state.movesUsed;
    expect(
      s
          .move(
            selection,
            CargoDestination.storage(s.state.transfer.storage.id),
            confirmStorage: true,
          )!
          .isApplied,
      isFalse,
    );
    expect(s.state.movesUsed, moves);
    expect(s.state.undoRemaining, 3);
  });
  test(
    'Undo restores snapshots, while departure closes the preceding history',
    () {
      final s = HarborSession();
      addTearDown(s.dispose);
      final base = s.state;
      move(s, HarborDevelopmentLevel.cargoId(0, 0), EntityId('red-a'));
      final restored = s.undo()!;
      s.finishAnimation(s.transition!.serial);
      expect(restored.state.transfer, same(base.transfer));
      expect(s.state.undoRemaining, 2);
      for (var w = 0; w < 2; w++)
        for (final item in [0, 4]) {
          move(s, HarborDevelopmentLevel.cargoId(w, item), EntityId('red-a'));
        }
      expect(s.view.canUndo, isFalse);
      expect(s.view.undoIssue, GameCommandIssue.departureBarrier);
      expect(
        s.state.transfer.fleet.pointById(EntityId('dock-a'))!.ship!.id,
        EntityId('gold-a'),
      );
    },
  );
  test(
    'Ship retrieval uses separate rights and can return cargo to a ship',
    () {
      final s = HarborSession();
      addTearDown(s.dispose);
      final id = HarborDevelopmentLevel.cargoId(0, 0);
      move(s, id, EntityId('red-a'));
      move(s, id, null);
      expect(s.state.transfer.remainingRetrievals, 1);
      expect(s.state.movesUsed, 2);
      move(s, id, EntityId('red-b'));
      expect(s.state.transfer.storage.isEmpty, isTrue);
    },
  );
  test(
    'Pause, restart and late animation callbacks cannot corrupt a new session',
    () {
      final s = HarborSession();
      addTearDown(s.dispose);
      final old = s.select(HarborDevelopmentLevel.cargoId(0, 0))!;
      s.move(old, CargoDestination.ship(EntityId('red-a')));
      final serial = s.transition!.serial;
      s.restart();
      expect(s.state.sessionId, isNot(old.sessionId));
      final next = s.select(old.cargoId)!;
      s.move(next, CargoDestination.ship(EntityId('red-a')));
      s.finishAnimation(serial);
      expect(s.busy, isTrue);
      s.finishAnimation(s.transition!.serial);
      final owners = s.state.transfer;
      s.pause();
      expect(s.state.status, GameSessionStatus.paused);
      expect(s.select(old.cargoId), isNull);
      s.resume();
      expect(s.state.transfer, same(owners));
      s.restart();
      expect(
        s.move(old, const CargoDestination.ship())!.issue,
        GameCommandIssue.sessionMismatch,
      );
      expect(s.state.movesUsed, 0);
    },
  );
  test(
    'Move exhaustion offers real recovery, then loses when undo is exhausted',
    () {
      final s = HarborSession(
        configuration: HarborDevelopmentLevel.configuration(moveLimit: 1),
      );
      addTearDown(s.dispose);
      for (var i = 0; i < 3; i++) {
        move(s, HarborDevelopmentLevel.cargoId(0, 0), EntityId('red-a'));
        expect(s.outcome.kind, GameOutcomeKind.recoveryAvailable);
        s.undo();
        s.finishAnimation(s.transition!.serial);
      }
      move(s, HarborDevelopmentLevel.cargoId(0, 0), EntityId('red-a'));
      expect(s.outcome.kind, GameOutcomeKind.lost);
      expect(s.outcome.reason, GameOutcomeReason.moveLimitReached);
      expect(s.select(HarborDevelopmentLevel.cargoId(0, 4)), isNull);
      s.restart();
      expect(s.state.status, GameSessionStatus.active);
      expect(s.state.undoRemaining, 3);
    },
  );
  test('Disposed sessions ignore animation completion and new callbacks', () {
    final s = HarborSession();
    final selection = s.select(HarborDevelopmentLevel.cargoId(0, 0))!;
    s.move(selection, CargoDestination.ship(EntityId('red-a')));
    final serial = s.transition!.serial;
    final state = s.state;
    s.dispose();
    s.finishAnimation(serial);
    s.restart();
    expect(s.move(selection, const CargoDestination.ship()), isNull);
    expect(s.state, same(state));
  });
}
