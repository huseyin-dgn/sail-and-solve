import 'package:game_content/game_content.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('only replay-verified generated content registers without replacing campaign', () {
    final generated = const ProceduralLevelGenerator()
        .generate(
          GenerationConfiguration(
            seed: 3,
            cargoCount: 4,
            profile: ArenaProfile(
              size: GridSize(width: 300, height: 300),
              layerLimit: 2,
              difficultyKey: 'development',
              allowFullyCoveredCargo: true,
            ),
          ),
        )
        .level!;
    final registry = VerifiedContentRegistry()
      ..register(generated)
      ..register(generated);
    expect(registry.levels.length, 1);
    final node = generated.journeyLevel(
      portId: EntityId('port'),
      groupId: EntityId('group'),
      order: 0,
      nameKey: 'generatedDevelopment',
      stars: null,
    );
    expect(node.solutionVerified, isTrue);
    expect(node.status, JourneyContentStatus.development);
    expect(node.stars, isNull);
    expect(() => registry.levels.clear(), throwsUnsupportedError);
  });
}
