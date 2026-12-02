import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'cargo_balance_test.dart' as b;
import 'future_move_test.dart' as future;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as linked;
import 'undo_checkpoints_test.dart' as undo;

FutureMoveConfiguration delayed({
  Map<String, int> delays = const {'a': 2},
  int max = 5,
  bool? cancellationCost = true,
}) => FutureMoveConfiguration(
  enabled: true,
  delays: {for (final e in delays.entries) f.id(e.key): e.value},
  maxPending: max,
  cancellationLimit: 3,
  cancellationConsumesMove: cancellationCost,
  balanceReservationOrder: CargoBalanceReservationOrder.issueSequence,
);
Ship ship({
  String name = 's',
  int units = 8,
  num weight = 30,
  num tolerance = 0,
  Iterable<CargoContainer> loaded = const [],
  Iterable<CargoRegion> order = b.order,
}) => f
    .ship(name, units: units, weight: weight, loaded: loaded)
    .withCargoBalance(
      b.balance(frontRear: tolerance, leftRight: tolerance, regions: order),
    );
GameState single({
  List<CargoContainer>? items,
  Ship? vessel,
  FutureMoveConfiguration? config,
  int? limit,
  CheckpointPolicy? checkpoint,
}) => linked.setup(
  items: items ?? [linked.cargo('a'), linked.cargo('b'), linked.cargo('loose')],
  groups: [],
  ship: vessel ?? ship(),
  future: config ?? delayed(),
  limit: limit,
  checkpoint: checkpoint,
);
Ship current(GameState state, [String name = 's']) =>
    state.transfer.fleet.shipById(f.id(name))!;
CargoBalanceProjection forecast(GameState state, [String name = 's']) =>
    state.futureMoves.projectedBalance(current(state, name))!;
void integrity(GameState state) {
  linked.integrity(state);
  for (final s in state.transfer.fleet.knownShips) {
    if (s.balance == null) continue;
    expect(
      s.balance!.assignments.keys.toSet(),
      s.loadedCargo.map((c) => c.id).toSet(),
    );
    expect(
      s.balance!.regionWeights.values.fold<num>(0, (a, b) => a + b),
      s.totalWeight,
    );
    final pending = state.futureMoves.pending
        .expand((o) => o.members)
        .where((m) => m.shipId == s.id)
        .toList();
    final projection = state.futureMoves.projectedBalance(s)!;
    expect(
      projection.regionWeights.values.fold<num>(0, (a, b) => a + b),
      s.totalWeight + (state.futureMoves.reservations[s.id]?.weight ?? 0),
    );
    expect(
      projection.reservations.keys.toSet(),
      pending.map((m) => m.cargoId).toSet(),
    );
    expect(
      [
        ...s.balance!.loadingSequences.values,
        ...pending.map((m) => m.balanceReservation!.sequence),
      ].toSet().length,
      s.loadedCargo.length + pending.length,
    );
  }
}

void main() {
  test(
    'Scheduling separates real and forecast weights and reserves capacity once',
    () {
      final base = single(
        items: [linked.cargo('a', weight: 3), linked.cargo('loose')],
      );
      final result = future.send(base, 'a');
      future.applied(result);
      final s = result.state, reservation = s.futureMoves.pending.single;
      expect(current(s).loadedCargo, isEmpty);
      expect(current(s).balance!.isBalanced, isTrue);
      expect(current(s).totalWeight, 0);
      expect(reservation.balanceReservation!.sequence, 0);
      expect(reservation.balanceReservation!.region, b.order.first);
      expect(forecast(s).front, 3);
      expect(forecast(s).isBalanced, isFalse);
      expect(s.futureMoves.reservations[f.id('s')]!.capacity, 1);
      expect(s.futureMoves.reservations[f.id('s')]!.weight, 3);
      expect([s.turn, s.movesUsed], [base.turn + 1, base.movesUsed + 1]);
      expect(reservation.completionTurn, s.turn + 2);
      integrity(s);
    },
  );

  test('Completion converts the reserved region without double counting', () {
    final scheduled = future.send(single(), 'a').state;
    final slot = scheduled.futureMoves.pending.single.balanceReservation!;
    final result = future.wait(scheduled, next: true);
    future.applied(result);
    final s = result.state;
    expect(current(s).balance!.assignments[f.id('a')], slot.region);
    expect(current(s).balance!.loadingSequences[f.id('a')], slot.sequence);
    expect(current(s).totalWeight, 1);
    expect(s.futureMoves.pending, isEmpty);
    expect(s.futureMoves.reservations, isEmpty);
    expect(forecast(s).regionWeights, current(s).balance!.regionWeights);
    expect(
      result.events
          .where((e) => e.kind == GameEventKind.futureMoveCompleted)
          .length,
      1,
    );
    integrity(s);
  });

  test('Cancellation releases all live reservations and leaves real state unchanged', () {
    final scheduled = future.send(single(), 'a').state;
    final result = future.cancel(scheduled);
    future.applied(result);
    expect(result.state.transfer, same(scheduled.transfer));
    expect(result.state.futureMoves.pending, isEmpty);
    expect(result.state.futureMoves.reservations, isEmpty);
    expect(forecast(result.state).reservations, isEmpty);
    expect(current(result.state).totalWeight, 0);
    integrity(result.state);
  });

  test(
    'Cancellation policy remains explicit and rejection preserves ledger',
    () {
      final scheduled = future
          .send(single(config: delayed(cancellationCost: null)), 'a')
          .state;
      final result = future.cancel(scheduled);
      f.unchanged(scheduled, result);
      expect(result.issue, GameCommandIssue.cancellationPolicyRequired);
      expect(result.state.futureMoves, same(scheduled.futureMoves));
    },
  );

  test(
    'Cancelled positions stay consumed and do not change another reservation',
    () {
      var s = single(config: delayed(delays: {'a': 8, 'b': 8}));
      s = future.send(s, 'a').state;
      s = future.send(s, 'b').state;
      final second = s.futureMoves.pending.last.balanceReservation!;
      s = future.cancel(s, s.futureMoves.pending.first.id).state;
      expect(s.futureMoves.pending.single.balanceReservation, same(second));
      s = future.send(s, 'loose').state;
      expect(current(s).balance!.loadingSequences[f.id('loose')], 2);
      expect(current(s).balance!.assignments[f.id('loose')], b.order[2]);
      expect(forecast(s).reservations[f.id('b')], same(second));
      integrity(s);
    },
  );

  test(
    'Immediate load after cancellation also skips the consumed reservation',
    () {
      var s = future.send(single(config: delayed(delays: {'a': 8})), 'a').state;
      s = future.cancel(s).state;
      final result = future.send(s, 'b');
      future.applied(result);
      expect(current(result.state).balance!.loadingSequences[f.id('b')], 1);
      expect(current(result.state).balance!.assignments[f.id('b')], b.order[1]);
    },
  );

  test('Out of order completion preserves issued positions', () {
    var s = single(config: delayed(delays: {'a': 5, 'b': 1}));
    s = future.send(s, 'a').state;
    s = future.send(s, 'b').state;
    s = future.wait(s).state;
    expect(current(s).balance!.loadingSequences[f.id('b')], 1);
    expect(current(s).balance!.assignments[f.id('b')], b.order[1]);
    expect(s.futureMoves.pending.single.cargoId, f.id('a'));
    integrity(s);
    s = future.wait(s, next: true).state;
    expect(current(s).loadedCargo.map((c) => c.id), [f.id('b'), f.id('a')]);
    expect(current(s).balance!.loadingSequences[f.id('a')], 0);
    expect(current(s).balance!.isBalanced, isTrue);
    integrity(s);
  });

  test('Configured region cycle controls reservations and completion', () {
    final regions = b.order.reversed.toList();
    final scheduled = future
        .send(single(vessel: ship(order: regions)), 'a')
        .state;
    expect(
      scheduled.futureMoves.pending.single.balanceReservation!.region,
      regions.first,
    );
    final done = future.wait(scheduled, next: true).state;
    expect(current(done).balance!.assignments[f.id('a')], regions.first);
    integrity(done);
  });

  test(
    'Reserved capacity and weight reject competing load without state mutation',
    () {
      for (final vessel in [ship(units: 1), ship(weight: 1)]) {
        final scheduled = future
            .send(
              single(
                vessel: vessel,
                config: delayed(delays: {'a': 5}),
              ),
              'a',
            )
            .state;
        final result = future.send(scheduled, 'b');
        f.unchanged(scheduled, result);
        expect(result.state.futureMoves, same(scheduled.futureMoves));
        integrity(result.state);
      }
    },
  );

  test('Forecast balance cannot cause departure before actual completion', () {
    final initialCargo = [linked.cargo('loaded')];
    final scheduled = future
        .send(single(vessel: ship(units: 2, loaded: initialCargo)), 'a')
        .state;
    expect(current(scheduled).balance!.isBalanced, isFalse);
    expect(forecast(scheduled).isBalanced, isTrue);
    expect(scheduled.transfer.fleet.departedShips, isEmpty);
    final result = future.wait(scheduled, next: true);
    future.applied(result);
    expect(
      result.state.transfer.fleet.departedShips.single.balance!.isBalanced,
      isTrue,
    );
    expect(result.state.futureMoves.reservations, isEmpty);
    integrity(result.state);
  });

  test('Actual balanced ship is held while reservations remain pending', () {
    var s = single(
      items: [linked.cargo('a'), linked.cargo('loose')],
      vessel: ship(
        units: 3,
        loaded: [linked.cargo('old-a'), linked.cargo('old-b')],
      ),
      config: delayed(delays: {'a': 5}),
    );
    s = future.send(s, 'a').state;
    expect(current(s).balance!.isBalanced, isTrue);
    expect(s.futureMoves.pending, hasLength(1));
    expect(s.transfer.fleet.departedShips, isEmpty);
    expect(s.outcome!.kind, isNot(GameOutcomeKind.won));
    integrity(s);
  });

  for (final count in [2, 3]) {
    test(
      '$count member immediate group allocates in ordinal ID order atomically',
      () {
        final names = ['a', 'b', if (count == 3) 'c'];
        final base = linked.setup(
          items: [
            for (final n in names.reversed) linked.cargo(n),
            linked.cargo('loose'),
          ],
          groups: [linked.group(members: names.reversed.toList())],
          ship: ship(),
        );
        final result = linked.send(base);
        linked.applied(result);
        final s = result.state;
        expect(current(s).balance!.assignments, {
          for (var i = 0; i < count; i++) f.id(names[i]): b.order[i],
        });
        expect(current(s).totalWeight, count);
        expect(result.transfer!.groupSources.length, count);
        expect(s.transfer.fleet.departedShips, isEmpty);
        expect(base.transfer.fleet.activeShips.single.loadedCargo, isEmpty);
        integrity(s);
      },
    );
  }

  test('Same ship group is evaluated as a whole before departure', () {
    final base = linked.setup(
      items: [linked.cargo('a'), linked.cargo('b')],
      ship: ship(units: 2),
    );
    final result = linked.send(base);
    linked.applied(result);
    expect(
      result.state.transfer.fleet.departedShips.single.loadedCargo.length,
      2,
    );
    expect(
      result.state.transfer.fleet.departedShips.single.balance!.isBalanced,
      isTrue,
    );
    expect(
      result.events.where((e) => e.kind == GameEventKind.shipDeparted).length,
      1,
    );
    expect(result.state.outcome!.kind, GameOutcomeKind.won);
    integrity(result.state);
  });

  test(
    'Split group updates separate ships and preserves FIFO and full manifests',
    () {
      final base = linked.setup(
        items: [linked.cargo('a'), linked.cargo('b')],
        ship: ship(units: 2, loaded: [linked.cargo('old-s')]),
        second: ship(name: 't', units: 2, loaded: [linked.cargo('old-t')]),
        queue: [f.ship('first'), f.ship('second')],
      );
      final result = linked.send(base, targets: {'a': 's', 'b': 't'});
      linked.applied(result);
      expect(result.state.transfer.fleet.departedShips.map((s) => s.id), [
        f.id('s'),
        f.id('t'),
      ]);
      expect(
        result.state.transfer.fleet.pointById(f.id('dock-a'))!.ship!.id,
        f.id('first'),
      );
      expect(
        result.state.transfer.fleet.pointById(f.id('dock-b'))!.ship!.id,
        f.id('second'),
      );
      for (final s in result.state.transfer.fleet.departedShips) {
        expect(s.loadedCargo, hasLength(2));
        expect(s.balance!.isBalanced, isTrue);
      }
      integrity(result.state);
    },
  );

  for (final count in [2, 3]) {
    test(
      '$count member delayed group reserves and completes as one operation',
      () {
        final names = ['a', 'b', if (count == 3) 'c'];
        final base = linked.setup(
          items: [
            for (final name in names) linked.cargo(name),
            linked.cargo('loose'),
          ],
          groups: [linked.group(members: names, delay: 2)],
          ship: ship(),
          future: delayed(delays: const {}),
        );
        final scheduled = linked.send(base);
        linked.applied(scheduled);
        final s = scheduled.state, operation = s.futureMoves.pending.single;
        expect(current(s).loadedCargo, isEmpty);
        expect(
          operation.members.map((m) => m.balanceReservation!.region),
          b.order.take(count),
        );
        expect(s.futureMoves.reservations[f.id('s')]!.capacity, count);
        expect(forecast(s).reservations.length, count);
        integrity(s);
        final result = linked.wait(s);
        linked.applied(result);
        expect(current(result.state).loadedCargo.length, count);
        expect(result.state.futureMoves.reservations, isEmpty);
        expect(
          result.state.futureMoves.operations.single.status,
          PendingTransferStatus.completed,
        );
        expect(result.transfers.single.groupSources.length, count);
        expect(
          result.events
              .where((e) => e.kind == GameEventKind.futureMoveCompleted)
              .length,
          1,
        );
        integrity(result.state);
      },
    );
  }

  test('Delayed split group reserves independently and cancellation releases every ship', () {
    final base = linked.setup(
      ship: ship(),
      second: ship(name: 't'),
      groups: [linked.group(delay: 5)],
      future: delayed(delays: const {}),
    );
    final s = linked.send(base, targets: {'a': 's', 'b': 't'}).state;
    expect(forecast(s).reservations[f.id('a')]!.sequence, 0);
    expect(forecast(s, 't').reservations[f.id('b')]!.sequence, 0);
    expect(s.futureMoves.reservations.length, 2);
    final result = future.cancel(s);
    future.applied(result);
    expect(result.state.transfer, same(s.transfer));
    expect(result.state.futureMoves.reservations, isEmpty);
    expect(forecast(result.state).reservations, isEmpty);
    expect(forecast(result.state, 't').reservations, isEmpty);
    integrity(result.state);
  });

  test(
    'Delayed split group completes both manifests before FIFO departure',
    () {
      final base = linked.setup(
        items: [linked.cargo('a'), linked.cargo('b')],
        ship: ship(units: 2, loaded: [linked.cargo('old-s')]),
        second: ship(name: 't', units: 2, loaded: [linked.cargo('old-t')]),
        groups: [linked.group(delay: 2)],
        future: delayed(delays: const {}),
        queue: [f.ship('first'), f.ship('second')],
      );
      final s = linked.send(base, targets: {'a': 's', 'b': 't'}).state;
      expect(s.transfer.fleet.departedShips, isEmpty);
      final result = linked.wait(s);
      linked.applied(result);
      expect(result.state.transfer.fleet.departedShips.map((s) => s.id), [
        f.id('s'),
        f.id('t'),
      ]);
      expect(result.state.outcome!.kind, GameOutcomeKind.won);
      integrity(result.state);
    },
  );

  test(
    'Group admission includes another pending capacity and weight reservation',
    () {
      final base = linked.setup(
        ship: ship(units: 3, weight: 3),
        items: [
          linked.cargo('a'),
          linked.cargo('b'),
          linked.cargo('loose', weight: 2),
        ],
        future: delayed(delays: {'loose': 5}),
      );
      final s = future.send(base, 'loose').state;
      final result = linked.send(s);
      f.unchanged(s, result);
      expect(result.state.futureMoves, same(s.futureMoves));
      expect(current(s).loadedCargo, isEmpty);
      integrity(s);
    },
  );

  test('Any invalid group target rejects the full group and leaves assignments untouched', () {
    final base = linked.setup(
      ship: ship(),
      second: ship(name: 't', units: 1, loaded: [linked.cargo('full')]),
    );
    final result = linked.send(base, targets: {'a': 's', 'b': 't'});
    f.unchanged(base, result);
    expect(current(base).balance!.assignments, isEmpty);
    expect(result.state.futureMoves, same(base.futureMoves));
    integrity(base);
  });

  test('Immediate group undo and checkpoint restore assignments and weights together', () {
    final base = linked.setup(ship: ship(), checkpoint: undo.policy());
    final captured = undo.capture(base).state;
    final result = linked.send(captured);
    linked.applied(result);
    final undone = undo.undo(result.state);
    linked.applied(undone);
    expect(undone.state.transfer.fleet, same(captured.transfer.fleet));
    expect(current(undone.state).balance!.assignments, isEmpty);
    final repeated = linked.send(undone.state);
    linked.applied(repeated);
    final restored = undo.restore(repeated.state, captured.checkpoint!);
    linked.applied(restored);
    expect(restored.state.transfer.fleet, same(captured.transfer.fleet));
    expect(restored.state.futureMoves, same(captured.futureMoves));
    expect(current(restored.state).totalWeight, 0);
  });

  test('Future scheduling preserves existing undo and checkpoint barrier contracts', () {
    final base = single(
      checkpoint: undo.policy(),
      config: delayed(delays: {'a': 5}),
    );
    final captured = undo.capture(base).state;
    final pending = future.send(captured, 'a').state;
    for (final result in [
      undo.undo(pending),
      undo.capture(pending),
      undo.restore(pending, captured.checkpoint!),
    ]) {
      f.unchanged(pending, result);
      expect(result.issue, GameCommandIssue.futureMoveUndoUnsupported);
      expect(result.state.futureMoves, same(pending.futureMoves));
    }
    integrity(pending);
  });

  test(
    'A late invalid member allocation rolls back already proposed group loads',
    () {
      final base = linked.setup(ship: ship());
      final context = base.configuration.transfersFor(base);
      final executor = CargoTransfers(
        matching: context.matching,
        groups: context.groups,
        linked: context.linked,
        completingBalanceReservations: {
          f.id('a'): CargoBalanceReservation(0, b.order[0]),
          f.id('b'): CargoBalanceReservation(0, b.order[0]),
        },
      );
      final result = executor.executeGroup(
        base.transfer,
        linked.command(base).transfer,
      );
      expect(result.isExecuted, isFalse);
      expect(result.state, same(base.transfer));
      expect(current(base).loadedCargo, isEmpty);
      expect(current(base).balance!.nextSequence, 0);
      expect(
        base.transfer.locate(f.id('a'))!.kind,
        CargoLocationKind.activeWagon,
      );
      expect(
        base.transfer.locate(f.id('b'))!.kind,
        CargoLocationKind.activeWagon,
      );
      integrity(base);
    },
  );

  test('Independent reservation and delayed group use distinct positions across completion', () {
    var s = linked.setup(
      ship: ship(),
      groups: [linked.group(delay: 1)],
      future: delayed(delays: {'loose': 6}),
    );
    s = future.send(s, 'loose').state;
    s = linked.send(s).state;
    expect(forecast(s).reservations.values.map((r) => r.sequence), [0, 1, 2]);
    s = future.wait(s).state;
    expect(s.futureMoves.pending.single.cargoId, f.id('loose'));
    expect(current(s).balance!.loadingSequences, {f.id('a'): 1, f.id('b'): 2});
    integrity(s);
    s = future.wait(s, next: true).state;
    expect(current(s).balance!.loadingSequences[f.id('loose')], 0);
    integrity(s);
  });

  test('Pending balance and projection maps cannot be mutated', () {
    final scheduled = future.send(single(), 'a').state;
    final projection = forecast(scheduled);
    expect(() => projection.regionWeights.clear(), throwsUnsupportedError);
    expect(() => projection.reservations.clear(), throwsUnsupportedError);
    final completed = future.wait(scheduled, next: true).state;
    expect(
      () => current(completed).balance!.loadingSequences.clear(),
      throwsUnsupportedError,
    );
    expect(projection.reservations, hasLength(1));
    integrity(scheduled);
    integrity(completed);
  });

  test('Move exhaustion and zero-cost cancellation retain the existing loss contract', () {
    final scheduled = future
        .send(single(limit: 1, config: delayed(cancellationCost: false)), 'a')
        .state;
    expect(scheduled.status, GameSessionStatus.active);
    expect(f.queries.legalMoves(scheduled).futureWait, 0);
    expect(f.queries.legalMoves(scheduled).futureCancel, greaterThan(0));
    final result = future.cancel(scheduled);
    future.applied(result);
    expect(result.state.movesUsed, 1);
    expect(result.state.turn, 2);
    expect(result.state.outcome!.kind, GameOutcomeKind.lost);
    expect(result.state.futureMoves.reservations, isEmpty);
    integrity(result.state);
  });

  test(
    'Unbalanced completed group stays loaded without inventing a win policy',
    () {
      final base = linked.setup(
        ship: ship(units: 2),
        items: [linked.cargo('a', weight: 3), linked.cargo('b')],
        groups: [linked.group(delay: 1)],
        future: delayed(delays: const {}),
      );
      final scheduled = linked.send(base).state;
      expect(forecast(scheduled).isBalanced, isFalse);
      final result = linked.wait(scheduled);
      linked.applied(result);
      expect(current(result.state).loadedCargo, hasLength(2));
      expect(current(result.state).balance!.isBalanced, isFalse);
      expect(result.state.transfer.fleet.departedShips, isEmpty);
      expect(result.state.futureMoves.reservations, isEmpty);
      expect(result.state.outcome!.kind, GameOutcomeKind.incomplete);
      integrity(result.state);
    },
  );

  test('Failed completion revalidation releases its region without moving real cargo', () {
    var independent = true;
    final initial = f.start(
      GameState.initial(
        sessionId: f.id('failure-session'),
        configuration: GameConfiguration(
          id: f.id('failure-level'),
          mode: GameMode.journey,
          initialTransfer: f.transfer(
            a: ship(),
            items: [f.cargo('a'), f.cargo('loose')],
          ),
          matchingCatalog: f.catalog(),
          futureMove: delayed(),
          groups: (_) => independent
              ? CargoGroupStatus.independent
              : CargoGroupStatus.unknown,
        ),
      ),
    );
    final pending = future.send(initial, 'a').state;
    independent = false;
    final result = future.wait(pending, next: true);
    future.applied(result);
    expect(result.state.transfer, same(pending.transfer));
    expect(
      result.state.futureMoves.operations.single.status,
      PendingTransferStatus.failed,
    );
    expect(result.state.futureMoves.reservations, isEmpty);
    expect(forecast(result.state).reservations, isEmpty);
    expect(result.state.futureMoves.isLocked(f.id('a')), isFalse);
    integrity(result.state);
  });

  test(
    'Normal undo and checkpoint after cancellation preserve consumed positions',
    () {
      final base = single(checkpoint: undo.policy());
      final pending = future.send(base, 'a').state;
      final cancelled = future.cancel(pending).state;
      final captured = undo.capture(cancelled).state;
      final moved = future.send(captured, 'b');
      future.applied(moved);
      expect(current(moved.state).balance!.loadingSequences[f.id('b')], 1);
      final undone = undo.undo(moved.state);
      future.applied(undone);
      expect(undone.state.futureMoves, same(cancelled.futureMoves));
      final repeated = future.send(undone.state, 'loose');
      future.applied(repeated);
      expect(
        current(repeated.state).balance!.loadingSequences[f.id('loose')],
        1,
      );
      final restored = undo.restore(repeated.state, captured.checkpoint!);
      future.applied(restored);
      expect(restored.state.futureMoves, same(cancelled.futureMoves));
      expect(restored.state.transfer.fleet, same(cancelled.transfer.fleet));
      integrity(restored.state);
    },
  );

  test(
    'Legal moves include group and pending wait while outcome cannot win early',
    () {
      final base = linked.setup(
        ship: ship(units: 2),
        groups: [linked.group(delay: 2)],
        items: [linked.cargo('a'), linked.cargo('b')],
        future: delayed(delays: const {}),
      );
      expect(f.queries.legalMoves(base).linkedGroups, greaterThan(0));
      final pending = linked.send(base).state;
      expect(f.queries.legalMoves(pending).futureWait, greaterThan(0));
      expect(pending.outcome!.kind, isNot(GameOutcomeKind.won));
      final done = linked.wait(pending).state;
      expect(done.outcome!.kind, GameOutcomeKind.won);
      integrity(done);
    },
  );
}
