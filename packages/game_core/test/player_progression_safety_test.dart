import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'endless_engine_test.dart' as endless;
import 'game_engine_test.dart' as f;
import 'journey_stars_test.dart' as stars;
import 'journey_test.dart' as j;
import 'linked_cargo_test.dart' as linked;

ProgressionPolicy variant(
  ProgressionPolicy p, {
  int history = 2,
  int receipts = 4096,
  int chain = 512,
  int replay = 0,
  int version = 1,
  XpCurve? curve,
  EndlessScorePolicy? score,
  Map<String, RewardDefinition>? rewards,
}) => ProgressionPolicy(
  id: p.id,
  version: version,
  curve: curve ?? p.curve,
  catalog: p.catalog,
  rewards: rewards ?? p.rewards,
  sourceRewards: p.sourceRewards,
  score: score ?? p.score,
  economyVersion: p.economyVersion,
  startingCurrency: p.startingCurrency,
  maximumBalance: p.maximumBalance,
  historyLimit: history,
  resultReceiptLimit: receipts,
  chainLimit: chain,
  replayLimit: replay,
  endlessXpPerGoal: p.endlessXpPerGoal,
  endlessCurrencyPerWave: p.endlessCurrencyPerWave,
  services: p.services,
);
EndlessJournal ended(String id, int commands) {
  final run = EndlessJournal(
    initialConfiguration: EndlessDevelopment.configuration(
      checkpointInterval: 4,
    ),
    sessionId: f.id(id),
  );
  for (var i = 0; i < commands; i++) {
    expect(endless.shipOne(run).isApplied, isTrue);
  }
  expect(
    run
        .execute(
          EndEndlessRun(
            sessionId: run.state.sessionId,
            expectedVersion: run.state.version,
          ),
        )
        .isApplied,
    isTrue,
  );
  return run;
}

void main() {
  final base = ProgressionPolicy.development();
  test(
    'score versions retain independent records after global history pruning',
    () {
      final old = variant(base, history: 1);
      final first = PlayerProgressionEngine(old)
          .endless(PlayerProgression.initial('p', old), ended('old-score', 12));
      final newer = variant(
        base,
        version: 2,
        history: 1,
        score: EndlessScorePolicy(
          id: base.score.id,
          version: 2,
          weights: {PlayerMetric.obligations: 1},
        ),
      );
      final engine = PlayerProgressionEngine(newer);
      final second = engine.endless(
        engine.migrate(first.after, old),
        ended('new-score', 6),
      );
      final key = second.endlessResult!.comparisonKey;
      expect(key, isNot(first.endlessResult!.comparisonKey));
      expect(second.after.records, hasLength(2));
      expect(second.after.recent, hasLength(1));
      expect(second.after.bestFor(key).first.id, 'endless/new-score');
      final loaded = PlayerProgression.fromJson(
        second.after.toJson(),
        'p',
        newer,
      );
      expect(loaded.bestFor(key).first.id, 'endless/new-score');
      expect(
        loaded.bestFor(first.endlessResult!.comparisonKey).first.id,
        'endless/old-score',
      );
    },
  );
  test('helper components are claimed once and redeem through the same service ledger', () {
    final policy = variant(
      base,
      rewards: {
        ...base.rewards,
        'achievement-manual': RewardDefinition(
          'achievement-manual',
          RewardBundle(rights: {AssistanceKind.hint: 1}),
          mode: RewardClaimMode.manual,
        ),
      },
    );
    final c = stars.campaign(), progress = j.empty(stars.campaign());
    final a = c.begin(progress, f.id('one'), f.id('helper-reward'));
    final e = PlayerProgressionEngine(policy);
    final won = e
        .journey(
          PlayerProgression.initial('p', policy),
          a,
          stars.solve(a),
          progress,
        )
        .after;
    final claim = won.rewards.values.firstWhere((r) => !r.claimed);
    final claimed = e.claim(won, claim.claimId).after;
    expect(claimed.rights[AssistanceKind.hint], 1);
    final redeemed = e.purchase(claimed, 'paid-hint', 'entitlement');
    expect(redeemed.rights[AssistanceKind.hint], 0);
    expect(redeemed.wallet.balance, claimed.wallet.balance);
    expect(e.purchase(redeemed, 'paid-hint', 'entitlement'), same(redeemed));
    expect(e.claim(redeemed, claim.claimId).duplicate, isTrue);
  });
  test('independent personal records survive history pruning, lower scores and exact ties', () {
    final policy = variant(base), e = PlayerProgressionEngine(policy);
    var p = PlayerProgression.initial('p', policy);
    final first = e.endless(p, ended('highest', 12));
    p = first.after;
    final key = first.endlessResult!.comparisonKey;
    p = e.endless(p, ended('tie', 12)).after;
    expect(p.records[key]![PersonalRecordKind.score]!.id, 'endless/highest');
    p = e.endless(p, ended('lower', 6)).after;
    p = e.endless(p, ended('empty', 0)).after;
    expect(p.recent, hasLength(2));
    expect(p.best, hasLength(2));
    expect(p.records[key]![PersonalRecordKind.score]!.id, 'endless/highest');
    expect(p.recentFor(scoreVersion: 999), isEmpty);
    expect(p.bestFor(key).first.id, 'endless/highest');
    final loaded = PlayerProgression.fromJson(
      jsonDecode(jsonEncode(p.toJson())),
      'p',
      policy,
    );
    expect(
      loaded.records[key]![PersonalRecordKind.waves]!.id,
      'endless/highest',
    );
    final corrupt = jsonDecode(jsonEncode(p.toJson())) as Map;
    corrupt['recent'][0]['score'] = 999999;
    expect(
      () => PlayerProgression.fromJson(corrupt, 'p', policy),
      throwsArgumentError,
    );
  });
  test('explicit policy migration preserves historical XP, claims and wallet without regrant', () {
    final campaign = stars.campaign(), old = PlayerProgressionEngine(base);
    final progress = j.empty(campaign),
        a = campaign.begin(progress, f.id('one'), f.id('migration'));
    final terminal = stars.solve(a);
    final earned = old
        .journey(PlayerProgression.initial('p', base), a, terminal, progress)
        .after;
    final newer = variant(
      base,
      version: 2,
      curve: XpCurve(
        id: 'new-curve',
        version: 2,
        thresholds: [0, 1, 2],
        capAtMaximum: true,
      ),
    );
    expect(
      () => PlayerProgression.fromJson(earned.toJson(), 'p', newer),
      throwsStateError,
    );
    final migrated = PlayerProgressionEngine(newer).migrate(earned, base);
    expect(migrated.xp, earned.xp);
    expect(migrated.wallet.balance, earned.wallet.balance);
    expect(migrated.rewards.keys, earned.rewards.keys);
    final r = PlayerProgressionEngine(newer)
        .journey(migrated, a, terminal, progress);
    expect(r.duplicate, isTrue);
    expect(r.after.xp, earned.xp);
    expect(
      newer.curve
          .award(
            transactionId: 'no-drop',
            profileId: 'p',
            source: 's',
            previous: earned.xp,
            amount: 100,
          )
          .after
          .total,
      earned.xp,
    );
  });
  test(
    'bounded replay rewards and receipt exhaustion do not enable farming',
    () {
      final rewards = {
        ...base.rewards,
        'replay': RewardDefinition('replay', RewardBundle(xp: 1)),
      };
      final p = ProgressionPolicy(
        id: base.id,
        version: 1,
        curve: base.curve,
        catalog: base.catalog,
        rewards: rewards,
        sourceRewards: {...base.sourceRewards, RewardSource.replay: 'replay'},
        score: base.score,
        replayLimit: 1,
      );
      final e = PlayerProgressionEngine(p), c = stars.campaign();
      var state = PlayerProgression.initial('p', p), progress = j.empty(c);
      for (var i = 0; i < 4; i++) {
        final a = c.begin(progress, f.id('one'), f.id('replay-$i'));
        final actual = stars.solve(a);
        final result = e.journey(state, a, actual, progress);
        if (i == 3) expect(result.xpAward.amount, 0);
        state = result.after;
        progress = progress.record(c, a.finish(actual));
      }
      expect(
        state.rewards.values.where((r) => r.source == RewardSource.replay),
        hasLength(1),
      );
      final limited = variant(base, receipts: 1),
          engine = PlayerProgressionEngine(limited);
      final initial = PlayerProgression.initial('p', limited);
      final first = engine.endless(initial, ended('bounded-first', 0));
      expect(
        () => engine.endless(first.after, ended('bounded-second', 0)),
        throwsStateError,
      );
      expect(first.after.processedResults, hasLength(1));
    },
  );
  test('reward chain rejects atomically at its configured bound', () {
    final limited = variant(base, chain: 1), c = stars.campaign();
    final before = PlayerProgression.initial('p', limited),
        progress = j.empty(c);
    final a = c.begin(progress, f.id('one'), f.id('chain'));
    expect(
      () =>
          PlayerProgressionEngine(limited)
              .journey(before, a, stars.solve(a), progress),
      throwsStateError,
    );
    expect(before.xp, 0);
    expect(before.wallet.balance, 0);
    expect(before.rewards, isEmpty);
  });
  test('Undo and checkpoint restore rewind mechanic achievements but retain spent rights', () {
    var s = linked.setup(
      checkpoint: CheckpointPolicy(
        restoreLimit: 1,
        authorize: (_, _, moves) => moves,
      ),
    );
    final cp = f.engine.execute(
      s,
      CreateCheckpoint(sessionId: s.sessionId, expectedVersion: s.version),
    );
    expect(cp.isApplied, isTrue);
    s = cp.state;
    final moved = linked.send(s);
    expect(moved.isApplied, isTrue);
    expect(moved.state.runtime.settledMechanics['linkedCargo'], 1);
    final undone = f.engine.execute(
      moved.state,
      UndoCommand(sessionId: s.sessionId, expectedVersion: moved.state.version),
    );
    expect(undone.isApplied, isTrue);
    expect(undone.state.runtime.settledMechanics['linkedCargo'] ?? 0, 0);
    expect(undone.state.runtime.mechanics['linkedCargo'], 1);
    expect(undone.state.runtime.undoUsed, 1);
    final again = linked.send(undone.state);
    expect(again.isApplied, isTrue);
    final restored = f.engine.execute(
      again.state,
      RestoreCheckpoint(
        sessionId: s.sessionId,
        expectedVersion: again.state.version,
        checkpoint: cp.checkpoint!,
      ),
    );
    expect(restored.isApplied, isTrue);
    expect(restored.state.runtime.settledMechanics['linkedCargo'] ?? 0, 0);
    expect(restored.state.runtime.checkpointsUsed, 1);
  });
  test('genuine loss records its reason/statistics without a first-completion reward', () {
    final c = j.campaign(
      levels: [
        j.level(
          'one',
          0,
          build: () =>
              j.configuration('one', units: 2, time: j.timer(limit: 1)),
        ),
      ],
    );
    final progress = j.empty(c),
        a = c.begin(j.empty(c), f.id('one'), f.id('lost'));
    final started = f.start(
      GameState.initial(configuration: a.configuration, sessionId: a.sessionId),
    );
    final lost = f.engine
        .execute(
          started,
          AdvanceGameTime(
            sessionId: started.sessionId,
            expectedVersion: started.version,
            activeMilliseconds: 2,
          ),
        )
        .state;
    expect(lost.status, GameSessionStatus.lost);
    final result = PlayerProgressionEngine(base)
        .journey(PlayerProgression.initial('p', base), a, lost, progress);
    expect(result.xpAward.amount, 0);
    expect(result.after.statistics[PlayerMetric.journeyLosses], 1);
    expect(result.after.journeyStatistics.runs, 1);
    expect(result.after.journeyStatistics.losses, 1);
    expect(result.after.journeyStatistics.wins, 0);
    expect(result.after.endlessStatistics.runs, 0);
    expect(
      result.after.rewards.values.where(
        (r) => r.source == RewardSource.firstCompletion,
      ),
      isEmpty,
    );
  });
}
