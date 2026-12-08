import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_advanced_endless_test.dart' as advanced;
import 'physical_advanced_live_renewal_test.dart' as live;
import 'physical_balance_endless_test.dart' as helpers;
import 'physical_production_generation_test.dart' as varied;

int denseCount(int seed, int ordinal) {
  final stage = ordinal < 3 ? ordinal : 3;
  return varied.expectedCount(seed, ordinal) + 2 * (stage == 0 ? 2 : stage + 2);
}

void main() {
  test('parallel and sequential dense Journey use four real wagons', () {
    const generator = PhysicalAdvancedProceduralGenerator();
    for (final flow in [1, 2]) {
      final recipe = PhysicalAdvancedGenerationRecipe(
        seed: 320,
        stage: 3,
        manualBalance: true,
        layoutVariant: flow,
        wagonFlow: flow,
      );
      final wave = generator.generate(recipe)!;
      final config = wave.configuration;
      final yard = config.initialTransfer.yard;
      expect(config.id.value, endsWith('-wagons-$flow'));
      expect(config.initialCargoIds, hasLength(29));
      expect(yard.trains.expand((t) => t.wagons), hasLength(4));
      expect(
        yard.trains.expand((t) => t.activeWagons),
        hasLength(flow == 1 ? 4 : 2),
      );
      var state = physicalEndlessProofState(config);
      final proof = wave.physicalCertificate!;
      expect(proof.verify(state), isTrue);
      var arrived = 0;
      for (final step in proof.steps) {
        final before = state.transfer.yard.trains
            .expand((t) => t.notArrivedWagons)
            .length;
        final result = const GameEngine().execute(
          state,
          live.rebase(step['command'] as Map, state),
        );
        expect(result.isApplied, isTrue);
        state = result.state;
        arrived +=
            before -
            state.transfer.yard.trains.expand((t) => t.notArrivedWagons).length;
      }
      expect(arrived, flow == 2 ? 2 : 0);
      expect(state.status, GameSessionStatus.won);
      expect(
        state.transfer.yard.trains.expand((t) => t.departedWagons),
        hasLength(4),
      );
    }
  });

  for (final rolling in [false, true]) {
    test('dense Endless real waves, archive and resume rolling=$rolling', () {
      const seed = 17;
      final c = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
        seed: seed,
        variedWaves: true,
        denseWaves: true,
        rollingRenewal: rolling,
      );
      final old = PhysicalAdvancedDynamicEndlessDevelopment.configuration(
        seed: seed,
        variedWaves: true,
        rollingRenewal: rolling,
      );
      expect(c.endless!.id, isNot(old.endless!.id));
      final provider = c.endless!.provider as PhysicalAdvancedEndlessProvider;
      expect(provider.denseWaves, isTrue);
      expect(c.initialCargoIds, hasLength(12));
      final max = provider.waveFor(seed: seed, sequence: 14)!;
      expect(max.configuration.initialCargoIds, hasLength(29));
      expect(
        max.physicalCertificate!.verify(
          physicalEndlessProofState(max.configuration),
        ),
        isTrue,
      );
      final journal = EndlessJournal(
        initialConfiguration: c,
        sessionId: EntityId('dense-$rolling'),
      );
      const planner = PhysicalAdvancedRenewalPlanner();
      var admittedLive = false;
      for (
        var pass = 0;
        pass < 80 && journal.state.runtime.archive.waves < 5;
        pass++
      ) {
        final (initial, proof) = planner.certifyRetained(journal.state)!;
        expect(proof.verify(initial), isTrue);
        final sequence = journal.state.runtime.sequence;
        final archived = journal.state.runtime.archive.waves;
        for (final step in proof.steps) {
          final result = advanced.apply(
            journal,
            live.rebase(step['command'] as Map, journal.state),
          );
          expect(
            result.events.any((e) => e.kind == GameEventKind.futureMoveFailed),
            isFalse,
          );
          final state = journal.state;
          final r = state.runtime;
          expect(r.waveRoots.length, lessThanOrEqualTo(rolling ? 2 : 1));
          expect(
            state.configuration.initialCargoIds.length,
            lessThanOrEqualTo(rolling ? 58 : 29),
          );
          expect(state.transfer.fleet.loadingPoints, hasLength(3));
          expect(state.transfer.fleet.queue.ships.length, lessThanOrEqualTo(3));
          expect(
            r.archive.goals,
            List.generate(
              r.archive.waves,
              (i) => denseCount(seed, i),
            ).fold<int>(0, (a, b) => a + b),
          );
          for (var i = 0; i < r.waveRoots.length; i++) {
            expect(
              r.waveRoots[i],
              hasLength(denseCount(seed, r.archive.waves + i)),
            );
          }
          admittedLive |= r.waveRoots.length == 2;
          if (r.sequence != sequence || r.archive.waves != archived) break;
        }
        expect(
          journal.state.runtime.sequence != sequence ||
              journal.state.runtime.archive.waves != archived,
          isTrue,
        );
      }
      expect(journal.state.runtime.archive.waves, greaterThanOrEqualTo(5));
      if (rolling) expect(admittedLive, isTrue);
      journal.compact();
      expect(journal.lastCompactionError, isNull);
      final restored = helpers.restore(
        journal,
        journal.snapshot('owner'),
        resumedSessionId: 'dense-restored-$rolling',
      );
      expect(
        restored.state.runtime.archive.toJson(),
        journal.state.runtime.archive.toJson(),
      );
      expect(
        restored.state.transfer.yard.physicalLayoutData,
        journal.state.transfer.yard.physicalLayoutData,
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
