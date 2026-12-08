// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/development/physical_content_routing.dart';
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
        find.byKey(const ValueKey('journey-world-overview')),
        findsOneWidget,
      );
      for (final port in campaign.ports) {
        final button = t.widget<FilledButton>(
          find.descendant(
            of: find.byKey(ValueKey(port.id.value)),
            matching: find.byType(FilledButton),
          ),
        );
        expect(button.onPressed != null, port == campaign.ports.first);
      }
      expect(find.byKey(ValueKey(campaign.startLevelId.value)), findsNothing);
      await journey.card(t, campaign.ports.first.id.value);
      expect(
        find.byKey(const ValueKey('journey-geographic-chart')),
        findsOneWidget,
      );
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
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
