import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as endless;
import 'game_engine_test.dart' as f;
import 'journey_stars_test.dart' as stars;
import 'journey_test.dart' as j;

void main() {
  final policy = ProgressionPolicy.development(), c = stars.campaign();
  final engine = PlayerProgressionEngine(policy);
  test('real first win produces finite XP-level-achievement-money chain and one manual claim', () {
    final before = PlayerProgression.initial('owner', policy),
        previous = j.empty(c);
    final attempt = c.begin(previous, f.id('one'), f.id('actual-first'));
    final terminal = stars.solve(attempt);
    final settled = engine.journey(before, attempt, terminal, previous);
    expect(settled.xpAward.amount, greaterThan(40));
    expect(settled.xpAward.after.level, greaterThan(1));
    expect(settled.after.wallet.balance, greaterThan(30));
    expect(settled.after.achievements['first']!.unlocked, isTrue);
    expect(
      settled.after.rewards.values.where(
        (r) => r.mode == RewardClaimMode.manual && !r.claimed,
      ),
      hasLength(1),
    );
    final duplicate = engine.journey(
      settled.after,
      attempt,
      terminal,
      previous,
    );
    expect(duplicate.duplicate, isTrue);
    expect(duplicate.after, same(settled.after));
    final loaded = PlayerProgression.fromJson(
      jsonDecode(jsonEncode(settled.after.toJson())),
      'owner',
      policy,
    );
    final reward = loaded.rewards.values.firstWhere((r) => !r.claimed);
    final claimed = engine.claim(loaded, reward.claimId);
    expect(claimed.currency, 5);
    expect(engine.claim(claimed.after, reward.claimId).duplicate, isTrue);
    expect(() => engine.claim(loaded, 'not-eligible'), throwsStateError);
    expect(
      () => PlayerProgression.fromJson(loaded.toJson(), 'another', policy),
      throwsArgumentError,
    );
  });
  test(
    '1 to 2 to 3 to 2 stars grants each threshold once and no replay farming',
    () {
      var p = PlayerProgression.initial('owner', policy), progress = j.empty(c);
      var index = 0;
      for (final detours in [2, 1, 0, 1]) {
        final attempt = c.begin(
          progress,
          f.id('one'),
          f.id('attempt-${index++}'),
        );
        final terminal = stars.solve(attempt, detours: detours);
        final result = engine.journey(p, attempt, terminal, progress);
        if (index == 4) expect(result.xpAward.amount, 0);
        p = result.after;
        progress = progress.record(c, attempt.finish(terminal));
      }
      expect(
        p.rewards.values.where((r) => r.source == RewardSource.firstCompletion),
        hasLength(1),
      );
      expect(
        p.rewards.values.where((r) => r.source == RewardSource.starImprovement),
        hasLength(3),
      );
      expect(p.statistics[PlayerMetric.stars], 3);
      expect(p.statistics[PlayerMetric.uniqueLevels], 1);
      final second = c.begin(progress, f.id('two'), f.id('port-finish'));
      final finalState = j.win(second);
      final finished = engine.journey(p, second, finalState, progress);
      expect(
        finished.after.rewards.values.where(
          (r) => r.source == RewardSource.port,
        ),
        hasLength(1),
      );
    },
  );
  test('nonterminal and arbitrary result claims cannot settle', () {
    final attempt = c.begin(j.empty(c), f.id('one'), f.id('not-won'));
    final state = GameState.initial(
      configuration: attempt.configuration,
      sessionId: attempt.sessionId,
    );
    expect(
      () => engine.journey(
        PlayerProgression.initial('o', policy),
        attempt,
        state,
        j.empty(c),
      ),
      throwsStateError,
    );
    expect(() => RewardBundle(xp: -1), throwsArgumentError);
  });
  test('Endless settles only on valid termination and stays stable across resume/compaction', () {
    final config = EndlessDevelopment.configuration(checkpointInterval: 4);
    final run = EndlessJournal(
      initialConfiguration: config,
      sessionId: f.id('stable-run'),
    );
    final p = PlayerProgression.initial('owner', policy);
    for (var i = 0; i < 12; i++) {
      expect(endless.shipOne(run).isApplied, isTrue);
    }
    expect(() => engine.endless(p, run), throwsStateError);
    final score = policy.score.calculate(playerSessionMetrics(run.state));
    run.compact();
    expect(policy.score.calculate(playerSessionMetrics(run.state)), score);
    final resumed = EndlessJournal.restore(
      jsonDecode(jsonEncode(run.snapshot('owner'))),
      configuration: config,
      owner: 'owner',
      resumedSessionId: f.id('resume-run'),
    );
    resumed.execute(
      EndEndlessRun(
        sessionId: resumed.state.sessionId,
        expectedVersion: resumed.state.version,
      ),
    );
    final r = engine.endless(p, resumed);
    expect(r.endlessResult!.id, 'endless/stable-run');
    expect(r.endlessResult!.score, score);
    expect(r.newRecords, containsAll(PersonalRecordKind.values));
    expect(engine.endless(r.after, resumed).duplicate, isTrue);
    expect(
      r.after.statistics[PlayerMetric.physicalCargo],
      playerSessionMetrics(resumed.state)[PlayerMetric.physicalCargo],
    );
  });
  test(
    'score weights difficulty penalties integer safety and policy partitions',
    () {
      final score = EndlessScorePolicy(
        id: 'fixture',
        version: 2,
        weights: {PlayerMetric.obligations: 10},
        penalties: {PlayerMetric.assistance: 7},
        stagePercent: 50,
      );
      expect(
        score.calculate({
          PlayerMetric.obligations: 2,
          PlayerMetric.stage: 2,
          PlayerMetric.assistance: 1,
        }),
        33,
      );
      expect(score.calculate({PlayerMetric.assistance: 100}), 0);
      expect(
        () => score.calculate({PlayerMetric.obligations: -1}),
        throwsArgumentError,
      );
      expect(
        () => score.calculate({PlayerMetric.obligations: progressionMaximum}),
        throwsStateError,
      );
    },
  );
}
