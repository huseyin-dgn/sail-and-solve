import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'undo_checkpoints_test.dart' as undo;

GameTimePolicy timer({
  int? limit = 1000,
  GameAnimationTime animation = GameAnimationTime.exclude,
}) => GameTimePolicy(
  limitMilliseconds: limit,
  animationTime: animation,
  backgroundTime: GameBackgroundTime.pause,
  deadlineRule: GameDeadlineRule.inclusiveCommands,
  expiryRule: GameExpiryRule.freezePendingAndLose,
  rewind: GameTimeRewind.preserveElapsed,
);
GameConfiguration configuration(
  String name, {
  int? moves,
  int units = 1,
  GameTimePolicy? time,
  FutureMoveConfiguration? future,
}) => GameConfiguration(
  id: f.id(name),
  mode: GameMode.journey,
  initialTransfer: f.transfer(
    a: f.ship('s', units: units),
    items: [f.cargo('a'), if (units > 1) f.cargo('b')],
  ),
  matchingCatalog: f.catalog(),
  groups: f.independent,
  moveLimit: moves,
  undoLimit: 2,
  timePolicy: time,
  futureMove: future,
  checkpointPolicy: undo.policy(),
);
JourneyLevel level(
  String name,
  int order, {
  String? after,
  int version = 1,
  String port = 'port',
  String group = 'group',
  JourneyContentStatus status = JourneyContentStatus.development,
  bool verified = true,
  GameConfiguration Function()? build,
  Set<JourneyMechanic> mechanics = const {},
}) => JourneyLevel(
  id: f.id(name),
  version: version,
  order: order,
  portId: f.id(port),
  groupId: f.id(group),
  nameKey: name,
  difficulty: Difficulty.easy,
  status: status,
  unlockAfter: after == null ? null : f.id(after),
  mechanics: mechanics,
  solutionVerified: verified,
  buildConfiguration: build ?? () => configuration(name),
);
JourneyCampaign campaign({
  List<JourneyLevel>? levels,
  int version = 1,
  List<JourneyPort>? ports,
  List<JourneyGroup>? groups,
  String start = 'one',
}) => JourneyCampaign(
  id: f.id('campaign'),
  version: version,
  startLevelId: f.id(start),
  status: JourneyContentStatus.development,
  versionPolicy: JourneyVersionPolicy.exactLevelVersion,
  ports: ports ?? [JourneyPort(id: f.id('port'), order: 0, nameKey: 'port')],
  groups:
      groups ??
      [
        JourneyGroup(
          id: f.id('group'),
          portId: f.id('port'),
          order: 0,
          nameKey: 'group',
        ),
      ],
  levels: levels ?? [level('one', 0), level('two', 1, after: 'one')],
);
JourneyProgress empty(JourneyCampaign c) =>
    JourneyProgress(campaignId: c.id, campaignVersion: c.version);
GameState win(JourneyAttempt attempt) {
  var state = f.start(
    GameState.initial(
      sessionId: attempt.sessionId,
      configuration: attempt.configuration,
    ),
  );
  for (final cargo in state.configuration.initialCargoIds) {
    state = f.engine
        .execute(
          state,
          f.move(
            state,
            cargo.value,
            const CargoDestination.ship(),
            version: state.version,
          ),
        )
        .state;
  }
  return state;
}

GameState timed({int? limit = 1000, int units = 2, int? moves}) => f.start(
  GameState.initial(
    sessionId: f.id('timed'),
    configuration: configuration(
      'timed',
      units: units,
      time: timer(limit: limit),
      moves: moves,
    ),
  ),
);
GameCommandResult tick(GameState s, int elapsed) => f.engine.execute(
  s,
  AdvanceGameTime(
    sessionId: s.sessionId,
    expectedVersion: s.version,
    activeMilliseconds: elapsed,
  ),
);
void main() {
  test(
    'First level open, next locked, genuine manifest win opens successor',
    () {
      final c = campaign(), p = empty(c);
      expect(c.unlocked(p, f.id('one')), isTrue);
      expect(c.unlocked(p, f.id('two')), isFalse);
      expect(() => c.begin(p, f.id('two'), f.id('locked')), throwsStateError);
      final a = c.begin(p, f.id('one'), f.id('first'));
      final state = win(a);
      expect(state.status, GameSessionStatus.won);
      final next = p.record(c, a.finish(state));
      expect(c.unlocked(next, f.id('two')), isTrue);
      expect(c.previous(f.id('two'))!.id, f.id('one'));
      expect(c.next(f.id('two')), isNull);
      expect(identical(next, next.record(c, a.finish(state))), isTrue);
    },
  );
  test('Campaign and port completion use all actual level results', () {
    final c = campaign(
      ports: [
        JourneyPort(id: f.id('a'), order: 0, nameKey: 'a'),
        JourneyPort(id: f.id('b'), order: 1, nameKey: 'b'),
      ],
      groups: [
        JourneyGroup(id: f.id('ga'), portId: f.id('a'), order: 0, nameKey: 'a'),
        JourneyGroup(id: f.id('gb'), portId: f.id('b'), order: 1, nameKey: 'b'),
      ],
      levels: [
        level('one', 0, port: 'a', group: 'ga'),
        level('two', 1, after: 'one', port: 'b', group: 'gb'),
      ],
    );
    var p = empty(c);
    for (final l in c.levels) {
      final a = c.begin(p, l.id, f.id('attempt-${l.id}'));
      p = p.record(c, a.finish(win(a)));
    }
    expect(c.complete(p), isTrue);
    expect(c.levelsInPort(f.id('b')).single.id, f.id('two'));
    final replay = c.begin(p, f.id('one'), f.id('replay'));
    final next = p.record(c, replay.finish(win(replay)));
    expect(next.bestMoves(c.levels.first), 1);
    expect(c.complete(next), isTrue);
  });
  for (final fault in [
    'duplicate',
    'order',
    'cycle',
    'reference',
    'start',
    'version',
    'unverified',
    'mechanics',
    'config',
    'unreachable',
  ]) {
    test('Reject invalid campaign $fault', () {
      expect(
        () => campaign(
          start: fault == 'start' ? 'missing' : 'one',
          version: fault == 'version' ? 0 : 1,
          levels: switch (fault) {
            'duplicate' => [level('one', 0), level('one', 1, after: 'one')],
            'order' => [level('one', 0), level('two', 0, after: 'one')],
            'cycle' => [
              level('one', 0, after: 'two'),
              level('two', 1, after: 'one'),
            ],
            'reference' => [level('one', 0, port: 'missing')],
            'unverified' => [level('one', 0, verified: false)],
            'mechanics' => [
              level('one', 0, mechanics: {JourneyMechanic.balance}),
            ],
            'config' => [level('one', 0, build: () => configuration('wrong'))],
            'unreachable' => [
              level('one', 0),
              level('two', 1, after: 'missing'),
            ],
            _ => null,
          },
        ),
        throwsArgumentError,
      );
    });
  }
  test(
    'Result cannot be forged from active, unrelated or wrong-session state',
    () {
      final c = campaign(), a = c.begin(empty(c), f.id('one'), f.id('session'));
      final ready = GameState.initial(
        sessionId: a.sessionId,
        configuration: a.configuration,
      );
      expect(() => a.finish(ready), throwsStateError);
      expect(() => a.finish(f.start(ready)), throwsStateError);
      expect(
        () => a.finish(win(c.begin(empty(c), f.id('one'), f.id('other')))),
        throwsStateError,
      );
    },
  );
  test('Schema roundtrip retains removed level results and unknown fields', () {
    final c = campaign(), a = c.begin(empty(c), f.id('one'), f.id('session'));
    final p = empty(c).record(c, a.finish(win(a)));
    final raw = {
      ...p.toJson(),
      'futureExtra': {'keep': true},
    };
    final restored = JourneyProgress.fromJson(raw);
    expect(restored.records.keys, p.records.keys);
    expect(restored.toJson()['futureExtra'], {'keep': true});
    final revised = campaign(
      version: 2,
      levels: [
        level('one', 0, version: 2),
        level('three', 1, after: 'one'),
      ],
    );
    expect(revised.completed(restored, revised.levels.first), isFalse);
    expect(restored.records, hasLength(1));
    expect(restored.bestMoves(revised.levels.first), isNull);
  });
  test(
    'Reorder preserves identities and prior completion remains replayable',
    () {
      final old = campaign();
      var p = empty(old);
      for (final l in old.levels) {
        final a = old.begin(p, l.id, f.id(l.id.value));
        p = p.record(old, a.finish(win(a)));
      }
      final changed = campaign(
        version: 2,
        start: 'two',
        levels: [
          level('two', 0),
          level('one', 1, after: 'two'),
          level('new', 2, after: 'one'),
        ],
      );
      expect(changed.unlocked(p, f.id('two')), isTrue);
      expect(changed.unlocked(p, f.id('new')), isTrue);
      expect(p.records.values.map((r) => r.levelId).toSet(), {
        f.id('one'),
        f.id('two'),
      });
    },
  );
  for (final schema in [0, 2]) {
    test('Unsupported progress schema $schema is not silently reset', () {
      expect(
        () => JourneyProgress.fromJson({'schema': schema}),
        throwsA(isA<JourneyDataException>()),
      );
    });
  }
  test('Corrupt results and duplicate attempt IDs reject', () {
    final c = campaign(), a = c.begin(empty(c), f.id('one'), f.id('s'));
    final raw = empty(c).record(c, a.finish(win(a))).toJson();
    expect(
      () => JourneyProgress.fromJson({
        ...raw,
        'results': [...(raw['results'] as List), ...(raw['results'] as List)],
      }),
      throwsA(isA<JourneyDataException>()),
    );
    expect(
      () => JourneyProgress.fromJson({
        ...raw,
        'results': [
          {'won': true},
        ],
      }),
      throwsA(isA<JourneyDataException>()),
    );
  });
  test('Future campaign version blocks writes and immutable records reject mutation', () {
    final c = campaign();
    final future = JourneyProgress(campaignId: c.id, campaignVersion: 9);
    expect(
      () => c.unlocked(future, f.id('one')),
      throwsA(isA<JourneyDataException>()),
    );
    expect(() => future.records.clear(), throwsUnsupportedError);
  });
  test(
    'Clock pulse does not invalidate owner versions and pause ignores elapsed',
    () {
      final s = timed();
      final r = tick(s, 500);
      expect(r.isApplied, isTrue);
      expect(r.state.version, s.version);
      expect(r.state.transfer, same(s.transfer));
      final paused = f.engine
          .execute(
            r.state,
            PauseGame(sessionId: s.sessionId, expectedVersion: r.state.version),
          )
          .state;
      expect(tick(paused, 900).isApplied, isFalse);
      expect(paused.activeElapsedMilliseconds, 500);
    },
  );
  test(
    'Exact deadline command can win and last permitted move is counted once',
    () {
      final s = timed(units: 1, moves: 1);
      final r = f.engine.execute(
        s,
        f.move(s, 'a', const CargoDestination.ship(), version: s.version),
        activeElapsedMilliseconds: 1000,
      );
      expect(r.state.status, GameSessionStatus.won);
      expect(r.state.movesUsed, 1);
      expect(r.state.activeElapsedMilliseconds, 1000);
      expect(
        r.events.where((e) => e.kind == GameEventKind.gameWon),
        hasLength(1),
      );
    },
  );
  test(
    'Late action loses without moving cargo and terminal event occurs once',
    () {
      final s = timed(units: 1);
      final r = f.engine.execute(
        s,
        f.move(s, 'a', const CargoDestination.ship(), version: s.version),
        activeElapsedMilliseconds: 1001,
      );
      expect(r.isApplied, isFalse);
      expect(r.state.status, GameSessionStatus.lost);
      expect(r.state.transfer, same(s.transfer));
      expect(r.state.movesUsed, 0);
      expect(
        r.events.where((e) => e.kind == GameEventKind.gameLost),
        hasLength(1),
      );
      expect(tick(r.state, 2000).events, isEmpty);
    },
  );
  test('Clock cannot run backwards or be forced through another session', () {
    final s = tick(timed(), 500).state;
    expect(tick(s, 400).issue, GameCommandIssue.invalidTime);
    final r = f.engine.execute(
      s,
      AdvanceGameTime(
        sessionId: f.id('wrong'),
        expectedVersion: s.version,
        activeMilliseconds: 9999,
      ),
    );
    expect(r.state, same(s));
  });
  test('Unlimited timing and untimed original behavior remain distinct', () {
    final measured = tick(timed(limit: null), 999999).state;
    expect(measured.status, GameSessionStatus.active);
    expect(measured.remainingMilliseconds, isNull);
    final normal = f.start(
      GameState.initial(
        sessionId: f.id('plain'),
        configuration: configuration('plain'),
      ),
    );
    expect(tick(normal, 1).isApplied, isFalse);
    expect(() => timer(limit: 0), throwsArgumentError);
    expect(() => timer(limit: -1), throwsArgumentError);
  });
  test('Undo/checkpoint preserve current elapsed time and existing departure barriers', () {
    var s = timed();
    s = f.engine
        .execute(
          s,
          f.move(s, 'a', const CargoDestination.ship(), version: s.version),
          activeElapsedMilliseconds: 300,
        )
        .state;
    final cp = undo.capture(s).state;
    final after = tick(cp, 700).state;
    final restored = undo.undo(after);
    expect(restored.isApplied, isTrue);
    expect(restored.state.activeElapsedMilliseconds, 700);
    expect(
      restored.state.transfer.fleet.activeShips.single.loadedCargo,
      isEmpty,
    );
  });
  test(
    'Expiry freezes pending Future Move reservations without advancing turns',
    () {
      final future = FutureMoveConfiguration(
        enabled: true,
        delays: {f.id('a'): 3},
        maxPending: 1,
        cancellationLimit: 1,
        cancellationConsumesMove: true,
      );
      var s = f.start(
        GameState.initial(
          sessionId: f.id('future'),
          configuration: configuration(
            'future',
            units: 2,
            time: timer(),
            future: future,
          ),
        ),
      );
      s = f.engine
          .execute(
            s,
            f.move(s, 'a', const CargoDestination.ship(), version: s.version),
            activeElapsedMilliseconds: 20,
          )
          .state;
      final lost = tick(s, 1001).state;
      expect(lost.status, GameSessionStatus.lost);
      expect(lost.turn, s.turn);
      expect(lost.futureMoves, same(s.futureMoves));
    },
  );
  test('Timed checkpoint restore preserves spent elapsed rather than snapshot time', () {
    var s = timed(units: 3);
    s = f.engine
        .execute(
          s,
          f.move(s, 'a', const CargoDestination.ship(), version: s.version),
          activeElapsedMilliseconds: 200,
        )
        .state;
    final captured = undo.capture(s).state;
    s = f.engine
        .execute(
          captured,
          f.move(
            captured,
            'b',
            const CargoDestination.ship(),
            version: captured.version,
          ),
          activeElapsedMilliseconds: 400,
        )
        .state;
    s = tick(s, 800).state;
    final restored = undo.restore(s, captured.checkpoint!);
    expect(restored.isApplied, isTrue);
    expect(restored.state.activeElapsedMilliseconds, 800);
    expect(
      restored.state.transfer.fleet.activeShips.single.loadedCargo,
      hasLength(1),
    );
  });
  test('Time policies do not implicitly enable an Endless mode engine', () {
    expect(
      () => GameConfiguration(
        id: f.id('endless'),
        mode: GameMode.endless,
        initialTransfer: f.transfer(),
        matchingCatalog: f.catalog(),
        timePolicy: timer(),
      ),
      throwsA(isA<GameConfigurationException>()),
    );
  });
}
