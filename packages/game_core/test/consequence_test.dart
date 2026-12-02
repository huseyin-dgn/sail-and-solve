import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;

const paid = ConsequenceActionCost(consumeMove: true, advanceTurn: true);

CargoArea area(
  String name, {
  bool shared = true,
  List<String>? trains,
  List<String>? docks,
  List<String> points = const ['bridge'],
}) => CargoArea(
  id: f.id(name),
  trainIds: (trains ?? ['train-$name']).map(f.id),
  loadingPointIds:
      (docks ?? (name == 'a' ? ['dock-a', 'dock-b'] : ['dock-b', 'dock-c']))
          .map(f.id),
  storageId: f.id(shared ? 'storage-a' : 'storage-$name'),
  transferPointIds: points.map(f.id),
);

AreaTransferPoint point({
  bool reverse = true,
  AreaTransferPolicy policy = AreaTransferPolicy.unlimitedHolding,
  bool configured = true,
  TransferReleaseOrder order = TransferReleaseOrder.any,
  ConsequenceActionCost cost = paid,
  ConsequenceActionCost releaseCost = paid,
  TransferReleaseTargets targets = TransferReleaseTargets.shipOrStorage,
}) => AreaTransferPoint(
  id: f.id('bridge'),
  fromAreaId: f.id('a'),
  toAreaId: f.id('b'),
  direction: reverse
      ? AreaTransferDirection.bidirectional
      : AreaTransferDirection.forward,
  policy: policy,
  cost: configured ? cost : null,
  releaseCost: configured ? releaseCost : null,
  releaseOrder: configured ? order : null,
  releaseTargets: configured ? targets : null,
  directTarget: configured ? DirectTransferTarget.selectedShip : null,
);

GameState setup({
  bool shared = true,
  bool reverse = true,
  bool configured = true,
  AreaTransferPolicy policy = AreaTransferPolicy.unlimitedHolding,
  TransferReleaseOrder order = TransferReleaseOrder.any,
  ConsequenceActionCost cost = paid,
  ConsequenceActionCost releaseCost = paid,
  TransferReleaseTargets targets = TransferReleaseTargets.shipOrStorage,
  List<CargoContainer>? a,
  List<CargoContainer>? b,
  List<WagonCargoAccess> access = const [],
  List<CargoContainer> storedA = const [],
  List<CargoContainer> storedB = const [],
  List<TransferPointCargo> held = const [],
  List<Ship> queue = const [],
  Ship? shipA,
  Ship? shipShared,
  Ship? shipB,
  int capacity = 3,
  int? limit,
  FutureMoveConfiguration? future,
  CheckpointPolicy? checkpoint,
  ConsequenceConfiguration? configuration,
}) {
  final config =
      configuration ??
      ConsequenceConfiguration(
        enabled: true,
        areas: [
          area('a', shared: shared),
          area('b', shared: shared),
        ],
        transferPoints: [
          point(
            reverse: reverse,
            configured: configured,
            policy: policy,
            order: order,
            cost: cost,
            releaseCost: releaseCost,
            targets: targets,
          ),
        ],
        storagePolicy: shared
            ? ConsequenceStoragePolicy.shared
            : ConsequenceStoragePolicy.separate,
      );
  final initial = CargoTransferState(
    yard: TrainYard(
      trains: [
        Train.initial(
          id: f.id('train-a'),
          wagons: [
            Wagon(
              id: f.id('wagon-a'),
              cargo: a ?? [f.cargo('red-a'), f.cargo('blue-a', color: 'blue')],
              access: access,
            ),
          ],
        ),
        Train.initial(
          id: f.id('train-b'),
          wagons: [
            Wagon(
              id: f.id('wagon-b'),
              cargo: b ?? [f.cargo('red-b'), f.cargo('blue-b', color: 'blue')],
            ),
          ],
        ),
      ],
    ),
    fleet: ShipFleet(
      loadingPoints: [
        LoadingPoint(
          id: f.id('dock-a'),
          ship: shipA ?? f.ship('ship-a', units: 4),
        ),
        LoadingPoint(
          id: f.id('dock-b'),
          ship: shipShared ?? f.ship('shared', units: 4),
        ),
        LoadingPoint(
          id: f.id('dock-c'),
          ship: shipB ?? f.ship('ship-b', rule: 'blue-rule', units: 4),
        ),
      ],
      queue: ShipQueue(ships: queue),
    ),
    storage: TemporaryStorage(
      id: f.id('storage-a'),
      capacity: capacity,
      cargo: storedA,
    ),
    consequence: ConsequenceCargoState(
      configuration: config,
      cargo: held,
      additionalStorages: shared
          ? const []
          : [
              TemporaryStorage(
                id: f.id('storage-b'),
                capacity: capacity,
                cargo: storedB,
              ),
            ],
    ),
    remainingRetrievals: 2,
  );
  return f.start(
    GameState.initial(
      sessionId: f.id('consequence'),
      configuration: GameConfiguration(
        id: f.id('areas'),
        mode: GameMode.journey,
        initialTransfer: initial,
        matchingCatalog: f.catalog(),
        groups: f.independent,
        undoLimit: 5,
        checkpointPolicy: checkpoint,
        futureMove: future,
        moveLimit: limit,
      ),
    ),
  );
}

GameCommandResult move(
  GameState state,
  String cargo,
  CargoDestination destination, {
  String? areaId,
  bool confirm = false,
}) => f.engine.execute(
  state,
  TransferCargo(
    sessionId: state.sessionId,
    expectedVersion: state.version,
    transfer: CargoTransferCommand(
      cargoId: f.id(cargo),
      source: state.transfer.locate(f.id(cargo))!.address,
      destination: destination,
      areaId: areaId == null ? null : f.id(areaId),
      confirmStorage: confirm,
    ),
  ),
);
CargoDestination crossing(String target, {String? ship}) =>
    CargoDestination.areaTransfer(
      pointId: f.id('bridge'),
      targetAreaId: f.id(target),
      directShipId: ship == null ? null : f.id(ship),
    );
void applied(GameCommandResult result) => expect(
  result.isApplied,
  isTrue,
  reason: '${result.issue}/${result.transfer?.issue}',
);
void integrity(GameState state) {
  final items = state.transfer.allCargo.toList();
  expect(items.length, state.configuration.initialCargoIds.length);
  expect(items.map((c) => c.id).toSet(), state.configuration.initialCargoIds);
  expect(state.transfer.fleet.activeShips.length, lessThanOrEqualTo(3));
}

void main() {
  test('Player selection includes only valid area targets and honors explicit depot focus', () {
    final state = setup(storedA: [f.cargo('stored')]);
    final selected = f.queries.selectCargo(
      state,
      f.id('blue-a'),
      areaId: f.id('a'),
    );
    expect(selected.areaTargets.single.targetAreaId, f.id('b'));
    expect(
      f.queries.selectCargo(state, f.id('blue-a'), areaId: f.id('b')).targets,
      isEmpty,
    );
    expect(
      f.queries
          .selectCargo(state, f.id('stored'), areaId: f.id('a'))
          .targets
          .map((t) => t.shipId),
      [f.id('ship-a'), f.id('shared')],
    );
    expect(
      f.queries
          .selectCargo(state, f.id('stored'), areaId: f.id('b'))
          .targets
          .single
          .shipId,
      f.id('shared'),
    );
  });

  test(
    'A conflicting point release economy cannot redefine GC-10 scheduling cost',
    () {
      var state = setup(
        releaseCost: const ConsequenceActionCost(
          consumeMove: false,
          advanceTurn: false,
        ),
        future: FutureMoveConfiguration(
          enabled: true,
          delays: {f.id('blue-a'): 1},
          maxPending: 1,
          cancellationLimit: 0,
        ),
      );
      state = move(state, 'blue-a', crossing('b')).state;
      final result = move(
        state,
        'blue-a',
        CargoDestination.ship(f.id('ship-b')),
      );
      f.unchanged(state, result);
      expect(result.transfer!.issue, CargoTransferIssue.areaPolicyRequired);
      expect(
        f.queries.selectCargo(state, f.id('blue-a')).decision,
        CargoMoveDecision.incomplete,
      );
    },
  );

  test('Cancelling a point-origin reservation releases it once and leaves its owner intact', () {
    var state = setup(
      future: FutureMoveConfiguration(
        enabled: true,
        delays: {f.id('blue-a'): 2},
        maxPending: 1,
        cancellationLimit: 1,
        cancellationConsumesMove: true,
      ),
    );
    state = move(state, 'blue-a', crossing('b')).state;
    state = move(state, 'blue-a', CargoDestination.ship(f.id('ship-b'))).state;
    final operation = state.futureMoves.pending.single;
    final result = f.engine.execute(
      state,
      CancelFutureMove(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        operationId: operation.id,
      ),
    );
    applied(result);
    expect(result.state.transfer.locate(f.id('blue-a'))!.areaId, f.id('b'));
    expect(result.state.futureMoves.reservations, isEmpty);
    expect(result.state.futureMoves.cancellationsRemaining, 0);
    f.unchanged(
      result.state,
      f.engine.execute(
        result.state,
        CancelFutureMove(
          sessionId: state.sessionId,
          expectedVersion: result.state.version,
          operationId: operation.id,
        ),
      ),
    );
    integrity(result.state);
  });

  test(
    'Exactly two unique connected areas with valid references are required',
    () {
      expect(
        () => ConsequenceConfiguration(
          enabled: true,
          areas: [area('a'), area('a')],
          transferPoints: [point()],
          storagePolicy: ConsequenceStoragePolicy.shared,
        ),
        throwsArgumentError,
      );
      expect(
        () => ConsequenceConfiguration(
          enabled: true,
          areas: [area('a')],
          transferPoints: [point()],
          storagePolicy: ConsequenceStoragePolicy.shared,
        ),
        throwsArgumentError,
      );
      expect(
        () => ConsequenceConfiguration(
          enabled: true,
          areas: [area('a'), area('b')],
          transferPoints: [
            AreaTransferPoint(
              id: f.id('bridge'),
              fromAreaId: f.id('a'),
              toAreaId: f.id('missing'),
              direction: AreaTransferDirection.forward,
              policy: AreaTransferPolicy.direct,
            ),
          ],
          storagePolicy: ConsequenceStoragePolicy.shared,
        ),
        throwsArgumentError,
      );
      expect(
        () => ConsequenceConfiguration(
          enabled: true,
          areas: [
            area('a', points: ['unknown']),
            area('b'),
          ],
          transferPoints: [point()],
          storagePolicy: ConsequenceStoragePolicy.shared,
        ),
        throwsArgumentError,
      );
    },
  );

  test('Conflicting train membership and unknown ship/depot connections are rejected', () {
    for (final areas in [
      [
        area('a'),
        area('b', trains: ['train-a']),
      ],
      [
        area('a'),
        area('b', trains: ['missing']),
      ],
      [
        area('a', docks: ['unknown']),
        area('b'),
      ],
      [area('a'), area('b', shared: false)],
    ]) {
      expect(
        () => setup(
          configuration: ConsequenceConfiguration(
            enabled: true,
            areas: areas,
            transferPoints: [point()],
            storagePolicy: ConsequenceStoragePolicy.shared,
          ),
        ),
        throwsArgumentError,
      );
    }
    expect(
      () => CargoArea(
        id: f.id('a'),
        trainIds: [f.id('t'), f.id('t')],
        loadingPointIds: [],
        storageId: f.id('s'),
        transferPointIds: [],
      ),
      throwsArgumentError,
    );
  });

  test(
    'Normal target queries and commands use only the source area ship points',
    () {
      final state = setup();
      final selected = f.queries.selectCargo(state, f.id('blue-a'));
      expect(selected.targets, isEmpty);
      expect(selected.decision, CargoMoveDecision.storageConfirmation);
      final denied = move(
        state,
        'blue-a',
        CargoDestination.ship(f.id('ship-b')),
      );
      f.unchanged(state, denied);
      expect(
        f.queries
            .snapshot(state, areaId: f.id('a'))
            .loadingPoints
            .where((p) => p.reachable)
            .map((p) => p.id),
        [f.id('dock-a'), f.id('dock-b')],
      );
      expect(state.transfer.fleet.loadingPoints.length, 3);
    },
  );

  test('Atomic crossing keeps cargo identity and gives a real receiving-point location', () {
    final state = setup();
    final cargo = state.transfer.locate(f.id('blue-a'))!.cargo;
    final result = move(state, 'blue-a', crossing('b'));
    applied(result);
    final location = result.state.transfer.locate(cargo.id)!;
    expect(location.kind, CargoLocationKind.transferPoint);
    expect(location.areaId, f.id('b'));
    expect(location.cargo, same(cargo));
    expect(location.address.ownerId, f.id('bridge'));
    expect(result.state.transfer.yard.sourceOf(cargo.id)?.cargo, isNull);
    expect(result.movesConsumed, 1);
    expect(result.turnsAdvanced, 1);
    expect(state.transfer.consequence!.cargo, isEmpty);
    expect(
      f.queries.selectCargo(result.state, cargo.id).targets.single.shipId,
      f.id('ship-b'),
    );
    integrity(result.state);
  });

  test('One-way transfer rejects the forbidden direction without consuming counters', () {
    final state = setup(reverse: false);
    f.unchanged(state, move(state, 'red-b', crossing('a')));
    final result = move(state, 'blue-a', crossing('b'));
    applied(result);
    f.unchanged(result.state, move(result.state, 'blue-a', crossing('a')));
  });

  test('Bidirectional crossing moves a single point owner back to the original area', () {
    var state = move(setup(), 'blue-a', crossing('b')).state;
    final result = move(state, 'blue-a', crossing('a'));
    applied(result);
    state = result.state;
    expect(state.transfer.consequence!.cargo.single.areaId, f.id('a'));
    expect(state.transfer.consequence!.cargo.single.cargo.id, f.id('blue-a'));
    integrity(state);
  });

  test('Wrong source area, point, destination area and unversioned commands are rejected', () {
    final state = setup();
    f.unchanged(state, move(state, 'blue-a', crossing('b'), areaId: 'b'));
    f.unchanged(state, move(state, 'blue-a', crossing('missing')));
    f.unchanged(
      state,
      move(
        state,
        'blue-a',
        CargoDestination.areaTransfer(
          pointId: f.id('missing'),
          targetAreaId: f.id('b'),
        ),
      ),
    );
    final command = f.move(state, 'blue-a', crossing('b'));
    final rejected = f.engine.execute(state, command);
    f.unchanged(state, rejected);
    expect(rejected.issue, GameCommandIssue.versionRequired);
  });

  test('Holding capacity has no artificial limit and preserves every cargo identity', () {
    var state = setup(
      a: [for (var i = 0; i < 80; i++) f.cargo('cargo-$i')],
      b: [],
    );
    for (var i = 0; i < 80; i++) {
      final result = move(state, 'cargo-$i', crossing('b'));
      applied(result);
      state = result.state;
    }
    expect(state.transfer.consequence!.cargo.length, 80);
    expect(state.outcome!.shippedCargoCount, 0);
    expect(state.isTerminal, isFalse);
    integrity(state);
  });

  for (final order in TransferReleaseOrder.values) {
    test('Transfer point extraction obeys explicitly configured $order', () {
      var state = setup(
        order: order,
        a: [
          f.cargo('first', color: 'blue'),
          f.cargo('last', color: 'blue'),
        ],
      );
      state = move(state, 'first', crossing('b')).state;
      state = move(state, 'last', crossing('b')).state;
      final first = f.queries.selectCargo(state, f.id('first'));
      final last = f.queries.selectCargo(state, f.id('last'));
      expect(first.targets.isNotEmpty, order != TransferReleaseOrder.lifo);
      expect(last.targets.isNotEmpty, order != TransferReleaseOrder.fifo);
      final selected = order == TransferReleaseOrder.lifo ? 'last' : 'first';
      final result = move(
        state,
        selected,
        CargoDestination.ship(f.id('ship-b')),
      );
      applied(result);
      expect(result.state.transfer.consequence!.cargo.length, 1);
      integrity(result.state);
    });
  }

  test('Unresolved policies do not invent free transfers or terminal loss', () {
    final state = setup(configured: false);
    f.unchanged(state, move(state, 'blue-a', crossing('b')));
    expect(f.queries.areaTransfers(state, f.id('blue-a')).isIncomplete, isTrue);
    expect(state.configuration.consequence!.hasUnresolvedPolicy, isTrue);
  });

  test('Direct passage requires explicit ship destination and never stores at the point', () {
    final state = setup(policy: AreaTransferPolicy.direct);
    f.unchanged(state, move(state, 'blue-a', crossing('b')));
    f.unchanged(state, move(state, 'blue-a', crossing('b', ship: 'ship-a')));
    final result = move(state, 'blue-a', crossing('b', ship: 'ship-b'));
    applied(result);
    expect(
      result.state.transfer.locate(f.id('blue-a'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(result.state.transfer.consequence!.cargo, isEmpty);
    expect(result.movesConsumed, 1);
    expect(
      f.queries.areaTransfers(state, f.id('blue-a')).targets.single.shipId,
      f.id('ship-b'),
    );
    integrity(result.state);
  });

  test(
    'Shared storage is one LIFO owner; an area must be chosen explicitly',
    () {
      var state = setup(storedA: [f.cargo('bottom'), f.cargo('top')]);
      expect(
        f.queries.selectCargo(state, f.id('top')).issue,
        CargoTransferIssue.areaRequired,
      );
      f.unchanged(
        state,
        move(
          state,
          'bottom',
          CargoDestination.ship(f.id('ship-a')),
          areaId: 'a',
        ),
      );
      final old = TransferCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: CargoTransferCommand(
          cargoId: f.id('top'),
          source: state.transfer.locate(f.id('top'))!.address,
          destination: CargoDestination.ship(f.id('shared')),
          areaId: f.id('b'),
        ),
      );
      final result = move(
        state,
        'top',
        CargoDestination.ship(f.id('ship-a')),
        areaId: 'a',
      );
      applied(result);
      state = result.state;
      expect(state.transfer.storage.cargo.single.id, f.id('bottom'));
      f.unchanged(state, f.engine.execute(state, old));
      integrity(state);
    },
  );

  test(
    'Separate storages keep independent capacities, identities and LIFO order',
    () {
      var state = setup(
        shared: false,
        capacity: 1,
        a: [f.cargo('blue-a', color: 'blue')],
        storedB: [f.cargo('blue-stored', color: 'blue')],
      );
      final result = move(
        state,
        'blue-a',
        CargoDestination.storage(f.id('storage-a')),
        confirm: true,
      );
      applied(result);
      state = result.state;
      expect(state.transfer.storage.usedCapacity, 1);
      expect(state.transfer.storageById(f.id('storage-b'))!.usedCapacity, 1);
      expect(
        state.transfer.storageById(f.id('storage-b'))!.top!.id,
        f.id('blue-stored'),
      );
      f.unchanged(
        state,
        move(
          state,
          'blue-a',
          CargoDestination.ship(f.id('ship-b')),
          areaId: 'b',
        ),
      );
      final loaded = move(
        state,
        'blue-stored',
        CargoDestination.ship(f.id('ship-b')),
      );
      applied(loaded);
      expect(
        loaded.state.transfer.storageById(f.id('storage-b'))!.isEmpty,
        isTrue,
      );
      expect(loaded.state.transfer.storage.usedCapacity, 1);
      integrity(loaded.state);
    },
  );

  test(
    'Storage admission checks reachable ships, not the other area fleet',
    () {
      final state = setup();
      applied(
        move(
          state,
          'blue-a',
          CargoDestination.storage(f.id('storage-a')),
          confirm: true,
        ),
      );
      final denied = move(
        state,
        'red-a',
        CargoDestination.storage(f.id('storage-a')),
        confirm: true,
      );
      f.unchanged(state, denied);
      expect(denied.transfer!.issue, CargoTransferIssue.shipTargetAvailable);
      final waiting = move(
        state,
        'blue-a',
        CargoDestination.storage(f.id('storage-a')),
      );
      expect(waiting.status, GameCommandStatus.storageConfirmationRequired);
      f.unchanged(state, waiting);
    },
  );

  test('Holding release cannot bypass normal storage admission or configured targets', () {
    var state = move(setup(), 'blue-a', crossing('b')).state;
    f.unchanged(
      state,
      move(
        state,
        'blue-a',
        CargoDestination.storage(f.id('storage-a')),
        areaId: 'b',
        confirm: true,
      ),
    );
    state = move(state, 'blue-a', crossing('a')).state;
    applied(
      move(
        state,
        'blue-a',
        CargoDestination.storage(f.id('storage-a')),
        areaId: 'a',
        confirm: true,
      ),
    );
    final onlyShips = move(
      setup(targets: TransferReleaseTargets.shipOnly),
      'blue-a',
      crossing('b'),
    ).state;
    final back = move(onlyShips, 'blue-a', crossing('a')).state;
    f.unchanged(
      back,
      move(
        back,
        'blue-a',
        CargoDestination.storage(f.id('storage-a')),
        areaId: 'a',
        confirm: true,
      ),
    );
  });

  test('Ship retrieval retains its separate allowance and uses the chosen area depot', () {
    var state = setup(shared: false);
    state = move(state, 'blue-b', CargoDestination.ship(f.id('ship-b'))).state;
    final result = move(
      state,
      'blue-b',
      CargoDestination.storage(f.id('storage-b')),
      areaId: 'b',
    );
    applied(result);
    expect(result.state.transfer.remainingRetrievals, 1);
    expect(
      result.state.transfer.storageById(f.id('storage-b'))!.top!.id,
      f.id('blue-b'),
    );
    f.unchanged(state, move(state, 'blue-b', crossing('a'), areaId: 'b'));
  });

  test('Multiple blockers remain until all real source cargos leave and undo restores them', () {
    var state = setup(
      a: [f.cargo('left'), f.cargo('right'), f.cargo('under')],
      access: [
        WagonCargoAccess(
          cargoId: f.id('under'),
          blockedBy: [f.id('left'), f.id('right')],
        ),
      ],
    );
    f.unchanged(state, move(state, 'under', crossing('b')));
    state = move(state, 'left', crossing('b')).state;
    expect(state.transfer.locate(f.id('under'))!.isAccessible, isFalse);
    final before = state;
    state = move(state, 'right', crossing('b')).state;
    expect(state.transfer.locate(f.id('under'))!.isAccessible, isTrue);
    final result = f.engine.execute(
      state,
      UndoCommand(sessionId: state.sessionId, expectedVersion: state.version),
    );
    applied(result);
    expect(result.state.transfer, same(before.transfer));
    expect(result.state.transfer.locate(f.id('under'))!.blockingCargoIds, [
      f.id('right'),
    ]);
    integrity(result.state);
  });

  for (final consumeMove in [true, false]) {
    for (final advanceTurn in [true, false]) {
      test('Explicit crossing cost $consumeMove/$advanceTurn is undo-safe', () {
        final state = setup(
          cost: ConsequenceActionCost(
            consumeMove: consumeMove,
            advanceTurn: advanceTurn,
          ),
        );
        final result = move(state, 'blue-a', crossing('b'));
        applied(result);
        expect(result.movesConsumed, consumeMove ? 1 : 0);
        expect(result.turnsAdvanced, advanceTurn ? 1 : 0);
        final restored = f.engine.execute(
          result.state,
          UndoCommand(
            sessionId: state.sessionId,
            expectedVersion: result.state.version,
          ),
        );
        applied(restored);
        expect(restored.state.transfer, same(state.transfer));
        expect(restored.state.turn, 0);
        expect(restored.state.movesUsed, 0);
        expect(restored.state.version, greaterThan(result.state.version));
      });
    }
  }

  test('Move limit does not permit paid crossing and does not forbid explicit free crossing', () {
    var state = move(
      setup(limit: 1),
      'red-a',
      CargoDestination.ship(f.id('ship-a')),
    ).state;
    f.unchanged(state, move(state, 'blue-a', crossing('b')));
    state = move(
      setup(
        limit: 1,
        cost: const ConsequenceActionCost(
          consumeMove: false,
          advanceTurn: false,
        ),
      ),
      'red-a',
      CargoDestination.ship(f.id('ship-a')),
    ).state;
    applied(move(state, 'blue-a', crossing('b')));
    expect(f.queries.legalMoves(state).areaTransfers, greaterThan(0));
  });

  test(
    'Future locked cargo cannot cross; another area shares global reservations',
    () {
      var state = setup(
        future: FutureMoveConfiguration(
          enabled: true,
          delays: {f.id('red-a'): 3},
          maxPending: 2,
          cancellationLimit: 1,
          cancellationConsumesMove: true,
        ),
        a: [f.cargo('red-a', units: 2)],
        b: [f.cargo('red-b', units: 2)],
        shipShared: f.ship('shared', units: 3),
      );
      state = move(state, 'red-a', CargoDestination.ship(f.id('shared'))).state;
      expect(state.futureMoves.pending.single.areaId, f.id('a'));
      f.unchanged(state, move(state, 'red-a', crossing('b')));
      f.unchanged(
        state,
        move(state, 'red-b', CargoDestination.ship(f.id('shared'))),
      );
      expect(state.futureMoves.reservations[f.id('shared')]!.capacity, 2);
      integrity(state);
    },
  );

  test('Crossings advance Future Move and do not duplicate or move its reservation', () {
    var state = setup(
      future: FutureMoveConfiguration(
        enabled: true,
        delays: {f.id('red-a'): 1},
        maxPending: 2,
        cancellationLimit: 1,
        cancellationConsumesMove: true,
      ),
    );
    state = move(state, 'red-a', CargoDestination.ship(f.id('ship-a'))).state;
    final result = move(state, 'blue-a', crossing('b'));
    applied(result);
    expect(result.movesConsumed, 1);
    expect(result.turnsAdvanced, 1);
    expect(result.state.futureMoves.pending, isEmpty);
    expect(
      result.state.transfer.locate(f.id('red-a'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(
      result.state.transfer.locate(f.id('blue-a'))!.kind,
      CargoLocationKind.transferPoint,
    );
    integrity(result.state);
  });

  test('Future Move from holding captures its area and completes with current access checks', () {
    var state = setup(
      future: FutureMoveConfiguration(
        enabled: true,
        delays: {f.id('blue-a'): 1},
        maxPending: 2,
        cancellationLimit: 1,
        cancellationConsumesMove: true,
      ),
    );
    state = move(state, 'blue-a', crossing('b')).state;
    state = move(state, 'blue-a', CargoDestination.ship(f.id('ship-b'))).state;
    expect(state.futureMoves.pending.single.areaId, f.id('b'));
    f.unchanged(state, move(state, 'blue-a', crossing('a')));
    final result = f.engine.execute(
      state,
      WaitFutureMove(
        sessionId: state.sessionId,
        expectedVersion: state.version,
      ),
    );
    applied(result);
    expect(
      result.state.transfer.locate(f.id('blue-a'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(result.state.transfer.consequence!.cargo, isEmpty);
    integrity(result.state);
  });

  test('Direct delayed area loading is rejected until that product policy is defined', () {
    final state = setup(
      policy: AreaTransferPolicy.direct,
      future: FutureMoveConfiguration(
        enabled: true,
        delays: {f.id('blue-a'): 1},
        maxPending: 1,
        cancellationLimit: 0,
      ),
    );
    final result = move(state, 'blue-a', crossing('b', ship: 'ship-b'));
    f.unchanged(state, result);
    expect(
      result.transfer!.issue,
      CargoTransferIssue.delayedAreaTransferUnsupported,
    );
  });

  test(
    'Checkpoint restores both point ownership and independent depot contents',
    () {
      var state = setup(
        shared: false,
        checkpoint: CheckpointPolicy(
          restoreLimit: 1,
          authorize: (_, _, moves) => moves,
        ),
      );
      final checkpoint = f.engine.execute(
        state,
        CreateCheckpoint(
          sessionId: state.sessionId,
          expectedVersion: state.version,
        ),
      );
      state = move(checkpoint.state, 'blue-a', crossing('b')).state;
      state = move(
        state,
        'blue-b',
        CargoDestination.ship(f.id('ship-b')),
      ).state;
      state = move(
        state,
        'blue-b',
        CargoDestination.storage(f.id('storage-b')),
        areaId: 'b',
      ).state;
      final result = f.engine.execute(
        state,
        RestoreCheckpoint(
          sessionId: state.sessionId,
          expectedVersion: state.version,
          checkpoint: checkpoint.checkpoint!,
        ),
      );
      applied(result);
      expect(
        result.state.transfer.consequence,
        same(checkpoint.state.transfer.consequence),
      );
      expect(result.state.transfer.remainingRetrievals, 1);
      expect(result.state.undoRemaining, 2);
      expect(
        result.state.transfer.locate(f.id('blue-a'))!.kind,
        CargoLocationKind.activeWagon,
      );
      integrity(result.state);
    },
  );

  test('A crossing-only legal move prevents early loss and held cargo prevents early win', () {
    var state = setup(
      a: [f.cargo('blue-a', color: 'blue')],
      b: [],
      capacity: 1,
      storedA: [f.cargo('blocked-blue', color: 'blue')],
    );
    expect(f.queries.legalMoves(state).areaTransfers, greaterThan(0));
    expect(state.isTerminal, isFalse);
    state = move(state, 'blue-a', crossing('b')).state;
    expect(state.outcome!.shippedCargoCount, 0);
    expect(state.outcome!.remainingCargoCount, 2);
    expect(state.isTerminal, isFalse);
  });

  test(
    'FIFO replacement inherits its dock access and departure blocks rewind',
    () {
      var state = setup(
        shipA: f.ship('ship-a', units: 1),
        queue: [f.ship('replacement', rule: 'blue-rule', units: 2)],
      );
      state = move(state, 'red-a', CargoDestination.ship(f.id('ship-a'))).state;
      expect(
        state.transfer.fleet.pointById(f.id('dock-a'))!.ship!.id,
        f.id('replacement'),
      );
      expect(
        f.queries.selectCargo(state, f.id('blue-a')).targets.single.shipId,
        f.id('replacement'),
      );
      f.unchanged(
        state,
        move(state, 'blue-b', CargoDestination.ship(f.id('replacement'))),
      );
      f.unchanged(
        state,
        f.engine.execute(
          state,
          UndoCommand(
            sessionId: state.sessionId,
            expectedVersion: state.version,
          ),
        ),
      );
    },
  );

  test(
    'Equivalent area sequences produce deterministic states and ordered events',
    () {
      List<String> run() {
        var state = setup();
        final events = <String>[];
        for (final (cargo, target) in [
          ('blue-a', crossing('b')),
          ('blue-a', CargoDestination.ship(f.id('ship-b'))),
          ('red-a', crossing('b')),
        ]) {
          final result = move(state, cargo, target);
          applied(result);
          state = result.state;
          integrity(state);
          events.addAll(
            result.events.map((e) => '${e.kind}/${e.subjectId}/${e.value}'),
          );
        }
        return events;
      }

      expect(run(), run());
    },
  );
}
