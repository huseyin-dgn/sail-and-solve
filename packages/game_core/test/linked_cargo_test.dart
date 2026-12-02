import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;

CargoContainer cargo(
  String name, {
  int units = 1,
  num weight = 1,
  String color = 'red',
  String category = 'tools',
  Iterable<EntityId> features = const [],
}) => CargoContainer(
  id: f.id(name),
  size: CargoSize(
    id: f.id('size-$units-$weight'),
    capacityUnits: units,
    weight: weight,
  ),
  properties: CargoProperties(
    colorId: f.id(color),
    categoryId: f.id(category),
    featureIds: features,
  ),
);
LinkedCargoGroup group({
  List<String> members = const ['a', 'b'],
  String name = 'g',
  String wagon = 'wagon',
  int? delay,
}) => LinkedCargoGroup(
  id: f.id(name),
  memberIds: members.map(f.id),
  initialWagonId: f.id(wagon),
  rules: LinkedCargoRules(colorId: f.id('red'), categoryId: f.id('tools')),
  delayTurns: delay,
);
const cost = LinkedCargoCost(consumeMove: true, advanceTurn: true);

GameState setup({
  List<CargoContainer>? items,
  List<LinkedCargoGroup>? groups,
  LinkedCargoCost? economy = cost,
  Ship? ship,
  Ship? second,
  Ship? third,
  List<Ship> queue = const [],
  List<WagonCargoAccess> access = const [],
  FutureMoveConfiguration? future,
  int? limit,
  int undo = 3,
  CheckpointPolicy? checkpoint,
  bool areas = false,
  List<MatchCondition>? conditions,
  TrainYard? yard,
}) {
  final initial = f.transfer(
    items: items ?? [cargo('a'), cargo('b'), cargo('loose')],
    trains: yard,
    a: ship ?? f.ship('s', units: 8),
    b: second,
    waiting: queue,
  );
  final trains =
      yard ??
      f.yard(items ?? [cargo('a'), cargo('b'), cargo('loose')], access: access);
  final fleet = third == null
      ? initial.fleet
      : ShipFleet(
          loadingPoints: initial.fleet.loadingPoints.map(
            (p) => p.id == f.id('dock-c') ? p.withShip(third) : p,
          ),
          queue: initial.fleet.queue,
        );
  final transfer = CargoTransferState(
    yard: trains,
    fleet: fleet,
    storage: initial.storage,
    remainingRetrievals: initial.remainingRetrievals,
    consequence: !areas
        ? null
        : ConsequenceCargoState(
            configuration: ConsequenceConfiguration(
              enabled: true,
              storagePolicy: ConsequenceStoragePolicy.shared,
              areas: [
                CargoArea(
                  id: f.id('area-a'),
                  trainIds: [f.id('train')],
                  loadingPointIds: [f.id('dock-a'), f.id('dock-b')],
                  storageId: initial.storage.id,
                  transferPointIds: [f.id('bridge')],
                ),
                CargoArea(
                  id: f.id('area-b'),
                  trainIds: [],
                  loadingPointIds: [f.id('dock-b'), f.id('dock-c')],
                  storageId: initial.storage.id,
                  transferPointIds: [f.id('bridge')],
                ),
              ],
              transferPoints: [
                AreaTransferPoint(
                  id: f.id('bridge'),
                  fromAreaId: f.id('area-a'),
                  toAreaId: f.id('area-b'),
                  direction: AreaTransferDirection.forward,
                  policy: AreaTransferPolicy.unlimitedHolding,
                  cost: const ConsequenceActionCost(
                    consumeMove: true,
                    advanceTurn: true,
                  ),
                  releaseCost: const ConsequenceActionCost(
                    consumeMove: true,
                    advanceTurn: true,
                  ),
                  releaseOrder: TransferReleaseOrder.any,
                  releaseTargets: TransferReleaseTargets.shipOrStorage,
                ),
              ],
            ),
          ),
  );
  final catalog = MatchingCatalog(
    colorIds: ['red', 'blue'].map(f.id),
    categoryIds: ['tools', 'fruit'].map(f.id),
    sizeIds: transfer.allCargo.map((c) => c.size.id).toSet(),
    featureIds: transfer.allCargo
        .expand((c) => c.properties.featureIds)
        .toSet(),
    conditions:
        conditions ??
        [
          MatchCondition(
            id: f.id('red-rule'),
            expression: ColorMatch(f.id('red')),
          ),
          MatchCondition(
            id: f.id('blue-rule'),
            expression: ColorMatch(f.id('blue')),
          ),
        ],
  );
  return f.start(
    GameState.initial(
      sessionId: f.id('linked-session'),
      configuration: GameConfiguration(
        id: f.id('linked-level'),
        mode: GameMode.journey,
        initialTransfer: transfer,
        matchingCatalog: catalog,
        groups: f.independent,
        linkedCargo: LinkedCargoConfiguration(
          enabled: true,
          groups: groups ?? [group()],
          cost: economy,
        ),
        futureMove: future,
        moveLimit: limit,
        undoLimit: undo,
        checkpointPolicy: checkpoint,
      ),
    ),
  );
}

TransferCargoGroup command(
  GameState state, {
  String groupId = 'g',
  Map<String, String>? targets,
  Map<EntityId, CargoAddress>? sources,
  String? area,
}) {
  final definition = state.configuration.linkedCargo!.group(f.id(groupId))!;
  return TransferCargoGroup(
    sessionId: state.sessionId,
    expectedVersion: state.version,
    transfer: LinkedCargoTransferCommand(
      groupId: definition.id,
      sources:
          sources ??
          {
            for (final id in definition.memberIds)
              id: state.transfer.locate(id)!.address,
          },
      assignments: targets == null
          ? {for (final id in definition.memberIds) id: f.id('s')}
          : {
              for (final entry in targets.entries)
                f.id(entry.key): f.id(entry.value),
            },
      areaId: area == null ? null : f.id(area),
    ),
  );
}

GameCommandResult send(
  GameState state, {
  Map<String, String>? targets,
  String groupId = 'g',
}) =>
    f.engine.execute(state, command(state, targets: targets, groupId: groupId));
void applied(GameCommandResult result) => expect(
  result.isApplied,
  isTrue,
  reason:
      '${result.issue}/${result.transfer?.linkedIssue}/${result.transfer?.issue}',
);
GameCommandResult wait(GameState state, {bool next = true}) => f.engine.execute(
  state,
  WaitFutureMove(
    sessionId: state.sessionId,
    expectedVersion: state.version,
    untilNext: next,
  ),
);
FutureMoveConfiguration future({
  Map<String, int> delays = const {},
  int max = 2,
}) => FutureMoveConfiguration(
  enabled: true,
  delays: {for (final entry in delays.entries) f.id(entry.key): entry.value},
  maxPending: max,
  cancellationLimit: 2,
  cancellationConsumesMove: true,
);
void integrity(GameState state) {
  final cargo = state.transfer.allCargo.toList();
  expect(cargo.length, state.configuration.initialCargoIds.length);
  expect(cargo.map((c) => c.id).toSet(), state.configuration.initialCargoIds);
  for (final operation in state.futureMoves.pending) {
    for (final member in operation.members) {
      expect(state.transfer.locate(member.cargoId)!.address, member.source);
      expect(
        state.transfer.fleet.pointById(member.pointId)!.ship!.id,
        member.shipId,
      );
    }
  }
}

void main() {
  test('Group definitions reject invalid counts, duplicate members and identity conflicts', () {
    for (final members in [
      <String>[],
      ['a'],
      ['a', 'a'],
      ['a', 'b', 'c', 'd'],
    ]) {
      expect(() => group(members: members), throwsArgumentError);
    }
    expect(
      () => LinkedCargoConfiguration(
        enabled: true,
        groups: [group(), group()],
        cost: cost,
      ),
      throwsArgumentError,
    );
    expect(
      () => LinkedCargoConfiguration(
        enabled: true,
        groups: [
          group(),
          group(name: 'other', members: ['b', 'loose']),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => LinkedCargoConfiguration(enabled: false, groups: [group()]),
      throwsArgumentError,
    );
    expect(
      () => setup(
        groups: [
          group(members: ['a', 'missing']),
        ],
      ),
      throwsArgumentError,
    );
  });

  test(
    'Initial source wagon and both explicit color/category rules are mandatory',
    () {
      expect(() => setup(groups: [group(wagon: 'other')]), throwsArgumentError);
      expect(
        () => setup(
          items: [
            cargo('a'),
            cargo('b', color: 'blue'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => setup(
          items: [
            cargo('a'),
            cargo('b', category: 'fruit'),
          ],
        ),
        throwsArgumentError,
      );
      final yard = f.yard(
        [cargo('a')],
        next: [
          Wagon(id: f.id('next'), cargo: [cargo('b')]),
        ],
      );
      expect(() => setup(yard: yard), throwsArgumentError);
    },
  );

  test('Different member delays require explicit common policy; invalid group delays reject', () {
    expect(() => group(delay: 0), throwsArgumentError);
    expect(() => group(delay: -1), throwsArgumentError);
    expect(() => setup(groups: [group(delay: 2)]), throwsArgumentError);
    expect(
      () => setup(future: future(delays: {'a': 1, 'b': 2})),
      throwsArgumentError,
    );
    expect(
      () => setup(
        groups: [group(delay: 2)],
        future: future(),
        economy: const LinkedCargoCost(consumeMove: false, advanceTurn: true),
      ),
      throwsArgumentError,
    );
    expect(
      () => setup(
        groups: [group(delay: 2)],
        future: future(),
        economy: const LinkedCargoCost(consumeMove: true, advanceTurn: false),
      ),
      throwsArgumentError,
    );
  });

  test('Two and three members load atomically with one configured move and train flow', () {
    for (final count in [2, 3]) {
      final members = ['a', 'b', if (count == 3) 'c'];
      final state = setup(
        items: members.map(cargo).toList(),
        groups: [group(members: members)],
      );
      final result = send(state);
      applied(result);
      expect(result.movesConsumed, 1);
      expect(result.turnsAdvanced, 1);
      expect(result.transfer!.groupSources.length, count);
      expect(result.transfer!.groupDestinations.length, count);
      expect(
        result.events.where((e) => e.kind == GameEventKind.cargoMoved).length,
        count,
      );
      expect(
        result.events
            .where((e) => e.kind == GameEventKind.wagonDeparted)
            .length,
        1,
      );
      expect(
        result.state.transfer.fleet.activeShips.single.loadedCargo.map(
          (c) => c.id,
        ),
        members.map(f.id),
      );
      expect(
        f.queries.snapshot(result.state).linkedGroups.single.status,
        LinkedCargoStatus.loaded,
      );
      integrity(result.state);
    }
  });

  test(
    'One accessible member cannot move when its partner has multiple blockers',
    () {
      var state = setup(
        items: [cargo('a'), cargo('b'), cargo('c'), cargo('d')],
        access: [
          WagonCargoAccess(
            cargoId: f.id('b'),
            blockedBy: [f.id('c'), f.id('d')],
          ),
        ],
      );
      expect(f.queries.linkedGroup(state, f.id('g')).blockedMemberIds, [
        f.id('b'),
      ]);
      f.unchanged(state, send(state));
      for (final id in ['c', 'd']) {
        state = f.engine
            .execute(state, f.move(state, id, CargoDestination.ship(f.id('s'))))
            .state;
        if (id == 'c')
          expect(f.queries.linkedGroup(state, f.id('g')).canMove, isFalse);
      }
      expect(f.queries.linkedGroup(state, f.id('g')).canMove, isTrue);
      applied(send(state));
    },
  );

  test('Group-internal physical blockers are never implicitly removed', () {
    final state = setup(
      access: [
        WagonCargoAccess(cargoId: f.id('a'), blockedBy: [f.id('b')]),
      ],
    );
    final options = f.queries.linkedGroup(state, f.id('g'));
    expect(options.decision, LinkedCargoDecision.blocked);
    f.unchanged(state, send(state));
    f.unchanged(
      state,
      f.engine.execute(
        state,
        f.move(state, 'b', CargoDestination.ship(f.id('s'))),
      ),
    );
  });

  test('All individual routes reject linked members despite an independent callback', () {
    final state = setup(areas: true, future: future(delays: {'a': 1, 'b': 1}));
    for (final target in [
      CargoDestination.ship(f.id('s')),
      CargoDestination.storage(f.id('storage')),
      CargoDestination.areaTransfer(
        pointId: f.id('bridge'),
        targetAreaId: f.id('area-b'),
      ),
    ]) {
      f.unchanged(
        state,
        f.engine.execute(
          state,
          f.move(state, 'a', target, confirm: true, version: state.version),
        ),
      );
    }
    expect(state.futureMoves.pending, isEmpty);
    final loaded = send(state).state;
    final complete = wait(loaded).state;
    f.unchanged(
      complete,
      f.engine.execute(
        complete,
        f.move(
          complete,
          'a',
          CargoDestination.storage(f.id('storage')),
          version: complete.version,
        ),
      ),
    );
    expect(complete.transfer.remainingRetrievals, 2);
  });

  test('Combined capacity excludes same-ship overload while offering valid split distributions', () {
    final state = setup(
      items: [cargo('a', units: 2), cargo('b', units: 2)],
      ship: f.ship('s', units: 3),
      second: f.ship('other', units: 3),
    );
    final options = f.queries.linkedGroup(state, f.id('g'));
    expect(options.decision, LinkedCargoDecision.choice);
    expect(options.distributions.length, 2);
    f.unchanged(state, send(state));
    final result = send(state, targets: {'a': 's', 'b': 'other'});
    applied(result);
    expect(
      result.state.transfer.fleet.pointForShip(f.id('s'))!.ship!.usedCapacity,
      2,
    );
    expect(
      result.state.transfer.fleet
          .pointForShip(f.id('other'))!
          .ship!
          .usedCapacity,
      2,
    );
    integrity(result.state);
  });

  test(
    'Combined weight rejects a distribution whose members fit separately',
    () {
      final state = setup(
        items: [cargo('a', weight: 2), cargo('b', weight: 2)],
        ship: f.ship('s', weight: 3),
        second: f.ship('other', weight: 3),
      );
      expect(f.queries.linkedGroup(state, f.id('g')).distributions.length, 2);
      f.unchanged(state, send(state));
      applied(send(state, targets: {'a': 'other', 'b': 's'}));
    },
  );

  test(
    'At most 27 combinations are enumerated in member-ID and point-ID order',
    () {
      final state = setup(
        items: [cargo('a'), cargo('b'), cargo('c')],
        groups: [
          group(members: ['c', 'a', 'b']),
        ],
        ship: f.ship('s', units: 8),
        second: f.ship('second', units: 8),
        third: f.ship('third', units: 8),
      );
      final options = f.queries.linkedGroup(state, f.id('g'));
      expect(options.distributions.length, 27);
      expect(options.group!.memberIds, ['a', 'b', 'c'].map(f.id));
      expect(options.distributions.first.assignments.values, [
        f.id('s'),
        f.id('s'),
        f.id('s'),
      ]);
      expect(options.distributions.last.assignments.values, [
        f.id('third'),
        f.id('third'),
        f.id('third'),
      ]);
      expect(state.turn, 0);
    },
  );

  test('Incomplete or extraneous distribution and changed source maps reject atomically', () {
    final state = setup();
    f.unchanged(state, send(state, targets: {'a': 's'}));
    f.unchanged(
      state,
      send(state, targets: {'a': 's', 'b': 's', 'loose': 's'}),
    );
    f.unchanged(state, send(state, targets: {'a': 's', 'b': 'missing'}));
    f.unchanged(
      state,
      f.engine.execute(
        state,
        command(
          state,
          sources: {f.id('a'): state.transfer.locate(f.id('a'))!.address},
        ),
      ),
    );
    f.unchanged(
      state,
      f.engine.execute(
        state,
        command(
          state,
          sources: {
            f.id('a'): CargoAddress(CargoLocationKind.storage, f.id('storage')),
            f.id('b'): state.transfer.locate(f.id('b'))!.address,
          },
        ),
      ),
    );
  });

  test(
    'Session/version gates reject stale, foreign and paused group commands',
    () {
      var state = setup();
      final old = command(state);
      state = f.engine
          .execute(
            state,
            f.move(state, 'loose', CargoDestination.ship(f.id('s'))),
          )
          .state;
      f.unchanged(state, f.engine.execute(state, old));
      f.unchanged(
        state,
        f.engine.execute(
          state,
          TransferCargoGroup(
            sessionId: f.id('foreign'),
            expectedVersion: state.version,
            transfer: old.transfer,
          ),
        ),
      );
      state = f.engine
          .execute(
            state,
            PauseGame(
              sessionId: state.sessionId,
              expectedVersion: state.version,
            ),
          )
          .state;
      f.unchanged(state, send(state));
    },
  );

  test(
    'Late per-member matching failure rolls the entire private proposal back',
    () {
      final state = setup(items: [cargo('a'), cargo('b')]);
      final transfers = CargoTransfers(
        linked: state.configuration.linkedCargo,
        groups: f.independent,
        matching: (ship, cargo) =>
            cargo.id == f.id('b') && ship.loadedCargo.isNotEmpty
            ? CargoMatchingDecision.rejected
            : CargoMatchingDecision.accepted,
      );
      final result = transfers.executeGroup(
        state.transfer,
        command(state).transfer,
      );
      expect(result.isExecuted, isFalse);
      expect(result.state, same(state.transfer));
      expect(result.state.yard, same(state.transfer.yard));
      expect(result.state.fleet, same(state.transfer.fleet));
      expect(result.shipFlow, isNull);
      expect(result.trainFlow, isNull);
      integrity(state);
    },
  );

  test(
    'Simultaneous three-ship departures use point-ID order and FIFO once',
    () {
      final state = setup(
        items: [cargo('a'), cargo('b'), cargo('c')],
        groups: [
          group(members: ['a', 'b', 'c']),
        ],
        ship: f.ship('s', units: 1),
        second: f.ship('second', units: 1),
        third: f.ship('third', units: 1),
        queue: [f.ship('next-1'), f.ship('next-2'), f.ship('next-3')],
      );
      final result = send(
        state,
        targets: {'a': 'third', 'b': 'second', 'c': 's'},
      );
      applied(result);
      expect(
        result.events
            .where((e) => e.kind == GameEventKind.shipDeparted)
            .map((e) => e.subjectId),
        ['s', 'second', 'third'].map(f.id),
      );
      expect(
        result.state.transfer.fleet.loadingPoints.map((p) => p.ship!.id),
        ['next-1', 'next-2', 'next-3'].map(f.id),
      );
      expect(result.state.status, GameSessionStatus.won);
      expect(
        result.events.where((e) => e.kind == GameEventKind.gameWon).length,
        1,
      );
      expect(result.state.outcome!.shippedCargoCount, 3);
      integrity(result.state);
    },
  );

  test('One departing ship applies a barrier to the entire split group', () {
    final state = setup(
      ship: f.ship('s', units: 1),
      second: f.ship('other', units: 5),
    );
    final result = send(state, targets: {'a': 's', 'b': 'other'});
    applied(result);
    expect(result.preventsUndo, isTrue);
    f.unchanged(
      result.state,
      f.engine.execute(
        result.state,
        UndoCommand(
          sessionId: state.sessionId,
          expectedVersion: result.state.version,
        ),
      ),
    );
    expect(
      f.queries.snapshot(result.state).linkedGroups.single.status,
      LinkedCargoStatus.loaded,
    );
  });

  test('Delayed group reserves and locks all targets in one shared pending operation', () {
    final state = setup(
      groups: [group(delay: 2)],
      future: future(),
      second: f.ship('other'),
    );
    final result = send(state, targets: {'a': 's', 'b': 'other'});
    applied(result);
    final next = result.state, pending = next.futureMoves.pending.single;
    expect(next.transfer, same(state.transfer));
    expect(pending.groupId, f.id('g'));
    expect(pending.members.length, 2);
    expect(pending.completionTurn, 3);
    expect(next.futureMoves.isLocked(f.id('a')), isTrue);
    expect(next.futureMoves.isLocked(f.id('b')), isTrue);
    expect(next.futureMoves.reservations[f.id('s')]!.capacity, 1);
    expect(next.futureMoves.reservations[f.id('other')]!.weight, 1);
    expect(
      f.queries.snapshot(next).linkedGroups.single.status,
      LinkedCargoStatus.pending,
    );
    expect(
      result.events.where((e) => e.kind == GameEventKind.cargoMoved),
      isEmpty,
    );
    f.unchanged(next, send(next, targets: {'a': 's', 'b': 'other'}));
    integrity(next);
  });

  test('Group reservations sum same-target units and reject competing normal loads', () {
    var state = setup(
      items: [cargo('a'), cargo('b'), cargo('loose', units: 2)],
      groups: [group(delay: 3)],
      future: future(),
      ship: f.ship('s', units: 3),
    );
    state = send(state).state;
    expect(state.futureMoves.reservations[f.id('s')]!.capacity, 2);
    f.unchanged(
      state,
      f.engine.execute(
        state,
        f.move(
          state,
          'loose',
          CargoDestination.ship(f.id('s')),
          version: state.version,
        ),
      ),
    );
    integrity(state);
  });

  test('Normal commands advance group time and every member completes on exactly the due turn', () {
    var state = setup(
      items: [cargo('a'), cargo('b'), cargo('c'), cargo('d')],
      groups: [group(delay: 2)],
      future: future(),
    );
    state = send(state).state;
    state = f.engine
        .execute(
          state,
          f.move(
            state,
            'c',
            CargoDestination.ship(f.id('s')),
            version: state.version,
          ),
        )
        .state;
    expect(state.futureMoves.pending.length, 1);
    expect(
      state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeWagon,
    );
    final result = f.engine.execute(
      state,
      f.move(
        state,
        'd',
        CargoDestination.ship(f.id('s')),
        version: state.version,
      ),
    );
    applied(result);
    expect(result.state.turn, 3);
    expect(result.movesConsumed, 1);
    expect(result.state.futureMoves.pending, isEmpty);
    expect(
      result.state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(
      result.state.transfer.locate(f.id('b'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(
      result.events
          .where((e) => e.kind == GameEventKind.futureMoveCompleted)
          .length,
      1,
    );
    expect(result.transfers.length, 2);
    integrity(result.state);
  });

  test('Common explicit delay overrides differing member data without min/max inference', () {
    final state = send(
      setup(
        groups: [group(delay: 4)],
        future: future(delays: {'a': 1, 'b': 9}),
      ),
    ).state;
    expect(state.futureMoves.pending.single.completionTurn, 5);
    final result = wait(state);
    applied(result);
    expect(result.state.turn, 5);
    expect(result.movesConsumed, 4);
    expect(result.state.futureMoves.reservations, isEmpty);
  });

  test('Equal configured member delays share one common completion and pending slot', () {
    final state = send(
      setup(future: future(delays: {'a': 2, 'b': 2, 'loose': 3}, max: 1)),
    ).state;
    expect(state.futureMoves.pending.length, 1);
    expect(state.futureMoves.pending.single.members.length, 2);
    f.unchanged(
      state,
      f.engine.execute(
        state,
        f.move(
          state,
          'loose',
          CargoDestination.ship(f.id('s')),
          version: state.version,
        ),
      ),
    );
    applied(wait(state));
  });

  test('Cancel releases every group reservation once and leaves every source in place', () {
    final state = send(setup(groups: [group(delay: 2)], future: future()))
        .state;
    final operation = state.futureMoves.pending.single;
    final cancel = CancelFutureMove(
      sessionId: state.sessionId,
      expectedVersion: state.version,
      operationId: operation.id,
    );
    final result = f.engine.execute(state, cancel);
    applied(result);
    expect(result.state.transfer, same(state.transfer));
    expect(result.state.futureMoves.reservations, isEmpty);
    expect(result.state.futureMoves.isLocked(f.id('a')), isFalse);
    expect(result.state.futureMoves.isLocked(f.id('b')), isFalse);
    expect(result.state.futureMoves.cancellationsRemaining, 1);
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
    f.unchanged(
      state,
      f.engine.execute(
        state,
        CancelFutureMove(
          sessionId: state.sessionId,
          expectedVersion: state.version,
          operationId: f.id('a'),
        ),
      ),
    );
    applied(send(result.state));
  });

  test('Linked sources retain blockers until actual completion and never partially open a dependent', () {
    var state = setup(
      items: [cargo('a'), cargo('b'), cargo('under'), cargo('outside')],
      groups: [group(delay: 1)],
      future: future(),
      access: [
        WagonCargoAccess(
          cargoId: f.id('under'),
          blockedBy: [f.id('a'), f.id('b'), f.id('outside')],
        ),
      ],
    );
    state = send(state).state;
    expect(state.transfer.locate(f.id('under'))!.blockingCargoIds.length, 3);
    final result = wait(state);
    applied(result);
    expect(result.state.transfer.locate(f.id('under'))!.blockingCargoIds, [
      f.id('outside'),
    ]);
    expect(result.state.transfer.locate(f.id('under'))!.isAccessible, isFalse);
    expect(
      result.events.where(
        (e) =>
            e.kind == GameEventKind.cargoOpened && e.subjectId == f.id('under'),
      ),
      isEmpty,
    );
  });

  test('Two pending groups completing together keep deterministic sequence and one final flow', () {
    var state = setup(
      items: [cargo('a'), cargo('b'), cargo('c'), cargo('d')],
      groups: [
        group(delay: 2),
        group(name: 'h', members: ['c', 'd'], delay: 1),
      ],
      ship: f.ship('s', units: 4),
      future: future(),
    );
    state = send(state).state;
    state = send(state, groupId: 'h').state;
    final operations = state.futureMoves.pending;
    final result = wait(state);
    applied(result);
    expect(
      result.events
          .where((e) => e.kind == GameEventKind.futureMoveCompleted)
          .map((e) => e.subjectId),
      operations.map((p) => p.id),
    );
    expect(
      result.events.where((e) => e.kind == GameEventKind.shipDeparted).length,
      1,
    );
    expect(result.state.status, GameSessionStatus.won);
    expect(result.state.futureMoves.pending, isEmpty);
    integrity(result.state);
  });

  test('A completed group operation cannot complete or be cancelled a second time', () {
    final initial = setup(groups: [group(delay: 1)], future: future());
    final scheduled = send(initial).state;
    // The actual GameEngine catalog is immutable; the domain atomic executor is
    // separately tested above for a late per-member checker rejection.
    final result = wait(scheduled);
    applied(result);
    expect(result.transfer!.groupDestinations.length, 2);
    expect(
      result.state.futureMoves.operations.single.status,
      PendingTransferStatus.completed,
    );
    f.unchanged(
      result.state,
      f.engine.execute(
        result.state,
        CancelFutureMove(
          sessionId: result.state.sessionId,
          expectedVersion: result.state.version,
          operationId: scheduled.futureMoves.pending.single.id,
        ),
      ),
    );
  });

  test('Consequence filters all group distributions and blocks individual area bypass', () {
    final state = setup(
      areas: true,
      second: f.ship('second'),
      third: f.ship('third'),
    );
    final options = f.queries.linkedGroup(
      state,
      f.id('g'),
      areaId: f.id('area-a'),
    );
    expect(options.distributions.length, 4);
    expect(
      options.distributions.every(
        (d) => !d.assignments.values.contains(f.id('third')),
      ),
      isTrue,
    );
    f.unchanged(state, send(state, targets: {'a': 's', 'b': 'third'}));
    f.unchanged(
      state,
      f.engine.execute(
        state,
        f.move(
          state,
          'a',
          CargoDestination.areaTransfer(
            pointId: f.id('bridge'),
            targetAreaId: f.id('area-b'),
          ),
          version: state.version,
        ),
      ),
    );
    applied(send(state, targets: {'a': 's', 'b': 'second'}));
  });

  test('Group undo restores all members and dependents together with monotonic version', () {
    final state = setup(
      items: [cargo('a'), cargo('b'), cargo('loose')],
      access: [
        WagonCargoAccess(
          cargoId: f.id('loose'),
          blockedBy: [f.id('a'), f.id('b')],
        ),
      ],
    );
    final moved = send(state).state;
    expect(moved.transfer.locate(f.id('loose'))!.isAccessible, isTrue);
    final result = f.engine.execute(
      moved,
      UndoCommand(sessionId: state.sessionId, expectedVersion: moved.version),
    );
    applied(result);
    expect(result.state.transfer, same(state.transfer));
    expect(result.state.undoRemaining, 2);
    expect(result.state.movesUsed, 0);
    expect(result.state.turn, 0);
    expect(result.state.version, greaterThan(moved.version));
    expect(
      result.state.transfer.locate(f.id('loose'))!.blockingCargoIds.toSet(),
      {f.id('a'), f.id('b')},
    );
    integrity(result.state);
  });

  test('Checkpoint restores a group transaction and following ordinary move without duplication', () {
    var state = setup(
      checkpoint: CheckpointPolicy(
        restoreLimit: 1,
        authorize: (_, _, count) => count,
      ),
    );
    final checkpoint = f.engine.execute(
      state,
      CreateCheckpoint(
        sessionId: state.sessionId,
        expectedVersion: state.version,
      ),
    );
    state = send(checkpoint.state).state;
    state = f.engine
        .execute(
          state,
          f.move(
            state,
            'loose',
            CargoDestination.ship(f.id('s')),
            version: state.version,
          ),
        )
        .state;
    final result = f.engine.execute(
      state,
      RestoreCheckpoint(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        checkpoint: checkpoint.checkpoint!,
      ),
    );
    applied(result);
    expect(result.state.transfer, same(checkpoint.state.transfer));
    expect(result.state.undoRemaining, 1);
    expect(
      f.queries.snapshot(result.state).linkedGroups.single.status,
      LinkedCargoStatus.available,
    );
    integrity(result.state);
  });

  test(
    'Pending group respects the existing Future Move undo/checkpoint barrier',
    () {
      final state = send(
        setup(
          groups: [group(delay: 2)],
          future: future(),
          checkpoint: CheckpointPolicy(
            restoreLimit: 1,
            authorize: (_, _, count) => count,
          ),
        ),
      ).state;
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
      f.unchanged(
        state,
        f.engine.execute(
          state,
          CreateCheckpoint(
            sessionId: state.sessionId,
            expectedVersion: state.version,
          ),
        ),
      );
      expect(state.undoRemaining, 3);
      integrity(state);
    },
  );

  for (final consumeMove in [false, true]) {
    for (final advanceTurn in [false, true]) {
      test(
        'Explicit immediate cost $consumeMove/$advanceTurn and whole undo',
        () {
          final before = setup(
            economy: LinkedCargoCost(
              consumeMove: consumeMove,
              advanceTurn: advanceTurn,
            ),
          );
          final result = send(before);
          applied(result);
          expect(result.state.movesUsed, consumeMove ? 1 : 0);
          expect(result.state.turn, advanceTurn ? 1 : 0);
          final undone = f.engine.execute(
            result.state,
            UndoCommand(
              sessionId: result.state.sessionId,
              expectedVersion: result.state.version,
            ),
          );
          applied(undone);
          expect(undone.state.transfer, same(before.transfer));
          integrity(undone.state);
        },
      );
    }
  }

  test('Partial individual eligibility is not a legal group move or a depot escape', () {
    final state = setup(
      items: [cargo('a'), cargo('b')],
      ship: f.ship('s', units: 1),
      undo: 0,
    );
    expect(f.queries.legalMoves(state).linkedGroups, 0);
    expect(f.queries.legalMoves(state).wagonToShip, 0);
    expect(f.queries.legalMoves(state).wagonToStorage, 0);
    expect(state.status, GameSessionStatus.lost);
  });

  test('Missing group cost stays incomplete rather than inventing a free move or loss', () {
    final state = setup(
      items: [cargo('a'), cargo('b')],
      economy: null,
      undo: 0,
    );
    expect(state.status, GameSessionStatus.active);
    expect(state.outcome!.kind, GameOutcomeKind.incomplete);
    f.unchanged(state, send(state));
  });

  test('A pending-only group remains playable and can win on the final budget turn', () {
    var state = setup(
      items: [cargo('a'), cargo('b')],
      groups: [group(delay: 2)],
      future: future(),
      ship: f.ship('s', units: 2),
      limit: 3,
      undo: 0,
    );
    state = send(state).state;
    expect(state.outcome!.kind, GameOutcomeKind.canContinue);
    expect(state.outcome!.shippedCargoCount, 0);
    final result = wait(state);
    applied(result);
    expect(result.state.status, GameSessionStatus.won);
    expect(result.state.movesUsed, 3);
    expect(result.state.outcome!.shippedCargoCount, 2);
  });

  test(
    'Repeated group choices are read-only and sequences are deterministic',
    () {
      List<String> run() {
        final state = setup(second: f.ship('other'));
        final options = f.queries.linkedGroup(state, f.id('g'));
        expect(options.distributions.length, 4);
        expect(
          f.queries
              .linkedGroup(state, f.id('g'))
              .distributions
              .map((d) => d.assignments),
          options.distributions.map((d) => d.assignments),
        );
        expect(state.turn, 0);
        final result = send(state, targets: {'a': 'other', 'b': 's'});
        applied(result);
        integrity(result.state);
        return result.events
            .map((e) => '${e.kind}/${e.subjectId}/${e.ownerId}/${e.value}')
            .toList();
      }

      expect(run(), run());
    },
  );
}
