import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'cargo_matching_test.dart' as m;
import 'game_engine_test.dart' as f;

const engine = GameEngine();
const queries = GameQueries();
GameState ready(
  CargoTransferState transfer, {
  int undo = 0,
  int? limit,
  GameMode mode = GameMode.journey,
  MatchingCatalog? rules,
  CargoGroupCheck? groups = f.independent,
  CheckpointPolicy? checkpoint,
  OutcomeContinuationCheck? continuation,
  JourneyGoalCheck? goal,
  ShipDepartureCheck? departure,
}) => GameState.initial(
  sessionId: f.id('session'),
  configuration: GameConfiguration(
    id: f.id('level'),
    mode: mode,
    initialTransfer: transfer,
    matchingCatalog: rules ?? f.catalog(),
    undoLimit: undo,
    moveLimit: limit,
    groups: groups,
    checkpointPolicy: checkpoint,
    journeyGoal: goal,
    outcomeContinuation: continuation,
    departureConditions: departure,
  ),
);
GameState active(
  CargoTransferState transfer, {
  int undo = 0,
  int? limit,
  GameMode mode = GameMode.journey,
  MatchingCatalog? rules,
  CargoGroupCheck? groups = f.independent,
  CheckpointPolicy? checkpoint,
  OutcomeContinuationCheck? continuation,
  JourneyGoalCheck? goal,
  ShipDepartureCheck? departure,
}) => engine
    .execute(
      ready(
        transfer,
        undo: undo,
        limit: limit,
        mode: mode,
        rules: rules,
        groups: groups,
        checkpoint: checkpoint,
        continuation: continuation,
        goal: goal,
        departure: departure,
      ),
      StartGame(sessionId: f.id('session')),
    )
    .state;
GameCommandResult send(GameState state, String name, {String? target}) =>
    engine.execute(
      state,
      f.move(
        state,
        name,
        CargoDestination.ship(target == null ? null : f.id(target)),
        version: state.version,
      ),
    );
GameCommandResult store(GameState state, String name) => engine.execute(
  state,
  f.move(
    state,
    name,
    CargoDestination.storage(f.id('storage')),
    confirm: true,
    version: state.version,
  ),
);
GameCommandResult undo(GameState state) => engine.execute(
  state,
  UndoCommand(sessionId: state.sessionId, expectedVersion: state.version),
);
List<CargoContainer> packed({String color = 'blue'}) =>
    List.generate(5, (i) => f.cargo('s$i', color: color, units: 4));
CargoTransferState blocked() => f.transfer(
  items: [f.cargo('x', color: 'blue')],
  stored: packed(),
  a: f.ship('a'),
);
void outcome(GameState s, GameOutcomeKind kind, {GameOutcomeReason? reason}) {
  final report = queries.outcome(s);
  expect(report.kind, kind);
  if (reason != null) expect(report.reason, reason);
  expect(report.initialCargoCount, s.configuration.initialCargoIds.length);
  expect(
    report.shippedCargoCount + report.remainingCargoCount,
    report.initialCargoCount,
  );
  expect(report.sessionId, s.sessionId);
  expect(report.configurationId, s.configuration.id);
  expect([report.movesUsed, report.turn], [s.movesUsed, s.turn]);
}

void main() {
  test(
    'Journey wins only after all original cargo is in departed manifests',
    () {
      final base = active(
        f.transfer(
          items: [f.cargo('x'), f.cargo('y')],
          a: f.ship('a', units: 2),
        ),
      );
      final first = send(base, 'x');
      expect(first.isApplied, isTrue);
      expect(first.state.outcome!.shippedCargoCount, 0);
      expect(first.state.outcome!.activeShipCargoCount, 1);
      final last = send(first.state, 'y');
      outcome(
        last.state,
        GameOutcomeKind.won,
        reason: GameOutcomeReason.allCargoShipped,
      );
      expect(last.state.status, GameSessionStatus.won);
      expect(last.outcome!.shippedCargoCount, 2);
      expect(last.outcome!.departedShipCount, 1);
      expect(last.events.last.kind, GameEventKind.gameWon);
      expect(base.transfer.yard.remainingCargoCount, 2);
    },
  );
  test('Pending wagon cargo prevents an early win and is counted', () {
    final state = active(
      f.transfer(
        trains: f.yard(
          [f.cargo('x')],
          next: [
            Wagon(id: f.id('next'), cargo: [f.cargo('y')]),
          ],
        ),
        a: f.ship('a', units: 1),
        waiting: [f.ship('next-ship')],
      ),
    );
    expect(state.outcome!.initialCargoCount, 2);
    final next = send(state, 'x').state;
    expect(next.outcome!.shippedCargoCount, 1);
    expect(next.outcome!.remainingCargoCount, 1);
    outcome(next, GameOutcomeKind.canContinue);
    expect(
      next.transfer.yard.sourceOf(f.id('y'))!.wagon.status,
      WagonStatus.active,
    );
  });
  test(
    'Stored cargo prevents a win even when the last active wagon empties',
    () {
      final state = active(
        f.transfer(
          items: [f.cargo('x')],
          stored: [f.cargo('stored')],
          a: f.ship('a', units: 1),
          waiting: [f.ship('next')],
        ),
      );
      final next = send(state, 'x').state;
      outcome(next, GameOutcomeKind.canContinue);
      expect(next.transfer.yard.remainingCargoCount, 0);
      expect(next.outcome!.remainingCargoCount, 1);
    },
  );
  test('Other trains remain part of the completion objective', () {
    final other = Train.initial(
      id: f.id('other'),
      wagons: [
        Wagon(id: f.id('other-wagon'), cargo: [f.cargo('y')]),
      ],
      flowPolicy: const WagonFlowPolicy.allAtStart(),
    );
    final state = active(
      f.transfer(
        trains: f.yard([f.cargo('x')], other: other),
        a: f.ship('a', units: 1),
        waiting: [f.ship('next')],
      ),
    );
    final next = send(state, 'x').state;
    expect(next.outcome!.initialCargoCount, 2);
    outcome(next, GameOutcomeKind.canContinue);
  });
  test('Final underfilled active ship remains incomplete without inventing departure', () {
    final state = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a'), rights: 0),
    );
    final next = send(state, 'x').state;
    outcome(
      next,
      GameOutcomeKind.incomplete,
      reason: GameOutcomeReason.partialShipCompletionUndetermined,
    );
    expect(next.status, GameSessionStatus.active);
    expect(next.outcome!.activeShipCargoCount, 1);
    expect(next.outcome!.shippedCargoCount, 0);
    expect(next.transfer.fleet.departedShips, isEmpty);
  });
  test('Empty inventory has no invented completion policy', () {
    final state = active(f.transfer());
    outcome(
      state,
      GameOutcomeKind.incomplete,
      reason: GameOutcomeReason.emptyInventory,
    );
    expect(state.isTerminal, isFalse);
  });
  test('Initial inventory is immutable and includes queued, active and departed cargo', () {
    final transfer = f.transfer(
      items: [f.cargo('wagon')],
      stored: [f.cargo('stored')],
      a: f.ship('active', loaded: [f.cargo('loaded')]),
      waiting: [
        f.ship('queued', loaded: [f.cargo('queued-cargo')]),
      ],
    );
    final owners = CargoTransferState(
      yard: transfer.yard,
      storage: transfer.storage,
      remainingRetrievals: 0,
      fleet: ShipFleet(
        loadingPoints: transfer.fleet.loadingPoints,
        queue: transfer.fleet.queue,
        departedShips: [
          f.ship('departed', units: 1, loaded: [f.cargo('sent')]),
        ],
      ),
    );
    final state = active(owners);
    expect(state.outcome!.initialCargoCount, 5);
    expect(state.outcome!.shippedCargoCount, 1);
    expect(state.outcome!.remainingCargoCount, 4);
    expect(state.outcome!.activeShipCargoCount, 1);
    expect(
      () => state.configuration.initialCargoIds.clear(),
      throwsUnsupportedError,
    );
    expect(state.transfer.cargoIds.length, 5);
  });
  test('Empty queue alone never implies a terminal result', () {
    final state = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
    expect(state.transfer.fleet.queue.isEmpty, isTrue);
    outcome(state, GameOutcomeKind.canContinue);
  });
  test('Three departures do not win while original cargo remains', () {
    final base = f.transfer(items: [f.cargo('x'), f.cargo('later')]);
    final fleet = ShipFleet(
      loadingPoints: [
        LoadingPoint(id: f.id('a'), ship: f.ship('a', units: 1)),
        LoadingPoint(
          id: f.id('b'),
          ship: f.ship('b', units: 1, loaded: [f.cargo('b-loaded')]),
        ),
        LoadingPoint(
          id: f.id('c'),
          ship: f.ship('c', units: 1, loaded: [f.cargo('c-loaded')]),
        ),
      ],
      queue: ShipQueue(ships: [f.ship('next')]),
    );
    final state = active(
      CargoTransferState(
        yard: base.yard,
        fleet: fleet,
        storage: base.storage,
        remainingRetrievals: 0,
      ),
    );
    final next = send(state, 'x').state;
    expect(next.outcome!.departedShipCount, 3);
    expect(next.outcome!.shippedCargoCount, 3);
    expect(next.outcome!.remainingCargoCount, 1);
    outcome(next, GameOutcomeKind.canContinue);
  });
  test(
    'Single and multiple ship targets are counted as immediately legal choices',
    () {
      final single = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
      expect(queries.legalMoves(single).wagonToShip, 1);
      final multi = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a'), b: f.ship('b')),
      );
      expect(queries.legalMoves(multi).wagonToShip, 2);
      final pending = engine.execute(
        multi,
        f.move(multi, 'x', const CargoDestination.ship()),
      );
      f.unchanged(multi, pending);
      expect(pending.status, GameCommandStatus.selectionRequired);
    },
  );
  test(
    'Confirmed storage transfer is legal only when no valid ship accepts',
    () {
      final state = active(
        f.transfer(
          items: [f.cargo('x', color: 'blue')],
          a: f.ship('a'),
        ),
      );
      expect(queries.legalMoves(state).wagonToStorage, 1);
      expect(store(state, 'x').isApplied, isTrue);
      final matching = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a')),
      );
      expect(queries.legalMoves(matching).wagonToStorage, 0);
    },
  );
  test('Only storage top contributes legal LIFO loading options', () {
    final state = active(
      f.transfer(
        stored: [
          f.cargo('bottom'),
          f.cargo('top', color: 'blue'),
        ],
        a: f.ship('a'),
      ),
    );
    expect(queries.legalMoves(state).storageToShip, 0);
    outcome(state, GameOutcomeKind.lost);
    final other = active(
      f.transfer(
        stored: [
          f.cargo('bottom', color: 'blue'),
          f.cargo('top'),
        ],
        a: f.ship('a'),
      ),
    );
    expect(queries.legalMoves(other).storageToShip, 1);
    outcome(other, GameOutcomeKind.canContinue);
  });
  test(
    'Ship retrieval is legal with separate rights and sufficient storage',
    () {
      final state = active(
        f.transfer(a: f.ship('a', loaded: [f.cargo('x')]), rights: 1),
      );
      expect(queries.legalMoves(state).shipToStorage, 1);
      outcome(state, GameOutcomeKind.canContinue);
      expect(store(state, 'x').isApplied, isTrue);
      final none = active(
        f.transfer(a: f.ship('a', loaded: [f.cargo('x')]), rights: 0),
      );
      expect(queries.legalMoves(none).shipToStorage, 0);
    },
  );
  test('Full storage does not cause loss while another cargo has a legal ship target', () {
    final state = active(
      f.transfer(items: [f.cargo('x')], stored: packed(), a: f.ship('a')),
    );
    expect(state.transfer.storage.remainingCapacity, 0);
    expect(queries.legalMoves(state).wagonToShip, 1);
    outcome(state, GameOutcomeKind.canContinue);
  });
  test('A blocked cargo does not hide another accessible move', () {
    final state = active(
      f.transfer(
        trains: f.yard(
          [f.cargo('top'), f.cargo('bottom')],
          access: [
            WagonCargoAccess(cargoId: f.id('bottom'), blockedBy: [f.id('top')]),
          ],
        ),
        a: f.ship('a'),
      ),
    );
    expect(queries.legalMoves(state).wagonToShip, 1);
    outcome(state, GameOutcomeKind.canContinue);
  });
  test('Definite no-move state loses only after all current routes and recovery fail', () {
    final state = active(blocked());
    outcome(
      state,
      GameOutcomeKind.lost,
      reason: GameOutcomeReason.noLegalMoves,
    );
    expect(state.status, GameSessionStatus.lost);
    expect(state.outcome!.legalMoves.count, 0);
    expect(state.outcome!.recovery.isAvailable, isFalse);
  });
  test(
    'Missing matching properties are incomplete, never proven no-move loss',
    () {
      final state = active(
        f.transfer(
          items: [f.cargo('x', color: null)],
          stored: packed(),
          a: f.ship('a'),
        ),
      );
      outcome(
        state,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.evaluationIncomplete,
      );
      expect(state.outcome!.legalMoves.isIncomplete, isTrue);
    },
  );
  test('Unknown or unsupported group evaluation cannot prove loss', () {
    for (final check in <CargoGroupCheck?>[
      null,
      (_) => CargoGroupStatus.linked,
    ]) {
      final state = active(blocked(), groups: check);
      outcome(state, GameOutcomeKind.incomplete);
      expect(state.outcome!.legalMoves.isIncomplete, isTrue);
    }
  });
  test('One known legal action is enough to continue despite another incomplete action', () {
    final state = active(
      f.transfer(
        items: [f.cargo('x'), f.cargo('unknown', color: null)],
        a: f.ship('a'),
      ),
    );
    outcome(state, GameOutcomeKind.canContinue);
    expect(state.outcome!.legalMoves.isIncomplete, isTrue);
  });
  test('No-progress state with real undo history offers recovery and re-evaluates undo', () {
    final base = active(
      f.transfer(
        items: [
          f.cargo('x'),
          f.cargo('stuck', color: 'blue'),
        ],
        stored: packed(),
        a: f.ship('a'),
      ),
      undo: 1,
    );
    final moved = send(base, 'x').state;
    outcome(moved, GameOutcomeKind.recoveryAvailable);
    expect(moved.outcome!.recovery.undo, isTrue);
    final r = undo(moved);
    expect(r.isApplied, isTrue);
    outcome(r.state, GameOutcomeKind.canContinue);
    expect(r.state.undoRemaining, 0);
    expect(r.state.movesUsed, 0);
    expect(r.state.version, moved.version + 1);
  });
  test(
    'Positive undo allowance without history does not prevent a definite loss',
    () {
      final state = active(blocked(), undo: 5);
      outcome(state, GameOutcomeKind.lost);
      expect(state.outcome!.recovery.undo, isFalse);
    },
  );
  test(
    'Departure barrier blocks recovery even with positive undo allowance',
    () {
      final state = active(
        f.transfer(
          items: [
            f.cargo('x'),
            f.cargo('stuck', color: 'blue'),
          ],
          stored: packed(),
          a: f.ship('a', units: 1),
        ),
        undo: 5,
      );
      final moved = send(state, 'x').state;
      outcome(moved, GameOutcomeKind.lost);
      expect(moved.undoRemaining, 5);
      expect(moved.historyLength, 0);
      expect(moved.outcome!.recovery.undo, isFalse);
      expect(moved.outcome!.shippedCargoCount, 1);
    },
  );
  test('Closed checkpoint never appears as an available recovery', () {
    final state = active(blocked());
    outcome(state, GameOutcomeKind.lost);
    expect(state.outcome!.recovery.checkpoint, isFalse);
  });
  for (final (label, authorize, available)
      in <(String, int? Function(GameState, GameCheckpoint, int), bool)>[
        ('authorized', (_, _, n) => n, true),
        ('denied', (_, _, _) => null, false),
        ('unsafe cost', (_, _, _) => 0, false),
        ('unaffordable', (_, _, _) => 20, false),
      ]) {
    test('$label checkpoint policy is evaluated for recovery', () {
      final base = active(
        f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
        undo: 2,
        limit: 1,
        checkpoint: CheckpointPolicy(restoreLimit: 1, authorize: authorize),
      );
      final saved = engine.execute(
        base,
        CreateCheckpoint(
          sessionId: base.sessionId,
          expectedVersion: base.version,
        ),
      );
      final moved = send(saved.state, 'x').state;
      outcome(
        moved,
        GameOutcomeKind.recoveryAvailable,
        reason: GameOutcomeReason.moveLimitReached,
      );
      expect(moved.outcome!.recovery.checkpoint, available);
      if (available) {
        final restored = engine.execute(
          moved,
          RestoreCheckpoint(
            sessionId: moved.sessionId,
            expectedVersion: moved.version,
            checkpoint: saved.checkpoint!,
          ),
        );
        expect(restored.isApplied, isTrue);
        outcome(restored.state, GameOutcomeKind.canContinue);
        expect(restored.state.movesUsed, 0);
        expect(restored.state.checkpointRestoresUsed, 1);
      }
    });
  }
  test(
    'Last allowed move wins after automatic departure before exhaustion loss',
    () {
      final base = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1)),
        limit: 1,
      );
      final r = send(base, 'x');
      outcome(r.state, GameOutcomeKind.won);
      expect(r.state.movesRemaining, 0);
      expect(
        r.events
            .map((e) => e.kind)
            .toList()
            .indexOf(GameEventKind.shipDeparted),
        lessThan(r.events.length - 1),
      );
      expect(r.events.last.kind, GameEventKind.gameWon);
    },
  );
  test(
    'Exhaustion with remaining wagon cargo and no recovery is a definite loss',
    () {
      final base = active(
        f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
        limit: 1,
      );
      final r = send(base, 'x');
      outcome(
        r.state,
        GameOutcomeKind.lost,
        reason: GameOutcomeReason.moveLimitReached,
      );
      expect(r.state.movesRemaining, 0);
      expect(r.state.outcome!.legalMoves.count, 0);
    },
  );
  test(
    'Exhaustion cannot turn incomplete matching data into a definite loss',
    () {
      final base = active(
        f.transfer(
          items: [f.cargo('x'), f.cargo('unknown', color: null)],
          a: f.ship('a'),
        ),
        limit: 1,
      );
      final moved = send(base, 'x').state;
      outcome(moved, GameOutcomeKind.incomplete);
      expect(moved.outcome!.legalMoves.isIncomplete, isTrue);
    },
  );
  test(
    'Unlimited configuration keeps normal continuation without a time source',
    () {
      var state = active(
        f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
      );
      state = send(state, 'x').state;
      expect(state.movesRemaining, isNull);
      outcome(state, GameOutcomeKind.canContinue);
    },
  );
  test('Invalid command preserves the exact outcome and all counters', () {
    final state = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
    final bad = send(state, 'x', target: 'missing');
    f.unchanged(state, bad);
    expect(bad.outcome, same(state.outcome));
    expect(state.movesUsed, 0);
  });
  test(
    'Ready and paused states are separate from outcomes; resume re-evaluates',
    () {
      final initial = ready(blocked());
      outcome(
        initial,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.sessionNotActive,
      );
      expect(initial.status, GameSessionStatus.ready);
      final state = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
      final paused = engine
          .execute(state, PauseGame(sessionId: state.sessionId))
          .state;
      outcome(
        paused,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.sessionNotActive,
      );
      expect(queries.legalMoves(paused).hasLegalMove, isFalse);
      final resumed = engine
          .execute(paused, ResumeGame(sessionId: paused.sessionId))
          .state;
      outcome(resumed, GameOutcomeKind.canContinue);
    },
  );
  test(
    'Won and lost sessions reject every command and never re-emit final events',
    () {
      final won = send(
        active(f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1))),
        'x',
      ).state;
      final lost = active(blocked());
      for (final state in [won, lost]) {
        for (final command in <GameCommand>[
          f.move(
            state,
            'x',
            const CargoDestination.ship(),
            version: state.version,
          ),
          StartGame(sessionId: state.sessionId),
          PauseGame(sessionId: state.sessionId),
          ResumeGame(sessionId: state.sessionId),
          UndoCommand(
            sessionId: state.sessionId,
            expectedVersion: state.version,
          ),
          CreateCheckpoint(
            sessionId: state.sessionId,
            expectedVersion: state.version,
          ),
        ]) {
          final r = engine.execute(state, command);
          f.unchanged(state, r);
          expect(r.issue, GameCommandIssue.sessionCompleted);
          expect(r.outcome, same(state.outcome));
        }
        expect(
          const GameOutcomeEvaluator().evaluate(state),
          same(state.outcome),
        );
      }
    },
  );
  test('Result event is emitted once even for multiple departures', () {
    final state = active(
      f.transfer(
        items: [f.cargo('x')],
        a: f.ship('a', units: 1),
        b: f.ship('b', units: 1, loaded: [f.cargo('loaded')]),
      ),
    );
    final r = send(state, 'x');
    outcome(r.state, GameOutcomeKind.won);
    expect(
      r.events.where((e) => e.kind == GameEventKind.shipDeparted).length,
      2,
    );
    expect(r.events.where((e) => e.kind == GameEventKind.gameWon).length, 1);
    expect(r.state.outcome!.shippedCargoCount, 2);
    expect(queries.outcome(r.state), same(r.outcome));
  });
  test('Terminal checkpoint restore cannot reactivate the session', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1)),
      undo: 2,
      checkpoint: CheckpointPolicy(restoreLimit: 1, authorize: (_, _, n) => n),
    );
    final saved = engine.execute(
      base,
      CreateCheckpoint(
        sessionId: base.sessionId,
        expectedVersion: base.version,
      ),
    );
    final won = send(saved.state, 'x').state;
    final r = engine.execute(
      won,
      RestoreCheckpoint(
        sessionId: won.sessionId,
        expectedVersion: won.version,
        checkpoint: saved.checkpoint!,
      ),
    );
    f.unchanged(won, r);
    expect(r.issue, GameCommandIssue.sessionCompleted);
  });
  test(
    'Endless never inherits Journey victory or an invented no-move end policy',
    () {
      final state = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1)),
        mode: GameMode.endless,
      );
      final next = send(state, 'x').state;
      outcome(
        next,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.endlessPolicyUndetermined,
      );
      expect(next.isTerminal, isFalse);
      outcome(
        active(blocked(), mode: GameMode.endless),
        GameOutcomeKind.incomplete,
      );
    },
  );
  test('Configured Journey goals must be satisfied before victory', () {
    for (final status in [
      JourneyGoalStatus.unsatisfied,
      JourneyGoalStatus.incomplete,
    ]) {
      final state = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1)),
        goal: (_) => status,
      );
      final next = send(state, 'x').state;
      outcome(
        next,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.objectiveUndetermined,
      );
      expect(next.isTerminal, isFalse);
    }
    outcome(
      active(blocked(), goal: (_) => JourneyGoalStatus.incomplete),
      GameOutcomeKind.incomplete,
    );
  });
  test(
    'Explicit future pending or unknown continuation prevents premature loss',
    () {
      for (final signal in [
        OutcomeContinuation.pending,
        OutcomeContinuation.incomplete,
      ]) {
        final state = active(blocked(), continuation: (_) => signal);
        outcome(state, GameOutcomeKind.incomplete);
        expect(state.isTerminal, isFalse);
      }
    },
  );
  test('Explicit recovery extension is separate from ordinary legal moves', () {
    final state = active(
      blocked(),
      continuation: (_) => OutcomeContinuation.recoveryAvailable,
    );
    outcome(state, GameOutcomeKind.recoveryAvailable);
    expect(state.outcome!.recovery.external, isTrue);
    expect(state.outcome!.legalMoves.count, 0);
  });
  test(
    'An explicitly pending operation also defers a completed Journey result',
    () {
      final base = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1)),
        continuation: (_) => OutcomeContinuation.pending,
      );
      final state = send(base, 'x').state;
      outcome(
        state,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.continuationPending,
      );
    },
  );
  test('Unresolved departure conditions do not become a proven deadlock', () {
    final owners = f.transfer(
      items: [
        f.cargo('x'),
        f.cargo('blue', color: 'blue'),
      ],
      stored: packed(),
      a: f.ship('a', units: 1, departure: [f.id('balance')]),
    );
    final state = active(owners);
    final moved = send(state, 'x').state;
    outcome(
      moved,
      GameOutcomeKind.incomplete,
      reason: GameOutcomeReason.departurePending,
    );
    expect(moved.transfer.fleet.departedShips, isEmpty);
  });
  test('Underfilled-final-ship policy stays open on the last allowed move', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a'), rights: 0),
      limit: 1,
    );
    outcome(
      send(base, 'x').state,
      GameOutcomeKind.incomplete,
      reason: GameOutcomeReason.partialShipCompletionUndetermined,
    );
  });
  for (final (label, expression) in <(String, MatchExpression)>[
    ('category', CategoryMatch(f.id('food'))),
    ('concept', ConceptMatch(f.id('fruit'))),
    ('feature', FeatureMatch(f.id('cold'))),
    (
      'AND OR',
      CombinedMatch(
        combination: MatchCombination.all,
        children: [
          ColorMatch(f.id('red')),
          CombinedMatch(
            combination: MatchCombination.any,
            children: [CategoryMatch(f.id('food')), FeatureMatch(f.id('cold'))],
          ),
        ],
      ),
    ),
  ]) {
    test('$label acceptance is used by legal move evaluation', () {
      final rules = m.catalog([
        MatchCondition(id: f.id('rule'), expression: expression),
      ]);
      final item = m.cargo(
        name: 'x',
        color: 'red',
        category: 'food',
        word: 'apple',
        features: ['cold'],
      );
      final state = active(
        f.transfer(items: [item], a: m.ship('a')),
        rules: rules,
      );
      expect(queries.legalMoves(state).wagonToShip, 1);
      expect(send(state, 'x').isApplied, isTrue);
    });
  }
  test('Hidden acceptance participates but safe result exposes no rules or raw ships', () {
    final rule = MatchCondition(
      id: f.id('secret'),
      expression: ColorMatch(f.id('blue')),
      visibility: MatchVisibility.hidden,
    );
    final state = active(
      f.transfer(
        items: [f.cargo('x')],
        a: f.ship('a', rule: 'secret'),
      ),
      rules: f.catalog(conditions: [rule]),
    );
    expect(queries.legalMoves(state).wagonToShip, 0);
    expect(queries.legalMoves(state).wagonToStorage, 1);
    final report = queries.outcome(state);
    expect(() => (report as dynamic).configuration, throwsNoSuchMethodError);
    expect(
      () => (report.legalMoves as dynamic).targets,
      throwsNoSuchMethodError,
    );
    expect(() => (report as dynamic).matchingIssue, throwsNoSuchMethodError);
  });
  test('Capacity and weight rejection are considered beyond matching', () {
    for (final ship in [f.ship('a', units: 1), f.ship('a', weight: 1)]) {
      final item = ship.totalCapacity == 1
          ? f.cargo('x', units: 2)
          : f.cargo('x', weight: 3);
      final state = active(f.transfer(items: [item], a: ship));
      expect(queries.legalMoves(state).wagonToShip, 0);
      expect(queries.legalMoves(state).wagonToStorage, 1);
    }
  });
  test(
    'Result queries and legal scans never mutate state or generate commands',
    () {
      final state = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
      final before = f.fingerprint(state);
      final history = state.history;
      for (var i = 0; i < 3; i++) {
        queries.outcome(state);
        queries.legalMoves(state);
        queries.snapshot(state);
      }
      expect(f.fingerprint(state), before);
      expect(state.history, same(history));
      expect(state.movesUsed, 0);
    },
  );
  test(
    'Equivalent sessions produce deterministic reports and final event order',
    () {
      final configuration = ready(
        f.transfer(
          items: [f.cargo('x'), f.cargo('y')],
          a: f.ship('a', units: 2),
        ),
      ).configuration;
      List<Object?> run() {
        var state = GameState.initial(
          sessionId: f.id('session'),
          configuration: configuration,
        );
        final events = <Object?>[];
        for (var step = 0; step < 3; step++) {
          final r = step == 0
              ? engine.execute(state, StartGame(sessionId: state.sessionId))
              : send(state, step == 1 ? 'x' : 'y');
          state = r.state;
          events.addAll(
            r.events.map((e) => (e.kind, e.subjectId, e.ownerId, e.value)),
          );
        }
        final report = state.outcome!;
        return [
          f.fingerprint(state),
          report.kind,
          report.reason,
          report.initialCargoCount,
          report.shippedCargoCount,
          events,
        ];
      }

      expect(run(), run());
    },
  );
  test('Recovery support does not block a fulfilled Journey objective', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a', units: 1)),
      continuation: (_) => OutcomeContinuation.recoveryAvailable,
    );
    outcome(send(base, 'x').state, GameOutcomeKind.won);
  });
  test(
    'Ready loaded ships without a completed flow remain pending, not lost',
    () {
      final state = active(
        f.transfer(a: f.ship('a', units: 1, loaded: [f.cargo('x')]), rights: 0),
      );
      outcome(
        state,
        GameOutcomeKind.incomplete,
        reason: GameOutcomeReason.departurePending,
      );
      expect(state.transfer.fleet.departedShips, isEmpty);
    },
  );
  test(
    'Undo after a departure preserves shipped counts and manifest identities',
    () {
      final base = active(
        f.transfer(
          items: [f.cargo('x'), f.cargo('y'), f.cargo('z')],
          a: f.ship('a', units: 1),
          waiting: [f.ship('next')],
        ),
        undo: 1,
      );
      final departed = send(base, 'x').state;
      final manifest = departed.transfer.fleet.departedShips.single;
      final moved = send(departed, 'y').state;
      final restored = undo(moved).state;
      expect(restored.outcome!.shippedCargoCount, 1);
      expect(restored.outcome!.activeShipCargoCount, 0);
      expect(restored.outcome!.remainingCargoCount, 2);
      expect(restored.transfer.fleet.departedShips.single, same(manifest));
      expect(restored.transfer.cargoIds, base.transfer.cargoIds);
    },
  );
  test('Dense arena counts only accessible current moves without copying snapshots', () {
    final items = List.generate(
      180,
      (i) => f.cargo('c$i', units: i.isEven ? 1 : 2),
    );
    final owners = f.transfer(
      trains: f.yard(
        items,
        access: [
          for (var i = 1; i < 180; i += 2)
            WagonCargoAccess(
              cargoId: f.id('c$i'),
              blockedBy: [f.id('c${i - 1}')],
            ),
        ],
      ),
      a: f.ship('a', units: 1000, weight: 1000),
    );
    final state = active(owners, undo: 1);
    final initial = state.configuration.initialCargoIds;
    expect(state.transfer, same(owners));
    expect(queries.legalMoves(state).wagonToShip, 90);
    expect(state.outcome!.initialCargoCount, 180);
    final moved = send(state, 'c0').state;
    expect(queries.legalMoves(moved).wagonToShip, 90);
    final restored = undo(moved).state;
    expect(restored.transfer, same(owners));
    expect(restored.configuration.initialCargoIds, same(initial));
    expect(restored.outcome!.remainingCargoCount, 180);
    expect(restored.outcome!.shippedCargoCount, 0);
  });
}
