import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/journey_campaign.dart';

import 'test_store.dart';
import 'transformation_mobile_test.dart' as transformation;

final campaign = JourneyDevelopmentCampaign.catalog;
final first = campaign.levels.first.id;

class FakeClock implements GameClock {
  int now = 0;
  @override
  int get milliseconds => now;
}

Future<AppSession> owner(TestStore store) async {
  final app = AppSession(store: store);
  await app.load();
  if (app.profile == null) await app.startGuest();
  return app;
}

void apply(HarborSession s, GameCommandResult? r) {
  expect(r, isNotNull);
  expect(r!.isApplied, isTrue, reason: '${r.issue}/${r.transfer?.issue}');
  if (s.transition != null) s.finishAnimation(s.transition!.serial);
}

void solve(HarborSession s, DenseArenaLevel level) {
  if (s.configuration.transformation?.enabled == true) {
    transformation.solve(
      s,
      level,
      combined: s.configuration.consequence?.enabled == true,
    );
    return;
  }
  for (final (id, ship) in level.walkthrough) {
    var source = s.state.transfer.locate(id)!;
    if (source.isShipped ||
        source.kind == CargoLocationKind.activeShip ||
        s.state.futureMoves.isLocked(id))
      continue;
    while (!s.state.transfer.locate(id)!.isAccessible) {
      apply(s, s.waitFutureMove(untilNext: true));
    }
    source = s.state.transfer.locate(id)!;
    if (s.configuration.consequence?.enabled == true)
      s.setInteractionArea(
        s.configuration
            .transfersFor(s.state)
            .sourceAreas(s.state.transfer, source)
            .first
            .id,
      );
    var selected = s.select(id)!;
    if (selected.linkedGroup != null) {
      final distribution = selected.linkedGroup!.distributions.firstWhere(
        (d) => d.assignments.values.every((v) => v == ship),
      );
      apply(s, s.moveGroup(selected, distribution));
    } else {
      if (!selected.options.targets.any((t) => t.shipId == ship)) {
        final dock = s.state.transfer.fleet.pointForShip(ship)!;
        final crossing = selected.options.areaTargets.firstWhere(
          (t) => s.configuration.consequence!
              .area(t.targetAreaId)!
              .loadingPointIds
              .contains(dock.id),
        );
        apply(s, s.move(selected, crossing.destination));
        s.setInteractionArea(crossing.targetAreaId);
        selected = s.select(id)!;
      }
      apply(s, s.move(selected, CargoDestination.ship(ship)));
    }
  }
  while (s.view.futureMove.canWait) {
    apply(s, s.waitFutureMove(untilNext: true));
  }
}

Future<void> winFirst(JourneyController c) async {
  solve(c.harbor, JourneyDevelopmentCampaign.level(c.launch.attempt.level.id));
  await c.pendingSave;
  expect(c.saveStatus, JourneySaveStatus.saved);
}

void main() {
  test('All eight authored campaign levels really win and persist across reopening', () async {
    final store = TestStore(), app = await owner(store), clock = FakeClock();
    addTearDown(app.dispose);
    final controller = JourneyController(
      app: app,
      campaign: campaign,
      levelId: first,
      clock: clock,
      autoTick: false,
    );
    addTearDown(controller.dispose);
    final sessions = <EntityId>{};
    for (var i = 0; i < campaign.levels.length; i++) {
      expect(sessions.add(controller.harbor.state.sessionId), isTrue);
      final level = JourneyDevelopmentCampaign.level(
        controller.launch.attempt.level.id,
      );
      expect(controller.harbor.state.transfer.fleet.departedShips, isEmpty);
      expect(controller.harbor.state.futureMoves.pending, isEmpty);
      solve(controller.harbor, level);
      expect(controller.harbor.state.status, GameSessionStatus.won);
      expect(
        controller.harbor.outcome.completedGoalCount,
        controller.harbor.configuration.initialCargoIds.length,
      );
      await controller.pendingSave;
      expect(controller.saveStatus, JourneySaveStatus.saved);
      if (i + 1 < campaign.levels.length) {
        expect(controller.next!.id, campaign.levels[i + 1].id);
        controller.advance();
      } else {
        expect(controller.next, isNull);
      }
    }
    expect(campaign.complete(app.journeyProgress(campaign)), isTrue);
    expect(app.journeyProgress(campaign).records, hasLength(8));
    final reopened = AppSession(store: store);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(campaign.complete(reopened.journeyProgress(campaign)), isTrue);
  });
  test('Locked level cannot create a HarborSession or a launch', () async {
    final app = await owner(TestStore());
    addTearDown(app.dispose);
    expect(
      () => app.beginJourney(campaign, campaign.levels[1].id),
      throwsStateError,
    );
    expect(
      () => JourneyController(
        app: app,
        campaign: campaign,
        levelId: campaign.levels[1].id,
      ),
      throwsStateError,
    );
    expect(app.journeyProgress(campaign).records, isEmpty);
  });
  test(
    'Duplicate terminal notifications and save calls do not write twice',
    () async {
      final store = TestStore(), app = await owner(store);
      addTearDown(app.dispose);
      final c = JourneyController(
        app: app,
        campaign: campaign,
        levelId: first,
        clock: FakeClock(),
        autoTick: false,
      );
      addTearDown(c.dispose);
      await winFirst(c);
      final writes = store.writes;
      await Future.wait([
        app.saveJourney(c.launch, c.harbor.state),
        app.saveJourney(c.launch, c.harbor.state),
      ]);
      expect(store.writes, writes);
      expect(app.journeyProgress(campaign).records, hasLength(1));
    },
  );
  test('Write failure preserves prior storage and locks next until successful retry', () async {
    final store = TestStore(), app = await owner(store);
    addTearDown(app.dispose);
    final c = JourneyController(
      app: app,
      campaign: campaign,
      levelId: first,
      clock: FakeClock(),
      autoTick: false,
    );
    addTearDown(c.dispose);
    final before = store.value;
    store.failWrite = true;
    solve(c.harbor, JourneyDevelopmentCampaign.level(first));
    await c.pendingSave;
    expect(c.harbor.state.status, GameSessionStatus.won);
    expect(c.saveStatus, JourneySaveStatus.failed);
    expect(store.value, before);
    expect(c.next, isNull);
    final reopen = AppSession(store: store);
    addTearDown(reopen.dispose);
    await reopen.load();
    expect(
      campaign.unlocked(
        reopen.journeyProgress(campaign),
        campaign.levels[1].id,
      ),
      isFalse,
    );
    store.failWrite = false;
    await c.retrySave();
    expect(c.saveStatus, JourneySaveStatus.saved);
    expect(c.next!.id, campaign.levels[1].id);
  });
  test(
    'Failed/later replay never removes completion or worsens best result',
    () async {
      final app = await owner(TestStore());
      addTearDown(app.dispose);
      final clock = FakeClock();
      final c = JourneyController(
        app: app,
        campaign: campaign,
        levelId: first,
        clock: clock,
        autoTick: false,
      );
      addTearDown(c.dispose);
      await winFirst(c);
      final best = app
          .journeyProgress(campaign)
          .bestMoves(campaign.levels.first);
      c.restart();
      clock.now += 300001;
      c.harbor.pulseTime();
      await c.pendingSave;
      expect(c.harbor.state.status, GameSessionStatus.lost);
      expect(
        campaign.unlocked(app.journeyProgress(campaign), campaign.levels[1].id),
        isTrue,
      );
      expect(
        app.journeyProgress(campaign).bestMoves(campaign.levels.first),
        best,
      );
    },
  );
  test('Profile change rejects old attempt results and guest/local namespaces stay isolated', () async {
    final app = await owner(TestStore());
    addTearDown(app.dispose);
    final c = JourneyController(
      app: app,
      campaign: campaign,
      levelId: first,
      clock: FakeClock(),
      autoTick: false,
    );
    addTearDown(c.dispose);
    final old = app.journeyOwnerKey;
    final detached = HarborSession(
      configuration: c.harbor.configuration,
      firstSessionId: c.harbor.state.sessionId,
      autoTick: false,
    );
    solve(detached, JourneyDevelopmentCampaign.level(first));
    final staleTerminal = detached.state;
    detached.dispose();
    await app.endGuest();
    expect(app.journeyOwnerKey, isNot(old));
    expect(c.harbor.state.status, GameSessionStatus.paused);
    final paused = c.harbor.state;
    expect(
      c.harbor.select(
        JourneyDevelopmentCampaign.level(first).walkthrough.first.$1,
      ),
      isNull,
    );
    expect(c.harbor.state, same(paused));
    expect(c.saveStatus, JourneySaveStatus.idle);
    expect(app.journeyProgress(campaign).records, isEmpty);
    await app.startGuest();
    await expectLater(
      app.saveJourney(c.launch, staleTerminal),
      throwsStateError,
    );
    expect(app.journeyProgress(campaign).records, isEmpty);
  });
  test('Settings avatar name and onboarding survive progress writes and profile reset preserves history separately', () async {
    final store = TestStore(), app = await owner(store);
    addTearDown(app.dispose);
    await app.updateName('Deniz');
    await app.updateAvatar(PlayerAvatar.anchor);
    await app.completeOnboarding();
    await app.updatePreferences((p) => p.copyWith(music: false));
    final c = JourneyController(
      app: app,
      campaign: campaign,
      levelId: first,
      clock: FakeClock(),
      autoTick: false,
    );
    addTearDown(c.dispose);
    await winFirst(c);
    final raw = LocalAppData.decode(store.value);
    expect(raw.profile!.name, 'Deniz');
    expect(raw.profile!.avatar, PlayerAvatar.anchor);
    expect(raw.preferences.music, isFalse);
    expect(raw.onboardingComplete, isTrue);
    final previous = app.journeyOwnerKey;
    await app.resetProfile();
    expect(app.journeyOwnerKey, isNot(previous));
    expect(app.journeyProgress(campaign).records, isEmpty);
    expect(
      LocalAppData.decode(store.value).journeyProfiles.containsKey(previous),
      isTrue,
    );
  });
  for (final bad in [
    {'schema': 9},
    {'schema': 0},
    {'schema': 1, 'results': 'bad'},
    'corrupt',
  ]) {
    test(
      'Unreadable/future progress is preserved and never reset: $bad',
      () async {
        final profile = PlayerProfile.create();
        final value = LocalAppData(
          profile: profile,
          isGuest: true,
          journeyProfiles: {
            'guest/${profile.id}': {campaign.id.value: bad},
          },
        ).encode();
        final store = TestStore()..value = value;
        final app = await owner(store);
        addTearDown(app.dispose);
        expect(
          () => app.journeyProgress(campaign),
          throwsA(isA<JourneyDataException>()),
        );
        expect(store.value, value);
        await app.updatePreferences((p) => p.copyWith(effects: false));
        final saved = jsonDecode(store.value!) as Map;
        expect(
          ((saved['journeyProfiles'] as Map)['guest/${profile.id}']
              as Map)[campaign.id.value],
          bad,
        );
      },
    );
  }
  test('Clock excludes animations/background, pulses preserve drag versions, restart resets elapsed', () async {
    final clock = FakeClock();
    final s = HarborSession(
      configuration: JourneyDevelopmentCampaign.level(first).configuration,
      clock: clock,
      autoTick: false,
    );
    addTearDown(s.dispose);
    final version = s.state.version;
    clock.now = 100;
    s.pulseTime();
    expect(s.state.activeElapsedMilliseconds, 100);
    expect(s.state.version, version);
    final entry = JourneyDevelopmentCampaign.level(first).walkthrough.first;
    final r = s.move(s.select(entry.$1)!, CargoDestination.ship(entry.$2))!;
    expect(r.isApplied, isTrue);
    clock.now = 10000;
    s.pulseTime();
    expect(s.state.activeElapsedMilliseconds, 100);
    s.finishAnimation(s.transition!.serial);
    s.pause();
    clock.now = 20000;
    s.resume();
    expect(s.state.activeElapsedMilliseconds, 100);
    clock.now = 20100;
    s.pulseTime();
    expect(s.state.activeElapsedMilliseconds, 200);
    s.restart();
    expect(s.state.activeElapsedMilliseconds, 0);
    expect(s.state.transfer.fleet.departedShips, isEmpty);
  });
  test(
    'Abandoned attempts and preview sessions cannot submit a campaign result',
    () async {
      final app = await owner(TestStore());
      addTearDown(app.dispose);
      final launch = app.beginJourney(campaign, first);
      final preview = HarborSession(
        configuration: JourneyDevelopmentCampaign.level(first).configuration,
        clock: FakeClock(),
        autoTick: false,
      );
      addTearDown(preview.dispose);
      solve(preview, JourneyDevelopmentCampaign.level(first));
      expect(() => app.saveJourney(launch, preview.state), throwsStateError);
    },
  );
  test(
    'Checkpoint is session local and restart cannot reuse old capability',
    () async {
      final app = await owner(TestStore());
      addTearDown(app.dispose);
      final c = JourneyController(
        app: app,
        campaign: campaign,
        levelId: first,
        clock: FakeClock(),
        autoTick: false,
      );
      addTearDown(c.dispose);
      final capture = c.harbor.createCheckpoint()!;
      expect(capture.isApplied, isTrue);
      final checkpoint = c.harbor.state.checkpoint!;
      final oldId = c.harbor.state.sessionId;
      c.restart();
      expect(c.harbor.state.sessionId, isNot(oldId));
      expect(c.harbor.state.checkpoint, isNull);
      final rejected = c.harbor.restoreCheckpoint(checkpoint)!;
      expect(rejected.isApplied, isFalse);
      expect(rejected.issue, GameCommandIssue.checkpointMismatch);
      expect(
        c.harbor.state.transfer.cargoIds,
        c.harbor.configuration.initialCargoIds,
      );
    },
  );
  test(
    'Explicit count-animation clock policy expires while visual input is gated',
    () {
      final base = JourneyDevelopmentCampaign.level(first).configuration;
      final config = GameConfiguration(
        id: base.id,
        mode: base.mode,
        initialTransfer: base.initialTransfer,
        matchingCatalog: base.matching.catalog,
        groups: base.groups,
        timePolicy: GameTimePolicy(
          limitMilliseconds: 1000,
          animationTime: GameAnimationTime.count,
          backgroundTime: GameBackgroundTime.pause,
          deadlineRule: GameDeadlineRule.inclusiveCommands,
          expiryRule: GameExpiryRule.freezePendingAndLose,
          rewind: GameTimeRewind.preserveElapsed,
        ),
      );
      final clock = FakeClock();
      final s = HarborSession(
        configuration: config,
        clock: clock,
        autoTick: false,
      );
      addTearDown(s.dispose);
      final entry = JourneyDevelopmentCampaign.level(first).walkthrough.first;
      s.move(s.select(entry.$1)!, CargoDestination.ship(entry.$2));
      expect(s.busy, isTrue);
      clock.now = 1001;
      s.pulseTime();
      expect(s.state.status, GameSessionStatus.lost);
      expect(s.state.movesUsed, 1);
    },
  );

  test('Future outer schema and corrupt file remain write protected until valid reload', () async {
    final store = TestStore()
      ..value = '{"version":99,"journeyProfiles":{"keep":true}}';
    final app = AppSession(store: store);
    addTearDown(app.dispose);
    await expectLater(app.load(), throwsA(isA<JourneyDataException>()));
    final original = store.value;
    await expectLater(app.startGuest(), throwsStateError);
    expect(store.value, original);
    store.value = '{broken';
    await expectLater(app.load(), throwsFormatException);
    expect(store.value, '{broken');
    store.value = null;
    await app.load();
    await app.startGuest();
    expect(app.isGuest, isTrue);
  });
  test('Legacy app schema without Journey migrates additively and preserves unknown fields', () async {
    final profile = PlayerProfile.create();
    final raw = {
      'version': 1,
      'profile': profile.toJson(),
      'isGuest': true,
      'unknownFuture': {'preserve': true},
    };
    final store = TestStore()..value = jsonEncode(raw);
    final app = await owner(store);
    addTearDown(app.dispose);
    expect(app.journeyProgress(campaign).records, isEmpty);
    await app.updateName('Deniz');
    expect((jsonDecode(store.value!) as Map)['unknownFuture'], {
      'preserve': true,
    });
  });
}
