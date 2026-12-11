import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/application/tutorial_controller.dart';
import 'package:mobile/development/journey_campaign.dart';

import 'daily_missions_integration_test.dart' as daily;
import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  test('tutorial persistence failures, skip resume replay and owner changes are isolated', () async {
    final store = TestStore();
    final a = await proof.owner(store);
    addTearDown(a.dispose);
    final c = TutorialController(
      app: a,
      topic: TutorialTopic.introduction,
      practice: JourneyDevelopmentCampaign.level(proof.first).configuration,
      autoTick: false,
    );
    addTearDown(c.dispose);
    final before = a.playerProgression.toJson(),
        campaign = a.journeyProgress(proof.campaign).toJson();
    final snapshot = a.endlessSnapshot;
    store.failWrite = true;
    await expectLater(c.start(), throwsStateError);
    expect(c.progress.status, TutorialStatus.notStarted);
    store.failWrite = false;
    await c.start();
    await c.next();
    await c.skip();
    expect(c.progress.step, 1);
    final b = await proof.owner(store);
    addTearDown(b.dispose);
    expect(
      b.tutorials.forTopic(TutorialTopic.introduction).status,
      TutorialStatus.skipped,
    );
    await c.start();
    await c.next();
    await c.next();
    expect(c.progress.completedOnce, isTrue);
    await c.start(replay: true);
    expect(c.progress.step, 0);
    expect(c.progress.completedOnce, isTrue);
    proof.solve(c.harbor!, JourneyDevelopmentCampaign.level(proof.first));
    expect(c.harbor!.state.isTerminal, isTrue);
    expect(a.playerProgression.toJson(), before);
    expect(a.journeyProgress(proof.campaign).toJson(), campaign);
    expect(a.endlessSnapshot, snapshot);
    await a.endGuest();
    expect(c.validOwner, isFalse);
    expect(
      a.tutorials.forTopic(TutorialTopic.introduction).completedOnce,
      isFalse,
    );
    await expectLater(c.next(), throwsStateError);
    await a.startGuest();
    expect(
      a.tutorials.forTopic(TutorialTopic.introduction).completedOnce,
      isTrue,
    );
  });
  test('level notices acknowledge durably without altering rewards and survive reload', () async {
    final store = TestStore();
    final app = await proof.owner(store);
    addTearDown(app.dispose);
    final c = JourneyController(
      app: app,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    addTearDown(c.dispose);
    await proof.winFirst(c);
    final notice = app.pendingLevelNotice!;
    expect(notice.beforeXp, 0);
    expect(notice.afterXp, app.playerProgression.xp);
    expect(notice.afterLevel, app.playerXp.level);
    expect(notice.afterLevel, greaterThan(notice.beforeLevel));
    final b = await proof.owner(store);
    addTearDown(b.dispose);
    expect(b.pendingLevelNotice!.id, notice.id);
    final before = app.playerProgression.toJson();
    store.failWrite = true;
    await expectLater(app.acknowledgeLevelNotice(notice.id), throwsStateError);
    expect(app.pendingLevelNotice, isNotNull);
    store.failWrite = false;
    await app.acknowledgeLevelNotice('stale');
    expect(app.pendingLevelNotice, isNotNull);
    await Future.wait([
      app.acknowledgeLevelNotice(notice.id),
      app.acknowledgeLevelNotice(notice.id),
    ]);
    expect(app.pendingLevelNotice, isNull);
    expect(app.playerProgression.toJson(), before);
    final duplicate = await app.saveJourney(c.launch, c.harbor.state);
    expect(duplicate.duplicate, isTrue);
    expect(app.pendingLevelNotice, isNull);
    final reloaded = await proof.owner(store);
    addTearDown(reloaded.dispose);
    expect(reloaded.pendingLevelNotice, isNull);
  });
  test(
    'a stale acknowledgement cannot consume a newer merged level notice',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final c = JourneyController(
        app: app,
        campaign: proof.campaign,
        levelId: proof.first,
        autoTick: false,
      );
      addTearDown(c.dispose);
      await proof.winFirst(c);
      final first = app.pendingLevelNotice!;
      final reward = app.playerProgression.rewards.values.firstWhere(
        (r) => !r.claimed,
      );
      await app.claimPlayerReward(reward.claimId);
      final merged = app.pendingLevelNotice!;
      expect(merged.id, isNot(first.id));
      expect(merged.beforeXp, first.beforeXp);
      expect(merged.afterXp, app.playerProgression.xp);
      await app.acknowledgeLevelNotice(first.id);
      expect(app.pendingLevelNotice!.id, merged.id);
      await app.acknowledgeLevelNotice(merged.id);
      expect(app.pendingLevelNotice, isNull);
    },
  );
  for (final dailyXp in [0, 1, 200]) {
    test(
      'atomic result projection includes daily XP $dailyXp currency and all reached levels',
      () async {
        final app = AppSession(
          store: TestStore(),
          dailyPolicy: DailyPolicy(
            catalog: [
              DailyTemplate(
                'win',
                PlayerMetric.journeyWins,
                1,
                reward: RewardBundle(xp: dailyXp, currency: 13),
              ),
            ],
            mode: RewardClaimMode.automatic,
          ),
        );
        addTearDown(app.dispose);
        await app.load();
        await app.startGuest();
        final c = JourneyController(
          app: app,
          campaign: proof.campaign,
          levelId: proof.first,
          autoTick: false,
        );
        addTearDown(c.dispose);
        await proof.winFirst(c);
        final s = c.settlement!;
        expect(s.after.toJson(), app.playerProgression.toJson());
        expect(s.xpAward.after.total, app.playerProgression.xp);
        if (dailyXp == 200)
          expect(s.xpAward.reachedLevels.length, greaterThan(1));
        expect(s.currency, app.playerProgression.wallet.balance);
        expect(app.pendingLevelNotice!.afterXp, s.after.xp);
        expect(app.pendingLevelNotice!.currency, s.currency);
        expect(s.newClaims.any((id) => id.contains('/dailyMission/')), isTrue);
      },
    );
  }
  test(
    'enabled login refreshes on entry and reload, with no extra same-day grant',
    () async {
      final store = TestStore(), clock = daily.DailyTestClock();
      final a = await daily.dailyApp(store, clock, login: true);
      addTearDown(a.dispose);
      expect(a.dailyProgress.streak, 1);
      final count = a.playerProgression.rewards.length;
      final b = await daily.dailyApp(store, clock, login: true);
      addTearDown(b.dispose);
      expect(b.playerProgression.rewards.length, count);
      clock.value = clock.value.add(const Duration(days: 1));
      final c = await daily.dailyApp(store, clock, login: true);
      addTearDown(c.dispose);
      expect(c.dailyProgress.streak, 2);
      expect(c.dailyLogin.claimable, isTrue);
    },
  );
  test('pre-progression campaign saves expose incomplete mode history without invented totals', () async {
    final store = TestStore(), app = await proof.owner(store);
    final c = JourneyController(
      app: app,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    await proof.winFirst(c);
    c.dispose();
    app.dispose();
    final raw = jsonDecode(store.value!) as Map;
    raw.remove('playerProfiles');
    store.value = jsonEncode(raw);
    final legacy = await proof.owner(store);
    addTearDown(legacy.dispose);
    expect(legacy.playerProgression.journeyStatistics.completeHistory, isFalse);
    expect(legacy.playerProgression.journeyStatistics.runs, 0);
  });
  test('corrupt feature metadata is write protected', () async {
    final store = TestStore(), app = await proof.owner(store);
    app.dispose();
    final raw = jsonDecode(store.value!) as Map;
    raw['playerFeatures'] = {'broken': true};
    final owner =
        '${raw['isGuest'] == true ? 'guest' : 'local'}/${raw['profile']['id']}';
    raw['playerFeatures'] = {
      owner: {'schema': 99},
    };
    store.value = jsonEncode(raw);
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    final disk = store.value;
    await expectLater(
      reopened.startTutorial(TutorialTopic.futureMove),
      throwsStateError,
    );
    expect(store.value, disk);
  });
}
