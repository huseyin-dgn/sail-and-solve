import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;
import 'journey_stars_test.dart' as stars;
import 'journey_test.dart' as j;
import 'player_progression_safety_test.dart' as safety;

void main() {
  final p = ProgressionPolicy.development(), now = DateTime.utc(2026, 12, 4);
  test(
    'UTC policy determinism and web-safe high-water survive serialization',
    () {
      final policy = DailyPolicy();
      final engine = DailyMissionEngine(policy, p);
      final player = PlayerProgression.initial('owner', p),
          initial = DailyProgress(owner: 'owner');
      final a = engine.refresh(initial, player, now),
          b = engine.refresh(initial, player, now);
      expect(a.daily.toJson(), b.daily.toJson());
      final read = DailyProgress.fromJson(
        jsonDecode(jsonEncode(a.daily.toJson())),
        'owner',
      );
      expect(
        engine
            .refresh(read, player, now.subtract(const Duration(days: 2)))
            .daily
            .period,
        read.period,
      );
      expect(
        policy.period(DateTime.parse('2026-12-04T03:00:00+03:00')),
        policy.period(now),
      );
      expect(policy.end(read.period), now.add(const Duration(days: 1)));
      expect(
        () => DailyProgress.fromJson(read.toJson(), 'other'),
        throwsArgumentError,
      );
    },
  );
  test('genuine Journey reward uses shared manual claim, bundled rights, and no double claim', () {
    final policy = DailyPolicy(
      catalog: [
        DailyTemplate(
          'one',
          PlayerMetric.journeyWins,
          1,
          reward: RewardBundle(
            xp: 7,
            currency: 3,
            rights: {AssistanceKind.hint: 1},
          ),
        ),
      ],
    );
    final engine = DailyMissionEngine(policy, p),
        c = stars.campaign(),
        previous = j.empty(stars.campaign());
    final before = PlayerProgression.initial('owner', p),
        a = c.begin(previous, f.id('one'), f.id('daily-real'));
    final result = PlayerProgressionEngine(p)
        .journey(before, a, stars.solve(a), previous);
    final settled = engine.settle(
      DailyProgress(owner: 'owner'),
      result,
      before,
      now,
    );
    final id = settled.daily.missions.single.claimId(
      'owner',
      settled.daily.period,
    );
    expect(settled.daily.missions.single.complete, isTrue);
    final claimed = PlayerProgressionEngine(p).claim(settled.player, id);
    expect(claimed.after.xp, settled.player.xp + 7);
    expect(claimed.after.rights[AssistanceKind.hint], 1);
    expect(
      PlayerProgressionEngine(p).claim(claimed.after, id).duplicate,
      isTrue,
    );
  });
  test('real compacted Endless run counts obligations, waves and single-run score once', () {
    final policy = DailyPolicy(
      count: 3,
      catalog: [
        DailyTemplate('cargo', PlayerMetric.obligations, 1),
        DailyTemplate(
          'waves',
          PlayerMetric.waves,
          1,
          singleResult: true,
          endless: true,
        ),
        DailyTemplate('score', null, 1, singleResult: true, endless: true),
      ],
    );
    final before = PlayerProgression.initial('p', p),
        run = safety.ended('daily-endless', 16);
    expect(run.compactionCount, greaterThan(0));
    final result = PlayerProgressionEngine(p).endless(before, run);
    final engine = DailyMissionEngine(policy, p);
    final settled = engine.settle(
      DailyProgress(owner: 'p'),
      result,
      before,
      now,
    );
    expect(settled.daily.missions.every((m) => m.complete), isTrue);
    final duplicate = PlayerProgressionEngine(p).endless(settled.player, run);
    expect(
      engine.settle(settled.daily, duplicate, settled.player, now).daily,
      same(settled.daily),
    );
  });
  test(
    'catalog upgrade retains current missions and changes only at next period',
    () {
      final player = PlayerProgression.initial('p', p);
      final a = DailyMissionEngine(
        DailyPolicy(catalog: [DailyTemplate('old', PlayerMetric.ships, 2)]),
        p,
      ).refresh(DailyProgress(owner: 'p'), player, now);
      final next = DailyMissionEngine(
        DailyPolicy(
          version: 2,
          catalog: [DailyTemplate('new', PlayerMetric.ships, 3)],
        ),
        p,
      );
      expect(
        next.refresh(a.daily, player, now).daily.missions.single.template.id,
        'old',
      );
      expect(
        next
            .refresh(a.daily, player, now.add(const Duration(days: 1)))
            .daily
            .missions
            .single
            .template
            .id,
        'new',
      );
      expect(
        () => DailyMissionEngine(
          DailyPolicy(),
          p,
        ).refresh(a.daily.copy(policyVersion: 99), player, now),
        throwsStateError,
      );
    },
  );
  test('login high-water, no catch-up grants, missed-day policy and bounded details', () {
    final player = PlayerProgression.initial('p', p),
        policy = DailyPolicy(
          loginEnabled: true,
          mode: RewardClaimMode.automatic,
        );
    final engine = DailyMissionEngine(policy, p);
    var a = engine.refresh(DailyProgress(owner: 'p'), player, now);
    final money = a.player.wallet.balance;
    expect(
      engine
          .refresh(a.daily, a.player, now.subtract(const Duration(days: 10)))
          .player
          .wallet
          .balance,
      money,
    );
    a = engine.refresh(a.daily, a.player, now.add(const Duration(days: 1)));
    expect(a.daily.streak, 2);
    a = engine.refresh(a.daily, a.player, now.add(const Duration(days: 6)));
    expect(a.daily.streak, 1);
    expect(
      a.player.rewards.values
          .where((r) => r.source == RewardSource.dailyLogin)
          .length,
      3,
    );
    expect(a.daily.toJson().containsKey('history'), isFalse);
  });
  test('invalid policy, corrupt data and foreign owner reject safely', () {
    expect(() => DailyPolicy(count: 0), throwsArgumentError);
    expect(
      () => DailyTemplate('x', PlayerMetric.ships, 0),
      throwsArgumentError,
    );
    expect(
      () => DailyProgress.fromJson({'schema': 7}, 'p'),
      throwsArgumentError,
    );
    expect(
      () => DailyMissionEngine(DailyPolicy(), p).refresh(
        DailyProgress(owner: 'other'),
        PlayerProgression.initial('p', p),
        now,
      ),
      throwsStateError,
    );
  });
}
