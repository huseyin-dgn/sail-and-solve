import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test(
    'distributed candidates retain inventory and replay a real solution',
    () {
      const generator = PhysicalAdvancedProceduralGenerator();
      for (final seed in [17, 64, 96, 160]) {
        final old = generator.generate(
          PhysicalAdvancedGenerationRecipe(seed: seed, stage: 3),
        )!;
        final candidate = generator.generate(
          PhysicalAdvancedGenerationRecipe(
            seed: seed,
            stage: 3,
            distributedYard: true,
          ),
        );
        expect(candidate, isNotNull, reason: 'seed $seed');
        final config = candidate!.configuration;
        final geometry = config.initialTransfer.yard.physicalIndex!.geometry;
        final previous =
            old.configuration.initialTransfer.yard.physicalIndex!.geometry;
        expect(config.initialCargoIds, old.configuration.initialCargoIds);
        expect(config.id, isNot(old.configuration.id));
        expect(
          geometry.placements.values.where((p) => p.layer == 0).length,
          greaterThan(
            previous.placements.values.where((p) => p.layer == 0).length,
          ),
        );
        expect(
          candidate.physicalCertificate!.verify(
            physicalEndlessProofState(config),
          ),
          isTrue,
        );
      }
    },
  );
}
