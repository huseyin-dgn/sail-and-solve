import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'journey_stars_test.dart' as stars;
import 'journey_test.dart' as journey;
import 'player_progression_safety_test.dart' as safety;

void main() {
  final policy = ProgressionPolicy.development();
  test(
    'mode counters survive pruning, reload, duplicate results and migration',
    () {
      final p = safety.variant(policy, history: 1),
          engine = PlayerProgressionEngine(p);
      final campaign = stars.campaign(),
          progress = journey.empty(stars.campaign());
      final attempt = campaign.begin(
        progress,
        f.id('one'),
        f.id('mode-journey'),
      );
      final j = engine.journey(
        PlayerProgression.initial('p', p),
        attempt,
        stars.solve(attempt),
        progress,
      );
      final firstRun = safety.ended('mode-endless-one', 6),
          secondRun = safety.ended('mode-endless-two', 12);
      final first = engine.endless(j.after, firstRun);
      final second = engine.endless(first.after, secondRun);
      final loaded = PlayerProgression.fromJson(
        jsonDecode(jsonEncode(second.after.toJson())),
        'p',
        p,
      );
      expect(loaded.recent.length, 1);
      expect(loaded.journeyStatistics.runs, 1);
      expect(loaded.journeyStatistics.wins, 1);
      expect(loaded.endlessStatistics.runs, 2);
      expect(loaded.endlessStatistics.wins, 0); // Ending a run is not a win.
      expect(loaded.endlessStatistics.losses, 0);
      expect(
        loaded.endlessStatistics.value(PlayerMetric.ships),
        first.endlessResult!.metrics[PlayerMetric.ships]! +
            second.endlessResult!.metrics[PlayerMetric.ships]!,
      );
      final duplicate = engine.endless(loaded, firstRun);
      expect(duplicate.after.endlessStatistics.runs, 2);
      expect(duplicate.duplicate, isTrue);
      expect(
        () => loaded.endlessStatistics.metrics[PlayerMetric.ships] = 9,
        throwsUnsupportedError,
      );
      final newer = safety.variant(p, version: 2, history: 1);
      expect(
        PlayerProgressionEngine(newer)
            .migrate(loaded, p)
            .endlessStatistics
            .runs,
        2,
      );
      final old = loaded.toJson()
        ..remove('journeyStatistics')
        ..remove('endlessStatistics');
      final legacy = PlayerProgression.fromJson(old, 'p', p);
      expect(legacy.statistics, loaded.statistics);
      expect(legacy.journeyStatistics.completeHistory, isFalse);
      expect(legacy.endlessStatistics.runs, 0);
      final afterLegacy = engine
          .endless(legacy, safety.ended('post-migration', 1))
          .after;
      expect(afterLegacy.endlessStatistics.runs, 1);
      expect(afterLegacy.endlessStatistics.completeHistory, isFalse);
      expect(
        () => ModeStatistics.fromJson({
          'schema': 1,
          'complete': true,
          'runs': 0,
          'wins': 1,
          'losses': 0,
          'metrics': {},
        }),
        throwsArgumentError,
      );
    },
  );
  test(
    'achievement projection separates locked progress completed and claimed',
    () {
      final engine = PlayerProgressionEngine(policy),
          initial = PlayerProgression.initial('p', policy);
      expect(
        initial.achievementViews(policy).first.status,
        AchievementStatus.locked,
      );
      final campaign = stars.campaign(),
          progress = journey.empty(stars.campaign());
      final attempt = campaign.begin(progress, f.id('one'), f.id('projection'));
      final after = engine
          .journey(initial, attempt, stars.solve(attempt), progress)
          .after;
      final view = after
          .achievementViews(policy)
          .firstWhere((v) => v.id == 'first');
      expect(view.status, AchievementStatus.completed);
      expect(view.claimable, isTrue);
      final claim = after.rewards.values.firstWhere(
        (r) => r.source == RewardSource.achievement && r.sourceId == 'first',
      );
      expect(
        engine
            .claim(after, claim.claimId)
            .after
            .achievementViews(policy)
            .firstWhere((v) => v.id == 'first')
            .status,
        AchievementStatus.claimed,
      );
      final partial = AchievementView(
        policy.catalog.definitions.first,
        const AchievementProgress(1, null),
        claimable: false,
        claimed: false,
      );
      expect(partial.status, AchievementStatus.inProgress);
    },
  );
  test('login uses the configured economy reward and claim mode', () {
    final economy = ProgressionPolicy(
      id: policy.id,
      version: policy.version,
      curve: policy.curve,
      catalog: policy.catalog,
      rewards: policy.rewards,
      sourceRewards: {
        ...policy.sourceRewards,
        RewardSource.dailyLogin: 'first',
      },
      score: policy.score,
    );
    final daily = DailyPolicy(
      loginEnabled: true,
      mode: RewardClaimMode.manual,
      loginReward: RewardBundle(currency: 999),
    );
    final result = DailyMissionEngine(daily, economy).refresh(
      DailyProgress(owner: 'p'),
      PlayerProgression.initial('p', economy),
      DateTime.utc(2026, 12, 11),
    );
    final reward = result.player.rewards.values.singleWhere(
      (r) => r.source == RewardSource.dailyLogin,
    );
    expect(reward.bundle.toJson(), economy.rewards['first']!.bundle.toJson());
    expect(reward.mode, RewardClaimMode.automatic);
    expect(reward.claimed, isTrue);
  });
  test('tutorial skip resume replay and completion survive owner-scoped serialization', () {
    for (final definition in TutorialDefinition.catalog) {
      var p = const TutorialProgress().start().advance(definition).skip();
      expect(p.step, 1);
      expect(p.start().step, 1);
      p = p.start();
      while (p.status == TutorialStatus.inProgress) {
        p = p.advance(definition);
      }
      final profile = TutorialProfile('p').update(definition.topic, p);
      final restored = TutorialProfile.fromJson(
        jsonDecode(jsonEncode(profile.toJson())),
        'p',
      );
      expect(restored.forTopic(definition.topic).completedOnce, isTrue);
      final replay = restored.forTopic(definition.topic).start(replay: true);
      expect(replay.step, 0);
      expect(replay.skip().completedOnce, isTrue);
      expect(
        () => TutorialProfile.fromJson(profile.toJson(), 'foreign'),
        throwsArgumentError,
      );
      expect(() => p.advance(definition), throwsStateError);
    }
    expect(
      () => TutorialProfile.fromJson({'schema': 2}, 'p'),
      throwsArgumentError,
    );
  });
  test('login defaults grant no invented economy and ledger fences stale daily fragments', () {
    final now = DateTime.utc(2026, 12, 11), disabled = DailyPolicy();
    expect(disabled.loginEnabled, isFalse);
    expect(disabled.loginReward.currency, 0);
    final configured = DailyPolicy(
      loginEnabled: true,
      offsetMinutes: 180,
      loginReward: RewardBundle(currency: 7),
      mode: RewardClaimMode.manual,
    );
    final engine = DailyMissionEngine(configured, policy),
        initial = DailyProgress(owner: 'p');
    final player = PlayerProgression.initial('p', policy);
    final a = engine.refresh(initial, player, now);
    final view = DailyLoginView(a.daily, a.player, configured, now);
    expect(view.claimable, isTrue);
    expect(view.streak, 1);
    expect(view.lastRewardDate, DateTime.utc(2026, 12, 10, 21));
    expect(view.nextEligibleDate, DateTime.utc(2026, 12, 11, 21));
    final claimed = PlayerProgressionEngine(policy)
        .claim(a.player, view.reward!.claimId)
        .after;
    expect(
      DailyLoginView(a.daily, claimed, configured, now).claimable,
      isFalse,
    );
    final next = engine.refresh(
      a.daily,
      claimed,
      now.add(const Duration(days: 1)),
    );
    final stale = engine.refresh(
      initial,
      next.player,
      now.subtract(const Duration(days: 2)),
    );
    expect(stale.daily.period, next.daily.period);
    expect(stale.daily.lastLogin, next.daily.lastLogin);
    expect(stale.player.rewards.length, next.player.rewards.length);
    expect(stale.daily.streak, 2);
    final rollback = engine.refresh(
      DailyProgress(owner: 'p', period: configured.period(now) + 10),
      player,
      now,
    );
    expect(rollback.player.rewards, isEmpty);
    expect(rollback.daily.lastLogin, -1);
  });
}
