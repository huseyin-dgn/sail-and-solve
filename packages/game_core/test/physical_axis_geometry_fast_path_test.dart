import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'physical_arena_test.dart' as fixtures;

void main() {
  test(
    'axis-aligned rotated rectangles retain exact support and edge semantics',
    () {
      final rotated = PhysicalFootprint(
        origin: const PhysicalPoint(30, 10),
        longAxis: const PhysicalPoint(0, 20),
        sideAxis: const PhysicalPoint(-10, 0),
      );
      final base = fixtures.box('base', 20, 10, 10, 20);
      expect(rotated.overlapsInterior(base.footprint), isTrue);
      expect(
        rotated.overlapsInterior(
          fixtures.box('edge', 30, 10, 10, 20).footprint,
        ),
        isFalse,
      );
      final upper = PhysicalCargoPlacement(
        cargoId: EntityId('upper'),
        layer: 1,
        footprint: rotated,
      );
      final g = fixtures.validate([
        fixtures.box('a', 20, 10, 10, 10),
        fixtures.box('b', 20, 20, 10, 10),
        upper,
      ]);
      expect(g.supports[upper.cargoId], [EntityId('a'), EntityId('b')]);
      expect(
        () => fixtures.validate([
          fixtures.box('a', 20, 10, 10, 10),
          fixtures.box('b', 20, 21, 10, 9),
          upper,
        ]),
        fixtures.issue(PhysicalArenaIssue.unsupportedFootprint),
      );
      final covered = fixtures.validate([
        base,
        PhysicalCargoPlacement(
          cargoId: EntityId('top'),
          layer: 1,
          footprint: rotated,
        ),
      ]);
      expect(covered.fullyCovered(base.cargoId, [EntityId('top')]), isTrue);
      expect(covered.fullyCovered(base.cargoId, []), isFalse);
    },
  );
}
