import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test(
    'exact candidate reconstruction retains certified identity and policies',
    () {
      const generator = PhysicalAdvancedProceduralGenerator();
      for (final stage in [0, 2, 3]) {
        final recipe = PhysicalAdvancedGenerationRecipe(
          seed: 17,
          stage: stage,
          manualBalance: true,
          linkedDelayTurns: stage == 0 ? 2 : 4,
        );
        final wave = generator.generate(recipe)!;
        final proof = wave.physicalCertificate!;
        final attempt = int.parse(
          wave.configuration.id.value.split('/').last.split('-').first,
        );
        final restored = generator.reconstruct(
          recipe,
          attempt: attempt,
          expectedFingerprint: proof.initialFingerprint,
        );
        expect(restored.id, wave.configuration.id);
        expect(proof.verify(physicalEndlessProofState(restored)), isTrue);
        expect(
          () => generator.reconstruct(
            recipe,
            attempt: attempt,
            expectedFingerprint: 'bad',
          ),
          throwsArgumentError,
        );
        expect(
          () => generator.reconstruct(
            recipe,
            attempt: 2,
            expectedFingerprint: proof.initialFingerprint,
          ),
          throwsArgumentError,
        );
      }
    },
  );
}
