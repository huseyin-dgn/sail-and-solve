import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'consequence_test.dart' as consequence;
import 'game_engine_test.dart' as f;
import 'undo_checkpoints_test.dart' as undo;

const order = [
  CargoRegion.frontLeft,
  CargoRegion.rearRight,
  CargoRegion.frontRight,
  CargoRegion.rearLeft,
];
CargoBalanceConfiguration balance({
  num frontRear = 0,
  num leftRight = 0,
  Iterable<CargoRegion> regions = order,
}) => CargoBalanceConfiguration(
  loadingOrder: regions,
  frontRearTolerance: frontRear,
  leftRightTolerance: leftRight,
);
Ship ship({
  int units = 6,
  num maxWeight = 30,
  Iterable<CargoContainer> loaded = const [],
  CargoBalanceConfiguration? configuration,
}) => Ship(
  id: f.id('a'),
  capacity: ShipCapacity(totalUnits: units, maxWeight: maxWeight),
  acceptanceConditionIds: [f.id('red-rule')],
  loadedCargo: loaded,
  cargoBalance: configuration ?? balance(),
);
const flow = ShipFlow();
final transfers = CargoTransfers(
  groups: f.independent,
  matching: CargoMatchingEngine(f.catalog()).check,
);
CargoTransferResult send(CargoTransferState state, String cargo) =>
    transfers.execute(
      state,
      CargoTransferCommand(
        cargoId: f.id(cargo),
        source: state.locate(f.id(cargo))!.address,
        destination: const CargoDestination.ship(),
      ),
    );
GameConfiguration configuration(
  CargoTransferState transfer, {
  CargoBalanceConfiguration? levelBalance,
  FutureMoveConfiguration? future,
  LinkedCargoConfiguration? linked,
}) => GameConfiguration(
  id: f.id('level'),
  mode: GameMode.journey,
  initialTransfer: transfer,
  cargoBalance: levelBalance,
  futureMove: future,
  linkedCargo: linked,
  matchingCatalog: f.catalog(),
  groups: f.independent,
);
FutureMoveConfiguration future() => FutureMoveConfiguration(
  enabled: true,
  delays: {f.id('x'): 1},
  maxPending: 1,
  cancellationLimit: 0,
);
LinkedCargoConfiguration linked() =>
    LinkedCargoConfiguration(enabled: true, groups: const []);

void main() {
  test('Rejects missing and repeated regions and invalid axis tolerances', () {
    for (final regions in [
      <CargoRegion>[],
      order.take(3).toList(),
      [...order, CargoRegion.frontLeft],
      List.filled(4, CargoRegion.frontLeft),
    ]) {
      expect(() => balance(regions: regions), throwsArgumentError);
    }
    for (final value in [
      -1,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(() => balance(frontRear: value), throwsArgumentError);
      expect(() => balance(leftRight: value), throwsArgumentError);
    }
    expect(balance().frontRearTolerance, 0);
  });

  test('Authored order and derived maps are immutable snapshots', () {
    final source = [...order];
    final config = balance(regions: source);
    source.clear();
    expect(config.loadingOrder, order);
    final state = ship(loaded: [f.cargo('x')], configuration: config).balance!;
    expect(() => config.loadingOrder.clear(), throwsUnsupportedError);
    expect(() => state.assignments.clear(), throwsUnsupportedError);
    expect(() => state.regionWeights.clear(), throwsUnsupportedError);
  });

  test('Empty ship has four zero regions and cannot depart', () {
    final s = ship();
    expect(s.balance!.regionWeights.values, everyElement(0));
    expect(s.balance!.isBalanced, isTrue);
    expect(
      flow.readiness(f.transfer(a: s).fleet, s.id).issue,
      ShipReadinessIssue.emptyShip,
    );
  });

  test('Uses cargo weights for all regions, axes and inclusive tolerances', () {
    final s = ship(
      loaded: [
        f.cargo('a', weight: 7),
        f.cargo('b', weight: 2),
        f.cargo('c', weight: 3),
        f.cargo('d', weight: 4),
      ],
      configuration: balance(frontRear: 4, leftRight: 6),
    );
    final b = s.balance!;
    expect(b.regionWeights, {
      CargoRegion.frontLeft: 7,
      CargoRegion.rearRight: 2,
      CargoRegion.frontRight: 3,
      CargoRegion.rearLeft: 4,
    });
    expect([b.front, b.rear, b.left, b.right], [10, 6, 11, 5]);
    expect(
      [b.frontRearDifference, b.leftRightDifference, s.totalWeight],
      [4, 6, 16],
    );
    expect(b.isBalanced, isTrue);
    expect(
      ship(
        loaded: s.loadedCargo,
        configuration: balance(frontRear: 3, leftRight: 6),
      ).balance!.isBalanced,
      isFalse,
    );
    expect(
      ship(
        loaded: s.loadedCargo,
        configuration: balance(frontRear: 4, leftRight: 5),
      ).balance!.isBalanced,
      isFalse,
    );
  });

  test('Fractional weights use the same units as total ship weight', () {
    final s = ship(
      loaded: [f.cargo('a', weight: 1.5), f.cargo('b', weight: 1.25)],
      configuration: balance(frontRear: .25, leftRight: .25),
    );
    expect(s.totalWeight, 2.75);
    expect(s.balance!.frontRearDifference, .25);
    expect(s.balance!.isBalanced, isTrue);
  });

  test('Automatic cycle is deterministic and per container, not size', () {
    final cargo = [
      f.cargo('a', units: 2),
      f.cargo('b'),
      f.cargo('c'),
      f.cargo('d'),
      f.cargo('e'),
    ];
    var s = ship(units: 8);
    for (final item in cargo) {
      s = s.withLoadedCargo([...s.loadedCargo, item]);
    }
    expect(s.balance!.assignments.values, [...order, order.first]);
    expect(
      s.balance!.assignments,
      ship(units: 8, loaded: cargo).balance!.assignments,
    );
    expect(s.balance!.nextSequence, 5);
  });

  test('Different loading sequences produce different balance results', () {
    final heavyA = f.cargo('a', weight: 3), heavyB = f.cargo('b', weight: 3);
    final lightA = f.cargo('c'), lightB = f.cargo('d');
    final balanced = ship(loaded: [heavyA, heavyB, lightA, lightB]);
    final unbalanced = ship(loaded: [heavyA, lightA, heavyB, lightB]);
    expect(balanced.totalWeight, unbalanced.totalWeight);
    expect(balanced.balance!.isBalanced, isTrue);
    expect(unbalanced.balance!.isBalanced, isFalse);
    expect(balanced.balance!.assignments[heavyB.id], CargoRegion.rearRight);
    expect(unbalanced.balance!.assignments[heavyB.id], CargoRegion.frontRight);
  });

  test('Explicit region order changes results without rearranging loads', () {
    final items = [
      f.cargo('a', weight: 3),
      f.cargo('b', weight: 3),
      f.cargo('c'),
      f.cargo('d'),
    ];
    expect(ship(loaded: items).balance!.isBalanced, isTrue);
    final other = ship(
      loaded: items,
      configuration: balance(regions: CargoRegion.values),
    );
    expect(other.balance!.isBalanced, isFalse);
    expect(other.loadedCargo, items);
  });

  test(
    'Manifest copies retain identity regions and sequence without rebalancing',
    () {
      final original = ship(loaded: [f.cargo('a'), f.cargo('b'), f.cargo('c')]);
      final reduced = original.withLoadedCargo(original.loadedCargo.skip(1));
      final next = reduced.withLoadedCargo([
        ...reduced.loadedCargo,
        f.cargo('d'),
      ]);
      expect(next.balance!.assignments, {
        f.id('b'): CargoRegion.rearRight,
        f.id('c'): CargoRegion.frontRight,
        f.id('d'): CargoRegion.rearLeft,
      });
      expect(next.balance!.nextSequence, 4);
      expect(next.balance!.regionWeights[CargoRegion.frontLeft], 0);
      expect(original.balance!.assignments.length, 3);
    },
  );

  test('Valid normal loading updates balance even when ship cannot depart', () {
    final before = f.transfer(a: ship(units: 1), items: [f.cargo('x')]);
    final result = send(before, 'x');
    expect(result.isExecuted, isTrue);
    expect(result.state.fleet.activeShips.single.totalWeight, 1);
    expect(result.state.fleet.activeShips.single.balance!.assignments, {
      f.id('x'): CargoRegion.frontLeft,
    });
    expect(result.shipFlow!.departures, isEmpty);
    expect(
      result.shipFlow!.readiness.single.issue,
      ShipReadinessIssue.cargoUnbalanced,
    );
    expect(result.state.cargoIds, before.cargoIds);
    expect(before.fleet.activeShips.single.loadedCargo, isEmpty);
  });

  test(
    'Departure callback cannot override unbalanced cargo; failure is atomic',
    () {
      final fleet = f.transfer(a: ship(units: 1, loaded: [f.cargo('x')])).fleet;
      final result = flow.departShip(
        fleet,
        f.id('a'),
        conditions: (_) => ShipConditionDecision.satisfied,
      );
      expect(result.issue, ShipFlowIssue.shipNotReady);
      expect(result.fleet, same(fleet));
      expect(result.departures, isEmpty);
    },
  );

  test('Balanced departure retains manifest and consumes FIFO replacement', () {
    final state = f.transfer(
      a: ship(units: 2),
      items: [f.cargo('x'), f.cargo('y')],
      waiting: [f.ship('next'), f.ship('last')],
    );
    final first = send(state, 'x');
    final result = send(first.state, 'y');
    expect(result.isExecuted, isTrue);
    final departed = result.state.fleet.departedShips.single;
    expect(departed.loadedCargo.map((c) => c.id), [f.id('x'), f.id('y')]);
    expect(departed.balance!.assignments.values, order.take(2));
    expect(departed.balance!.isBalanced, isTrue);
    expect(result.state.fleet.activeShips.single.id, f.id('next'));
    expect(result.state.fleet.queue.ships.single.id, f.id('last'));
    expect(result.state.cargoIds, state.cargoIds);
    expect(result.preventsUndo, isTrue);
  });

  test('Capacity, total weight, matching and stale source rejection preserve snapshot', () {
    final cases = [
      f.transfer(
        a: ship(units: 1, loaded: [f.cargo('existing')]),
        items: [f.cargo('x')],
      ),
      f.transfer(a: ship(maxWeight: 1), items: [f.cargo('x', weight: 3)]),
      f.transfer(
        a: ship(),
        items: [f.cargo('x', color: 'blue')],
      ),
    ];
    for (final state in cases) {
      final result = send(state, 'x');
      expect(result.isExecuted, isFalse);
      expect(result.state, same(state));
      expect(
        result.state.fleet.activeShips.single.balance,
        same(state.fleet.activeShips.single.balance),
      );
    }
    final state = f.transfer(a: ship(), items: [f.cargo('x')]);
    final result = transfers.execute(
      state,
      CargoTransferCommand(
        cargoId: f.id('x'),
        source: CargoAddress(CargoLocationKind.storage, f.id('storage')),
        destination: const CargoDestination.ship(),
      ),
    );
    expect(result.issue, CargoTransferIssue.sourceChanged);
    expect(result.state, same(state));
  });

  test('Storage to ship follows normal automatic distribution', () {
    final state = f.transfer(
      a: ship(),
      stored: [f.cargo('bottom'), f.cargo('top')],
    );
    final result = send(state, 'top');
    expect(result.isExecuted, isTrue);
    expect(result.state.storage.top!.id, f.id('bottom'));
    expect(
      result.state.fleet.activeShips.single.balance!.assignments[f.id('top')],
      order.first,
    );
    expect(result.state.cargoIds, state.cargoIds);
  });

  test(
    'Actual transfer order controls departure for the same cargo manifest',
    () {
      final items = [
        f.cargo('a', weight: 3),
        f.cargo('b', weight: 3),
        f.cargo('c'),
        f.cargo('d'),
      ];
      CargoTransferState load(List<String> ids) {
        var state = f.transfer(a: ship(units: 4), items: items);
        for (final id in ids) {
          final result = send(state, id);
          expect(result.isExecuted, isTrue, reason: '${result.issue}');
          state = result.state;
        }
        return state;
      }

      final good = load(['a', 'b', 'c', 'd']);
      final bad = load(['a', 'c', 'b', 'd']);
      expect(good.fleet.departedShips.single.balance!.isBalanced, isTrue);
      expect(bad.fleet.departedShips, isEmpty);
      expect(bad.fleet.activeShips.single.balance!.isBalanced, isFalse);
      expect(good.cargoIds, bad.cargoIds);
    },
  );

  test(
    'Rejected engine command preserves history, counters and balance snapshot',
    () {
      final initial = undo.active(f.transfer(a: ship(), items: [f.cargo('x')]));
      final loaded = undo.send(initial, 'x').state;
      final rejected = undo.store(loaded, 'x');
      f.unchanged(loaded, rejected);
      expect(rejected.state.history, same(loaded.history));
      expect(
        rejected.state.transfer.fleet.activeShips.single.balance,
        same(loaded.transfer.fleet.activeShips.single.balance),
      );
    },
  );

  test(
    'Balance retrieval is explicitly denied with the exact original snapshot',
    () {
      final state = f.transfer(a: ship(loaded: [f.cargo('x')]));
      final result = transfers.execute(
        state,
        CargoTransferCommand(
          cargoId: f.id('x'),
          source: state.locate(f.id('x'))!.address,
          destination: CargoDestination.storage(f.id('storage')),
        ),
      );
      expect(result.issue, CargoTransferIssue.cargoBalanceUnsupported);
      expect(result.state, same(state));
      expect(result.state.remainingRetrievals, state.remainingRetrievals);
    },
  );

  test(
    'Level default covers active, queued ships and preserves ship overrides',
    () {
      final local = balance(frontRear: 2, leftRight: 2);
      final global = balance(frontRear: 5, leftRight: 5);
      final config = configuration(
        f.transfer(
          a: ship(configuration: local),
          b: f.ship('b'),
          waiting: [f.ship('next')],
        ),
        levelBalance: global,
      );
      expect(
        config.initialTransfer.fleet
            .shipById(f.id('a'))!
            .balance!
            .configuration,
        same(local),
      );
      expect(
        config.initialTransfer.fleet
            .shipById(f.id('b'))!
            .balance!
            .configuration,
        same(global),
      );
      expect(
        config.initialTransfer.fleet.queue.ships.single.balance!.configuration,
        same(global),
      );
    },
  );

  test(
    'Future Move and Linked Cargo combinations reject at session boundary',
    () {
      final state = f.transfer(a: ship(), items: [f.cargo('x')]);
      for (final build in [
        () => configuration(state, future: future()),
        () => configuration(state, linked: linked()),
        () => configuration(
          f.transfer(a: f.ship('a'), items: [f.cargo('x')]),
          levelBalance: balance(),
          future: future(),
        ),
      ]) {
        expect(
          build,
          throwsA(
            isA<GameConfigurationException>().having(
              (e) => e.issue,
              'issue',
              GameConfigurationIssue.unsupportedCargoBalanceCombination,
            ),
          ),
        );
      }
    },
  );

  test('Low-level Future Move and group entry points also fail safely', () {
    final state = f.transfer(a: ship(), items: [f.cargo('x')]);
    final delayed = CargoTransfers(
      groups: f.independent,
      futureConfiguration: future(),
    );
    final result = delayed.execute(
      state,
      CargoTransferCommand(
        cargoId: f.id('x'),
        source: state.locate(f.id('x'))!.address,
        destination: const CargoDestination.ship(),
      ),
    );
    expect(result.issue, CargoTransferIssue.cargoBalanceUnsupported);
    expect(result.state, same(state));
    final grouped = CargoTransfers(groups: f.independent, linked: linked());
    expect(
      grouped.groupOptions(state, f.id('group')).issue,
      LinkedCargoIssue.cargoBalanceUnsupported,
    );
    final groupResult = grouped.executeGroup(
      state,
      LinkedCargoTransferCommand(
        groupId: f.id('group'),
        sources: const {},
        assignments: const {},
      ),
    );
    expect(groupResult.isExecuted, isFalse);
    expect(groupResult.state, same(state));
  });

  test('Consequence combination is rejected for ship and level enablement', () {
    expect(() => consequence.setup(shipA: ship()), throwsArgumentError);
    final normal = consequence.setup().configuration.initialTransfer;
    expect(
      () => configuration(normal, levelBalance: balance()),
      throwsArgumentError,
    );
  });

  test(
    'Normal undo restores exact assignments, weights and next loading position',
    () {
      final initial = undo.active(
        f.transfer(a: ship(), items: [f.cargo('x'), f.cargo('y')]),
      );
      final moved = undo.send(initial, 'x');
      expect(moved.isApplied, isTrue);
      expect(
        moved.state.transfer.fleet.activeShips.single.balance!.nextSequence,
        1,
      );
      final restored = undo.undo(moved.state);
      expect(restored.isApplied, isTrue);
      expect(restored.state.transfer.fleet, same(initial.transfer.fleet));
      final retried = undo.send(restored.state, 'y');
      expect(retried.isApplied, isTrue);
      expect(
        retried.state.transfer.fleet.activeShips.single.balance!.assignments,
        {f.id('y'): order.first},
      );
      expect(retried.state.transfer.fleet.activeShips.single.totalWeight, 1);
    },
  );

  test('Checkpoint restores nonempty balance snapshot and deterministic continuation', () {
    final initial = undo.active(
      f.transfer(a: ship(), items: [f.cargo('x'), f.cargo('y'), f.cargo('z')]),
      checkpoints: undo.policy(),
    );
    final first = undo.send(initial, 'x').state;
    final captured = undo.capture(first).state;
    final moved = undo.send(captured, 'y').state;
    final restored = undo.restore(moved, captured.checkpoint!);
    expect(restored.isApplied, isTrue);
    expect(restored.state.transfer.fleet, same(captured.transfer.fleet));
    final s = restored.state.transfer.fleet.activeShips.single;
    expect(s.balance!.assignments, {f.id('x'): order.first});
    expect([s.totalWeight, s.balance!.nextSequence], [1, 1]);
    final next = undo.send(restored.state, 'z');
    expect(next.isApplied, isTrue);
    expect(
      next.state.transfer.fleet.activeShips.single.balance!.assignments[f.id(
        'z',
      )],
      order[1],
    );
  });

  test(
    'Disabled balance preserves ordinary loading, departure and retrieval',
    () {
      final state = f.transfer(a: f.ship('a', units: 1), items: [f.cargo('x')]);
      final result = send(state, 'x');
      expect(result.isExecuted, isTrue);
      expect(result.state.fleet.departedShips.single.balance, isNull);
      final retrievable = f.transfer(a: f.ship('a', loaded: [f.cargo('x')]));
      final retrieved = transfers.execute(
        retrievable,
        CargoTransferCommand(
          cargoId: f.id('x'),
          source: retrievable.locate(f.id('x'))!.address,
          destination: CargoDestination.storage(f.id('storage')),
        ),
      );
      expect(retrieved.isExecuted, isTrue);
      expect(configuration(state).initialTransfer, same(state));
      expect(
        () => configuration(
          f.transfer(a: f.ship('a'), items: [f.cargo('x')]),
          future: future(),
        ),
        returnsNormally,
      );
    },
  );
}
