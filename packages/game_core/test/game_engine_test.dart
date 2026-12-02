import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

EntityId id(String value) => EntityId(value);
CargoContainer cargo(
  String name, {
  String? color = 'red',
  int units = 1,
  num weight = 1,
}) => CargoContainer(
  id: id(name),
  size: CargoSize(
    id: id('size-$units-$weight'),
    capacityUnits: units,
    weight: weight,
  ),
  properties: CargoProperties(colorId: color == null ? null : id(color)),
);
Ship ship(
  String name, {
  String rule = 'red-rule',
  int units = 6,
  num weight = 20,
  int? target,
  Iterable<CargoContainer> loaded = const [],
  Iterable<EntityId> departure = const [],
}) => Ship(
  id: id(name),
  capacity: ShipCapacity(
    totalUnits: units,
    targetUnits: target,
    maxWeight: weight,
  ),
  acceptanceConditionIds: [id(rule)],
  loadedCargo: loaded,
  departureConditionIds: departure,
);
TrainYard yard(
  Iterable<CargoContainer> items, {
  Iterable<WagonCargoAccess> access = const [],
  Iterable<Wagon> next = const [],
  Train? other,
}) => TrainYard(
  trains: [
    Train.initial(
      id: id('train'),
      wagons: [
        Wagon(id: id('wagon'), cargo: items, access: access),
        ...next,
      ],
      flowPolicy: next.isEmpty
          ? const WagonFlowPolicy.allAtStart()
          : WagonFlowPolicy.sequential(activeWagonLimit: 1),
    ),
    if (other != null) other,
  ],
);
CargoTransferState transfer({
  Iterable<CargoContainer> items = const [],
  TrainYard? trains,
  Ship? a,
  Ship? b,
  Iterable<Ship> waiting = const [],
  Iterable<CargoContainer> stored = const [],
  int rights = 2,
}) => CargoTransferState(
  yard: trains ?? yard(items),
  fleet: ShipFleet(
    loadingPoints: [
      LoadingPoint(id: id('dock-c')),
      LoadingPoint(id: id('dock-b'), ship: b),
      LoadingPoint(id: id('dock-a'), ship: a),
    ],
    queue: ShipQueue(ships: waiting),
  ),
  storage: TemporaryStorage(id: id('storage'), capacity: 20, cargo: stored),
  remainingRetrievals: rights,
);
MatchingCatalog catalog({
  Iterable<MatchCondition>? conditions,
}) => MatchingCatalog(
  colorIds: ['red', 'blue'].map(id),
  sizeIds: ['size-1-1', 'size-2-1', 'size-1-3', 'size-4-1'].map(id),
  conditions:
      conditions ??
      [
        MatchCondition(id: id('red-rule'), expression: ColorMatch(id('red'))),
        MatchCondition(id: id('blue-rule'), expression: ColorMatch(id('blue'))),
      ],
);
CargoGroupStatus independent(CargoContainer item) =>
    CargoGroupStatus.independent;
GameState initial(
  CargoTransferState state, {
  int? limit,
  GameMode mode = GameMode.journey,
  CargoGroupCheck? groups = independent,
  MatchingCatalog? rules,
}) => GameState.initial(
  sessionId: id('session'),
  configuration: GameConfiguration(
    id: id('level'),
    mode: mode,
    initialTransfer: state,
    matchingCatalog: rules ?? catalog(),
    moveLimit: limit,
    groups: groups,
  ),
);
const engine = GameEngine();
const queries = GameQueries();
GameState start(GameState state) =>
    engine.execute(state, StartGame(sessionId: state.sessionId)).state;
TransferCargo move(
  GameState state,
  String name,
  CargoDestination destination, {
  bool confirm = false,
  int? version,
  CargoAddress? source,
}) => TransferCargo(
  sessionId: state.sessionId,
  expectedVersion: version,
  transfer: CargoTransferCommand(
    cargoId: id(name),
    source: source ?? state.transfer.locate(id(name))!.address,
    destination: destination,
    confirmStorage: confirm,
  ),
);
void unchanged(GameState before, GameCommandResult result) {
  expect(result.isApplied, isFalse);
  expect(result.state, same(before));
  expect(result.state.transfer, same(before.transfer));
  expect(result.events, isEmpty);
  expect(result.movesConsumed, 0);
  expect(result.turnsAdvanced, 0);
  expect(result.preventsUndo, isFalse);
}

void executed(GameState before, GameCommandResult result) {
  expect(
    result.isApplied,
    isTrue,
    reason: '${result.issue}/${result.transfer?.issue}',
  );
  expect(result.movesConsumed, 1);
  expect(result.turnsAdvanced, 1);
  expect(result.state.turn, before.turn + 1);
  expect(result.state.movesUsed, before.movesUsed + 1);
  expect(result.state.version, before.version + 1);
  expect(result.state.transfer.cargoIds, before.transfer.cargoIds);
  expect(result.transfer!.state, same(result.state.transfer));
  expect(
    result.events.where((e) => e.kind == GameEventKind.moveConsumed).length,
    1,
  );
  expect(
    result.events.where((e) => e.kind == GameEventKind.turnAdvanced).length,
    1,
  );
}

List<Object?> fingerprint(GameState state) => [
  state.sessionId,
  state.mode,
  state.status,
  state.turn,
  state.movesUsed,
  state.movesRemaining,
  state.version,
  state.transfer.remainingRetrievals,
  for (final train in state.transfer.yard.trains)
    [
      train.id,
      for (final wagon in train.wagons)
        [
          wagon.id,
          wagon.status,
          wagon.cargo.map((c) => c.id).toList(),
          wagon.removedCargoIds.toList(),
        ],
    ],
  for (final point in state.transfer.fleet.loadingPoints)
    [
      point.id,
      point.ship?.id,
      point.ship?.loadedCargo.map((c) => c.id).toList(),
    ],
  state.transfer.fleet.queue.ships.map((s) => s.id).toList(),
  state.transfer.storage.cargo.map((c) => c.id).toList(),
  for (final ship in state.transfer.fleet.departedShips)
    [ship.id, ship.loadedCargo.map((c) => c.id).toList()],
  for (final cargoId in state.transfer.cargoIds)
    [
      cargoId,
      state.transfer.locate(cargoId)!.address.kind,
      state.transfer.locate(cargoId)!.address.ownerId,
    ],
];

void main() {
  test('Initial state wraps the exact validated transfer with zero-based counters and authoritative mode', () {
    final owners = transfer(
      items: [cargo('x')],
      a: ship('a'),
      waiting: [ship('queued')],
    );
    for (final mode in GameMode.values) {
      final state = initial(owners, mode: mode, limit: 3);
      expect(state.transfer, same(owners));
      expect(state.configuration.initialTransfer, same(owners));
      expect(state.status, GameSessionStatus.ready);
      expect(state.mode, mode);
      expect([state.turn, state.movesUsed, state.version], [0, 0, 0]);
      expect(state.movesRemaining, 3);
      expect(state.moveLimitReached, isFalse);
      final view = queries.snapshot(state);
      expect(view.configurationId, id('level'));
      expect(view.activeTrains.length, 1);
      expect(view.activeWagons.length, 1);
      expect(view.loadingPoints.length, 3);
      expect(view.activeShips.single.id, id('a'));
      expect(view.nextShips.single.id, id('queued'));
      expect(view.storage, same(owners.storage));
      expect(view.retrievalsRemaining, 2);
    }
    expect(initial(owners).movesRemaining, isNull);
  });

  test('Configuration rejects invalid limits, cross-catalog identities and incompatible initial manifests', () {
    final valid = transfer(items: [cargo('x')], a: ship('a'));
    for (final limit in [0, -1])
      expect(
        () => initial(valid, limit: limit),
        throwsA(
          isA<GameConfigurationException>().having(
            (e) => e.issue,
            'issue',
            GameConfigurationIssue.invalidMoveLimit,
          ),
        ),
      );
    expect(
      () => initial(transfer(a: ship('missing', rule: 'absent'))),
      throwsA(
        isA<GameConfigurationException>().having(
          (e) => e.issue,
          'issue',
          GameConfigurationIssue.invalidShipRules,
        ),
      ),
    );
    expect(
      () => initial(transfer(waiting: [ship('queued', rule: 'absent')])),
      throwsArgumentError,
    );
    expect(
      () => initial(transfer(items: [cargo('unknown', color: 'green')])),
      throwsA(
        isA<GameConfigurationException>().having(
          (e) => e.issue,
          'issue',
          GameConfigurationIssue.invalidCargoIdentity,
        ),
      ),
    );
    expect(
      () => initial(transfer(items: [cargo('unknown', units: 3)])),
      throwsArgumentError,
    );
    expect(
      () => initial(
        transfer(
          a: ship('bad', loaded: [cargo('x', color: 'blue')]),
        ),
      ),
      throwsA(
        isA<GameConfigurationException>().having(
          (e) => e.issue,
          'issue',
          GameConfigurationIssue.invalidLoadedCargo,
        ),
      ),
    );
    expect(
      () =>
          initial(transfer(a: ship('bad', loaded: [cargo('x', color: null)]))),
      throwsArgumentError,
    );
    final unconfigured = Ship(
      id: id('empty-rules'),
      capacity: ShipCapacity(totalUnits: 2, maxWeight: 3),
    );
    expect(() => initial(transfer(a: unconfigured)), throwsArgumentError);
    final ambiguous = Ship(
      id: id('ambiguous'),
      capacity: unconfigured.capacity,
      acceptanceConditionIds: [id('red-rule'), id('blue-rule')],
    );
    expect(() => initial(transfer(a: ambiguous)), throwsArgumentError);
    final same = cargo('same');
    expect(
      () => initial(
        transfer(
          items: [same],
          a: ship('duplicate', loaded: [same]),
        ),
      ),
      throwsArgumentError,
    );
  });

  test('Explicit ready/start/pause/resume lifecycle changes version only and rejects invalid transitions', () {
    final ready = initial(transfer(items: [cargo('x')], a: ship('a')));
    unchanged(
      ready,
      engine.execute(ready, move(ready, 'x', const CargoDestination.ship())),
    );
    for (final command in <GameCommand>[
      PauseGame(sessionId: ready.sessionId),
      ResumeGame(sessionId: ready.sessionId),
    ])
      unchanged(ready, engine.execute(ready, command));
    final started = engine.execute(
      ready,
      StartGame(sessionId: ready.sessionId),
    );
    expect(started.state.status, GameSessionStatus.active);
    expect(started.state.version, 1);
    expect(started.events.single.kind, GameEventKind.sessionStarted);
    expect(started.state.transfer, same(ready.transfer));
    expect(started.movesConsumed, 0);
    unchanged(
      started.state,
      engine.execute(started.state, StartGame(sessionId: ready.sessionId)),
    );
    final paused = engine.execute(
      started.state,
      PauseGame(sessionId: ready.sessionId),
    );
    expect(paused.state.status, GameSessionStatus.paused);
    expect(paused.state.version, 2);
    expect(paused.events.single.kind, GameEventKind.paused);
    final blocked = engine.execute(
      paused.state,
      move(paused.state, 'x', const CargoDestination.ship()),
    );
    unchanged(paused.state, blocked);
    expect(blocked.issue, GameCommandIssue.sessionNotActive);
    expect(blocked.transfer, isNull);
    expect(
      queries.selectCargo(paused.state, id('x')).decision,
      CargoMoveDecision.automaticShip,
    );
    expect(
      queries.snapshot(paused.state).accessibleCargo.single.cargoId,
      id('x'),
    );
    unchanged(
      paused.state,
      engine.execute(paused.state, PauseGame(sessionId: ready.sessionId)),
    );
    final resumed = engine.execute(
      paused.state,
      ResumeGame(sessionId: ready.sessionId),
    );
    expect(resumed.state.status, GameSessionStatus.active);
    expect(resumed.state.version, 3);
    expect(resumed.events.single.kind, GameEventKind.resumed);
    expect(resumed.state.transfer, same(ready.transfer));
    expect([resumed.state.turn, resumed.state.movesUsed], [0, 0]);
    unchanged(
      resumed.state,
      engine.execute(resumed.state, ResumeGame(sessionId: ready.sessionId)),
    );
  });

  test(
    'One real matching transfer consumes exactly one move, turn and version',
    () {
      final state = start(initial(transfer(items: [cargo('x')], a: ship('a'))));
      final result = engine.execute(
        state,
        move(state, 'x', const CargoDestination.ship(), version: state.version),
      );
      executed(state, result);
      expect(result.transfer!.before!.kind, CargoLocationKind.activeWagon);
      expect(result.transfer!.after!.kind, CargoLocationKind.activeShip);
      expect(result.state.transfer.fleet.activeShips.single.usedCapacity, 1);
      expect(state.transfer.fleet.activeShips.single.loadedCargo, isEmpty);
      expect(state.transfer.yard.sourceOf(id('x'))!.cargo!.id, id('x'));
      expect(result.state.configuration, same(state.configuration));
    },
  );

  test('Queries and incomplete matching neither consume resources nor expose partial definite targets', () {
    final base = catalog();
    final full = MatchingCatalog(
      colorIds: base.colorIds,
      sizeIds: base.sizeIds,
      categoryIds: [id('food')],
      conditions: [
        MatchCondition(id: id('red-rule'), expression: ColorMatch(id('red'))),
        MatchCondition(
          id: id('category'),
          expression: CategoryMatch(id('food')),
        ),
      ],
    );
    final state = start(
      initial(
        transfer(
          items: [cargo('x')],
          a: ship('a'),
          b: ship('b', rule: 'category'),
        ),
        rules: full,
      ),
    );
    final before = fingerprint(state);
    for (var i = 0; i < 2; i++) {
      final selection = queries.selectCargo(state, id('x'));
      expect(selection.decision, CargoMoveDecision.incomplete);
      expect(selection.targets, isEmpty);
      expect(selection.automaticTarget, isNull);
      queries.snapshot(state);
      queries.locate(state, id('x'));
      queries.matching(state, id('a'), id('x'));
    }
    expect(fingerprint(state), before);
    final rejected = engine.execute(
      state,
      move(state, 'x', const CargoDestination.ship()),
    );
    unchanged(state, rejected);
    expect(rejected.transfer!.issue, CargoTransferIssue.acceptanceIncomplete);
  });

  test('Target choice alone consumes nothing; explicit valid selection commits once', () {
    final state = start(
      initial(transfer(items: [cargo('x')], a: ship('a'), b: ship('b'))),
    );
    final query = queries.selectCargo(state, id('x'));
    expect(query.decision, CargoMoveDecision.shipChoice);
    expect(query.targets.map((t) => t.shipId), [id('a'), id('b')]);
    final pending = engine.execute(
      state,
      move(state, 'x', const CargoDestination.ship()),
    );
    unchanged(state, pending);
    expect(pending.status, GameCommandStatus.selectionRequired);
    expect(pending.issue, isNull);
    final selected = engine.execute(
      state,
      move(state, 'x', CargoDestination.ship(id('b'))),
    );
    executed(state, selected);
    expect(selected.transfer!.after!.address.ownerId, id('b'));
    expect(
      selected.state.transfer.fleet.shipById(id('a'))!.loadedCargo,
      isEmpty,
    );
  });

  test('Invalid target, capacity, weight and matching failures preserve every game counter and owner', () {
    final cases = [
      (cargo('x'), ship('a'), id('missing')),
      (cargo('x', units: 2), ship('a', units: 1), id('a')),
      (cargo('x', weight: 3), ship('a', weight: 2), id('a')),
      (cargo('x', color: 'blue'), ship('a'), id('a')),
    ];
    for (final (item, target, targetId) in cases) {
      final state = start(
        initial(
          transfer(
            items: [item],
            a: target,
            waiting: [ship('queued')],
            stored: [cargo('stored')],
          ),
        ),
      );
      final result = engine.execute(
        state,
        move(state, 'x', CargoDestination.ship(targetId)),
      );
      unchanged(state, result);
      expect(result.issue, GameCommandIssue.transferRejected);
      expect(result.status, GameCommandStatus.rejected);
      expect(result.transfer!.state, same(state.transfer));
      expect(state.transfer.remainingRetrievals, 2);
    }
  });

  test('Storage option requires confirmation and GS03 still forbids normal depot movement', () {
    final state = start(
      initial(
        transfer(
          items: [cargo('x', color: 'blue')],
          a: ship('a'),
        ),
      ),
    );
    expect(
      queries.selectCargo(state, id('x')).decision,
      CargoMoveDecision.storageConfirmation,
    );
    final pending = engine.execute(
      state,
      move(state, 'x', CargoDestination.storage(id('storage'))),
    );
    unchanged(state, pending);
    expect(pending.status, GameCommandStatus.storageConfirmationRequired);
    final confirmed = engine.execute(
      state,
      move(state, 'x', CargoDestination.storage(id('storage')), confirm: true),
    );
    executed(state, confirmed);
    expect(confirmed.state.transfer.storage.top!.id, id('x'));
    final match = start(initial(transfer(items: [cargo('x')], a: ship('a'))));
    final forbidden = engine.execute(
      match,
      move(match, 'x', CargoDestination.storage(id('storage')), confirm: true),
    );
    unchanged(match, forbidden);
    expect(forbidden.transfer!.issue, CargoTransferIssue.shipTargetAvailable);
  });

  test('Central storage-to-ship command preserves LIFO and refusal consumes no turn', () {
    final state = start(
      initial(transfer(stored: [cargo('bottom'), cargo('top')], a: ship('a'))),
    );
    final invalid = engine.execute(
      state,
      move(state, 'bottom', const CargoDestination.ship()),
    );
    unchanged(state, invalid);
    expect(invalid.transfer!.issue, CargoTransferIssue.storageNotTop);
    final sent = engine.execute(
      state,
      move(state, 'top', const CargoDestination.ship()),
    );
    executed(state, sent);
    expect(sent.state.transfer.storage.top!.id, id('bottom'));
    expect(sent.state.transfer.yard, same(state.transfer.yard));
    final noTarget = start(
      initial(
        transfer(
          stored: [cargo('top', color: 'blue')],
          a: ship('a'),
        ),
      ),
    );
    unchanged(
      noTarget,
      engine.execute(
        noTarget,
        move(noTarget, 'top', const CargoDestination.ship()),
      ),
    );
  });

  test('Successful ship retrieval consumes a normal move and its separate configured right', () {
    final state = start(
      initial(
        transfer(a: ship('a', loaded: [cargo('x'), cargo('y')]), rights: 1),
      ),
    );
    final retrieved = engine.execute(
      state,
      move(state, 'x', CargoDestination.storage(id('storage'))),
    );
    executed(state, retrieved);
    expect(retrieved.transfer!.retrievalsSpent, 1);
    expect(retrieved.state.transfer.remainingRetrievals, 0);
    expect(
      retrieved.state.transfer.fleet.activeShips.single.loadedCargo.single.id,
      id('y'),
    );
    expect(retrieved.preventsUndo, isFalse);
    expect(retrieved.transfer!.shipFlow, isNull);
    final exhausted = engine.execute(
      retrieved.state,
      move(retrieved.state, 'y', CargoDestination.storage(id('storage'))),
    );
    unchanged(retrieved.state, exhausted);
    expect(exhausted.transfer!.issue, CargoTransferIssue.noRetrievalRights);
  });

  test('Unknown and linked group membership cannot be authorized by the central engine', () {
    for (final groups in <CargoGroupCheck?>[
      null,
      (c) => CargoGroupStatus.linked,
    ]) {
      final state = start(
        initial(
          transfer(items: [cargo('x')], a: ship('a')),
          groups: groups,
        ),
      );
      final result = engine.execute(
        state,
        move(state, 'x', const CargoDestination.ship()),
      );
      unchanged(state, result);
      expect(
        result.transfer!.issue,
        groups == null
            ? CargoTransferIssue.groupNotEvaluated
            : CargoTransferIssue.linkedCargoUnsupported,
      );
    }
  });

  test(
    'Last allowed move completes Journey; further commands preserve the win',
    () {
      final state = start(
        initial(
          transfer(items: [cargo('x')], a: ship('a', units: 1)),
          limit: 1,
        ),
      );
      final last = engine.execute(
        state,
        move(state, 'x', const CargoDestination.ship()),
      );
      executed(state, last);
      expect(last.moveLimitReached, isTrue);
      expect(last.state.movesRemaining, 0);
      expect(last.state.status, GameSessionStatus.won);
      expect(last.state.transfer.fleet.activeShips, isEmpty);
      expect(
        last.events
            .where((e) => e.kind == GameEventKind.moveLimitReached)
            .length,
        1,
      );
      expect(queries.snapshot(last.state).movesRemaining, 0);
      expect(queries.locate(last.state, id('x'))!.isShipped, isTrue);
      final extra = engine.execute(
        last.state,
        move(last.state, 'x', CargoDestination.storage(id('storage'))),
      );
      unchanged(last.state, extra);
      expect(extra.issue, GameCommandIssue.sessionCompleted);
      expect(extra.transfer, isNull);
      final paused = engine.execute(
        last.state,
        PauseGame(sessionId: state.sessionId),
      );
      final resumed = engine.execute(
        paused.state,
        ResumeGame(sessionId: state.sessionId),
      );
      expect(resumed.state.movesRemaining, 0);
      expect(resumed.state.turn, 1);
      expect(resumed.state.status, GameSessionStatus.won);
    },
  );

  test('Unlimited Endless uses the same integer counters without real-time or generated cargo', () {
    var state = start(
      initial(
        transfer(items: [cargo('x'), cargo('y'), cargo('z')], a: ship('a')),
        mode: GameMode.endless,
      ),
    );
    for (final name in ['x', 'y', 'z']) {
      final result = engine.execute(
        state,
        move(state, name, const CargoDestination.ship()),
      );
      executed(state, result);
      state = result.state;
      expect(state.movesRemaining, isNull);
    }
    expect([state.movesUsed, state.turn, state.version], [3, 3, 4]);
    expect(state.transfer.cargoIds.length, 3);
  });

  test('Session and expected-version checks reject old commands before touching cargo', () {
    final state = start(
      initial(transfer(items: [cargo('x'), cargo('y')], a: ship('a'))),
    );
    final old = move(
      state,
      'y',
      const CargoDestination.ship(),
      version: state.version,
    );
    final changed = engine
        .execute(state, move(state, 'x', const CargoDestination.ship()))
        .state;
    final stale = engine.execute(changed, old);
    unchanged(changed, stale);
    expect(stale.issue, GameCommandIssue.staleVersion);
    expect(stale.transfer, isNull);
    final foreign = engine.execute(
      changed,
      PauseGame(sessionId: id('different'), expectedVersion: changed.version),
    );
    unchanged(changed, foreign);
    expect(foreign.issue, GameCommandIssue.sessionMismatch);
    final oldSource = move(state, 'x', const CargoDestination.ship());
    final wrongOwner = engine.execute(changed, oldSource);
    unchanged(changed, wrongOwner);
    expect(wrongOwner.transfer!.issue, CargoTransferIssue.sourceChanged);
    final oldPause = engine.execute(
      changed,
      PauseGame(sessionId: state.sessionId, expectedVersion: state.version),
    );
    unchanged(changed, oldPause);
    expect(oldPause.issue, GameCommandIssue.staleVersion);
  });

  test('Without a version token, a now-full target is still revalidated against current state', () {
    final state = start(
      initial(
        transfer(
          items: [cargo('x'), cargo('y')],
          a: ship('a', units: 1, departure: [id('balance')]),
        ),
      ),
    );
    final old = move(state, 'y', CargoDestination.ship(id('a')));
    expect(
      queries.selectCargo(state, id('y')).automaticTarget!.shipId,
      id('a'),
    );
    final first = engine.execute(
      state,
      move(state, 'x', const CargoDestination.ship()),
    );
    executed(state, first);
    expect(first.transfer!.shipFlow!.departures, isEmpty);
    final stale = engine.execute(first.state, old);
    unchanged(first.state, stale);
    expect(stale.transfer!.issue, CargoTransferIssue.targetInvalid);
  });

  test('Automatic wagon and batch ship flows occur once with ordered events and intact manifests', () {
    final other = Train(
      id: id('other'),
      wagons: [
        Wagon(id: id('other-wagon'), cargo: [cargo('other-cargo')]),
      ],
    );
    final trains = yard(
      [cargo('x')],
      next: [
        Wagon(id: id('next'), cargo: [cargo('next-cargo')]),
      ],
      other: other,
    );
    final incoming = ship(
      'incoming-full',
      units: 1,
      loaded: [cargo('incoming-cargo')],
    );
    final state = start(
      initial(
        transfer(
          trains: trains,
          a: ship('a', units: 1),
          b: ship('b', units: 1, loaded: [cargo('b-cargo')]),
          waiting: [incoming, ship('second')],
          stored: [cargo('stored')],
        ),
      ),
    );
    final result = engine.execute(
      state,
      move(state, 'x', const CargoDestination.ship()),
    );
    executed(state, result);
    expect(result.events.map((e) => e.kind), [
      GameEventKind.cargoMoved,
      GameEventKind.cargoOpened,
      GameEventKind.wagonEmptied,
      GameEventKind.wagonDeparted,
      GameEventKind.wagonActivated,
      GameEventKind.shipDeparted,
      GameEventKind.shipArrived,
      GameEventKind.shipDeparted,
      GameEventKind.shipArrived,
      GameEventKind.moveConsumed,
      GameEventKind.turnAdvanced,
      GameEventKind.undoBarrier,
    ]);
    expect(result.transfer!.trainFlow!.activatedWagonIds, [id('next')]);
    expect(result.transfer!.shipFlow!.departures.map((d) => d.ship.id), [
      id('a'),
      id('b'),
    ]);
    expect(
      result.state.transfer.fleet.pointById(id('dock-a'))!.ship,
      same(incoming),
    );
    expect(result.state.transfer.fleet.departedShips.length, 2);
    expect(result.state.transfer.fleet.queue.isEmpty, isTrue);
    expect(result.state.transfer.yard.trainById(other.id), same(other));
    expect(
      result.transfer!.shipFlow!.departures.first.ship.loadedCargo.single.id,
      id('x'),
    );
    expect(result.transfer!.after!.isShipped, isTrue);
    expect(result.preventsUndo, isTrue);
    expect(result.state.transfer.storage, same(state.transfer.storage));
  });

  test('Blocked source queries and commands are inert; moving its blocker exposes the next cargo', () {
    final state = start(
      initial(
        transfer(
          trains: yard(
            [cargo('blocker'), cargo('blocked')],
            access: [
              WagonCargoAccess(
                cargoId: id('blocked'),
                blockedBy: [id('blocker')],
              ),
            ],
          ),
          a: ship('a'),
        ),
      ),
    );
    final view = queries.snapshot(state);
    expect(view.blockedCargo.single.blockingCargoIds, [id('blocker')]);
    expect(view.accessibleCargo.single.cargoId, id('blocker'));
    expect(
      queries.selectCargo(state, id('blocked')).issue,
      CargoTransferIssue.sourceBlocked,
    );
    final refused = engine.execute(
      state,
      move(state, 'blocked', const CargoDestination.ship()),
    );
    unchanged(state, refused);
    expect(refused.transfer!.issue, CargoTransferIssue.sourceBlocked);
    final moved = engine.execute(
      state,
      move(state, 'blocker', const CargoDestination.ship()),
    );
    executed(state, moved);
    expect(moved.transfer!.newlyAccessible.single.cargoId, id('blocked'));
    expect(
      moved.events
          .where((e) => e.kind == GameEventKind.cargoOpened)
          .single
          .subjectId,
      id('blocked'),
    );
    expect(queries.snapshot(moved.state).blockedCargo, isEmpty);
  });

  test('The same complete command sequence is deterministic despite intervening query order', () {
    final configuration = initial(
      transfer(
        items: [
          cargo('x'),
          cargo('y', color: 'blue'),
          cargo('z'),
        ],
        a: ship('a', units: 2),
        waiting: [ship('blue', rule: 'blue-rule')],
        rights: 1,
      ),
    ).configuration;
    (GameState, List<Object?>) run(bool reverseQueries) {
      var state = GameState.initial(
        sessionId: id('session'),
        configuration: configuration,
      );
      final events = <Object?>[];
      void apply(GameCommand command) {
        final result = engine.execute(state, command);
        expect(result.isApplied, isTrue);
        state = result.state;
        events.addAll(
          result.events.map((e) => (e.kind, e.subjectId, e.ownerId, e.value)),
        );
        if (reverseQueries) {
          queries.selectCargo(state, id('y'));
          queries.snapshot(state);
        } else {
          queries.snapshot(state);
          queries.selectCargo(state, id('x'));
        }
      }

      apply(StartGame(sessionId: state.sessionId));
      apply(PauseGame(sessionId: state.sessionId));
      apply(ResumeGame(sessionId: state.sessionId));
      apply(
        move(
          state,
          'y',
          CargoDestination.storage(id('storage')),
          confirm: true,
        ),
      );
      apply(move(state, 'x', const CargoDestination.ship()));
      apply(move(state, 'z', const CargoDestination.ship()));
      apply(move(state, 'y', const CargoDestination.ship()));
      apply(move(state, 'y', CargoDestination.storage(id('storage'))));
      return (state, events);
    }

    final (a, eventsA) = run(false);
    final (b, eventsB) = run(true);
    expect(fingerprint(a), fingerprint(b));
    expect(eventsA, eventsB);
    expect(
      [a.movesUsed, a.turn, a.version, a.transfer.remainingRetrievals],
      [5, 5, 8, 0],
    );
    expect(a.transfer.storage.top!.id, id('y'));
    expect(configuration.initialTransfer.yard.remainingCargoCount, 3);
  });

  test(
    'Player queries never expose hidden rule references or raw ship models',
    () {
      final secret = MatchCondition(
        id: id('secret-internal-id'),
        expression: ColorMatch(id('red')),
        visibility: MatchVisibility.hidden,
        hintId: id('hint.public'),
      );
      final state = initial(
        transfer(
          items: [cargo('x')],
          a: ship('a', rule: secret.id.value),
          waiting: [ship('queued', rule: secret.id.value)],
        ),
        rules: catalog(conditions: [secret]),
      );
      final view = queries.snapshot(state);
      final selection = queries.selectCargo(state, id('x'));
      expect(view.activeShips.single.matching.visibleConditions, isEmpty);
      expect(view.activeShips.single.matching.hintIds, [id('hint.public')]);
      expect(selection.automaticTarget!.shipId, id('a'));
      expect(
        () => (selection.targets.single as dynamic).ship,
        throwsNoSuchMethodError,
      );
      expect(
        () => (view.activeShips.single as dynamic).acceptanceConditionIds,
        throwsNoSuchMethodError,
      );
      expect(
        () => (view.nextShips.single as dynamic).acceptanceConditionIds,
        throwsNoSuchMethodError,
      );
      expect(() => (view as dynamic).configuration, throwsNoSuchMethodError);
      final matching = queries.matching(state, id('a'), id('x'))!;
      expect(matching.status, CargoMatchStatus.matched);
      expect(() => (matching as dynamic).issues, throwsNoSuchMethodError);
      expect(queries.matching(state, id('queued'), id('x')), isNull);
      expect(queries.matching(state, id('a'), id('missing')), isNull);
    },
  );

  test('Game and query collections stay immutable and previous ownership snapshots survive', () {
    final items = [cargo('x')];
    final owned = transfer(items: items, a: ship('a'));
    items.clear();
    final state = start(initial(owned));
    final before = fingerprint(state);
    final result = engine.execute(
      state,
      move(state, 'x', const CargoDestination.ship()),
    );
    executed(state, result);
    expect(fingerprint(state), before);
    expect(owned.yard.remainingCargoCount, 1);
    expect(owned.fleet.activeShips.single.usedCapacity, 0);
    final view = queries.snapshot(state);
    final selection = queries.selectCargo(state, id('x'));
    for (final list in <List<dynamic>>[
      result.events,
      view.activeTrains,
      view.activeWagons,
      view.accessibleCargo,
      view.blockedCargo,
      view.loadingPoints,
      view.activeShips,
      view.nextShips,
      view.storage.cargo,
      selection.targets,
    ])
      expect(() => list.clear(), throwsUnsupportedError);
    expect(state.configuration.initialTransfer, same(owned));
  });

  test(
    'Open target overshoot remains deferred and cannot spend session resources',
    () {
      final state = start(
        initial(
          transfer(
            items: [cargo('x', units: 2)],
            a: ship(
              'a',
              units: 6,
              target: 3,
              loaded: [cargo('loaded', units: 2)],
            ),
          ),
        ),
      );
      final result = engine.execute(
        state,
        move(state, 'x', const CargoDestination.ship()),
      );
      unchanged(state, result);
      expect(result.transfer!.issue, CargoTransferIssue.acceptanceIncomplete);
      expect(
        queries.selectCargo(state, id('x')).decision,
        CargoMoveDecision.incomplete,
      );
    },
  );
}
