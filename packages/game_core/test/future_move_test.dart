import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;

GameState setup({
  List<CargoContainer>? items,
  Map<String, int> delays = const {'a': 2},
  int maxPending = 3,
  int cancellations = 2,
  bool? cancellationCost = true,
  int? limit,
  Ship? ship,
  List<Ship> queue = const [],
  TrainYard? yard,
  List<CargoContainer> stored = const [],
  CargoGroupCheck? groups,
  CheckpointPolicy? checkpoint,
}) {
  final configuration = GameConfiguration(
    id: f.id('future-level'),
    mode: GameMode.journey,
    initialTransfer: f.transfer(
      items: items ?? [f.cargo('a'), f.cargo('b'), f.cargo('c')],
      trains: yard,
      a: ship ?? f.ship('s', units: 6),
      waiting: queue,
      stored: stored,
    ),
    matchingCatalog: f.catalog(),
    moveLimit: limit,
    undoLimit: 5,
    checkpointPolicy: checkpoint,
    groups: groups ?? f.independent,
    futureMove: FutureMoveConfiguration(
      enabled: true,
      delays: {
        for (final entry in delays.entries) f.id(entry.key): entry.value,
      },
      maxPending: maxPending,
      cancellationLimit: cancellations,
      cancellationConsumesMove: cancellationCost,
    ),
  );
  return f.start(
    GameState.initial(
      sessionId: f.id('future-session'),
      configuration: configuration,
    ),
  );
}

GameCommandResult send(GameState state, String cargo, {String target = 's'}) =>
    f.engine.execute(
      state,
      f.move(
        state,
        cargo,
        CargoDestination.ship(f.id(target)),
        version: state.version,
      ),
    );
GameCommandResult wait(GameState state, {bool next = false}) =>
    f.engine.execute(
      state,
      WaitFutureMove(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        untilNext: next,
      ),
    );
GameCommandResult cancel(GameState state, [EntityId? operation]) =>
    f.engine.execute(
      state,
      CancelFutureMove(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        operationId: operation ?? state.futureMoves.pending.first.id,
      ),
    );
void applied(GameCommandResult result) => expect(
  result.isApplied,
  isTrue,
  reason: '${result.issue}/${result.transfer?.issue}',
);
void integrity(GameState state) {
  final cargo = state.transfer.allCargo.toList();
  expect(cargo.length, state.configuration.initialCargoIds.length);
  expect(cargo.map((c) => c.id).toSet(), state.configuration.initialCargoIds);
  for (final operation in state.futureMoves.pending) {
    expect(state.transfer.locate(operation.cargoId)!.address, operation.source);
    expect(
      state.transfer.fleet.pointById(operation.pointId)!.ship!.id,
      operation.shipId,
    );
  }
}

void main() {
  for (final bothDelayed in [true, false]) {
    test(
      'Same-turn FIFO uses point order for delayed/normal loads: $bothDelayed',
      () {
        var state = f.start(
          GameState.initial(
            sessionId: f.id('simultaneous'),
            configuration: GameConfiguration(
              id: f.id('two-ships'),
              mode: GameMode.journey,
              initialTransfer: f.transfer(
                items: [f.cargo('a'), f.cargo('b')],
                a: f.ship('ship-a', units: 1),
                b: f.ship('ship-b', units: 1),
                waiting: [f.ship('first'), f.ship('second')],
              ),
              matchingCatalog: f.catalog(),
              groups: f.independent,
              futureMove: FutureMoveConfiguration(
                enabled: true,
                delays: {
                  f.id('b'): bothDelayed ? 2 : 1,
                  if (bothDelayed) f.id('a'): 1,
                },
                maxPending: 2,
                cancellationLimit: 0,
              ),
            ),
          ),
        );
        state = send(state, 'b', target: 'ship-b').state;
        final loaded = send(state, 'a', target: 'ship-a');
        applied(loaded);
        final result = bothDelayed ? wait(loaded.state) : loaded;
        applied(result);
        final departures = result.events
            .where((e) => e.kind == GameEventKind.shipDeparted)
            .toList();
        expect(departures.map((e) => e.subjectId), [
          f.id('ship-a'),
          f.id('ship-b'),
        ]);
        expect(
          result.state.transfer.fleet.pointById(f.id('dock-a'))!.ship!.id,
          f.id('first'),
        );
        expect(
          result.state.transfer.fleet.pointById(f.id('dock-b'))!.ship!.id,
          f.id('second'),
        );
        expect(result.state.outcome!.kind, GameOutcomeKind.won);
        expect(result.transfers.last.shipFlow!.departures.length, 2);
        integrity(result.state);
      },
    );
  }

  test('Pending storage top keeps LIFO and cannot be buried by a push', () {
    final state = send(
      setup(
        items: [f.cargo('b', color: 'blue')],
        stored: [f.cargo('a')],
        delays: {'a': 1},
        ship: f.ship('s', loaded: [f.cargo('loaded')]),
      ),
      'a',
    ).state;
    expect(state.transfer.storage.top!.id, f.id('a'));
    expect(
      f.queries.selectCargo(state, f.id('b')).issue,
      CargoTransferIssue.storagePending,
    );
    expect(
      f.queries.selectCargo(state, f.id('loaded')).issue,
      CargoTransferIssue.storagePending,
    );
    f.unchanged(
      state,
      f.engine.execute(
        state,
        f.move(
          state,
          'b',
          CargoDestination.storage(f.id('storage')),
          confirm: true,
          version: state.version,
        ),
      ),
    );
    final result = wait(state);
    applied(result);
    expect(result.state.transfer.storage.isEmpty, isTrue);
    expect(
      result.state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeShip,
    );
    integrity(result.state);
  });

  test(
    'Cancelling a blocker preserves its dependent and the other blockers',
    () {
      final state = send(
        setup(
          yard: f.yard(
            [f.cargo('a'), f.cargo('b'), f.cargo('c')],
            access: [
              WagonCargoAccess(
                cargoId: f.id('c'),
                blockedBy: [f.id('a'), f.id('b')],
              ),
            ],
          ),
        ),
        'a',
      ).state;
      final result = cancel(state);
      applied(result);
      expect(result.state.transfer.locate(f.id('c'))!.isAccessible, isFalse);
      expect(
        result.state.transfer.locate(f.id('c'))!.blockingCargoIds.toSet(),
        {f.id('a'), f.id('b')},
      );
      expect(
        result.events.where((e) => e.kind == GameEventKind.cargoOpened),
        isEmpty,
      );
    },
  );

  test('Checkpoint after cancellation preserves ledger and spent rights on restore', () {
    var state = cancel(
      send(
        setup(
          checkpoint: CheckpointPolicy(
            restoreLimit: 1,
            authorize: (_, _, moves) => moves,
          ),
        ),
        'a',
      ).state,
    ).state;
    final captured = f.engine.execute(
      state,
      CreateCheckpoint(
        sessionId: state.sessionId,
        expectedVersion: state.version,
      ),
    );
    state = send(captured.state, 'b').state;
    final result = f.engine.execute(
      state,
      RestoreCheckpoint(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        checkpoint: captured.checkpoint!,
      ),
    );
    applied(result);
    expect(result.state.futureMoves, same(captured.state.futureMoves));
    expect(result.state.futureMoves.cancellationsRemaining, 1);
    expect(
      result.state.transfer.locate(f.id('b'))!.kind,
      CargoLocationKind.activeWagon,
    );
    expect(result.state.version, greaterThan(state.version));
    expect(result.state.undoRemaining, 4);
    integrity(result.state);
  });

  test(
    'Explicit zero-move cancellation remains usable at exhausted move budget',
    () {
      final state = send(setup(limit: 1, cancellationCost: false), 'a').state;
      expect(state.status, GameSessionStatus.active);
      expect(f.queries.snapshot(state).futureMove.canWait, isFalse);
      expect(f.queries.snapshot(state).futureMove.canCancel, isTrue);
      final result = cancel(state);
      applied(result);
      expect(result.state.movesUsed, 1);
      expect(result.state.turn, 2);
      expect(result.state.futureMoves.pending, isEmpty);
      expect(result.state.outcome!.kind, GameOutcomeKind.lost);
    },
  );

  test('Future configuration rejects invalid economies and unknown cargo', () {
    for (final delay in [0, -1]) {
      expect(() => setup(delays: {'a': delay}), throwsArgumentError);
    }
    expect(() => setup(maxPending: 0), throwsArgumentError);
    expect(() => setup(maxPending: -1), throwsArgumentError);
    expect(() => setup(cancellations: -1), throwsArgumentError);
    expect(() => setup(delays: {'missing': 1}), throwsArgumentError);
    expect(
      () => FutureMoveConfiguration(
        enabled: false,
        delays: {f.id('a'): 1},
        maxPending: 0,
        cancellationLimit: 0,
      ),
      throwsArgumentError,
    );
  });

  test(
    'Schedule owns no cargo, consumes one turn, and delay starts after issue',
    () {
      final before = setup();
      final result = send(before, 'a');
      applied(result);
      final state = result.state, operation = state.futureMoves.pending.single;
      expect(state.transfer, same(before.transfer));
      expect(operation.issuedTurn, 1);
      expect(operation.completionTurn, 3);
      expect(operation.source, before.transfer.locate(f.id('a'))!.address);
      expect(operation.pointId, f.id('dock-a'));
      expect(operation.reservedCapacity, 1);
      expect(operation.reservedWeight, 1);
      expect(result.movesConsumed, 1);
      expect(result.turnsAdvanced, 1);
      expect(
        result.events.where((e) => e.kind == GameEventKind.cargoMoved),
        isEmpty,
      );
      expect(state.futureMoves.reservations[f.id('s')]!.capacity, 1);
      expect(before.futureMoves.pending, isEmpty);
      expect(
        () => state.futureMoves.operations.clear(),
        throwsUnsupportedError,
      );
      integrity(state);
    },
  );

  test('Zero-delay normal cargo keeps immediate behavior in mixed levels', () {
    final result = send(setup(), 'b');
    applied(result);
    expect(result.state.futureMoves.pending, isEmpty);
    expect(
      result.state.transfer.locate(f.id('b'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(result.movesConsumed, 1);
  });

  test('Duplicate scheduling and other routes cannot move locked cargo', () {
    final state = send(setup(), 'a').state;
    final duplicate = send(state, 'a');
    f.unchanged(state, duplicate);
    expect(duplicate.transfer!.issue, CargoTransferIssue.cargoPending);
    final stored = f.engine.execute(
      state,
      f.move(
        state,
        'a',
        CargoDestination.storage(f.id('storage')),
        version: state.version,
        confirm: true,
      ),
    );
    f.unchanged(state, stored);
    expect(
      f.queries.selectCargo(state, f.id('a')).issue,
      CargoTransferIssue.cargoPending,
    );
  });

  test('Invalid sources, matching and blocked cargo consume nothing', () {
    final yard = f.yard(
      [f.cargo('a'), f.cargo('b'), f.cargo('c', color: 'blue')],
      access: [
        WagonCargoAccess(cargoId: f.id('a'), blockedBy: [f.id('b')]),
      ],
    );
    final state = setup(yard: yard);
    f.unchanged(state, send(state, 'a'));
    f.unchanged(state, send(state, 'c'));
    f.unchanged(
      state,
      f.engine.execute(
        state,
        f.move(
          state,
          'b',
          CargoDestination.ship(f.id('s')),
          source: CargoAddress(CargoLocationKind.storage, f.id('storage')),
        ),
      ),
    );
    expect(state.futureMoves.reservations, isEmpty);
  });

  test('Pending limit rejects delayed cargo while allowing ordinary cargo', () {
    final state = send(
      setup(delays: {'a': 5, 'b': 5}, maxPending: 1),
      'a',
    ).state;
    final rejected = send(state, 'b');
    f.unchanged(state, rejected);
    expect(rejected.transfer!.issue, CargoTransferIssue.pendingLimitReached);
    applied(send(state, 'c'));
  });

  test(
    'Capacity reservations reject competing immediate and delayed loads',
    () {
      for (final delays in [
        const {'a': 3},
        const {'a': 3, 'b': 2},
      ]) {
        final state = send(
          setup(
            items: [f.cargo('a', units: 2), f.cargo('b', units: 2)],
            delays: delays,
            ship: f.ship('s', units: 3),
          ),
          'a',
        ).state;
        final result = send(state, 'b');
        f.unchanged(state, result);
        expect(
          result.transfer!.acceptance!.issues,
          contains(CargoAcceptanceIssue.insufficientCapacity),
        );
        expect(state.transfer.fleet.activeShips.single.usedCapacity, 0);
      }
    },
  );

  test('Weight reservations constrain matching targets and leave no partial changes', () {
    final state = send(
      setup(
        items: [f.cargo('a', weight: 3), f.cargo('b')],
        ship: f.ship('s', weight: 3),
      ),
      'a',
    ).state;
    final result = send(state, 'b');
    f.unchanged(state, result);
    expect(
      result.transfer!.acceptance!.issues,
      contains(CargoAcceptanceIssue.weightLimit),
    );
    expect(f.queries.snapshot(state).activeShips.single.reservedWeight, 3);
  });

  test(
    'Reserved target overshoot preserves the existing unresolved policy',
    () {
      var state = setup(
        items: [f.cargo('a'), f.cargo('b'), f.cargo('c')],
        ship: f.ship('s', units: 6, target: 2),
        delays: {'a': 4},
      );
      state = send(state, 'a').state;
      state = send(state, 'b').state;
      final rejected = send(state, 'c');
      f.unchanged(state, rejected);
      expect(rejected.transfer!.issue, CargoTransferIssue.acceptanceIncomplete);
      expect(state.transfer.fleet.departedShips, isEmpty);
    },
  );

  test('Normal moves advance time and completion uses no second move', () {
    var state = send(setup(), 'a').state;
    state = send(state, 'b').state;
    expect(state.turn, 2);
    expect(state.futureMoves.pending.single.completionTurn, 3);
    expect(
      state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeWagon,
    );
    final result = send(state, 'c');
    applied(result);
    expect(result.movesConsumed, 1);
    expect(result.turnsAdvanced, 1);
    expect(result.transfers.length, 2);
    expect(result.state.futureMoves.pending, isEmpty);
    expect(
      result.state.futureMoves.operations.single.status,
      PendingTransferStatus.completed,
    );
    expect(
      result.state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeShip,
    );
    integrity(result.state);
  });

  test(
    'Delay one completes on the next command, never its scheduling command',
    () {
      final scheduled = send(setup(delays: {'a': 1}), 'a').state;
      expect(scheduled.futureMoves.pending.single.completionTurn, 2);
      final result = wait(scheduled);
      applied(result);
      expect(result.state.turn, 2);
      expect(result.state.futureMoves.pending, isEmpty);
    },
  );

  test('Locked cargo keeps multiple blockers until each actually leaves', () {
    final yard = f.yard(
      [f.cargo('a'), f.cargo('b'), f.cargo('c')],
      access: [
        WagonCargoAccess(cargoId: f.id('c'), blockedBy: [f.id('a'), f.id('b')]),
      ],
    );
    var state = send(setup(yard: yard, delays: {'a': 1}), 'a').state;
    expect(state.transfer.locate(f.id('c'))!.blockingCargoIds.toSet(), {
      f.id('a'),
      f.id('b'),
    });
    state = wait(state).state;
    expect(state.transfer.locate(f.id('c'))!.isAccessible, isFalse);
    expect(state.transfer.locate(f.id('c'))!.blockingCargoIds, [f.id('b')]);
    final result = send(state, 'b');
    applied(result);
    expect(result.state.transfer.locate(f.id('c'))!.isAccessible, isTrue);
    expect(
      result.events
          .where((e) => e.kind == GameEventKind.cargoOpened)
          .single
          .subjectId,
      f.id('c'),
    );
  });

  test(
    'Same-turn completions use due turn then issuance order and depart once',
    () {
      var state = setup(
        items: [f.cargo('a'), f.cargo('b')],
        delays: {'a': 2, 'b': 1},
        ship: f.ship('s', units: 2),
        queue: [f.ship('replacement', units: 2)],
      );
      state = send(state, 'a').state;
      state = send(state, 'b').state;
      final operations = state.futureMoves.pending;
      expect(operations.map((p) => p.completionTurn).toSet(), {3});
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
      expect(
        result.state.transfer.fleet.departedShips.single.loadedCargo.map(
          (c) => c.id,
        ),
        [f.id('a'), f.id('b')],
      );
      expect(
        result.state.transfer.fleet.pointById(f.id('dock-a'))!.ship!.id,
        f.id('replacement'),
      );
      expect(result.state.status, GameSessionStatus.won);
      expect(
        result.events.where((e) => e.kind == GameEventKind.gameWon).length,
        1,
      );
      f.unchanged(result.state, wait(result.state));
      integrity(result.state);
    },
  );

  test('Jump wait consumes every turn and stops at next completion', () {
    final state = send(setup(delays: {'a': 4}), 'a').state;
    final result = wait(state, next: true);
    applied(result);
    expect(result.state.turn, 5);
    expect(result.movesConsumed, 4);
    expect(result.turnsAdvanced, 4);
    expect(result.state.movesUsed, 5);
    expect(result.state.futureMoves.pending, isEmpty);
    f.unchanged(result.state, wait(result.state));
  });

  test('Jump stops at budget without skipping or completing later cargo', () {
    final state = send(
      setup(delays: {'a': 4}, limit: 3, cancellations: 0),
      'a',
    ).state;
    final result = wait(state, next: true);
    applied(result);
    expect(result.state.turn, 3);
    expect(result.state.movesUsed, 3);
    expect(result.movesConsumed, 2);
    expect(result.state.status, GameSessionStatus.lost);
    expect(result.state.futureMoves.pending.length, 1);
    expect(
      result.events.where((e) => e.kind == GameEventKind.gameLost).length,
      1,
    );
    integrity(result.state);
  });

  test(
    'Completion on final budget turn wins before exhaustion is evaluated',
    () {
      final state = send(
        setup(
          items: [f.cargo('a')],
          delays: {'a': 2},
          limit: 3,
          ship: f.ship('s', units: 1),
        ),
        'a',
      ).state;
      expect(f.queries.outcome(state).kind, GameOutcomeKind.canContinue);
      final result = wait(state, next: true);
      expect(result.state.status, GameSessionStatus.won);
      expect(result.state.movesUsed, 3);
      expect(result.state.outcome!.shippedCargoCount, 1);
    },
  );

  test(
    'Pending-only levels remain playable and pending cargo is not shipped',
    () {
      final state = send(
        setup(items: [f.cargo('a')], ship: f.ship('s', units: 1)),
        'a',
      ).state;
      final view = f.queries.snapshot(state);
      expect(view.outcome.kind, GameOutcomeKind.canContinue);
      expect(view.outcome.shippedCargoCount, 0);
      expect(view.outcome.activeShipCargoCount, 0);
      expect(view.futureMove.canWait, isTrue);
      expect(view.accessibleCargo, isEmpty);
      expect(view.futureMove.remainingTurns(view.futureMove.pending.single), 2);
    },
  );

  test('Cancellation spends explicit rights, releases reservations, and advances time', () {
    final state = send(setup(), 'a').state;
    final result = cancel(state);
    applied(result);
    expect(result.state.turn, 2);
    expect(result.movesConsumed, 1);
    expect(result.state.futureMoves.cancellationsRemaining, 1);
    expect(result.state.futureMoves.pending, isEmpty);
    expect(result.state.futureMoves.reservations, isEmpty);
    expect(result.state.transfer, same(state.transfer));
    f.unchanged(
      result.state,
      cancel(result.state, state.futureMoves.pending.single.id),
    );
    applied(send(result.state, 'a'));
  });

  test(
    'Unknown cancellation cost and exhausted rights are safe rejections',
    () {
      for (final state in [
        send(setup(cancellationCost: null), 'a').state,
        send(setup(cancellations: 0), 'a').state,
      ]) {
        f.unchanged(state, cancel(state));
      }
    },
  );

  test('Explicit cancellation without move cost still advances one turn', () {
    final state = send(setup(cancellationCost: false), 'a').state;
    final result = cancel(state);
    applied(result);
    expect(result.movesConsumed, 0);
    expect(result.turnsAdvanced, 1);
    expect(result.state.movesUsed, 1);
  });

  test('Cancellation processes other due operations on its new turn', () {
    var state = send(setup(delays: {'a': 2, 'b': 4}), 'a').state;
    state = send(state, 'b').state;
    final result = cancel(state, state.futureMoves.pending.last.id);
    applied(result);
    expect(result.state.futureMoves.pending, isEmpty);
    expect(
      result.state.transfer.locate(f.id('a'))!.kind,
      CargoLocationKind.activeShip,
    );
    expect(
      result.state.transfer.locate(f.id('b'))!.kind,
      CargoLocationKind.activeWagon,
    );
    integrity(result.state);
  });

  test(
    'Failed revalidation releases reservation atomically without moving cargo',
    () {
      var independent = true;
      final state = send(
        setup(
          groups: (_) => independent
              ? CargoGroupStatus.independent
              : CargoGroupStatus.unknown,
        ),
        'a',
      ).state;
      independent = false;
      final result = wait(state, next: true);
      applied(result);
      expect(result.state.transfer, same(state.transfer));
      expect(
        result.state.futureMoves.operations.single.status,
        PendingTransferStatus.failed,
      );
      expect(result.state.futureMoves.reservations, isEmpty);
      expect(result.state.futureMoves.isLocked(f.id('a')), isFalse);
      expect(
        result.events
            .where((e) => e.kind == GameEventKind.futureMoveFailed)
            .length,
        1,
      );
      integrity(result.state);
    },
  );

  test('Pending snapshot blocks undo/checkpoint and old capability cannot cross barrier', () {
    var state = setup(
      checkpoint: CheckpointPolicy(
        restoreLimit: 2,
        authorize: (_, _, moves) => moves,
      ),
    );
    final capture = f.engine.execute(
      state,
      CreateCheckpoint(
        sessionId: state.sessionId,
        expectedVersion: state.version,
      ),
    );
    state = send(capture.state, 'a').state;
    f.unchanged(
      state,
      f.engine.execute(
        state,
        UndoCommand(sessionId: state.sessionId, expectedVersion: state.version),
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
    expect(state.undoRemaining, 5);
    final completed = wait(state, next: true).state;
    f.unchanged(
      completed,
      f.engine.execute(
        completed,
        RestoreCheckpoint(
          sessionId: completed.sessionId,
          expectedVersion: completed.version,
          checkpoint: capture.checkpoint!,
        ),
      ),
    );
    integrity(state);
    integrity(completed);
  });

  test('Ordinary undo after cancellation preserves spent cancellation rights and stale versions', () {
    var state = cancel(send(setup(), 'a').state).state;
    final old = f.move(
      state,
      'b',
      CargoDestination.ship(f.id('s')),
      version: state.version,
    );
    state = f.engine.execute(state, old).state;
    final result = f.engine.execute(
      state,
      UndoCommand(sessionId: state.sessionId, expectedVersion: state.version),
    );
    applied(result);
    expect(result.state.futureMoves.cancellationsRemaining, 1);
    expect(
      result.state.futureMoves.operations.single.status,
      PendingTransferStatus.cancelled,
    );
    expect(result.state.futureMoves.reservations, isEmpty);
    f.unchanged(result.state, f.engine.execute(result.state, old));
  });

  test('Wait is unavailable in ordinary and empty Future Move levels', () {
    final ordinary = f.start(
      f.initial(f.transfer(items: [f.cargo('a')], a: f.ship('s'))),
    );
    f.unchanged(ordinary, wait(ordinary));
    final empty = setup();
    f.unchanged(empty, wait(empty));
  });

  test('Future commands enforce session, version and pause gates', () {
    final state = send(setup(), 'a').state;
    f.unchanged(
      state,
      f.engine.execute(
        state,
        WaitFutureMove(
          sessionId: f.id('foreign'),
          expectedVersion: state.version,
        ),
      ),
    );
    f.unchanged(
      state,
      f.engine.execute(
        state,
        WaitFutureMove(
          sessionId: state.sessionId,
          expectedVersion: state.version - 1,
        ),
      ),
    );
    final paused = f.engine
        .execute(
          state,
          PauseGame(sessionId: state.sessionId, expectedVersion: state.version),
        )
        .state;
    f.unchanged(paused, wait(paused));
    f.unchanged(paused, cancel(paused));
    expect(paused.futureMoves, same(state.futureMoves));
  });

  test('Identical command sequences preserve manifests, counters and event ordering', () {
    List<String> run() {
      var state = setup(delays: {'a': 2, 'b': 1}, ship: f.ship('s', units: 3));
      final events = <String>[];
      for (final action in <GameCommandResult Function(GameState)>[
        (s) => send(s, 'a'),
        (s) => send(s, 'b'),
        (s) => wait(s),
        (s) => send(s, 'c'),
      ]) {
        final result = action(state);
        applied(result);
        state = result.state;
        integrity(state);
        events.addAll(
          result.events.map(
            (e) => '${e.kind}/${e.subjectId}/${e.ownerId}/${e.value}',
          ),
        );
      }
      expect(state.status, GameSessionStatus.won);
      return events;
    }

    expect(run(), run());
  });
}
