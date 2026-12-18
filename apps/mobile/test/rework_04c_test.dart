// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/physical_content_routing.dart';

import 'journey_progress_test.dart' as progression;
import 'journey_widget_test.dart' as fonts;
import 'support/refinement_03_journey.dart';
import 'support/rework_04b_scenes.dart';
import 'test_store.dart';
import 'transformation_mobile_test.dart' as widgets;

// Only unlock metadata is isolated for controller tests. The exact production
// GameConfiguration and mechanics are used unchanged.
JourneyCampaign isolatedLevel(int index) {
  final production = PhysicalContentRouting.campaign();
  final entry = production.levels[index];
  return JourneyCampaign(
    id: EntityId('04c-controller-$index'),
    version: 1,
    startLevelId: entry.id,
    ports: production.ports.where((p) => p.id == entry.portId),
    groups: production.groups.where((g) => g.id == entry.groupId),
    status: production.status,
    versionPolicy: production.versionPolicy,
    levels: [
      JourneyLevel(
        id: entry.id,
        version: entry.version,
        order: 0,
        portId: entry.portId,
        groupId: entry.groupId,
        nameKey: entry.nameKey,
        difficulty: entry.difficulty,
        status: entry.status,
        unlockAfter: null,
        mechanics: entry.mechanics,
        buildConfiguration: entry.buildConfiguration,
        solutionVerified: entry.solutionVerified,
        stars: entry.stars,
      ),
    ],
  );
}

void main() {
  for (final index in [1, 2]) {
    test('Production level ${index + 1} full certified solution still wins', () {
      final entry = PhysicalContentRouting.campaign().levels[index];
      final wave = const PhysicalAdvancedProceduralGenerator().generate(
        PhysicalAdvancedGenerationRecipe(
          seed: 17,
          stage: index,
          family: index == 1
              ? PhysicalAdvancedGenerationFamily.areasAndTransformation
              : PhysicalAdvancedGenerationFamily.allFive,
          manualBalance: index == 2,
        ),
      );
      expect(wave, isNotNull);
      final config = entry.buildConfiguration();
      expect(wave!.configuration.id, config.id);
      // Certificate replay independently checks every actual legal command and
      // terminal win, against the compiled production configuration itself.
      expect(
        wave.physicalCertificate!.verify(physicalEndlessProofState(config)),
        isTrue,
      );
    });

    test(
      'Production loss ${index + 1} settles once and restart has a fresh outcome',
      () async {
        final store = TestStore();
        final app = await progression.owner(store);
        addTearDown(app.dispose);
        final campaign = isolatedLevel(index);
        final c = JourneyController(
          app: app,
          campaign: campaign,
          levelId: campaign.startLevelId,
          autoTick: false,
        );
        addTearDown(c.dispose);
        if (index == 1) {
          journeyTwo(session: c.harbor);
        } else {
          izmirThree(session: c.harbor);
        }
        await c.pendingSave;
        expect(c.saveStatus, JourneySaveStatus.saved);
        expect(c.launch.attempt.finish(c.harbor.state).won, isFalse);
        expect(c.starPresentation!.award, isNull);
        final progress = app.journeyProgress(campaign);
        expect(progress.records.values.single.won, isFalse);
        expect(progress.bestMoves(c.launch.attempt.level), isNull);
        expect(c.next, isNull);
        final terminal = c.harbor.state;
        final writes = store.writes;
        await Future.wait([
          app.saveJourney(c.launch, terminal),
          app.saveJourney(c.launch, terminal),
        ]);
        expect(store.writes, writes);
        expect(c.harbor.undo(), isNull);
        c.restart();
        expect(c.harbor.state.sessionId, isNot(terminal.sessionId));
        expect(c.harbor.outcome.isTerminal, isFalse);
        expect(c.harbor.outcome.sessionId, c.harbor.state.sessionId);
        expect(c.harbor.state.movesUsed, 0);
        expect(c.harbor.state.checkpoint, isNull);
        expect(c.settlement, isNull);
      },
    );
  }

  test(
    'Storing the first raw cargo cannot restore wagon-only merge inputs',
    () {
      final scene = journeyTwo(crossings: 1);
      final s = scene.session;
      addTearDown(s.dispose);
      final held = s.view.consequence.heldCargo.single.cargo.id;
      applyBalance(
        s,
        s.move(
          s.select(held)!,
          CargoDestination.storage(s.view.storage.id),
          confirmStorage: true,
        ),
      );
      final raw = EntityId('endless/17/initial/red-b');
      s.setInteractionArea(s.state.transfer.locate(raw)!.areaId!);
      final pick = s.select(raw)!;
      applyBalance(
        s,
        s.move(pick, pick.options.areaTargets.single.destination),
      );
      expect(s.outcome.kind, GameOutcomeKind.lost);
      expect(s.outcome.reason, GameOutcomeReason.remainingCargoUnshippable);
      expect(s.state.transfer.locate(held)!.kind, CargoLocationKind.storage);
      expect(s.outcome.legalMoves.hasLegalMove, isTrue);
    },
  );

  testWidgets(
    'Production Canakkale loss uses one existing result panel and restarts',
    (t) async {
      await fonts.fonts(t);
      final scene = journeyTwo();
      addTearDown(scene.session.dispose);
      await widgets.pump(t, scene.level, scene.session);
      expect(find.byKey(const ValueKey('dense-result')), findsOneWidget);
      expect(
        find.text('The remaining cargo cannot complete the goal.'),
        findsOneWidget,
      );
      final old = scene.session.state.sessionId;
      await t.tap(find.byKey(const ValueKey('dense-restart')));
      await t.pumpAndSettle();
      expect(scene.session.state.sessionId, isNot(old));
      expect(scene.session.outcome.isTerminal, isFalse);
      expect(find.byKey(const ValueKey('dense-result')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
