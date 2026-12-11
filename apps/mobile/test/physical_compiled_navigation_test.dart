// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';

import 'foundation_test.dart' as foundation;
import 'journey_widget_test.dart' as journey;
import 'physical_advanced_dynamic_campaign_test.dart' as actions;
import 'test_store.dart';

void main() {
  testWidgets(
    'compiled default main menu opens and completes real Journey content',
    (t) async {
      expect(PhysicalContentRouting.candidateEnabledByBuild, isTrue);
      final campaign = PhysicalContentRouting.campaign();
      final store = TestStore()
        ..value = LocalAppData(
          isGuest: true,
          profile: PlayerProfile.create(),
          preferences: const AppPreferences(language: AppLanguage.english),
        ).encode();
      await foundation.start(t, store: store, locale: const Locale('en'));
      await foundation.tapText(t, 'Journey');
      expect(
        campaign.ports.map((port) => campaign.levelsInPort(port.id).length),
        orderedEquals([4, 6, 7, 7, 4]),
      );
      expect(
        find.byKey(const ValueKey('journey-region-summary')),
        findsOneWidget,
      );
      for (final region in [
        'turkey',
        'aegean',
        'mediterranean',
        'northern_europe',
      ]) {
        final button = t.widget<FilledButton>(
          find.descendant(
            of: find.byKey(ValueKey('journey-region-$region')),
            matching: find.byType(FilledButton),
          ),
        );
        expect(button.onPressed, isNotNull);
        expect(
          find.descendant(
            of: find.byKey(ValueKey('journey-region-$region')),
            matching: find.byIcon(
              region == 'turkey'
                  ? Icons.play_arrow_rounded
                  : Icons.lock_rounded,
            ),
          ),
          findsOneWidget,
        );
      }
      expect(find.byKey(ValueKey(campaign.startLevelId.value)), findsNothing);
      await journey.card(t, 'journey-region-turkey');
      expect(
        find.byKey(const ValueKey('journey-geographic-chart')),
        findsOneWidget,
      );
      await journey.openRegionRoute(t);
      await journey.card(t, campaign.startLevelId.value);
      final initialApp = AppScope.of(t.element(find.byType(DenseHarborScreen)));
      final beforeExit = initialApp.journeyProgress(campaign).records.length;
      await t.tap(find.byKey(const ValueKey('dense-pause')));
      await t.pumpAndSettle();
      final leave = find.byKey(const ValueKey('dense-menu'));
      await t.ensureVisible(leave);
      await t.pumpAndSettle();
      await t.tap(leave);
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(DenseHarborScreen), findsNothing);
      expect(find.byType(JourneyRegionLevelsScreen), findsOneWidget);
      expect(initialApp.journeyProgress(campaign).records.length, beforeExit);
      expect(t.takeException(), isNull);
      await journey.card(t, campaign.startLevelId.value);
      final screen = t.widget<DenseHarborScreen>(
        find.byType(DenseHarborScreen),
      );
      final session = screen.session!;
      expect(session.configuration.id, campaign.startLevelId);
      final wave = const PhysicalAdvancedProceduralGenerator().generate(
        PhysicalAdvancedGenerationRecipe(
          seed: 17,
          stage: 0,
          family: PhysicalAdvancedGenerationFamily.areasOnly,
        ),
      )!;
      for (final step in wave.physicalCertificate!.steps) {
        actions.execute(
          session,
          actions.rebase(step['command'] as Map, session.state),
        );
      }
      await t.pumpAndSettle();
      expect(session.state.status, GameSessionStatus.won);
      expect(find.byKey(const ValueKey('journey-next')), findsOneWidget);
      final app = AppScope.of(t.element(find.byType(DenseHarborScreen)));
      final regional = JourneyRegionProgress(
        journeyRegions.first,
        campaign,
        app.journeyProgress(campaign),
      );
      expect(regional.completed, 1);
      expect(regional.configured, 10);
      expect(regional.planned, 10);
      expect(regional.unlocked, 2);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(JourneyRegionLevelsScreen), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(JourneyRegionExplorationScreen), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('journey-region-summary')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
