import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/development/journey_campaign.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class GatedStore extends TestStore {
  Completer<void>? gate;
  bool entered = false;
  @override
  Future<void> write(String data) async {
    final pending = gate;
    if (pending != null) {
      entered = true;
      await pending.future;
    }
    await super.write(data);
  }
}

void main() {
  test('in-flight purchase gates double click and reload sees either both effects or neither', () async {
    final store = GatedStore();
    final app = await proof.owner(store);
    addTearDown(app.dispose);
    final j = JourneyController(
      app: app,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    await proof.winFirst(j);
    j.dispose();
    final c = EndlessController(
      app: app,
      configuration: EndlessDevelopment.configuration(
        assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
      ),
      sessionId: EntityId('gated'),
      autoTick: false,
    );
    addTearDown(c.dispose);
    await c.save();
    final balance = app.playerProgression.wallet.balance;
    store.gate = Completer<void>();
    final pending = c.purchase('paid-hint');
    await Future<void>.delayed(Duration.zero);
    expect(store.entered, isTrue);
    expect(c.harbor.canInteract, isFalse);
    await expectLater(c.purchase('paid-hint'), throwsStateError);
    final concurrentSave = c.save();
    expect(
      c.journal
          .execute(
            AdvanceGameTime(
              sessionId: c.harbor.state.sessionId,
              expectedVersion: c.harbor.state.version,
              activeMilliseconds: 1,
            ),
          )
          .issue,
      GameCommandIssue.transactionPending,
    );
    await expectLater(app.saveEndless(c.lease, c.journal), throwsStateError);
    expect(c.harbor.pause(), isNull);
    final crashView = await proof.owner(store);
    addTearDown(crashView.dispose);
    expect(crashView.playerProgression.wallet.balance, balance);
    final old = EndlessJournal.restore(
      crashView.endlessSnapshot,
      configuration: c.configuration,
      owner: crashView.journeyOwnerKey!,
      resumedSessionId: EntityId('before-commit'),
    );
    expect(old.state.runtime.paidHints, 0);
    store.gate!.complete();
    await pending;
    store.gate = null;
    await concurrentSave;
    final recovered = await proof.owner(store);
    addTearDown(recovered.dispose);
    expect(recovered.playerProgression.wallet.balance, balance - 5);
    expect(
      EndlessJournal.restore(
        recovered.endlessSnapshot,
        configuration: c.configuration,
        owner: recovered.journeyOwnerKey!,
        resumedSessionId: EntityId('after-commit'),
      ).state.runtime.paidHints,
      1,
    );
  });
  test(
    'unfunded paid service and legacy run settlement preserve existing data',
    () async {
      final store = TestStore(), app = await proof.owner(store);
      addTearDown(app.dispose);
      final config = EndlessDevelopment.configuration(
        assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
      );
      final c = EndlessController(
        app: app,
        configuration: config,
        sessionId: EntityId('no-money'),
        autoTick: false,
      );
      await c.save();
      final before = c.harbor.state, disk = store.value;
      await expectLater(c.purchase('paid-hint'), throwsStateError);
      expect(c.harbor.state, same(before));
      expect(store.value, disk);
      expect(app.playerProgression.wallet.balance, 0);
      c.dispose();
      final data = jsonDecode(store.value!) as Map;
      (data['endlessProfiles'][app.journeyOwnerKey] as Map).remove(
        'playerProgression',
      );
      store.value = jsonEncode(data);
      final reopened = await proof.owner(store);
      addTearDown(reopened.dispose);
      final legacy = EndlessController(
        app: reopened,
        configuration: config,
        sessionId: EntityId('legacy-resume'),
        resume: true,
        autoTick: false,
      );
      addTearDown(legacy.dispose);
      expect(legacy.lease.progressionEligible, isFalse);
      proof.apply(legacy.harbor, legacy.harbor.endEndless());
      await legacy.pendingSave;
      expect(reopened.playerProgression.xp, 0);
      expect(reopened.playerProgression.recent, isEmpty);
    },
  );
  test('new Journey lease revokes stale terminal callbacks and profile writes stay isolated', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final old = owner.beginJourney(proof.campaign, proof.first);
    final s = JourneyController(
      app: owner,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    addTearDown(s.dispose);
    expect(owner.ownsJourney(old), isFalse);
    final previous = owner.journeyOwnerKey;
    await owner.resetProfile();
    expect(owner.journeyOwnerKey, isNot(previous));
    expect(s.validOwner, isFalse);
    expect(owner.playerProgression.wallet.balance, 0);
  });
  test(
    'All authored mechanics feed only genuine terminal progression facts',
    () async {
      final owner = await proof.owner(TestStore());
      addTearDown(owner.dispose);
      final c = JourneyController(
        app: owner,
        campaign: proof.campaign,
        levelId: proof.first,
        autoTick: false,
      );
      addTearDown(c.dispose);
      for (var i = 0; i < proof.campaign.levels.length; i++) {
        proof.solve(
          c.harbor,
          JourneyDevelopmentCampaign.level(c.launch.attempt.level.id),
        );
        await c.pendingSave;
        expect(c.saveStatus, JourneySaveStatus.saved);
        if (i + 1 < proof.campaign.levels.length) c.advance();
      }
      final p = owner.playerProgression;
      for (final metric in [
        PlayerMetric.future,
        PlayerMetric.consequence,
        PlayerMetric.linked,
        PlayerMetric.balance,
        PlayerMetric.transformation,
      ]) {
        expect(p.statistics[metric] ?? 0, greaterThan(0), reason: metric.name);
      }
      expect(p.achievements['port']!.unlocked, isTrue);
    },
  );
  test('Journey one queued write publishes stars XP achievements money atomically; failure/retry/reload', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final c = JourneyController(
      app: owner,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    addTearDown(c.dispose);
    final before = store.value, initial = owner.playerProgression;
    store.failWrite = true;
    proof.solve(c.harbor, JourneyDevelopmentCampaign.level(proof.first));
    await c.pendingSave;
    expect(c.saveStatus, JourneySaveStatus.failed);
    expect(owner.playerProgression.xp, initial.xp);
    expect(store.value, before);
    expect(owner.journeyProgress(proof.campaign).records, isEmpty);
    store.failWrite = false;
    await c.retrySave();
    expect(c.saveStatus, JourneySaveStatus.saved);
    expect(c.settlement!.xpAward.amount, greaterThan(0));
    final p = owner.playerProgression;
    expect(p.wallet.balance, greaterThan(0));
    expect(p.achievements['first']!.unlocked, isTrue);
    await owner.saveJourney(c.launch, c.harbor.state);
    expect(owner.playerProgression.xp, p.xp);
    expect(owner.playerProgression.wallet.balance, p.wallet.balance);
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    expect(reopened.playerProgression.xp, p.xp);
    final manual = p.rewards.values.firstWhere((r) => !r.claimed);
    final futures = [
      reopened.claimPlayerReward(manual.claimId),
      reopened.claimPlayerReward(manual.claimId),
    ];
    final claims = await Future.wait(futures);
    expect(claims.where((r) => !r.duplicate), hasLength(1));
  });
  test('paid hint writes journal + wallet once, preserves free rights and rejects failures/stale/terminal', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final journey = JourneyController(
      app: owner,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    await proof.winFirst(journey);
    journey.dispose();
    final c = EndlessController(
      app: owner,
      configuration: EndlessDevelopment.configuration(
        assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
        checkpointInterval: 4,
      ),
      sessionId: EntityId('paid-run'),
      autoTick: false,
    );
    addTearDown(c.dispose);
    await c.save();
    final balance = owner.playerProgression.wallet.balance,
        state = c.harbor.state,
        disk = store.value;
    store.failWrite = true;
    await expectLater(c.purchase('paid-hint'), throwsStateError);
    expect(c.harbor.state, same(state));
    expect(store.value, disk);
    expect(owner.playerProgression.wallet.balance, balance);
    store.failWrite = false;
    await c.purchase('paid-hint');
    expect(owner.playerProgression.wallet.balance, balance - 5);
    expect(c.harbor.state.runtime.paidHints, 1);
    expect(
      const AssistanceQueries()
          .snapshot(c.harbor.state)
          .firstWhere((v) => v.kind == AssistanceKind.hint)
          .remaining,
      3,
    );
    expect(c.harbor.state.runtime.helperUses, 1);
    expect(c.harbor.state.runtime.hint, isNotNull);
    final raw = LocalAppData.decode(store.value);
    final restored = EndlessJournal.restore(
      raw.endlessProfiles[owner.journeyOwnerKey],
      configuration: c.configuration,
      owner: owner.journeyOwnerKey!,
      resumedSessionId: EntityId('paid-recovered'),
    );
    expect(restored.state.runtime.paidHints, 1);
    final wallet = PlayerProgression.fromJson(
      raw.playerProfiles[owner.journeyOwnerKey],
      owner.journeyOwnerKey!,
      owner.progressionPolicy,
    ).wallet;
    expect(wallet.balance, balance - 5);
    proof.apply(c.harbor, c.harbor.endEndless());
    await c.pendingSave;
    final endedBalance = owner.playerProgression.wallet.balance;
    await expectLater(c.purchase('paid-hint'), throwsStateError);
    expect(owner.playerProgression.wallet.balance, endedBalance);
  });
  test('Endless save resume compaction and ending share a stable settlement identity', () async {
    final store = TestStore(), owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final config = EndlessDevelopment.configuration(checkpointInterval: 4);
    final a = EndlessController(
      app: owner,
      configuration: config,
      sessionId: EntityId('origin'),
      autoTick: false,
    );
    for (var i = 0; i < 12; i++) {
      final hint = const AssistanceQueries().hint(a.harbor.state)!;
      proof.apply(
        a.harbor,
        a.harbor.move(a.harbor.select(hint.cargoId!)!, hint.destination!),
      );
    }
    await a.pauseAndSave();
    expect(owner.playerProgression.xp, 0);
    a.dispose();
    final b = EndlessController(
      app: owner,
      configuration: config,
      sessionId: EntityId('continued'),
      resume: true,
      autoTick: false,
    );
    addTearDown(b.dispose);
    proof.apply(b.harbor, b.harbor.endEndless());
    await b.pendingSave;
    expect(b.settlement!.endlessResult!.id, 'endless/origin');
    final p = owner.playerProgression;
    expect(p.xp, greaterThan(0));
    expect(p.recent, hasLength(1));
    await b.save();
    expect(owner.playerProgression.xp, p.xp);
    expect(owner.playerProgression.recent, hasLength(1));
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    expect(reopened.playerProgression.records.keys, p.records.keys);
  });
  test('legacy profiles start at zero without fabricated rewards; corrupt/newer data and policy are protected', () async {
    final store = TestStore(), owner = await proof.owner(store);
    addTearDown(owner.dispose);
    expect(owner.playerProgression.xp, 0);
    expect(owner.playerProgression.wallet.balance, 0);
    final oldId = owner.journeyOwnerKey;
    await owner.resetProfile();
    expect(owner.journeyOwnerKey, isNot(oldId));
    expect(owner.playerProgression.xp, 0);
    final map = jsonDecode(store.value!) as Map<String, dynamic>;
    map['playerProfiles'] = {
      owner.journeyOwnerKey: {'schema': 999},
    };
    store.value = jsonEncode(map);
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    expect(() => reopened.playerProgression, throwsArgumentError);
    expect(
      jsonDecode(
        store.value!,
      )['playerProfiles'][owner.journeyOwnerKey]['schema'],
      999,
    );
  });
}
