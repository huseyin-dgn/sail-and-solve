import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;

const engine = GameEngine();
const queries = GameQueries();
GameState active(
  CargoTransferState transfer, {
  int rights = 10,
  CheckpointPolicy? checkpoints,
  GameMode mode = GameMode.journey,
  int? limit,
}) => f.start(
  GameState.initial(
    sessionId: f.id('session'),
    configuration: GameConfiguration(
      id: f.id('level'),
      mode: mode,
      initialTransfer: transfer,
      matchingCatalog: f.catalog(),
      groups: f.independent,
      undoLimit: rights,
      checkpointPolicy: checkpoints,
      moveLimit: limit,
    ),
  ),
);
GameCommandResult undo(GameState s) => engine.execute(
  s,
  UndoCommand(sessionId: s.sessionId, expectedVersion: s.version),
);
GameCommandResult send(GameState s, String cargo, {String? ship}) =>
    engine.execute(
      s,
      f.move(
        s,
        cargo,
        CargoDestination.ship(ship == null ? null : f.id(ship)),
        version: s.version,
      ),
    );
GameCommandResult store(GameState s, String cargo) => engine.execute(
  s,
  f.move(
    s,
    cargo,
    CargoDestination.storage(f.id('storage')),
    confirm: true,
    version: s.version,
  ),
);
GameCommandResult capture(GameState s) => engine.execute(
  s,
  CreateCheckpoint(sessionId: s.sessionId, expectedVersion: s.version),
);
GameCommandResult restore(GameState s, GameCheckpoint cp) => engine.execute(
  s,
  RestoreCheckpoint(
    sessionId: s.sessionId,
    expectedVersion: s.version,
    checkpoint: cp,
  ),
);
CheckpointPolicy policy({int limit = 2, int? cost, bool deny = false}) =>
    CheckpointPolicy(
      restoreLimit: limit,
      authorize: (_, _, moves) => deny ? null : cost ?? moves,
    );
void restored(
  GameState before,
  GameState current,
  GameCommandResult r, {
  int cost = 1,
}) {
  expect(r.isApplied, isTrue, reason: '${r.issue}');
  final s = r.state;
  expect(s.configuration, same(before.configuration));
  expect(s.transfer.yard, same(before.transfer.yard));
  expect(s.transfer.fleet, same(before.transfer.fleet));
  expect(s.transfer.storage, same(before.transfer.storage));
  expect(s.transfer.remainingRetrievals, current.transfer.remainingRetrievals);
  expect(s.transfer.cargoIds, before.transfer.cargoIds);
  expect(s.transfer.allCargo.length, before.transfer.allCargo.length);
  expect([s.turn, s.movesUsed], [before.turn, before.movesUsed]);
  expect(s.version, current.version + 1);
  expect(s.undoRemaining, current.undoRemaining - cost);
  expect([r.movesConsumed, r.turnsAdvanced], [0, 0]);
  expect(r.events.map((e) => e.kind).toSet().length, r.events.length);
}

void denied(GameState s, GameCommandResult r, GameCommandIssue issue) {
  f.unchanged(s, r);
  expect(r.issue, issue);
  expect(r.state.history, same(s.history));
  expect(r.state.undoRemaining, s.undoRemaining);
}

void main() {
  test('Configured undo allowance supports zero and rejects negative', () {
    expect(f.initial(f.transfer()).undoRemaining, 0);
    expect(active(f.transfer(), rights: 0).undoRemaining, 0);
    expect(
      () => active(f.transfer(), rights: -1),
      throwsA(
        isA<GameConfigurationException>().having(
          (e) => e.issue,
          'issue',
          GameConfigurationIssue.invalidUndoLimit,
        ),
      ),
    );
    expect(() => policy(limit: -1), throwsArgumentError);
  });
  test(
    'Wagon to ship restores capacity, weight and exact ownership snapshot',
    () {
      final base = active(
        f.transfer(items: [f.cargo('x', weight: 3)], a: f.ship('a')),
      );
      final moved = send(base, 'x').state;
      expect(moved.transfer.fleet.activeShips.single.totalWeight, 3);
      expect(moved.history!.before, same(base));
      expect(
        (moved.history!.command as TransferCargo).transfer.cargoId,
        f.id('x'),
      );
      expect(moved.history!.result!.state, same(moved.transfer));
      restored(base, moved, undo(moved));
      expect(base.transfer.fleet.activeShips.single.usedCapacity, 0);
    },
  );
  test('Wagon to storage restores LIFO contents and capacity', () {
    final base = active(
      f.transfer(
        items: [f.cargo('x', color: 'blue')],
        stored: [f.cargo('bottom')],
        a: f.ship('a'),
      ),
    );
    final moved = store(base, 'x').state;
    expect(moved.transfer.storage.top!.id, f.id('x'));
    restored(base, moved, undo(moved));
    expect(base.transfer.storage.top!.id, f.id('bottom'));
  });
  test('Storage to ship restores exact bottom to top order', () {
    final base = active(
      f.transfer(stored: [f.cargo('bottom'), f.cargo('top')], a: f.ship('a')),
    );
    final moved = send(base, 'top').state;
    final r = undo(moved);
    restored(base, moved, r);
    expect(r.state.transfer.storage.cargo.map((c) => c.id), [
      f.id('bottom'),
      f.id('top'),
    ]);
  });
  test('Ship retrieval undo restores cargo without refunding spent retrieval rights', () {
    final base = active(
      f.transfer(
        a: f.ship('a', loaded: [f.cargo('x'), f.cargo('y')]),
        rights: 1,
      ),
    );
    final moved = store(base, 'x').state;
    expect(moved.transfer.remainingRetrievals, 0);
    final r = undo(moved);
    restored(base, moved, r);
    expect(
      r.state.transfer.fleet.activeShips.single.loadedCargo.map((c) => c.id),
      [f.id('x'), f.id('y')],
    );
    denied(r.state, store(r.state, 'x'), GameCommandIssue.transferRejected);
  });
  test(
    'Successive undo consumes current rights and cannot multiply allowance',
    () {
      var s = active(
        f.transfer(
          items: [f.cargo('a'), f.cargo('b'), f.cargo('c')],
          a: f.ship('ship'),
        ),
        rights: 3,
      );
      final base = s;
      for (final name in ['a', 'b', 'c']) {
        s = send(s, name).state;
      }
      expect(s.historyLength, 3);
      for (var remaining = 2; remaining >= 0; remaining--) {
        final old = s;
        final r = undo(s);
        expect(r.isApplied, isTrue);
        s = r.state;
        expect([s.undoRemaining, s.historyLength], [remaining, remaining]);
        expect(s.version, old.version + 1);
      }
      expect(s.transfer, same(base.transfer));
      denied(s, undo(s), GameCommandIssue.undoExhausted);
    },
  );
  test('Zero rights rejects undo with nonempty history', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a')),
      rights: 0,
    );
    final moved = send(base, 'x').state;
    denied(moved, undo(moved), GameCommandIssue.undoExhausted);
  });
  test('Empty history rejects undo atomically', () {
    final s = active(f.transfer());
    denied(s, undo(s), GameCommandIssue.emptyHistory);
  });
  test(
    'Queries, pending selections, confirmation and failures retain history',
    () {
      var s = active(
        f.transfer(
          items: [
            f.cargo('x'),
            f.cargo('y'),
            f.cargo('blue', color: 'blue'),
          ],
          a: f.ship('a'),
          b: f.ship('b'),
        ),
      );
      s = send(s, 'x', ship: 'a').state;
      final history = s.history;
      queries.snapshot(s);
      queries.locate(s, f.id('y'));
      queries.selectCargo(s, f.id('y'));
      queries.canUndo(s);
      final pending = send(s, 'y');
      f.unchanged(s, pending);
      expect(pending.status, GameCommandStatus.selectionRequired);
      final confirm = engine.execute(
        s,
        f.move(s, 'blue', CargoDestination.storage(f.id('storage'))),
      );
      f.unchanged(s, confirm);
      expect(confirm.status, GameCommandStatus.storageConfirmationRequired);
      denied(
        s,
        send(s, 'y', ship: 'missing'),
        GameCommandIssue.transferRejected,
      );
      expect(s.history, same(history));
    },
  );
  test('Pause and resume retain history and do not become undo moves', () {
    final base = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
    var s = send(base, 'x').state;
    final history = s.history;
    s = engine.execute(s, PauseGame(sessionId: s.sessionId)).state;
    denied(s, undo(s), GameCommandIssue.sessionNotActive);
    s = engine.execute(s, ResumeGame(sessionId: s.sessionId)).state;
    expect(s.history, same(history));
    restored(base, s, undo(s));
  });
  test('Ready sessions reject undo and checkpoint creation', () {
    final s = f.initial(f.transfer());
    denied(s, undo(s), GameCommandIssue.sessionNotActive);
    denied(s, capture(s), GameCommandIssue.sessionNotActive);
  });
  test('Undo releases move exhaustion without deciding game outcome', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a')),
      limit: 1,
    );
    final moved = send(base, 'x').state;
    expect(moved.moveLimitReached, isTrue);
    final next = undo(moved).state;
    expect(next.movesRemaining, 1);
    expect(send(next, 'x').isApplied, isTrue);
  });
  test(
    'Undo restores blocked relationships and reverses newly accessible cargo',
    () {
      final base = active(
        f.transfer(
          trains: f.yard(
            [f.cargo('top'), f.cargo('bottom')],
            access: [
              WagonCargoAccess(
                cargoId: f.id('bottom'),
                blockedBy: [f.id('top')],
              ),
            ],
          ),
          a: f.ship('a'),
        ),
      );
      final moved = send(base, 'top').state;
      expect(queries.locate(moved, f.id('bottom'))!.isAccessible, isTrue);
      final r = undo(moved);
      restored(base, moved, r);
      expect(queries.locate(r.state, f.id('bottom'))!.blockingCargoIds, [
        f.id('top'),
      ]);
    },
  );
  test(
    'Automatic wagon departure and sequential activation restore together',
    () {
      final base = active(
        f.transfer(
          trains: f.yard(
            [f.cargo('x')],
            next: [
              Wagon(id: f.id('next'), cargo: [f.cargo('y')]),
            ],
          ),
          a: f.ship('a'),
        ),
      );
      final moved = send(base, 'x').state;
      expect(
        moved.transfer.yard.sourceOf(f.id('y'))!.wagon.status,
        WagonStatus.active,
      );
      final r = undo(moved);
      restored(base, moved, r);
      expect(
        r.state.transfer.yard.sourceOf(f.id('y'))!.wagon.status,
        WagonStatus.notArrived,
      );
    },
  );
  test(
    'Departure closes earlier history; later undo preserves manifests and FIFO',
    () {
      var s = active(
        f.transfer(
          items: [f.cargo('x'), f.cargo('y'), f.cargo('z')],
          a: f.ship('a', units: 2),
          waiting: [f.ship('next'), f.ship('last')],
        ),
      );
      s = send(s, 'x').state;
      expect(s.historyLength, 1);
      final departure = send(s, 'y');
      s = departure.state;
      expect(departure.preventsUndo, isTrue);
      expect(s.historyLength, 0);
      expect(s.undoBarrierVersion, s.version);
      denied(s, undo(s), GameCommandIssue.departureBarrier);
      final moved = send(s, 'z').state;
      final r = undo(moved);
      restored(s, moved, r);
      expect(
        r.state.transfer.fleet.departedShips.single,
        same(s.transfer.fleet.departedShips.single),
      );
      expect(r.state.transfer.fleet.queue.ships.map((s) => s.id), [
        f.id('last'),
      ]);
      denied(r.state, undo(r.state), GameCommandIssue.departureBarrier);
    },
  );
  test(
    'A single move causing multiple departures has one indivisible barrier',
    () {
      final base = active(
        f.transfer(
          items: [f.cargo('x'), f.cargo('later')],
          a: f.ship('a', units: 1),
          b: f.ship('b', units: 1, loaded: [f.cargo('loaded')]),
          waiting: [f.ship('n1'), f.ship('n2')],
        ),
      );
      final moved = send(base, 'x').state;
      expect(moved.transfer.fleet.departedShips.length, 2);
      denied(moved, undo(moved), GameCommandIssue.departureBarrier);
    },
  );
  test('Storage loading also cannot undo a ship departure', () {
    final moved = send(
      active(
        f.transfer(
          items: [f.cargo('later')],
          stored: [f.cargo('x')],
          a: f.ship('a', units: 1),
        ),
      ),
      'x',
    ).state;
    denied(moved, undo(moved), GameCommandIssue.departureBarrier);
  });
  test('Stale, repeated and foreign undo commands preserve original state', () {
    var s = active(
      f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
    );
    s = send(send(s, 'x').state, 'y').state;
    final command = UndoCommand(
      sessionId: s.sessionId,
      expectedVersion: s.version,
    );
    final next = engine.execute(s, command).state;
    denied(next, engine.execute(next, command), GameCommandIssue.staleVersion);
    denied(
      next,
      engine.execute(
        next,
        UndoCommand(sessionId: f.id('foreign'), expectedVersion: next.version),
      ),
      GameCommandIssue.sessionMismatch,
    );
  });
  test('Unversioned successful transfer object cannot replay after undo', () {
    final base = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
    final command = f.move(base, 'x', const CargoDestination.ship());
    final next = undo(engine.execute(base, command).state).state;
    denied(
      next,
      engine.execute(next, command),
      GameCommandIssue.versionRequired,
    );
  });
  test(
    'Reconstructed unversioned commands require freshness after a rewind',
    () {
      final base = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
      final next = undo(send(base, 'x').state).state;
      denied(
        next,
        engine.execute(next, f.move(next, 'x', const CargoDestination.ship())),
        GameCommandIssue.versionRequired,
      );
      expect(send(next, 'x').isApplied, isTrue);
    },
  );
  test('Old versioned transfer never becomes valid after restoration', () {
    final base = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
    final command = f.move(
      base,
      'x',
      const CargoDestination.ship(),
      version: base.version,
    );
    final next = undo(engine.execute(base, command).state).state;
    denied(next, engine.execute(next, command), GameCommandIssue.staleVersion);
  });
  test('History shares prior states and old snapshots remain immutable', () {
    final base = active(
      f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
    );
    final first = send(base, 'x').state;
    final second = send(first, 'y').state;
    expect(second.history!.before, same(first));
    expect(first.history!.before, same(base));
    final r = undo(second);
    expect(r.state.history, same(first.history));
    expect(first.transfer.yard.remainingCargoCount, 1);
    expect(() => r.events.clear(), throwsUnsupportedError);
  });
  test(
    'Player queries expose availability and reasons without raw history',
    () {
      var s = active(f.transfer(items: [f.cargo('x')], a: f.ship('a')));
      expect(queries.undoIssue(s), GameCommandIssue.emptyHistory);
      s = send(s, 'x').state;
      final view = queries.snapshot(s);
      expect(view.canUndo, isTrue);
      expect(view.undoRemaining, 10);
      expect(view.hasUndoBarrier, isFalse);
      expect(view.hasCheckpoint, isFalse);
      expect(view.canCreateCheckpoint, isFalse);
      expect(() => (view as dynamic).history, throwsNoSuchMethodError);
    },
  );
  test('Checkpoints require explicit finite Journey policy', () {
    for (final s in [
      active(f.transfer()),
      active(f.transfer(), checkpoints: policy(), mode: GameMode.endless),
    ]) {
      denied(s, capture(s), GameCommandIssue.checkpointPolicyRequired);
    }
    final zero = active(f.transfer(), checkpoints: policy(limit: 0));
    denied(zero, capture(zero), GameCommandIssue.checkpointLimitReached);
  });
  test('Capture changes only version and checkpoint capability', () {
    final base = active(f.transfer(), checkpoints: policy());
    final r = capture(base);
    restored(base, base, r, cost: 0);
    expect(r.checkpoint!.snapshot, same(base));
    expect(r.state.checkpoint, same(r.checkpoint));
    expect(r.state.history, isNull);
    expect(r.events.single.kind, GameEventKind.checkpointCreated);
    expect(r.checkpoint!.configurationId, base.configuration.id);
  });
  test('Authorized checkpoint rewinds atomically with monotonic version and rights', () {
    final base = active(
      f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
      checkpoints: policy(),
    );
    final saved = capture(base);
    var s = send(saved.state, 'x').state;
    s = send(s, 'y').state;
    expect(queries.canRestoreCheckpoint(s, saved.checkpoint!), isTrue);
    final r = restore(s, saved.checkpoint!);
    restored(base, s, r, cost: 2);
    expect(r.state.checkpointRestoresUsed, 1);
    expect(r.state.history, isNull);
    expect(r.state.checkpoint, isNull);
    denied(
      r.state,
      restore(r.state, saved.checkpoint!),
      GameCommandIssue.checkpointMismatch,
    );
  });
  test('Checkpoint rejects foreign session, configuration and same-ID fresh session', () {
    final owned = f.transfer(items: [f.cargo('x')], a: f.ship('a'));
    final base = active(owned, checkpoints: policy());
    final saved = capture(base);
    for (final session in ['session', 'other']) {
      final other = f.start(
        GameState.initial(
          sessionId: f.id(session),
          configuration: base.configuration,
        ),
      );
      denied(
        other,
        restore(other, saved.checkpoint!),
        GameCommandIssue.checkpointMismatch,
      );
    }
    final other = active(owned, checkpoints: policy());
    denied(
      other,
      restore(other, saved.checkpoint!),
      GameCommandIssue.checkpointMismatch,
    );
  });
  test('Foreign branch and replaced checkpoints are rejected', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a')),
      checkpoints: policy(),
    );
    final left = capture(base);
    final right = capture(base);
    final moved = send(left.state, 'x').state;
    denied(
      moved,
      restore(moved, right.checkpoint!),
      GameCommandIssue.checkpointMismatch,
    );
    final replaced = capture(moved);
    denied(
      replaced.state,
      restore(replaced.state, left.checkpoint!),
      GameCommandIssue.checkpointMismatch,
    );
  });
  test('Checkpoint cannot cross departure barrier or rewrite manifests', () {
    final base = active(
      f.transfer(
        items: [f.cargo('x'), f.cargo('later')],
        a: f.ship('a', units: 1),
      ),
      checkpoints: policy(),
    );
    final saved = capture(base);
    final moved = send(saved.state, 'x').state;
    denied(
      moved,
      restore(moved, saved.checkpoint!),
      GameCommandIssue.departureBarrier,
    );
    expect(moved.checkpoint, isNull);
  });
  test('Checkpoint after departure restores only subsequent moves', () {
    final base = active(
      f.transfer(
        items: [f.cargo('x'), f.cargo('y')],
        a: f.ship('a', units: 1),
        waiting: [f.ship('next')],
      ),
      checkpoints: policy(),
    );
    final departed = send(base, 'x').state;
    final saved = capture(departed);
    final moved = send(saved.state, 'y').state;
    restored(departed, moved, restore(moved, saved.checkpoint!));
  });
  test('Checkpoint cannot bypass insufficient or exhausted undo rights', () {
    final base = active(
      f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
      rights: 1,
      checkpoints: policy(),
    );
    final saved = capture(base);
    var s = send(send(saved.state, 'x').state, 'y').state;
    denied(s, restore(s, saved.checkpoint!), GameCommandIssue.undoExhausted);
    s = undo(s).state;
    denied(s, restore(s, saved.checkpoint!), GameCommandIssue.undoExhausted);
  });
  for (final (label, p, issue) in [
    (
      'unapproved',
      policy(deny: true),
      GameCommandIssue.checkpointNotAuthorized,
    ),
    ('negative', policy(cost: -1), GameCommandIssue.checkpointUnsafeCost),
    ('discounted', policy(cost: 0), GameCommandIssue.checkpointUnsafeCost),
    ('unaffordable', policy(cost: 11), GameCommandIssue.undoExhausted),
  ]) {
    test('$label checkpoint restoration is atomic', () {
      final base = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a')),
        checkpoints: p,
      );
      final saved = capture(base);
      final s = send(saved.state, 'x').state;
      denied(s, restore(s, saved.checkpoint!), issue);
    });
  }
  test(
    'Checkpoint and later undo preserve spent retrieval rights and history',
    () {
      var base = active(
        f.transfer(
          items: [f.cargo('y')],
          a: f.ship('a', loaded: [f.cargo('x')]),
        ),
        checkpoints: policy(),
      );
      base = send(base, 'y').state;
      final saved = capture(base);
      final moved = store(saved.state, 'x').state;
      final r = restore(moved, saved.checkpoint!);
      restored(base, moved, r);
      expect(r.state.history, same(base.history));
      expect(r.state.transfer.remainingRetrievals, 1);
      expect(undo(r.state).state.transfer.remainingRetrievals, 1);
    },
  );
  test('Finite restoration ledger survives undo and blocks recapture', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a')),
      checkpoints: policy(limit: 1),
    );
    final saved = capture(base);
    final moved = send(saved.state, 'x').state;
    var s = restore(moved, saved.checkpoint!).state;
    s = undo(send(s, 'x').state).state;
    expect(s.checkpointRestoresUsed, 1);
    denied(s, capture(s), GameCommandIssue.checkpointLimitReached);
  });
  test('No-op, future and abandoned branch checkpoints cannot restore', () {
    final base = active(
      f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
      checkpoints: policy(),
    );
    var saved = capture(base);
    denied(
      saved.state,
      restore(saved.state, saved.checkpoint!),
      GameCommandIssue.checkpointNotRewind,
    );
    saved = capture(send(saved.state, 'x').state);
    var s = undo(saved.state).state;
    denied(
      s,
      restore(s, saved.checkpoint!),
      GameCommandIssue.checkpointNotAncestor,
    );
    s = send(s, 'y').state;
    denied(
      s,
      restore(s, saved.checkpoint!),
      GameCommandIssue.checkpointNotAncestor,
    );
  });
  test(
    'Outcome validates policy; queries do not authorize; restore calls once',
    () {
      var calls = 0;
      final base = active(
        f.transfer(items: [f.cargo('x')], a: f.ship('a')),
        checkpoints: CheckpointPolicy(
          restoreLimit: 1,
          authorize: (_, _, moves) {
            calls++;
            return moves;
          },
        ),
      );
      final saved = capture(base);
      final moved = send(saved.state, 'x').state;
      queries.canRestoreCheckpoint(moved, saved.checkpoint!);
      queries.checkpointRestoreIssue(moved, saved.checkpoint!);
      queries.snapshot(moved);
      expect(calls, 1); // Automatic outcome evaluation after the transfer.
      expect(restore(moved, saved.checkpoint!).isApplied, isTrue);
      expect(calls, 2);
    },
  );
  test('Repeated checkpoint commands and paused restoration are rejected', () {
    final base = active(
      f.transfer(items: [f.cargo('x')], a: f.ship('a')),
      checkpoints: policy(),
    );
    final command = CreateCheckpoint(
      sessionId: base.sessionId,
      expectedVersion: base.version,
    );
    final saved = engine.execute(base, command);
    denied(
      saved.state,
      engine.execute(saved.state, command),
      GameCommandIssue.staleVersion,
    );
    final moved = send(saved.state, 'x').state;
    final load = RestoreCheckpoint(
      sessionId: moved.sessionId,
      expectedVersion: moved.version,
      checkpoint: saved.checkpoint!,
    );
    final next = engine.execute(moved, load).state;
    denied(next, engine.execute(next, load), GameCommandIssue.staleVersion);
    final paused = engine
        .execute(moved, PauseGame(sessionId: moved.sessionId))
        .state;
    denied(
      paused,
      restore(paused, saved.checkpoint!),
      GameCommandIssue.sessionNotActive,
    );
  });
  test('Equivalent command sequences restore deterministically', () {
    final config = active(
      f.transfer(items: [f.cargo('x'), f.cargo('y')], a: f.ship('a')),
      checkpoints: policy(),
    ).configuration;
    List<Object?> run() {
      var s = f.start(
        GameState.initial(sessionId: f.id('session'), configuration: config),
      );
      final events = <Object?>[];
      final saved = capture(s);
      s = saved.state;
      for (final name in ['x', 'y']) {
        final r = send(s, name);
        s = r.state;
        events.addAll(r.events.map((e) => (e.kind, e.value)));
      }
      var r = undo(s);
      s = r.state;
      events.addAll(r.events.map((e) => (e.kind, e.value)));
      r = restore(s, saved.checkpoint!);
      s = r.state;
      events.addAll(r.events.map((e) => (e.kind, e.value)));
      return [
        f.fingerprint(s),
        s.undoRemaining,
        s.checkpointRestoresUsed,
        events,
      ];
    }

    expect(run(), run());
  });
  test('Dense arena preserves every ID, blocker and shared configuration', () {
    final items = List.generate(
      180,
      (i) => f.cargo('c$i', units: i.isEven ? 1 : 2),
    );
    final base = active(
      f.transfer(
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
      ),
      rights: 40,
    );
    var s = base;
    for (var i = 0; i < 30; i++) {
      final r = send(s, 'c$i');
      expect(r.isApplied, isTrue);
      s = r.state;
    }
    expect(s.historyLength, 30);
    for (var i = 0; i < 30; i++) {
      final r = undo(s);
      expect(r.isApplied, isTrue);
      s = r.state;
      expect(s.configuration, same(base.configuration));
      expect(s.transfer.cargoIds.length, 180);
      expect(s.transfer.allCargo.length, 180);
    }
    expect(s.transfer, same(base.transfer));
    expect(s.undoRemaining, 10);
    expect(queries.snapshot(s).blockedCargo.length, 90);
  });
}
