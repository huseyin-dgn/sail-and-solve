import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'cargo_balance_integration_test.dart' as integration;
import 'cargo_balance_test.dart' as balance;
import 'consequence_test.dart' as c;
import 'future_move_test.dart' as future;
import 'game_engine_test.dart' as f;
import 'linked_cargo_test.dart' as linked;
import 'undo_checkpoints_test.dart' as undo;

CargoBalanceConfiguration policy() => CargoBalanceConfiguration(
  loadingOrder: balance.order,
  frontRearTolerance: 0,
  leftRightTolerance: 0,
  vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
);
Ship vessel(
  String name, {
  int units = 8,
  Iterable<CargoContainer> loaded = const [],
}) => f.ship(name, units: units, loaded: loaded).withCargoBalance(policy());
Ship current(GameState s, String name) =>
    s.transfer.fleet.shipById(f.id(name))!;
GameCommandResult send(GameState s, String cargo, String ship, String area) =>
    c.move(s, cargo, CargoDestination.ship(f.id(ship)), areaId: area);

void main() {
  for (final shared in [true, false]) {
    for (final route in [('red-a', 'ship-a', 'a'), ('red-b', 'shared', 'b')]) {
      test('Area normal balance load shared=$shared route=$route', () {
        final s = c.setup(
          shared: shared,
          shipA: vessel('ship-a'),
          shipShared: vessel('shared'),
        );
        final result = send(s, route.$1, route.$2, route.$3);
        c.applied(result);
        integration.integrity(result.state);
        expect(current(result.state, route.$2).balance!.front, 1);
      });
    }
    test(
      'Two areas share one ledger and retrieval/reload depot shared=$shared',
      () {
        var s = c.setup(shared: shared, shipShared: vessel('shared'));
        s = send(s, 'red-a', 'shared', 'a').state;
        s = send(s, 'red-b', 'shared', 'b').state;
        expect(current(s, 'shared').balance!.isBalanced, isTrue);
        final before = s;
        final retrieved = c.move(
          s,
          'red-a',
          CargoDestination.storage(f.id('storage-a')),
          areaId: 'a',
        );
        c.applied(retrieved);
        s = retrieved.state;
        expect(current(s, 'shared').balance!.assignments, {
          f.id('red-b'): CargoRegion.rearRight,
        });
        expect(current(s, 'shared').balance!.front, 0);
        expect(current(s, 'shared').totalWeight, 1);
        expect(s.transfer.storage.top!.id, f.id('red-a'));
        expect(
          s.transfer.remainingRetrievals,
          before.transfer.remainingRetrievals - 1,
        );
        final restored = undo.undo(s);
        c.applied(restored);
        expect(restored.state.transfer.fleet, same(before.transfer.fleet));
        expect(
          restored.state.transfer.remainingRetrievals,
          s.transfer.remainingRetrievals,
        );
        final reload = send(s, 'red-a', 'shared', 'a');
        c.applied(reload);
        expect(
          current(reload.state, 'shared').balance!.assignments[f.id('red-a')],
          CargoRegion.frontRight,
        );
        integration.integrity(reload.state);
      },
    );
    test('Area depot retrieval capacity failure is atomic shared=$shared', () {
      final s = c.setup(
        shared: shared,
        capacity: 1,
        storedA: [f.cargo('stored')],
        shipA: vessel('ship-a', loaded: [f.cargo('loaded')]),
      );
      final r = c.move(
        s,
        'loaded',
        CargoDestination.storage(f.id('storage-a')),
        areaId: 'a',
      );
      f.unchanged(s, r);
      expect(r.transfer!.issue, CargoTransferIssue.storageFull);
    });
  }
  test('Forbidden area target preserves balance and history', () {
    final s = c.setup(shipB: vessel('ship-b'));
    final r = send(s, 'red-a', 'ship-b', 'a');
    f.unchanged(s, r);
  });
  test('Direct crossing uses destination access and one atomic load', () {
    final s = c.setup(
      policy: AreaTransferPolicy.direct,
      shipB: f.ship('ship-b', rule: 'blue-rule').withCargoBalance(policy()),
    );
    final r = c.move(s, 'blue-a', c.crossing('b', ship: 'ship-b'), areaId: 'a');
    c.applied(r);
    expect(r.state.transfer.consequence!.cargo, isEmpty);
    expect(current(r.state, 'ship-b').balance!.front, 1);
    integration.integrity(r.state);
  });
  test('Failed direct crossing retains exact source and every counter', () {
    final s = c.setup(
      policy: AreaTransferPolicy.direct,
      shipB: vessel('ship-b', units: 1, loaded: [f.cargo('full')]),
    );
    f.unchanged(
      s,
      c.move(s, 'blue-a', c.crossing('b', ship: 'ship-b'), areaId: 'a'),
    );
  });
  test('Holding point owns cargo without region until successful release', () {
    var s = c.setup(
      shipB: f.ship('ship-b', rule: 'blue-rule').withCargoBalance(policy()),
    );
    final held = c.move(s, 'blue-a', c.crossing('b'), areaId: 'a');
    c.applied(held);
    s = held.state;
    expect(current(s, 'ship-b').totalWeight, 0);
    expect(current(s, 'ship-b').balance!.assignments, isEmpty);
    final failed = send(s, 'blue-a', 'shared', 'b');
    f.unchanged(s, failed);
    expect(
      failed.state.transfer.consequence!.cargo.single.cargo.id,
      f.id('blue-a'),
    );
    final released = send(s, 'blue-a', 'ship-b', 'b');
    c.applied(released);
    expect(released.state.transfer.consequence!.cargo, isEmpty);
    integration.integrity(released.state);
  });
  test(
    'Holding release to storage respects LIFO and allocates only on load',
    () {
      var s = c.setup(
        shipA: vessel('ship-a'),
        shipShared: vessel('shared'),
        shipB: vessel('ship-b'),
      );
      s = c.move(s, 'blue-a', c.crossing('b'), areaId: 'a').state;
      final stored = c.move(
        s,
        'blue-a',
        CargoDestination.storage(f.id('storage-a')),
        areaId: 'b',
        confirm: true,
      );
      c.applied(stored);
      expect(stored.state.transfer.storage.top!.id, f.id('blue-a'));
      integration.integrity(stored.state);
    },
  );
  test('Retrieval no rights rejects without changing regions', () {
    final s = undo.active(
      f.transfer(a: vessel('a', loaded: [f.cargo('x')]), rights: 0),
    );
    final r = undo.store(s, 'x');
    f.unchanged(s, r);
    expect(r.transfer!.issue, CargoTransferIssue.noRetrievalRights);
  });
  test('Storage reload rejects a non-top identity', () {
    final s = undo.active(
      f.transfer(a: vessel('a'), stored: [f.cargo('bottom'), f.cargo('top')]),
    );
    final r = undo.send(s, 'bottom');
    f.unchanged(s, r);
    expect(r.transfer!.issue, CargoTransferIssue.storageNotTop);
  });
  test('Full unbalanced ship offers retrieval and remains nonterminal', () {
    var s = undo.active(
      f.transfer(
        a: vessel('a', units: 2),
        items: [f.cargo('x', weight: 3), f.cargo('y')],
      ),
    );
    s = undo.send(s, 'x').state;
    s = undo.send(s, 'y').state;
    expect(current(s, 'a').capacityTargetReached, isTrue);
    expect(current(s, 'a').balance!.isBalanced, isFalse);
    expect(f.queries.legalMoves(s).shipToStorage, 2);
    expect(f.queries.outcome(s).isTerminal, isFalse);
    expect(
      f.queries.snapshot(s).activeShips.single.departureBlockedByBalance,
      isTrue,
    );
  });
  test('Departure protects manifests and cannot retrieve departed cargo', () {
    var s = undo.active(
      f.transfer(
        a: vessel('a', units: 2),
        items: [f.cargo('x'), f.cargo('y')],
        waiting: [vessel('next')],
      ),
    );
    s = undo.send(s, 'x').state;
    s = undo.send(s, 'y').state;
    final r = undo.store(s, 'x');
    expect(r.isApplied, isFalse);
    expect(s.transfer.fleet.departedShips.single.balance!.isBalanced, isTrue);
    expect(current(s, 'next').balance!.assignments, isEmpty);
    expect(current(s, 'next').balance!.nextSequence, 0);
    expect(undo.undo(s).isApplied, isFalse);
  });
  test(
    'Retrieval checkpoint preserves original assignment and monotonic rights',
    () {
      final initial = undo.active(
        f.transfer(
          a: vessel('a', loaded: [f.cargo('x')]),
          items: [f.cargo('y')],
        ),
        checkpoints: undo.policy(),
      );
      final captured = undo.capture(initial).state;
      final retrieved = undo.store(captured, 'x');
      c.applied(retrieved);
      final restored = undo.restore(retrieved.state, captured.checkpoint!);
      c.applied(restored);
      expect(restored.state.transfer.fleet, same(captured.transfer.fleet));
      expect(
        restored.state.transfer.remainingRetrievals,
        retrieved.state.transfer.remainingRetrievals,
      );
      expect(restored.state.version, retrieved.state.version + 1);
      integration.integrity(restored.state);
    },
  );
  test('Cross area pending positions survive retrieval and cancellation', () {
    var s = c.setup(
      shipShared: vessel('shared', loaded: [f.cargo('loaded')]),
      future: integration.delayed(delays: {'red-a': 8, 'red-b': 8}),
    );
    s = send(s, 'red-a', 'shared', 'a').state;
    s = send(s, 'red-b', 'shared', 'b').state;
    final reservation = s.futureMoves.pending.last.balanceReservation!;
    final retrieved = c.move(
      s,
      'loaded',
      CargoDestination.storage(f.id('storage-a')),
      areaId: 'a',
    );
    c.applied(retrieved);
    s = retrieved.state;
    expect(s.futureMoves.pending.last.balanceReservation, same(reservation));
    s = future.cancel(s, s.futureMoves.pending.first.id).state;
    final r = send(s, 'loaded', 'shared', 'a');
    c.applied(r);
    expect(
      current(r.state, 'shared').balance!.loadingSequences[f.id('loaded')],
      3,
    );
    expect(
      r.state.futureMoves.pending.single.balanceReservation,
      same(reservation),
    );
    integration.integrity(r.state);
    final done = future.wait(r.state, next: true);
    c.applied(done);
    integration.integrity(done.state);
  });
  test(
    'Read-only preview includes existing reservations and matches completion',
    () {
      var s = c.setup(
        shipShared: vessel('shared'),
        future: integration.delayed(delays: {'red-a': 2}),
      );
      s = send(s, 'red-a', 'shared', 'a').state;
      final preview = f.queries.previewBalance(s, {
        f.id('red-b'): f.id('shared'),
      }, areaId: f.id('b'))[f.id('shared')]!;
      expect(preview.isBalanced, isTrue);
      expect([preview.front, preview.rear], [1, 1]);
      final loaded = send(s, 'red-b', 'shared', 'b');
      c.applied(loaded);
      final done = future.wait(loaded.state, next: true);
      c.applied(done);
      expect(
        current(done.state, 'shared').balance!.isBalanced,
        preview.isBalanced,
      );
      expect(
        f.queries.previewBalance(s, {
          f.id('red-b'): f.id('ship-a'),
        }, areaId: f.id('b')),
        isEmpty,
      );
    },
  );
  test(
    'Independent storage in area B removes original region and reloads fresh',
    () {
      final initial = c.setup(
        shared: false,
        shipB: vessel('ship-b', loaded: [f.cargo('loaded')]),
      );
      final removed = c.move(
        initial,
        'loaded',
        CargoDestination.storage(f.id('storage-b')),
        areaId: 'b',
      );
      c.applied(removed);
      expect(
        removed.state.transfer.storageById(f.id('storage-b'))!.top!.id,
        f.id('loaded'),
      );
      expect(removed.state.transfer.storage.cargo, isEmpty);
      final loaded = send(removed.state, 'loaded', 'ship-b', 'b');
      c.applied(loaded);
      expect(
        current(loaded.state, 'ship-b').balance!.assignments[f.id('loaded')],
        CargoRegion.rearRight,
      );
      integration.integrity(loaded.state);
    },
  );
  test('Delayed storage reload reserves fresh region and owns source until completion', () {
    var s = c.setup(
      shipShared: vessel('shared'),
      storedA: [f.cargo('red-a-loaded')],
      future: integration.delayed(delays: {'red-a-loaded': 2}),
    );
    s = send(s, 'red-a-loaded', 'shared', 'a').state;
    s = future.wait(s, next: true).state;
    s = c
        .move(
          s,
          'red-a-loaded',
          CargoDestination.storage(f.id('storage-a')),
          areaId: 'a',
        )
        .state;
    final scheduled = send(s, 'red-a-loaded', 'shared', 'a');
    c.applied(scheduled);
    expect(scheduled.state.transfer.storage.top!.id, f.id('red-a-loaded'));
    expect(current(scheduled.state, 'shared').loadedCargo, isEmpty);
    expect(
      scheduled.state.futureMoves.pending.single.balanceReservation!.sequence,
      1,
    );
    final done = future.wait(scheduled.state, next: true);
    c.applied(done);
    expect(done.state.transfer.storage.cargo, isEmpty);
    expect(
      current(done.state, 'shared').balance!.assignments[f.id('red-a-loaded')],
      CargoRegion.rearRight,
    );
    integration.integrity(done.state);
  });
  test('Delayed holding release uses reservation without double ownership', () {
    var s = c.setup(
      shipShared: vessel('shared'),
      future: integration.delayed(delays: {'red-a': 2}),
    );
    s = c.move(s, 'red-a', c.crossing('b'), areaId: 'a').state;
    final scheduled = send(s, 'red-a', 'shared', 'b');
    c.applied(scheduled);
    expect(current(scheduled.state, 'shared').totalWeight, 0);
    expect(scheduled.state.transfer.consequence!.cargo, hasLength(1));
    final done = future.wait(scheduled.state, next: true);
    c.applied(done);
    expect(done.state.transfer.consequence!.cargo, isEmpty);
    integration.integrity(done.state);
  });
  test('Delayed direct crossing remains closed with balance enabled', () {
    final s = c.setup(
      policy: AreaTransferPolicy.direct,
      shipShared: vessel('shared'),
      future: integration.delayed(delays: {'red-a': 2}),
    );
    final r = c.move(s, 'red-a', c.crossing('b', ship: 'shared'), areaId: 'a');
    f.unchanged(s, r);
    expect(
      r.transfer!.issue,
      CargoTransferIssue.delayedAreaTransferUnsupported,
    );
  });
  for (final count in [2, 3]) {
    test(
      'Combined $count member group invalid target rolls back all reservations',
      () {
        final members = ['a', 'b', if (count == 3) 'c'];
        final s = linked.setup(
          areas: true,
          items: [for (final id in members) linked.cargo(id)],
          groups: [linked.group(members: members, delay: 2)],
          ship: vessel('s'),
          third: vessel('inaccessible'),
          future: integration.delayed(delays: {}),
        );
        final r = f.engine.execute(
          s,
          linked.command(
            s,
            area: 'area-a',
            targets: {
              for (final id in members) id: id == 'b' ? 'inaccessible' : 's',
            },
          ),
        );
        f.unchanged(s, r);
        expect(r.state.futureMoves.pending, isEmpty);
        integration.integrity(r.state);
      },
    );
    test('Combined $count member group forecast is atomic and read-only', () {
      final members = ['a', 'b', if (count == 3) 'c'];
      final s = linked.setup(
        areas: true,
        items: [for (final id in members) linked.cargo(id)],
        groups: [linked.group(members: members)],
        ship: vessel('s'),
      );
      final map = {for (final id in members) f.id(id): f.id('s')};
      final preview = f.queries.previewBalance(
        s,
        map,
        areaId: f.id('area-a'),
        groupId: f.id('g'),
      );
      expect(preview[f.id('s')]!.front + preview[f.id('s')]!.rear, count);
      final result = f.engine.execute(s, linked.command(s, area: 'area-a'));
      c.applied(result);
      expect(
        current(result.state, 's').balance!.front,
        preview[f.id('s')]!.front,
      );
      expect(current(s, 's').totalWeight, 0);
      final rejected = c.move(
        result.state,
        'a',
        CargoDestination.storage(f.id('storage')),
        areaId: 'area-a',
      );
      f.unchanged(result.state, rejected);
      expect(
        rejected.transfer!.issue,
        CargoTransferIssue.linkedCargoNotRetrievable,
      );
    });
  }
  for (final delay in [false, true]) {
    for (final split in [false, true]) {
      test('Combined linked area distribution delay=$delay split=$split', () {
        final s = linked.setup(
          areas: true,
          ship: vessel('s'),
          second: vessel('second'),
          future: delay ? integration.delayed(delays: {}) : null,
          groups: [linked.group(delay: delay ? 2 : null)],
        );
        final assignments = {
          f.id('a'): f.id('s'),
          f.id('b'): f.id(split ? 'second' : 's'),
        };
        final r = f.engine.execute(
          s,
          linked.command(
            s,
            targets: {
              for (final e in assignments.entries) e.key.value: e.value.value,
            },
            area: 'area-a',
          ),
        );
        c.applied(r);
        integration.integrity(r.state);
        final finalState = delay ? linked.wait(r.state).state : r.state;
        integration.integrity(finalState);
        expect(current(finalState, 's').loadedCargo, hasLength(split ? 1 : 2));
      });
    }
  }
}
