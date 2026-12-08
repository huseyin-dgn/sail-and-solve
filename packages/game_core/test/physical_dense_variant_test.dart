import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('dense variants add exact inventory, support and ship obligations', () {
    const generator = PhysicalAdvancedProceduralGenerator();
    final legacyRecipe = PhysicalAdvancedGenerationRecipe(seed: 16, stage: 3);
    final old = generator.generate(legacyRecipe)!;
    expect(old.configuration.initialCargoIds, hasLength(19));
    final geometries = <Object?>{};
    for (final variant in [1, 2]) {
      final recipe = PhysicalAdvancedGenerationRecipe(
        seed: 16,
        stage: 3,
        layoutVariant: variant,
        manualBalance: true,
      );
      final wave = generator.generate(recipe);
      expect(wave, isNotNull, reason: 'dense variant $variant must certify');
      final c = wave!.configuration;
      final t = c.initialTransfer;
      final g = t.yard.physicalIndex!.geometry;
      final proof = wave.physicalCertificate!;
      expect(c.id.value, endsWith('-layout-$variant'));
      expect(c.initialCargoIds, hasLength(29));
      expect(c.initialCargoIds, hasLength(recipe.cargoCount));
      expect(g.placements, hasLength(29));
      expect(g.profile.layerLimit, 5);
      expect(proof.verify(physicalEndlessProofState(c)), isTrue);
      expect(proof.costs['transformationRights'], 3);
      expect(t.fleet.loadingPoints, hasLength(3));
      expect(
        t.fleet.activeShips
            .singleWhere((s) => s.id.value.endsWith('/ship-red'))
            .capacity
            .totalUnits,
        10,
      );
      expect(
        t.fleet.activeShips
            .singleWhere((s) => s.id.value.endsWith('/ship-blue'))
            .capacity
            .totalUnits,
        21,
      );
      final extras = g.placements.values
          .where((p) => p.cargoId.value.contains('-extra-'))
          .toList();
      expect(extras, hasLength(10));
      for (final p in extras.where((p) => p.layer > 0)) {
        expect(g.supports[p.cargoId], hasLength(1));
      }
      final blue = extras.singleWhere(
        (p) => p.cargoId.value.endsWith('blue-extra-0'),
      );
      expect(blue.footprint.longAxis.x == 0, variant == 2);
      geometries.add((blue.footprint.origin.x, blue.footprint.origin.y));
      final duplicate = generator.generate(recipe)!;
      expect(duplicate.physicalCertificate!.toJson(), proof.toJson());
      final restored = const PhysicalLayoutCodec().restoreYard(
        t.yard.physicalLayoutData!,
        trustedTrains: t.yard.trains,
      );
      expect(restored.physicalLayoutData, t.yard.physicalLayoutData);
    }
    expect(geometries, hasLength(2));
    expect(
      () => PhysicalAdvancedGenerationRecipe(
        seed: 16,
        stage: 3,
        layoutVariant: 3,
      ),
      throwsArgumentError,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
