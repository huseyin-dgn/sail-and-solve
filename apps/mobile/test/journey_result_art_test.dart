// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/journey_campaign.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';
import 'package:mobile/presentation/widgets/journey_result_art.dart';

import 'dense_harbor_widget_test.dart' show button;
import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void main() {
  test('milestone uses current-version wins once; a replay is not a new completion', () {
    final campaign = JourneyDevelopmentCampaign.catalog;
    final levels = campaign.levels.take(2).toList();
    Map<String, Object?> record(
      JourneyLevel level,
      String attempt,
      int moves,
    ) => {
      'campaign': campaign.id.value,
      'level': level.id.value,
      'version': level.version,
      'attempt': attempt,
      'won': true,
      'moves': moves,
      'milliseconds': 1000 * moves,
      'completedGoals': 5,
      'initialGoals': 5,
      'mechanics': {'departedShips': 3},
    };
    JourneyProgress progress(List<Map<String, Object?>> records) =>
        JourneyProgress.fromJson({
          'schema': JourneyProgress.schemaVersion,
          'campaign': campaign.id.value,
          'campaignVersion': campaign.version,
          'results': records,
        });
    final first = record(levels.first, 'art17-a', 8);
    final last = record(levels.last, 'art17-b', 10);
    final partial = progress([first]);
    final complete = progress([first, last]);
    final result = complete.records[EntityId('art17-b')]!;
    expect(
      JourneyMilestoneArtData.newlyComplete(campaign, partial, result, levels),
      isFalse,
    );
    expect(
      JourneyMilestoneArtData.newlyComplete(campaign, complete, result, levels),
      isTrue,
    );
    final replay = progress([first, last, record(levels.last, 'art17-c', 9)]);
    expect(
      JourneyMilestoneArtData.newlyComplete(
        campaign,
        replay,
        replay.records[EntityId('art17-c')]!,
        levels,
      ),
      isFalse,
    );
    final summary = JourneyMilestoneArtData.summarize(
      progress: replay,
      levels: levels,
      region: true,
      name: 'Test region',
      planned: 3,
    );
    expect(summary.completed, 2);
    expect(summary.total, 2);
    expect(summary.goals, 10);
    expect(summary.ships, 6);
    expect(summary.moves, 17);
    expect(summary.milliseconds, 17000);
    expect(summary.planned, 3);
  });

  testWidgets(
    'saved chapter and port result use the real Journey progression at 320px',
    (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final clock = proof.FakeClock();
      await journey.mount(
        t,
        app,
        clock,
        home: JourneyPlayScreen(
          app: app,
          levelId: proof.first,
          clock: clock,
          autoTick: false,
        ),
      );
      for (var i = 0; i < 2; i++) {
        final session = t
            .widget<DenseHarborScreen>(find.byType(DenseHarborScreen))
            .session!;
        proof.solve(
          session,
          JourneyDevelopmentCampaign.level(session.configuration.id),
        );
        await t.pumpAndSettle();
        expect(session.state.status, GameSessionStatus.won);
        expect(find.byType(JourneyResultArt), findsOneWidget);
        expect(find.text('LEVEL COMPLETED!'), findsOneWidget);
        expect(find.byKey(const ValueKey('journey-stars')), findsOneWidget);
        await button(t, 'journey-next');
      }
      expect(find.text('PORT COMPLETED!'), findsOneWidget);
      expect(find.byKey(const ValueKey('player-result-reward')), findsNothing);
      await button(t, 'journey-next');
      final next = t
          .widget<DenseHarborScreen>(find.byType(DenseHarborScreen))
          .session!;
      expect(
        next.configuration.id,
        JourneyDevelopmentCampaign.catalog.levels[2].id,
      );
      expect(find.byType(JourneyResultArt), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
    skip: PhysicalContentRouting.candidateEnabledByBuild,
  );
}
