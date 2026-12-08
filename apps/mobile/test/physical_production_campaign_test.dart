import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/development/physical_development_content.dart';
import 'package:mobile/development/physical_production_campaign.dart';

import 'journey_progress_test.dart' as proof;
import 'physical_advanced_dynamic_campaign_test.dart' as actions;
import 'test_store.dart';

void main() {
  test(
    '24-level candidate keeps v1 prefix and certifies all extension policies',
    () {
      final watch = Stopwatch()..start();
      final old = PhysicalDevelopmentContent.advancedDynamicCampaign();
      final next = PhysicalContentRouting.campaign(candidateEnabled: true);
      expect(
        next,
        same(PhysicalContentRouting.campaign(candidateEnabled: true)),
      );
      expect(next.id, old.id);
      expect(next.version, old.version + 2);
      expect(next.levels, hasLength(28));
      expect(next.ports, hasLength(5));
      expect(next.levels.map((x) => x.id).toSet(), hasLength(28));
      for (var i = 0; i < 4; i++) {
        expect(next.levels[i].id, old.levels[i].id);
        expect(next.levels[i].version, old.levels[i].version);
        expect(
          next.levels[i]
              .buildConfiguration()
              .initialTransfer
              .yard
              .physicalLayoutData,
          old.levels[i]
              .buildConfiguration()
              .initialTransfer
              .yard
              .physicalLayoutData,
        );
      }
      final entries = PhysicalProductionCampaign.extension;
      expect(
        entries.map((e) => e.recipe.family).toSet(),
        PhysicalAdvancedGenerationFamily.values.toSet(),
      );
      expect(
        entries
            .where((e) => e.recipe.combined)
            .map((e) => e.recipe.linkedDelayTurns)
            .toSet(),
        {1, 2, 3, 4},
      );
      expect(entries.any((e) => e.recipe.separateStorage), isTrue);
      expect(entries.any((e) => e.recipe.bidirectional), isTrue);
      expect(entries.any((e) => !e.recipe.holding), isTrue);
      for (var i = 0; i < entries.length; i++) {
        final e = entries[i], level = next.levels[i + 4];
        expect(level.id, e.configuration.id);
        expect(level.unlockAfter, next.levels[i + 3].id);
        expect(level.solutionVerified, isTrue);
        expect(level.stars!.three.maxMoves, e.moves);
        expect(level.stars!.two.maxMoves, e.moves + 4);
        expect(e.cargoCount, e.recipe.cargoCount);
        expect(level.difficulty, e.difficulty);
        if (i > 0 && i != 6 && i != 13 && i != 20)
          expect(e.score, greaterThanOrEqualTo(entries[i - 1].score));
        final arena = PhysicalContentRouting.journeyLevel(
          level.id,
          candidateEnabled: true,
        );
        expect(arena.layout.placements.length, e.cargoCount);
        expect(
          arena,
          same(
            PhysicalContentRouting.journeyLevel(
              level.id,
              candidateEnabled: true,
            ),
          ),
        );
      }
      // ignore: avoid_print
      print(
        '24-level catalog and layout build ms=${watch.elapsedMilliseconds}',
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('saved v1 completion opens v2 extension and a new certified win earns stars', () async {
    final store = TestStore();
    final owner = await proof.owner(store);
    addTearDown(owner.dispose);
    final old = PhysicalDevelopmentContent.advancedDynamicCampaign();
    final original = JourneyController(
      app: owner,
      campaign: old,
      levelId: old.startLevelId,
      autoTick: false,
    );
    const families = [
      PhysicalAdvancedGenerationFamily.areasOnly,
      PhysicalAdvancedGenerationFamily.areasAndTransformation,
      PhysicalAdvancedGenerationFamily.allFive,
      PhysicalAdvancedGenerationFamily.allSix,
    ];
    const generator = PhysicalAdvancedProceduralGenerator();
    for (var i = 0; i < 4; i++) {
      final w = generator.generate(
        PhysicalAdvancedGenerationRecipe(
          seed: 17,
          stage: i,
          family: families[i],
          manualBalance: i >= 2,
        ),
      )!;
      for (final step in w.physicalCertificate!.steps) {
        actions.execute(
          original.harbor,
          actions.rebase(step['command'] as Map, original.harbor.state),
        );
      }
      await original.pendingSave;
      expect(original.saveStatus, JourneySaveStatus.saved);
      if (i < 3) original.advance();
    }
    expect(old.complete(owner.journeyProgress(old)), isTrue);
    original.dispose();
    final reopened = await proof.owner(store);
    addTearDown(reopened.dispose);
    final next = PhysicalProductionCampaign.catalog;
    final progress = reopened.journeyProgress(next);
    expect(progress.campaignVersion, 1);
    expect(next.unlocked(progress, next.levels[4].id), isTrue);
    expect(next.unlocked(progress, next.levels[5].id), isFalse);
    final controller = JourneyController(
      app: reopened,
      campaign: next,
      levelId: next.levels[4].id,
      autoTick: false,
    );
    addTearDown(controller.dispose);
    final w = generator.generate(
      PhysicalProductionCampaign.extension.first.recipe,
    )!;
    for (final step in w.physicalCertificate!.steps) {
      actions.execute(
        controller.harbor,
        actions.rebase(step['command'] as Map, controller.harbor.state),
      );
    }
    expect(controller.harbor.state.status, GameSessionStatus.won);
    await controller.pendingSave;
    expect(controller.saveStatus, JourneySaveStatus.saved);
    expect(controller.progress.campaignVersion, 3);
    expect(controller.progress.bestStars(next.levels[4]), 3);
    expect(controller.next!.id, next.levels[5].id);
  }, timeout: const Timeout(Duration(minutes: 5)));

  test(
    'candidate routing distinguishes old fixed dynamic and varied saves',
    () {
      final old = PhysicalDevelopmentContent.advancedDynamicEndless();
      final newer = PhysicalContentRouting.endless(
        paidHintLimit: 0,
        candidateEnabled: true,
      );
      expect(old.endless!.id, isNot(newer.endless!.id));
      for (final c in [old, newer]) {
        final journal = EndlessJournal(
          initialConfiguration: c,
          sessionId: EntityId('routing-${c.endless!.id}'),
        );
        final snapshot = journal.snapshot('owner');
        for (final flag in [false, true]) {
          final selected = PhysicalContentRouting.endless(
            paidHintLimit: 0,
            candidateEnabled: flag,
            resume: true,
            snapshot: snapshot,
          );
          expect(selected.endless!.id, c.endless!.id);
          expect(
            EndlessJournal.restore(
              snapshot,
              configuration: selected,
              owner: 'owner',
              resumedSessionId: EntityId('routing-resumed'),
            ).state.status,
            GameSessionStatus.paused,
          );
        }
      }
    },
  );
}
