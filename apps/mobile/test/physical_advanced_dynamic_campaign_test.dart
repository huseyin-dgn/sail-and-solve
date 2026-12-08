import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/development/physical_development_content.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

GameCommand rebase(Map raw, GameState state) {
  final data = Map<String, Object?>.from(raw);
  data['session'] = state.sessionId.value;
  data['version'] = state.version;
  final cargo = data['cargo'];
  if (cargo is String &&
      cargo.startsWith('ct/') &&
      state.transfer.locate(EntityId(cargo)) == null) {
    final suffix = cargo.split('/').skip(2).join('/');
    data['cargo'] = state.transfer.allCargo
        .singleWhere(
          (x) =>
              x.id.value.startsWith('ct/') &&
              x.id.value.split('/').skip(2).join('/') == suffix,
        )
        .id
        .value;
  }
  return decodeGameCommand(data, state);
}

void execute(HarborSession s, GameCommand command) {
  if (command is TransformCargo) {
    if (command.areaId != null) s.setInteractionArea(command.areaId!);
    proof.apply(s, s.transform(command));
  } else if (command is TransferCargo) {
    final t = command.transfer;
    if (t.areaId != null) s.setInteractionArea(t.areaId!);
    proof.apply(
      s,
      s.move(
        s.select(t.cargoId)!,
        t.destination,
        confirmStorage: t.confirmStorage,
        balanceRegion: t.balanceRegion,
      ),
    );
  } else if (command is TransferCargoGroup) {
    final t = command.transfer;
    if (t.areaId != null) s.setInteractionArea(t.areaId!);
    final group = s.configuration.linkedCargo!.group(t.groupId)!;
    final selected = s.select(group.memberIds.first)!;
    final distribution = selected.linkedGroup!.distributions.singleWhere(
      (d) =>
          d.assignments.length == t.assignments.length &&
          t.assignments.entries.every((e) => d.assignments[e.key] == e.value),
    );
    proof.apply(
      s,
      s.moveGroup(selected, distribution, balanceRegions: t.balanceRegions),
    );
  } else if (command is WaitFutureMove) {
    proof.apply(s, s.waitFutureMove(untilNext: command.untilNext));
  } else {
    throw StateError('Unexpected certified action');
  }
}

void main() {
  test(
    'candidate routing preserves legacy defaults and resumes by saved identity',
    () {
      final old = PhysicalContentRouting.campaign(candidateEnabled: false);
      final candidate = PhysicalContentRouting.campaign(candidateEnabled: true);
      expect(old.id, proof.campaign.id);
      expect(candidate.id, isNot(old.id));
      expect(
        PhysicalContentRouting.journeyLevel(
          candidate.startLevelId,
          candidateEnabled: true,
        ).configuration.id,
        candidate.startLevelId,
      );
      final legacyEndless = PhysicalContentRouting.endless(
        paidHintLimit: 0,
        candidateEnabled: false,
      );
      final dynamicEndless = PhysicalContentRouting.endless(
        paidHintLimit: 0,
        candidateEnabled: true,
      );
      final oldJournal = EndlessJournal(
        initialConfiguration: legacyEndless,
        sessionId: EntityId('route-old'),
      );
      final newJournal = EndlessJournal(
        initialConfiguration: dynamicEndless,
        sessionId: EntityId('route-new'),
      );
      expect(
        PhysicalContentRouting.endless(
          paidHintLimit: 0,
          candidateEnabled: true,
          resume: true,
          snapshot: oldJournal.snapshot('owner'),
        ).endless!.id,
        legacyEndless.endless!.id,
      );
      expect(
        PhysicalContentRouting.endless(
          paidHintLimit: 0,
          candidateEnabled: false,
          resume: true,
          snapshot: newJournal.snapshot('owner'),
        ).endless!.id,
        dynamicEndless.endless!.id,
      );
      final altered = Map<String, Object?>.from(newJournal.snapshot('owner'));
      altered['seed'] = 99;
      expect(
        () => PhysicalContentRouting.endless(
          paidHintLimit: 0,
          resume: true,
          snapshot: altered,
        ),
        throwsArgumentError,
      );
    },
  );
  test(
    'generated four-level campaign wins, unlocks and persists separately',
    () async {
      final store = TestStore();
      final owner = await proof.owner(store);
      addTearDown(owner.dispose);
      final campaign = PhysicalDevelopmentContent.advancedDynamicCampaign();
      expect(campaign.levels, hasLength(4));
      expect(campaign.id, isNot(proof.campaign.id));
      const families = [
        PhysicalAdvancedGenerationFamily.areasOnly,
        PhysicalAdvancedGenerationFamily.areasAndTransformation,
        PhysicalAdvancedGenerationFamily.allFive,
        PhysicalAdvancedGenerationFamily.allSix,
      ];
      final controller = JourneyController(
        app: owner,
        campaign: campaign,
        levelId: campaign.startLevelId,
        autoTick: false,
      );
      addTearDown(controller.dispose);
      for (var stage = 0; stage < 4; stage++) {
        final s = controller.harbor;
        final w = const PhysicalAdvancedProceduralGenerator().generate(
          PhysicalAdvancedGenerationRecipe(
            seed: 17,
            stage: stage,
            family: families[stage],
            manualBalance: stage >= 2,
          ),
        )!;
        expect(s.configuration.id, w.configuration.id);
        expect(
          PhysicalDevelopmentContent.level(s.configuration)
              .layout
              .placements
              .length,
          w.configuration.initialCargoIds.length,
        );
        for (final step in w.physicalCertificate!.steps) {
          execute(s, rebase(step['command'] as Map, s.state));
        }
        expect(s.state.status, GameSessionStatus.won);
        await controller.pendingSave;
        expect(controller.saveStatus, JourneySaveStatus.saved);
        if (stage < 3) {
          expect(controller.next!.id, campaign.levels[stage + 1].id);
          controller.advance();
        }
      }
      final reopened = await proof.owner(store);
      addTearDown(reopened.dispose);
      expect(campaign.complete(reopened.journeyProgress(campaign)), isTrue);
      expect(reopened.journeyProgress(proof.campaign).records, isEmpty);
    },
  );

  test(
    'dynamic Endless controller renews, updates geometry, saves and restores',
    () async {
      final store = TestStore();
      final owner = await proof.owner(store);
      addTearDown(owner.dispose);
      final config = PhysicalDevelopmentContent.advancedDynamicEndless(
        manualBalance: false,
        checkpointInterval: 4,
      );
      final c = EndlessController(
        app: owner,
        configuration: config,
        sessionId: EntityId('dynamic-controller'),
        autoTick: false,
      );
      final s = c.harbor;
      expect(c.level.layout.placements, hasLength(8));
      const planner = PhysicalAdvancedRenewalPlanner();
      for (
        var pass = 0;
        pass < 8 && s.state.runtime.archive.waves == 0;
        pass++
      ) {
        final before = s.state;
        final (initial, certificate) = planner.certifyRetained(before)!;
        expect(certificate.verify(initial), isTrue);
        for (final step in certificate.steps) {
          execute(s, rebase(step['command'] as Map, s.state));
          if (s.state.runtime.sequence != before.runtime.sequence ||
              s.state.runtime.archive.waves != before.runtime.archive.waves)
            break;
        }
        expect(
          c.level.layout.placements.length,
          s.state.configuration.initialCargoIds.length,
        );
      }
      expect(s.state.runtime.archive.waves, greaterThan(0));
      expect(s.state.runtime.stage, greaterThan(0));
      final layout = s.state.transfer.yard.physicalLayoutData;
      final archive = s.state.runtime.archive.waves;
      expect(c.journal.lastCompactionError, isNull);
      await c.pauseAndSave();
      expect(c.saveStatus, EndlessSaveStatus.saved);
      c.dispose();
      final reopened = await proof.owner(store);
      addTearDown(reopened.dispose);
      final resumed = EndlessController(
        app: reopened,
        configuration: config,
        sessionId: EntityId('dynamic-controller-resumed'),
        autoTick: false,
        resume: true,
      );
      addTearDown(resumed.dispose);
      expect(resumed.harbor.state.transfer.yard.physicalLayoutData, layout);
      expect(resumed.harbor.state.runtime.archive.waves, archive);
      expect(
        resumed.level.layout.placements.length,
        resumed.harbor.state.configuration.initialCargoIds.length,
      );
      proof.apply(resumed.harbor, resumed.harbor.resume());
      expect(planner.certifyRetained(resumed.harbor.state), isNotNull);
    },
  );
}
