import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'journey_test.dart' as j;

JourneyStarPolicy stars({int version = 1}) => JourneyStarPolicy(
  version: version,
  two: JourneyStarRequirement(maxMoves: 4),
  three: JourneyStarRequirement(maxMoves: 2, maxUndo: 0, maxAssistance: 0),
);
JourneyCampaign campaign({JourneyStarPolicy? policy, int version = 1}) =>
    j.campaign(
      levels: [
        JourneyLevel(
          id: f.id('one'),
          version: version,
          order: 0,
          portId: f.id('port'),
          groupId: f.id('group'),
          nameKey: 'one',
          difficulty: Difficulty.easy,
          status: JourneyContentStatus.development,
          unlockAfter: null,
          mechanics: const {},
          solutionVerified: true,
          stars: policy ?? stars(),
          buildConfiguration: () => GameConfiguration(
            id: f.id('one'),
            mode: GameMode.journey,
            initialTransfer: f.transfer(
              items: [f.cargo('a'), f.cargo('b')],
              a: f.ship('ship', units: 2),
            ),
            matchingCatalog: f.catalog(),
            groups: f.independent,
            undoLimit: 2,
            assistance: EndlessDevelopment.assistance(),
          ),
        ),
        j.level('two', 1, after: 'one'),
      ],
    );
GameState solve(
  JourneyAttempt attempt, {
  int detours = 0,
  bool hint = false,
  bool undo = false,
}) {
  var s = f.start(
    GameState.initial(
      sessionId: attempt.sessionId,
      configuration: attempt.configuration,
    ),
  );
  if (hint)
    s = f.engine
        .execute(
          s,
          UseAssistance(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            kind: AssistanceKind.hint,
          ),
        )
        .state;
  GameState move(String cargo, CargoDestination target) {
    final r = f.engine.execute(s, f.move(s, cargo, target, version: s.version));
    expect(r.isApplied, isTrue, reason: '${r.issue}/${r.transfer?.issue}');
    return r.state;
  }

  s = move('a', CargoDestination.ship(f.id('ship')));
  if (undo) {
    s = f.engine
        .execute(
          s,
          UndoCommand(sessionId: s.sessionId, expectedVersion: s.version),
        )
        .state;
    s = move('a', CargoDestination.ship(f.id('ship')));
  }
  for (var i = 0; i < detours; i++) {
    s = move('a', CargoDestination.storage(f.id('storage')));
    s = move('a', CargoDestination.ship(f.id('ship')));
  }
  return move('b', CargoDestination.ship(f.id('ship')));
}

void main() {
  for (final (detours, expected) in [(0, 3), (1, 2), (2, 1)]) {
    test(
      'genuine win yields $expected stars with $detours legal retrieval detours',
      () {
        final c = campaign(), empty = j.empty(campaign());
        final attempt = c.begin(empty, f.id('one'), f.id('attempt'));
        final terminal = solve(attempt, detours: detours);
        expect(terminal.status, GameSessionStatus.won);
        expect(attempt.finish(terminal).stars!.count, expected);
      },
    );
  }
  test(
    'best stars survive 1, 3, 2 replays and duplicate terminal submission',
    () {
      final c = campaign();
      var progress = j.empty(c);
      for (final detours in [2, 0, 1]) {
        final a = c.begin(progress, f.id('one'), f.id('attempt-$detours'));
        final r = a.finish(solve(a, detours: detours));
        progress = progress.record(c, r);
        expect(progress.record(c, r), same(progress));
      }
      expect(progress.bestStars(c.levels.first), 3);
      expect(progress.bestMoves(c.levels.first), 2);
      expect(
        JourneyProgress.fromJson(jsonDecode(jsonEncode(progress.toJson())))
            .bestStars(c.levels.first),
        3,
      );
      expect(c.unlocked(progress, f.id('two')), isTrue);
    },
  );
  test(
    'one-star completion unlocks next level without a three-star requirement',
    () {
      final c = campaign();
      var p = j.empty(c);
      final a = c.begin(p, f.id('one'), f.id('attempt'));
      p = p.record(c, a.finish(solve(a, detours: 2)));
      expect(p.bestStars(c.levels.first), 1);
      expect(c.unlocked(p, f.id('two')), isTrue);
    },
  );
  test(
    'legacy completion stays completed and unlocked while stars remain unknown',
    () {
      final c = campaign(),
          a = campaign().begin(
            j.empty(campaign()),
            f.id('one'),
            f.id('attempt'),
          );
      final record = a.finish(solve(a)).toJson()..remove('stars');
      final loaded = JourneyProgress.fromJson({
        'schema': 1,
        'campaign': c.id.value,
        'campaignVersion': 1,
        'results': [record],
      });
      expect(c.completed(loaded, c.levels.first), isTrue);
      expect(loaded.bestStars(c.levels.first), isNull);
      expect(c.unlocked(loaded, f.id('two')), isTrue);
    },
  );
  test('help and undo policies use real nonrefunded usage', () {
    final c = campaign();
    for (final useUndo in [true, false]) {
      final a = c.begin(j.empty(c), f.id('one'), f.id('attempt-$useUndo'));
      final result = a.finish(solve(a, undo: useUndo, hint: !useUndo));
      expect(result.stars!.count, 2);
      expect(result.mechanicStats[useUndo ? 'undo' : 'assistance'], 1);
    }
  });
  test('incompatible thresholds, unknown facts and negative requirements are rejected', () {
    expect(() => JourneyStarRequirement(maxMoves: -1), throwsArgumentError);
    expect(
      () => JourneyStarPolicy(
        version: 1,
        two: JourneyStarRequirement(maxMoves: 2),
        three: JourneyStarRequirement(maxMoves: 3),
      ),
      throwsArgumentError,
    );
    expect(
      () => JourneyStarPolicy(
        version: 1,
        two: JourneyStarRequirement(facts: ['unknown']),
        three: JourneyStarRequirement(facts: ['unknown']),
      ),
      throwsArgumentError,
    );
  });
  test(
    'level and star-policy version changes do not compare incompatible ratings',
    () {
      final c = campaign();
      final a = c.begin(j.empty(c), f.id('one'), f.id('attempt'));
      final p = j.empty(c).record(c, a.finish(solve(a)));
      expect(p.bestStars(campaign(version: 2).levels.first), isNull);
      expect(
        p.bestStars(campaign(policy: stars(version: 2)).levels.first),
        isNull,
      );
      expect(c.completed(p, c.levels.first), isTrue);
    },
  );
  test('a loss has zero stars and uncompleted/active states cannot manufacture awards', () {
    final s = j.timed(limit: 1);
    final lost = j.tick(s, 2).state;
    expect(stars().evaluate(lost).count, 0);
    expect(() => stars().evaluate(s), throwsStateError);
    expect(
      () => JourneyStarAward.decode({
        'count': 3,
        'policy': 1,
        'conditions': {},
      }, won: false),
      throwsFormatException,
    );
  });
}
