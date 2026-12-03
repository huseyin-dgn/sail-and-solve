import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/arena_layout.dart';
import 'package:mobile/development/spatial_arena_levels.dart';

void main() {
  test('irregular profile and physical facts are resolution independent', () {
    final level = SpatialArenaExamples.build(SpatialArenaExample.normal);
    final profile = level.configuration.arenaProfile!;
    expect(
      profile.usableArea,
      lessThan(profile.size.width * profile.size.height),
    );
    expect(profile.contains(380, 200, 5, 5), isFalse);
    expect(() => profile.usableRegions.clear(), throwsUnsupportedError);
    expect(
      () =>
          ArenaProfile(size: profile.size, layerLimit: 0, difficultyKey: 'bad'),
      throwsArgumentError,
    );
    expect(
      () => ArenaProfile(
        size: profile.size,
        layerLimit: 2,
        difficultyKey: 'bad',
        usableRegions: [
          const ArenaRegion(column: 0, row: 0, width: 50, length: 50),
          const ArenaRegion(column: 20, row: 20, width: 50, length: 50),
        ],
      ),
      throwsArgumentError,
    );
    final facts = ArenaDifficultyFacts(level);
    expect(facts.layers, 6);
    expect(facts.graphDepth, 5);
    expect(facts.initiallyAccessible, 5);
    expect(facts.initialAccessibleRatio, closeTo(1 / 6, .00001));
    expect(facts.density, greaterThan(1));
  });
  test(
    'global links require physical intersections and correct draw order',
    () {
      final level = SpatialArenaExamples.build(SpatialArenaExample.dense);
      final first = level.layout.placements.first;
      ArenaPlacement replace({GridSize? footprint, int? order}) =>
          ArenaPlacement(
            cargoId: first.cargoId,
            anchor: first.anchor,
            layer: first.layer,
            footprint: footprint ?? first.footprint,
            visualHeight: first.visualHeight,
            rotation: first.rotation,
            drawOrder: order ?? first.drawOrder,
          );
      for (final changed in [
        replace(footprint: GridSize(width: 1, height: 1)),
        replace(order: 999999),
      ]) {
        expect(
          () => ArenaLayout(
            size: level.layout.size,
            placements: [changed, ...level.layout.placements.skip(1)],
            configuration: level.configuration,
          ),
          throwsA(isA<ArenaLayoutException>()),
        );
      }
    },
  );
  test('fully covered stacks require explicit level policy', () {
    final level = SpatialArenaExamples.build(SpatialArenaExample.dense);
    final c = level.configuration;
    final strict = GameConfiguration(
      id: c.id,
      mode: c.mode,
      initialTransfer: c.initialTransfer,
      matchingCatalog: c.matching.catalog,
      arenaProfile: ArenaProfile(
        size: level.layout.size,
        layerLimit: 24,
        difficultyKey: 'dense',
      ),
    );
    expect(
      () => ArenaLayout(
        size: level.layout.size,
        placements: level.layout.placements,
        configuration: strict,
      ),
      throwsA(
        isA<ArenaLayoutException>().having(
          (e) => e.issue,
          'issue',
          ArenaLayoutIssue.fullyCoveredCargo,
        ),
      ),
    );
  });
}
