import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/beta_campaign.dart';
import 'package:mobile/development/journey_campaign.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class DailyTestClock implements DailyClock {
  DateTime value = DateTime.utc(2026, 12, 4, 23, 59);
  @override
  DateTime now() => value;
}

Future<AppSession> dailyApp(
  TestStore store,
  DailyTestClock clock, {
  bool login = false,
  RewardClaimMode mode = RewardClaimMode.manual,
  int count = 12,
}) async {
  final app = AppSession(
    store: store,
    dailyClock: clock,
    dailyPolicy: DailyPolicy(count: count, loginEnabled: login, mode: mode),
  );
  await app.load();
  if (app.profile == null) await app.startGuest();
  return app;
}

Future<void> win(AppSession app) async {
  final c = JourneyController(
    app: app,
    campaign: proof.campaign,
    levelId: proof.first,
    autoTick: false,
  );
  await proof.winFirst(c);
  c.dispose();
}

void main() {
  test(
    'determinism, sticky same day, reload, UTC timezone and clock rollback',
    () async {
      final store = TestStore(), clock = DailyTestClock();
      final a = await dailyApp(store, clock, count: 3);
      addTearDown(a.dispose);
      await a.refreshDaily();
      final ids = a.dailyProgress.missions.map((m) => m.template.id).toList();
      final b = await dailyApp(store, clock, count: 3);
      addTearDown(b.dispose);
      await b.refreshDaily();
      expect(b.dailyProgress.missions.map((m) => m.template.id), ids);
      final period = b.dailyProgress.period;
      clock.value = clock.value.subtract(const Duration(days: 3));
      await b.refreshDaily();
      expect(b.dailyProgress.period, period);
      clock.value = DateTime.parse('2026-12-05T02:59:00+03:00');
      await b.refreshDaily();
      expect(b.dailyProgress.period, period);
      clock.value = DateTime.utc(2026, 12, 8);
      await b.refreshDaily();
      expect(b.dailyProgress.period, period + 4);
      expect(b.dailyProgress.missions.every((m) => m.value == 0), isTrue);
    },
  );
  test('inaccessible mechanics excluded; genuine Journey settlement, manual claim and duplicate protection', () async {
    final store = TestStore(), clock = DailyTestClock();
    final app = await dailyApp(store, clock);
    addTearDown(app.dispose);
    await app.refreshDaily();
    expect(
      app.dailyProgress.missions.any((m) => m.template.mechanic != null),
      isFalse,
    );
    await win(app);
    final mission = app.dailyProgress.missions.firstWhere(
      (m) => m.template.id == 'journey',
    );
    expect(mission.complete, isTrue);
    final id = mission.claimId(app.journeyOwnerKey!, app.dailyProgress.period);
    expect(app.playerProgression.rewards[id]!.claimed, isFalse);
    final before = app.playerProgression.wallet.balance;
    await app.claimPlayerReward(id);
    await app.claimPlayerReward(id);
    expect(
      app.playerProgression.wallet.balance,
      before + mission.template.reward.currency,
    );
    final reload = await dailyApp(store, clock);
    addTearDown(reload.dispose);
    expect(reload.playerProgression.rewards[id]!.claimed, isTrue);
    expect(
      reload.dailyProgress.missions
          .firstWhere((m) => m.template.id == 'journey')
          .value,
      1,
    );
  });
  test(
    'failed save preserves previous daily, wallet, stars and allows retry',
    () async {
      final store = TestStore(), clock = DailyTestClock();
      final app = await dailyApp(store, clock);
      addTearDown(app.dispose);
      await app.refreshDaily();
      final before = store.value;
      final c = JourneyController(
        app: app,
        campaign: proof.campaign,
        levelId: proof.first,
        autoTick: false,
      );
      addTearDown(c.dispose);
      store.failWrite = true;
      proof.solve(c.harbor, JourneyDevelopmentCampaign.level(proof.first));
      await c.pendingSave;
      expect(c.saveStatus, JourneySaveStatus.failed);
      expect(store.value, before);
      expect(app.dailyProgress.missions.every((m) => m.value == 0), isTrue);
      store.failWrite = false;
      await c.retrySave();
      expect(c.saveStatus, JourneySaveStatus.saved);
      expect(
        app.dailyProgress.missions
            .firstWhere((m) => m.template.id == 'journey')
            .complete,
        isTrue,
      );
      final id = app.dailyProgress.missions
          .firstWhere((m) => m.template.id == 'journey')
          .claimId(app.journeyOwnerKey!, app.dailyProgress.period);
      store.failWrite = true;
      await expectLater(app.claimPlayerReward(id), throwsStateError);
      expect(app.playerProgression.rewards[id]!.claimed, isFalse);
      store.failWrite = false;
      await app.claimPlayerReward(id);
    },
  );
  test('automatic rewards, optional login streak, missed days and retained unclaimed rewards', () async {
    final store = TestStore(), clock = DailyTestClock();
    final app = await dailyApp(
      store,
      clock,
      login: true,
      mode: RewardClaimMode.automatic,
    );
    addTearDown(app.dispose);
    await app.refreshDaily();
    final balance = app.playerProgression.wallet.balance;
    await app.refreshDaily();
    expect(app.playerProgression.wallet.balance, balance);
    expect(app.dailyProgress.streak, 1);
    clock.value = clock.value.add(const Duration(days: 1));
    await app.refreshDaily();
    expect(app.dailyProgress.streak, 2);
    clock.value = clock.value.add(const Duration(days: 3));
    await app.refreshDaily();
    expect(app.dailyProgress.streak, 1);
    expect(app.dailyProgress.bestStreak, 2);
    await win(app);
    expect(
      app.playerProgression.rewards.values
          .where((r) => r.source == RewardSource.dailyMission)
          .every((r) => r.claimed),
      isTrue,
    );
  });
  test('cross-day active attempt settles only on terminal day; old pending reward remains claimable', () async {
    final store = TestStore(), clock = DailyTestClock();
    final app = await dailyApp(store, clock);
    addTearDown(app.dispose);
    await app.refreshDaily();
    final period = app.dailyProgress.period;
    final c = JourneyController(
      app: app,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    addTearDown(c.dispose);
    clock.value = clock.value.add(const Duration(minutes: 2));
    await proof.winFirst(c);
    expect(app.dailyProgress.period, period + 1);
    final id = app.dailyProgress.missions
        .firstWhere((m) => m.template.id == 'journey')
        .claimId(app.journeyOwnerKey!, period + 1);
    clock.value = clock.value.add(const Duration(days: 1));
    await app.refreshDaily();
    await app.claimPlayerReward(id);
    expect(app.playerProgression.rewards[id]!.claimed, isTrue);
  });
  test('legacy migration and profile reset isolate daily state without losing saved records', () async {
    final store = TestStore(), clock = DailyTestClock();
    final app = await dailyApp(store, clock);
    addTearDown(app.dispose);
    final decoded = jsonDecode(store.value!) as Map;
    expect(decoded['dailyProfiles'], isEmpty);
    await app.refreshDaily();
    final old = app.journeyOwnerKey!;
    await app.resetProfile();
    expect(app.journeyOwnerKey, isNot(old));
    expect(app.dailyProgress.period, -1);
    await app.refreshDaily();
    expect(
      (jsonDecode(store.value!)['dailyProfiles'] as Map).keys,
      contains(old),
    );
  });
  test(
    'new beta Journey uses existing stars XP wallet and daily settlement',
    () async {
      final store = TestStore(), clock = DailyTestClock();
      final app = await dailyApp(store, clock);
      addTearDown(app.dispose);
      await app.refreshDaily();
      final campaign = BetaCampaign.catalog;
      final launch = app.beginJourney(campaign, campaign.startLevelId);
      var s = GameState.initial(
        configuration: launch.attempt.configuration,
        sessionId: launch.attempt.sessionId,
      );
      s = const GameEngine()
          .execute(s, StartGame(sessionId: s.sessionId))
          .state;
      for (final step
          in BetaCampaign.pack.entries.first.level.certificate.steps) {
        s = const GameEngine()
            .execute(
              s,
              decodeGameCommand({
                ...Map<String, Object?>.from(step['command'] as Map),
                'session': s.sessionId.value,
                'version': s.version,
              }, s),
            )
            .state;
      }
      final result = await app.saveJourney(launch, s);
      expect(result.after.xp, greaterThan(0));
      expect(app.journeyProgress(campaign).bestStars(campaign.levels.first), 3);
      expect(
        app.dailyProgress.missions
            .firstWhere((m) => m.template.id == 'journey')
            .complete,
        isTrue,
      );
      expect((await app.saveJourney(launch, s)).duplicate, isTrue);
    },
  );
}
