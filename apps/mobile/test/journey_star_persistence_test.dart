import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/journey_campaign.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  final campaign = JourneyDevelopmentCampaign.catalog,
      first = campaign.levels.first;
  test('real stars are not published on save failure; retry and reload preserve them', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final c = JourneyController(
      app: owner,
      campaign: campaign,
      levelId: first.id,
      clock: proof.FakeClock(),
      autoTick: false,
    );
    addTearDown(c.dispose);
    store.failWrite = true;
    proof.solve(c.harbor, JourneyDevelopmentCampaign.level(first.id));
    await c.pendingSave;
    expect(c.saveStatus, JourneySaveStatus.failed);
    expect(c.starPresentation!.award!.count, 3);
    expect(c.starPresentation!.saved, isFalse);
    expect(owner.journeyProgress(campaign).bestStars(first), isNull);
    store.failWrite = false;
    await c.retrySave();
    expect(c.starPresentation!.saved, isTrue);
    expect(c.starPresentation!.isNewBest, isTrue);
    final reopened = AppSession(store: store);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.journeyProgress(campaign).bestStars(first), 3);
    expect(
      campaign.unlocked(
        reopened.journeyProgress(campaign),
        campaign.levels[1].id,
      ),
      isTrue,
    );
  });
  test(
    '2, 3, 2 actual replays retain best stars independently of best moves',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final c = JourneyController(
        app: app,
        campaign: campaign,
        levelId: first.id,
        clock: proof.FakeClock(),
        autoTick: false,
      );
      addTearDown(c.dispose);
      for (final expected in [2, 3, 2]) {
        final level = JourneyDevelopmentCampaign.level(first.id);
        if (expected == 2) {
          final (cargo, ship) = level.walkthrough.first;
          proof.apply(
            c.harbor,
            c.harbor.move(c.harbor.select(cargo)!, CargoDestination.ship(ship)),
          );
          proof.apply(
            c.harbor,
            c.harbor.move(
              c.harbor.select(cargo)!,
              CargoDestination.storage(c.harbor.view.storage.id),
            ),
          );
          proof.apply(
            c.harbor,
            c.harbor.move(c.harbor.select(cargo)!, CargoDestination.ship(ship)),
          );
        }
        proof.solve(c.harbor, level);
        await c.pendingSave;
        expect(c.starPresentation!.award!.count, expected);
        expect(c.starPresentation!.saved, isTrue);
        if (app.journeyProgress(campaign).records.length < 3) c.restart();
      }
      expect(app.journeyProgress(campaign).bestStars(first), 3);
      expect(app.journeyProgress(campaign).bestMoves(first), 12);
      expect(c.starPresentation!.previousBest, 3);
      expect(c.starPresentation!.isNewBest, isFalse);
    },
  );
  test('legacy JSON keeps completion and unlocks while rating remains explicitly unknown', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    final c = JourneyController(
      app: owner,
      campaign: campaign,
      levelId: first.id,
      clock: proof.FakeClock(),
      autoTick: false,
    );
    proof.solve(c.harbor, JourneyDevelopmentCampaign.level(first.id));
    await c.pendingSave;
    final data = jsonDecode(store.value!) as Map;
    final records =
        data['journeyProfiles'][owner.journeyOwnerKey][campaign
                .id
                .value]['results']
            as List;
    (records.first as Map).remove('stars');
    store.value = jsonEncode(data);
    c.dispose();
    owner.dispose();
    final reopened = AppSession(store: store);
    addTearDown(reopened.dispose);
    await reopened.load();
    final progress = reopened.journeyProgress(campaign);
    expect(progress.bestStars(first), isNull);
    expect(campaign.completed(progress, first), isTrue);
    expect(campaign.unlocked(progress, campaign.levels[1].id), isTrue);
    final map = JourneyMapSnapshot(campaign, progress);
    expect(map.nodes.first.starsKnown, isFalse);
    expect(map.nodes.first.maximumStars, 3);
    expect(map.nodes.first.status, JourneyMapStatus.completed);
    await reopened.endGuest();
    expect(reopened.journeyProgress(campaign).records, isEmpty);
  });
}
