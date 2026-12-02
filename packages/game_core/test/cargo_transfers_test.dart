import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

EntityId id(String s) => EntityId(s);
CargoContainer item(
  String s, {
  int units = 1,
  num weight = 1,
  String? size,
  String? origin,
}) => CargoContainer(
  id: id(s),
  size: CargoSize(
    id: id(size ?? 'size-$units-$weight'),
    capacityUnits: units,
    weight: weight,
  ),
  properties: CargoProperties(wordId: id('word')),
  sourceWagonId: origin == null ? null : id(origin),
);
Ship ship(
  String name, {
  int units = 5,
  int? target,
  num weight = 20,
  Iterable<CargoContainer> cargo = const [],
  Iterable<EntityId> conditions = const [],
}) => Ship(
  id: id(name),
  capacity: ShipCapacity(
    totalUnits: units,
    targetUnits: target,
    maxWeight: weight,
  ),
  loadedCargo: cargo,
  departureConditionIds: conditions,
);
TrainYard yard(
  Iterable<CargoContainer> cargo, {
  Iterable<WagonCargoAccess> access = const [],
  Iterable<Wagon> next = const [],
  bool sequential = false,
  Train? other,
}) => TrainYard(
  trains: [
    Train.initial(
      id: id('train'),
      wagons: [
        Wagon(id: id('wagon'), cargo: cargo, access: access),
        ...next,
      ],
      flowPolicy: sequential
          ? WagonFlowPolicy.sequential(activeWagonLimit: 1)
          : const WagonFlowPolicy.allAtStart(),
    ),
    if (other != null) other,
  ],
);
CargoTransferState state({
  Iterable<CargoContainer> wagon = const [],
  TrainYard? trains,
  Ship? a,
  Ship? b,
  Ship? c,
  Iterable<Ship> waiting = const [],
  Iterable<Ship> departed = const [],
  Iterable<CargoContainer> stored = const [],
  int capacity = 5,
  int rights = 2,
}) => CargoTransferState(
  yard: trains ?? yard(wagon),
  fleet: ShipFleet(
    loadingPoints: [
      LoadingPoint(id: id('dock-c'), ship: c),
      LoadingPoint(id: id('dock-a'), ship: a),
      LoadingPoint(id: id('dock-b'), ship: b),
    ],
    queue: ShipQueue(ships: waiting),
    departedShips: departed,
  ),
  storage: TemporaryStorage(
    id: id('storage'),
    capacity: capacity,
    cargo: stored,
  ),
  remainingRetrievals: rights,
);
CargoMatchingDecision accept(Ship s, CargoContainer c) =>
    CargoMatchingDecision.accepted;
CargoMatchingDecision reject(Ship s, CargoContainer c) =>
    CargoMatchingDecision.rejected;
CargoGroupStatus independent(CargoContainer c) => CargoGroupStatus.independent;
const moves = CargoTransfers(matching: accept, groups: independent);
const noMatch = CargoTransfers(matching: reject, groups: independent);
CargoTransferCommand command(
  CargoTransferState s,
  String cargo,
  CargoDestination destination, {
  bool confirm = false,
  CargoAddress? source,
}) => CargoTransferCommand(
  cargoId: id(cargo),
  source: source ?? s.locate(id(cargo))!.address,
  destination: destination,
  confirmStorage: confirm,
);
void unchanged(
  CargoTransferState original,
  CargoTransferResult result,
  CargoTransferIssue issue,
) {
  expect(result.issue, issue);
  expect(result.isExecuted, isFalse);
  expect(result.state, same(original));
  expect(result.state.yard, same(original.yard));
  expect(result.state.fleet, same(original.fleet));
  expect(result.state.storage, same(original.storage));
  expect(result.trainFlow, isNull);
  expect(result.shipFlow, isNull);
  expect(result.newlyAccessible, isEmpty);
  expect(result.retrievalsSpent, 0);
  expect(result.preventsUndo, isFalse);
}

void conserved(CargoTransferState original, CargoTransferResult result) {
  expect(result.isExecuted, isTrue, reason: '${result.issue}');
  expect(result.state.cargoIds, original.cargoIds);
  expect(result.state.allCargo.length, original.allCargo.length);
  expect(result.after!.cargo, same(result.before!.cargo));
  expect(
    result.state.locate(result.cargoId!)!.cargo,
    same(result.before!.cargo),
  );
}

void main() {
  test('Global live IDs include waiting wagons, storage and all ship lifecycle partitions', () {
    final x = item('x');
    expect(
      () => TrainYard(
        trains: [
          Train(
            id: id('t'),
            wagons: [
              Wagon(id: id('w1'), cargo: [x]),
              Wagon(id: id('w2'), cargo: [x]),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => state(
        wagon: [x],
        a: ship('a', cargo: [x]),
      ),
      throwsArgumentError,
    );
    expect(
      () => state(
        stored: [x],
        a: ship('a', cargo: [x]),
      ),
      throwsArgumentError,
    );
    expect(
      () => state(
        wagon: [x],
        departed: [
          ship('gone', cargo: [x]),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => state(
        stored: [x],
        waiting: [
          ship('queued', cargo: [x]),
        ],
      ),
      throwsArgumentError,
    );
    final future = yard(
      [],
      next: [
        Wagon(id: id('future'), cargo: [x]),
      ],
      sequential: true,
    );
    expect(() => state(trains: future, stored: [x]), throwsArgumentError);
    expect(
      () => state(
        wagon: [item('one', size: 'shared')],
        stored: [item('two', size: 'shared', units: 2)],
      ),
      throwsArgumentError,
    );
    expect(() => state(rights: -1), throwsArgumentError);
  });

  test('Removal receipts resolve to real cargo, never replace ownership or permit loss', () {
    final x = item('x', origin: 'wagon');
    final original = state(wagon: [x], a: ship('a'));
    final removed = const CargoRemoval().tryRemove(
      original.yard,
      trainId: id('train'),
      wagonId: id('wagon'),
      cargoId: x.id,
    );
    expect(
      () => CargoTransferState(
        yard: removed.yard,
        fleet: original.fleet,
        storage: original.storage,
        remainingRetrievals: 0,
      ),
      throwsA(
        isA<CargoIntegrityException>().having(
          (e) => e.issue,
          'issue',
          CargoIntegrityIssue.orphanRemovalReceipt,
        ),
      ),
    );
    final valid = state(trains: removed.yard, stored: [x]);
    expect(valid.locate(x.id)!.kind, CargoLocationKind.storage);
    expect(valid.cargoIds, {x.id});
    expect(
      () => state(
        trains: removed.yard,
        stored: [item('x', origin: 'wrong')],
      ),
      throwsA(isA<CargoIntegrityException>()),
    );
  });

  test('Location and accessibility derive from actual membership, including shipped and queued loads', () {
    final trains = yard(
      [item('active'), item('blocked')],
      access: [
        WagonCargoAccess(cargoId: id('blocked'), blockedBy: [id('active')]),
      ],
      next: [
        Wagon(id: id('future'), cargo: [item('future')]),
      ],
      sequential: true,
    );
    final s = state(
      trains: trains,
      a: ship('a', cargo: [item('on-ship')]),
      stored: [item('bottom'), item('top')],
      waiting: [
        ship('queued', cargo: [item('queued-load')]),
      ],
      departed: [
        ship('gone', cargo: [item('shipped')]),
      ],
    );
    final kinds = {
      'active': CargoLocationKind.activeWagon,
      'future': CargoLocationKind.notArrivedWagon,
      'top': CargoLocationKind.storage,
      'on-ship': CargoLocationKind.activeShip,
      'queued-load': CargoLocationKind.queuedShip,
      'shipped': CargoLocationKind.departedShip,
    };
    for (final entry in kinds.entries)
      expect(s.locate(id(entry.key))!.kind, entry.value);
    expect(s.locate(id('blocked'))!.blockingCargoIds, [id('active')]);
    expect(s.locate(id('blocked'))!.isAccessible, isFalse);
    expect(s.locate(id('bottom'))!.isAccessible, isFalse);
    expect(s.locate(id('top'))!.isAccessible, isTrue);
    expect(s.locate(id('shipped'))!.isShipped, isTrue);
    expect(s.locate(id('future'))!.isActive, isFalse);
    expect(s.locate(id('missing')), isNull);
  });

  test('Storage uses size units, exact capacity and immutable LIFO with no weight limit', () {
    const storageFlow = StorageFlow();
    final a = item('a', units: 2);
    final b = item('b');
    final original = TemporaryStorage(id: id('s'), capacity: 5, cargo: [a, b]);
    expect(original.usedCapacity, 3);
    expect(original.remainingCapacity, 2);
    expect(original.canAccept(item('large', units: 3)), isFalse);
    expect(
      storageFlow.push(original, item('large', units: 3)).storage,
      same(original),
    );
    final c = item('c', units: 2, weight: 1000000);
    expect(original.canAccept(c), isTrue);
    final full = storageFlow.push(original, c).storage;
    expect(full.remainingCapacity, 0);
    expect(full.top, same(c));
    expect(storageFlow.pop(full, b.id).issue, StorageIssue.notTop);
    expect(
      storageFlow.pop(full, id('missing')).issue,
      StorageIssue.cargoNotFound,
    );
    var current = full;
    for (final expected in [c, b, a]) {
      final popped = storageFlow.pop(current, expected.id);
      expect(popped.cargo, same(expected));
      current = popped.storage;
    }
    expect(current.isEmpty, isTrue);
    expect(current.top, isNull);
    expect(storageFlow.pop(current, a.id).issue, StorageIssue.empty);
    expect(storageFlow.push(original, a).issue, StorageIssue.duplicateCargoId);
    expect(
      storageFlow
          .push(original, item('conflict', size: a.size.id.value, units: 1))
          .issue,
      StorageIssue.invalidData,
    );
    expect(original.cargo, [a, b]);
  });

  test('Options distinguish automatic, choice, explicit storage, no option and incomplete', () {
    final x = item('x');
    final single = state(wagon: [x], a: ship('a'));
    expect(
      moves.options(single, x.id).decision,
      CargoMoveDecision.automaticShip,
    );
    final multiple = state(wagon: [x], a: ship('z'), b: ship('a'));
    final choices = moves.options(multiple, x.id);
    expect(choices.decision, CargoMoveDecision.shipChoice);
    expect(choices.targets!.validTargets.map((c) => c.ship.id.value), [
      'z',
      'a',
    ]);
    expect(
      noMatch.options(single, x.id).decision,
      CargoMoveDecision.storageConfirmation,
    );
    expect(
      noMatch
          .options(state(wagon: [x], stored: [item('full', units: 5)]), x.id)
          .decision,
      CargoMoveDecision.noOption,
    );
    expect(
      const CargoTransfers(groups: independent).options(single, x.id).decision,
      CargoMoveDecision.incomplete,
    );
    expect(
      const CargoTransfers(matching: accept).options(single, x.id).issue,
      CargoTransferIssue.groupNotEvaluated,
    );
    expect(single.locate(x.id)!.kind, CargoLocationKind.activeWagon);
    expect(single.storage.isEmpty, isTrue);
  });

  test('Wagon-to-ship moves the same cargo and reveals only newly accessible sources', () {
    final x = item('x', units: 2, origin: 'wagon');
    final blocked = item('blocked');
    final s = state(
      trains: yard(
        [x, blocked],
        access: [
          WagonCargoAccess(cargoId: blocked.id, blockedBy: [x.id]),
        ],
      ),
      a: ship('a'),
    );
    final result = moves.execute(
      s,
      command(s, 'x', const CargoDestination.ship()),
    );
    conserved(s, result);
    expect(result.before!.kind, CargoLocationKind.activeWagon);
    expect(result.after!.kind, CargoLocationKind.activeShip);
    expect(result.after!.cargo.sourceWagonId, id('wagon'));
    expect(result.newlyAccessible.map((c) => c.cargoId), [blocked.id]);
    expect(result.state.yard.sourceOf(x.id)!.isRemoved, isTrue);
    expect(result.state.fleet.activeShips.single.usedCapacity, 2);
    expect(result.state.fleet.activeShips.single.totalWeight, 1);
    expect(s.yard.sourceOf(x.id)!.cargo, same(x));
    expect(s.fleet.activeShips.single.loadedCargo, isEmpty);
    expect(result.preventsUndo, isFalse);
  });

  test('One atomic move retires a wagon, activates its successor, departs ship and consumes FIFO', () {
    final x = item('x', origin: 'wagon');
    final future = item('future');
    final other = Train(
      id: id('other'),
      wagons: [
        Wagon(id: id('other-wagon'), cargo: [item('other-cargo')]),
      ],
    );
    final s = state(
      trains: yard(
        [x],
        next: [
          Wagon(id: id('next'), cargo: [future]),
        ],
        sequential: true,
        other: other,
      ),
      a: ship('a', units: 1),
      waiting: [ship('replacement'), ship('later')],
      stored: [item('stored')],
    );
    final result = moves.execute(
      s,
      command(s, 'x', const CargoDestination.ship()),
    );
    conserved(s, result);
    expect(result.emptiedWagonId, id('wagon'));
    expect(result.trainFlow!.departedWagonIds, [id('wagon')]);
    expect(result.trainFlow!.activatedWagonIds, [id('next')]);
    expect(result.state.yard.trainById(other.id), same(other));
    expect(result.newlyAccessible.map((c) => c.cargoId), [future.id]);
    expect(result.after!.kind, CargoLocationKind.departedShip);
    expect(result.shipFlow!.departures.single.ship.loadedCargo, [same(x)]);
    expect(result.shipFlow!.arrivals.single.ship.id, id('replacement'));
    expect(result.state.fleet.queue.ships.single.id, id('later'));
    expect(result.state.storage, same(s.storage));
    expect(result.preventsUndo, isTrue);
    expect(s.fleet.departedShips, isEmpty);
    expect(s.yard.sourceOf(x.id)!.wagon.status, WagonStatus.active);
    unchanged(
      result.state,
      moves.execute(
        result.state,
        command(result.state, 'x', CargoDestination.storage(id('storage'))),
      ),
      CargoTransferIssue.cargoShipped,
    );
  });

  test(
    'Multiple targets require current explicit choice and never pick first',
    () {
      final s = state(wagon: [item('x')], a: ship('a'), b: ship('b'));
      unchanged(
        s,
        moves.execute(s, command(s, 'x', const CargoDestination.ship())),
        CargoTransferIssue.targetSelectionRequired,
      );
      final selected = moves.execute(
        s,
        command(s, 'x', CargoDestination.ship(id('b'))),
      );
      conserved(s, selected);
      expect(selected.after!.address.ownerId, id('b'));
      expect(selected.state.fleet.shipById(id('a'))!.loadedCargo, isEmpty);
    },
  );

  test('Rejected explicit targets retain capacity, weight and matching reasons atomically', () {
    final cases = [
      (
        ship('a', units: 1),
        item('x', units: 2),
        moves,
        CargoAcceptanceIssue.insufficientCapacity,
      ),
      (
        ship('a', weight: 1),
        item('x', weight: 2),
        moves,
        CargoAcceptanceIssue.weightLimit,
      ),
      (ship('a'), item('x'), noMatch, CargoAcceptanceIssue.matchingRejected),
    ];
    for (final (target, x, service, issue) in cases) {
      final s = state(
        wagon: [x],
        a: target,
        waiting: [ship('queued')],
        stored: [item('stored')],
      );
      final result = service.execute(
        s,
        command(s, 'x', CargoDestination.ship(target.id)),
      );
      unchanged(s, result, CargoTransferIssue.targetInvalid);
      expect(result.acceptance!.issues, contains(issue));
    }
  });

  test('Blocked and future-wagon sources fail before target evaluation and report blockers', () {
    final trains = yard(
      [item('blocker'), item('blocked')],
      access: [
        WagonCargoAccess(cargoId: id('blocked'), blockedBy: [id('blocker')]),
      ],
      next: [
        Wagon(id: id('next'), cargo: [item('future')]),
      ],
      sequential: true,
    );
    final s = state(trains: trains, a: ship('a'));
    var calls = 0;
    final service = CargoTransfers(
      groups: independent,
      matching: (ship, cargo) {
        calls++;
        return CargoMatchingDecision.accepted;
      },
    );
    final blocked = service.execute(
      s,
      command(s, 'blocked', const CargoDestination.ship()),
    );
    unchanged(s, blocked, CargoTransferIssue.sourceBlocked);
    expect(blocked.options!.location!.blockingCargoIds, [id('blocker')]);
    unchanged(
      s,
      service.execute(s, command(s, 'future', const CargoDestination.ship())),
      CargoTransferIssue.sourceInactive,
    );
    expect(calls, 0);
  });

  test('Missing or deferred matching grants neither ship movement nor storage fallback', () {
    final s = state(
      wagon: [item('x')],
      a: ship('a'),
      waiting: [ship('queued')],
    );
    for (final service in [
      const CargoTransfers(groups: independent),
      CargoTransfers(
        groups: independent,
        matching: (s, c) => CargoMatchingDecision.deferred,
      ),
    ]) {
      for (final target in [
        const CargoDestination.ship(),
        CargoDestination.storage(id('storage')),
      ]) {
        unchanged(
          s,
          service.execute(s, command(s, 'x', target, confirm: true)),
          CargoTransferIssue.acceptanceIncomplete,
        );
      }
    }
  });

  test('Stale source addresses and targets are revalidated, including a now-full active ship', () {
    final s = state(
      wagon: [item('x'), item('y')],
      a: ship('a', units: 1, conditions: [id('balance')]),
    );
    final old = command(s, 'y', CargoDestination.ship(id('a')));
    expect(moves.options(s, id('y')).decision, CargoMoveDecision.automaticShip);
    final loaded = moves.execute(
      s,
      command(s, 'x', const CargoDestination.ship()),
    );
    conserved(s, loaded);
    unchanged(
      loaded.state,
      moves.execute(loaded.state, old),
      CargoTransferIssue.targetInvalid,
    );
    final stored = noMatch.execute(
      s,
      command(s, 'y', CargoDestination.storage(id('storage')), confirm: true),
    );
    conserved(s, stored);
    unchanged(
      stored.state,
      moves.execute(stored.state, old),
      CargoTransferIssue.sourceChanged,
    );
  });

  test('Wagon-to-storage requires explicit choice, no valid ship and sufficient size capacity', () {
    final s = state(
      wagon: [item('x', units: 2)],
      a: ship('a'),
      stored: [item('bottom', units: 3)],
    );
    final target = CargoDestination.storage(id('storage'));
    unchanged(
      s,
      noMatch.execute(s, command(s, 'x', target)),
      CargoTransferIssue.storageConfirmationRequired,
    );
    unchanged(
      s,
      moves.execute(s, command(s, 'x', target, confirm: true)),
      CargoTransferIssue.shipTargetAvailable,
    );
    final moved = noMatch.execute(s, command(s, 'x', target, confirm: true));
    conserved(s, moved);
    expect(moved.state.storage.cargo.map((c) => c.id.value), ['bottom', 'x']);
    expect(moved.state.storage.remainingCapacity, 0);
    expect(moved.emptiedWagonId, id('wagon'));
    expect(moved.state.yard.trainById(id('train'))!.activeWagons, isEmpty);
    final tooBig = state(
      wagon: [item('x', units: 3)],
      stored: [item('bottom', units: 3)],
    );
    unchanged(
      tooBig,
      noMatch.execute(tooBig, command(tooBig, 'x', target, confirm: true)),
      CargoTransferIssue.storageFull,
    );
  });

  test('Wagon-to-storage also opens blocked cargo without changing ships or rights', () {
    final s = state(
      trains: yard(
        [item('x'), item('blocked')],
        access: [
          WagonCargoAccess(cargoId: id('blocked'), blockedBy: [id('x')]),
        ],
      ),
      a: ship('a'),
      waiting: [ship('queued')],
    );
    final result = noMatch.execute(
      s,
      command(s, 'x', CargoDestination.storage(id('storage')), confirm: true),
    );
    conserved(s, result);
    expect(result.newlyAccessible.single.cargoId, id('blocked'));
    expect(result.state.fleet, same(s.fleet));
    expect(result.state.remainingRetrievals, s.remainingRetrievals);
  });

  test('Storage-to-ship permits only the top and departure never auto-loads the next stored cargo', () {
    final s = state(
      stored: [item('bottom'), item('top')],
      a: ship('a', units: 1),
      waiting: [ship('incoming')],
    );
    unchanged(
      s,
      moves.execute(s, command(s, 'bottom', const CargoDestination.ship())),
      CargoTransferIssue.storageNotTop,
    );
    final moved = moves.execute(
      s,
      command(s, 'top', const CargoDestination.ship()),
    );
    conserved(s, moved);
    expect(moved.after!.isShipped, isTrue);
    expect(moved.preventsUndo, isTrue);
    expect(moved.state.storage.cargo.single.id, id('bottom'));
    expect(moved.state.fleet.activeShips.single.id, id('incoming'));
    expect(moved.state.fleet.activeShips.single.loadedCargo, isEmpty);
    expect(moved.trainFlow, isNull);
    expect(moved.state.yard, same(s.yard));
    expect(moved.state.remainingRetrievals, s.remainingRetrievals);
  });

  test(
    'Stored top stays in place on no target or unchosen multiple targets',
    () {
      final s = state(
        stored: [item('bottom'), item('top')],
        a: ship('a'),
        b: ship('b'),
      );
      unchanged(
        s,
        noMatch.execute(s, command(s, 'top', const CargoDestination.ship())),
        CargoTransferIssue.noShipTarget,
      );
      unchanged(
        s,
        moves.execute(s, command(s, 'top', const CargoDestination.ship())),
        CargoTransferIssue.targetSelectionRequired,
      );
      final moved = moves.execute(
        s,
        command(s, 'top', CargoDestination.ship(id('b'))),
      );
      conserved(s, moved);
      expect(moved.after!.address.ownerId, id('b'));
    },
  );

  test('Ship retrieval removes any chosen independent cargo, consumes one right and bypasses GS03', () {
    final x = item('x', units: 2, weight: 3);
    final s = state(
      a: ship('a', cargo: [x, item('last')]),
      b: ship('other-eligible'),
      stored: [item('bottom')],
      rights: 3,
    );
    final result = moves.execute(
      s,
      command(s, 'x', CargoDestination.storage(id('storage'))),
    );
    conserved(s, result);
    expect(result.state.storage.cargo.map((c) => c.id.value), ['bottom', 'x']);
    expect(
      result.state.fleet.shipById(id('a'))!.loadedCargo.single.id,
      id('last'),
    );
    expect(result.state.fleet.shipById(id('a'))!.usedCapacity, 1);
    expect(result.state.fleet.shipById(id('a'))!.totalWeight, 1);
    expect(result.state.remainingRetrievals, 2);
    expect(result.retrievalsSpent, 1);
    expect(result.preventsUndo, isFalse);
    expect(result.state.yard, same(s.yard));
    expect(s.remainingRetrievals, 3);
  });

  test('Retrieval failures preserve rights, storage, manifest and queue', () {
    final noRights = state(a: ship('a', cargo: [item('x')]), rights: 0);
    unchanged(
      noRights,
      moves.execute(
        noRights,
        command(noRights, 'x', CargoDestination.storage(id('storage'))),
      ),
      CargoTransferIssue.noRetrievalRights,
    );
    final full = state(
      a: ship('a', cargo: [item('x')]),
      stored: [item('full', units: 5)],
      waiting: [ship('queued')],
    );
    unchanged(
      full,
      moves.execute(
        full,
        command(full, 'x', CargoDestination.storage(id('storage'))),
      ),
      CargoTransferIssue.storageFull,
    );
    final departed = state(
      departed: [
        ship('gone', cargo: [item('x')]),
      ],
    );
    unchanged(
      departed,
      moves.execute(
        departed,
        command(departed, 'x', CargoDestination.storage(id('storage'))),
      ),
      CargoTransferIssue.cargoShipped,
    );
    final active = state(a: ship('a', cargo: [item('x')]));
    unchanged(
      active,
      moves.execute(
        active,
        command(
          active,
          'x',
          CargoDestination.storage(id('storage')),
          source: CargoAddress(CargoLocationKind.activeShip, id('wrong')),
        ),
      ),
      CargoTransferIssue.sourceChanged,
    );
  });

  test('Unknown group status defers and known linked cargo rejects every single-cargo route', () {
    final wagonState = state(wagon: [item('x')], a: ship('a'));
    final storedState = state(stored: [item('x')], a: ship('a'));
    final shipState = state(a: ship('a', cargo: [item('x')]));
    final routes = [
      (wagonState, const CargoDestination.ship()),
      (wagonState, CargoDestination.storage(id('storage'))),
      (storedState, const CargoDestination.ship()),
      (shipState, CargoDestination.storage(id('storage'))),
    ];
    for (final (s, destination) in routes) {
      for (final check in <CargoGroupCheck?>[
        null,
        (c) => CargoGroupStatus.unknown,
      ]) {
        final unknown = CargoTransfers(matching: accept, groups: check);
        unchanged(
          s,
          unknown.execute(s, command(s, 'x', destination, confirm: true)),
          CargoTransferIssue.groupNotEvaluated,
        );
      }
      final linked = CargoTransfers(
        matching: accept,
        groups: (c) => CargoGroupStatus.linked,
      );
      unchanged(
        s,
        linked.execute(s, command(s, 'x', destination, confirm: true)),
        s == shipState
            ? CargoTransferIssue.linkedCargoNotRetrievable
            : CargoTransferIssue.linkedCargoUnsupported,
      );
    }
  });

  test('Unresolved target overshoot prevents both ship acceptance and depot fallback', () {
    final s = state(
      wagon: [item('x', units: 2)],
      a: ship('a', units: 6, target: 3, cargo: [item('loaded', units: 2)]),
    );
    final options = moves.options(s, id('x'));
    expect(options.decision, CargoMoveDecision.incomplete);
    expect(options.targets!.capacityCandidates.length, 1);
    expect(
      options.targets!.candidates.single.acceptance.decision,
      CargoAcceptanceDecision.requiresPolicy,
    );
    for (final destination in [
      const CargoDestination.ship(),
      CargoDestination.storage(id('storage')),
    ])
      unchanged(
        s,
        moves.execute(s, command(s, 'x', destination, confirm: true)),
        CargoTransferIssue.acceptanceIncomplete,
      );
  });

  test('Incomplete or rejected departure conditions retain accepted cargo without fake departure', () {
    for (final conditions in <ShipDepartureCheck?>[
      null,
      (s) => ShipConditionDecision.deferred,
      (s) => ShipConditionDecision.rejected,
    ]) {
      final s = state(
        wagon: [item('x')],
        a: ship('a', units: 1, conditions: [id('balance')]),
        waiting: [ship('incoming')],
      );
      final service = CargoTransfers(
        matching: accept,
        groups: independent,
        departureConditions: conditions,
      );
      final result = service.execute(
        s,
        command(s, 'x', const CargoDestination.ship()),
      );
      conserved(s, result);
      expect(result.after!.kind, CargoLocationKind.activeShip);
      expect(result.shipFlow!.departures, isEmpty);
      expect(result.shipFlow!.readiness.single.isReady, isFalse);
      expect(result.state.fleet.queue, same(s.fleet.queue));
      expect(result.preventsUndo, isFalse);
    }
  });

  test('Integrated batch departures retain GC-04 fixed point order and bounded replacement', () {
    final incoming = ship('incoming', units: 1, cargo: [item('incoming-load')]);
    final s = state(
      wagon: [item('x')],
      a: ship('a', units: 1),
      b: ship('b', units: 1, cargo: [item('b-load')]),
      c: ship('c', units: 1, cargo: [item('c-load')]),
      waiting: [incoming],
    );
    final result = moves.execute(
      s,
      command(s, 'x', const CargoDestination.ship()),
    );
    conserved(s, result);
    expect(result.shipFlow!.departures.map((d) => d.pointId.value), [
      'dock-a',
      'dock-b',
      'dock-c',
    ]);
    expect(result.state.fleet.activeShips.single, same(incoming));
    expect(result.state.fleet.queue.isEmpty, isTrue);
    expect(result.state.fleet.departedShips.length, 3);
    expect(result.state.locate(id('incoming-load'))!.isShipped, isFalse);
  });

  test('A late admission failure publishes no staged source removal or flow events', () {
    final s = state(
      wagon: [item('x')],
      a: ship('a', units: 1),
      waiting: [ship('incoming')],
      stored: [item('stored')],
    );
    var calls = 0;
    // Fault injection: production callbacks must be pure/deterministic. This
    // deliberately fails the second check after source proposal construction.
    final failing = CargoTransfers(
      groups: independent,
      matching: (ship, cargo) => ++calls == 1
          ? CargoMatchingDecision.accepted
          : CargoMatchingDecision.rejected,
    );
    final result = failing.execute(
      s,
      command(s, 'x', const CargoDestination.ship()),
    );
    unchanged(s, result, CargoTransferIssue.targetInvalid);
    expect(calls, 2);
    expect(s.yard.sourceOf(id('x'))!.isRemoved, isFalse);
    expect(s.fleet.queue.ships.single.id, id('incoming'));
    expect(s.fleet.departedShips, isEmpty);
  });

  test(
    'Unsupported, inactive, unknown and same-owner routes cannot mutate cargo',
    () {
      final s = state(
        wagon: [item('wagon-load')],
        stored: [item('stored')],
        a: ship('a', cargo: [item('ship-load')]),
        b: ship('b'),
        waiting: [
          ship('queued', cargo: [item('queued-load')]),
        ],
      );
      for (final (cargo, destination) in [
        ('wagon-load', CargoDestination.wagon(id('wagon'))),
        ('ship-load', CargoDestination.ship(id('b'))),
        ('ship-load', CargoDestination.ship(id('a'))),
        ('stored', CargoDestination.wagon(id('wagon'))),
        ('stored', CargoDestination.storage(id('storage'))),
      ])
        unchanged(
          s,
          moves.execute(s, command(s, cargo, destination)),
          CargoTransferIssue.unsupportedRoute,
        );
      unchanged(
        s,
        moves.execute(
          s,
          command(s, 'wagon-load', CargoDestination.ship(id('queued'))),
        ),
        CargoTransferIssue.targetInactive,
      );
      unchanged(
        s,
        moves.execute(
          s,
          command(s, 'wagon-load', CargoDestination.ship(id('missing'))),
        ),
        CargoTransferIssue.targetNotFound,
      );
      unchanged(
        s,
        moves.execute(
          s,
          command(
            s,
            'wagon-load',
            CargoDestination.storage(id('missing')),
            confirm: true,
          ),
        ),
        CargoTransferIssue.targetNotFound,
      );
      unchanged(
        s,
        moves.execute(
          s,
          command(s, 'queued-load', CargoDestination.storage(id('storage'))),
        ),
        CargoTransferIssue.sourceInactive,
      );
      unchanged(
        s,
        moves.execute(
          s,
          CargoTransferCommand(
            cargoId: id('missing'),
            source: CargoAddress(CargoLocationKind.activeWagon, id('wagon')),
            destination: const CargoDestination.ship(),
          ),
        ),
        CargoTransferIssue.cargoNotFound,
      );
    },
  );

  test('Inputs, ownership IDs, blocker views and success/query result lists are immutable', () {
    final input = [item('x'), item('blocked')];
    final s = state(
      trains: yard(
        input,
        access: [
          WagonCargoAccess(cargoId: id('blocked'), blockedBy: [id('x')]),
        ],
      ),
      a: ship('a'),
    );
    input.clear();
    final result = moves.execute(
      s,
      command(s, 'x', const CargoDestination.ship()),
    );
    conserved(s, result);
    expect(s.cargoIds.length, 2);
    expect(() => s.cargoIds.clear(), throwsUnsupportedError);
    for (final list in <List<dynamic>>[
      s.locate(id('blocked'))!.blockingCargoIds,
      result.newlyAccessible,
      result.trainFlow!.activatedWagonIds,
      result.shipFlow!.departures,
      moves.options(s, id('x')).targets!.validTargets,
      result.state.storage.cargo,
    ])
      expect(() => list.clear(), throwsUnsupportedError);
    expect(
      CargoAddress(CargoLocationKind.storage, id('storage')),
      CargoAddress(CargoLocationKind.storage, id('storage')),
    );
    expect(result.state.locate(id('blocked'))!.isAccessible, isTrue);
  });

  test('Four-route sequence conserves identity across receipts, LIFO, retrieval and shipment', () {
    final original = state(
      wagon: [item('x', origin: 'wagon')],
      a: ship('a', units: 1, conditions: [id('defer-departure')]),
      rights: 1,
    );
    final toStorage = noMatch.execute(
      original,
      command(
        original,
        'x',
        CargoDestination.storage(id('storage')),
        confirm: true,
      ),
    );
    conserved(original, toStorage);
    final toShip = moves.execute(
      toStorage.state,
      command(toStorage.state, 'x', const CargoDestination.ship()),
    );
    conserved(toStorage.state, toShip);
    final retrieve = moves.execute(
      toShip.state,
      command(toShip.state, 'x', CargoDestination.storage(id('storage'))),
    );
    conserved(toShip.state, retrieve);
    expect(retrieve.state.remainingRetrievals, 0);
    final depart =
        CargoTransfers(
          matching: accept,
          groups: independent,
          departureConditions: (s) => ShipConditionDecision.satisfied,
        ).execute(
          retrieve.state,
          command(retrieve.state, 'x', const CargoDestination.ship()),
        );
    conserved(retrieve.state, depart);
    expect(depart.after!.isShipped, isTrue);
    expect(depart.state.fleet.activeShips, isEmpty);
    expect(
      depart.state.fleet.departedShips.single.loadedCargo.single.sourceWagonId,
      id('wagon'),
    );
    expect(original.locate(id('x'))!.kind, CargoLocationKind.activeWagon);
  });
}
