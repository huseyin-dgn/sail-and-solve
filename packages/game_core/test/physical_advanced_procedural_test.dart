import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const generator = PhysicalAdvancedProceduralGenerator();

EndlessWave verified(PhysicalAdvancedGenerationRecipe recipe) {
  final wave = generator.generate(recipe);
  expect(
    wave,
    isNotNull,
    reason:
        'seed=${recipe.seed}, stage=${recipe.stage}, family=${recipe.family.name}',
  );
  final result = wave!;
  final c = result.configuration;
  final s = physicalEndlessProofState(c);
  expect(c.mode, GameMode.journey);
  expect(c.endless, isNull);
  expect(result.physicalCertificate!.verify(s), isTrue);
  expect(c.initialTransfer.fleet.loadingPoints, hasLength(3));
  expect(c.initialTransfer.fleet.activeShips, hasLength(3));
  return result;
}

void main() {
  test('four six-mechanic stages grow actual inventory, support and ship obligations', () {
    var previous = 0;
    for (var stage = 0; stage < 4; stage++) {
      final recipe = PhysicalAdvancedGenerationRecipe(seed: 17, stage: stage);
      final w = verified(recipe);
      final c = w.configuration;
      final t = c.initialTransfer;
      final g = t.yard.physicalIndex!.geometry;
      final expectedCount =
          8 +
          recipe.redDepth +
          [
            for (var layer = 1; layer <= recipe.blueDepth; layer++)
              (17 ~/ (1 << (layer - 1))).isEven ? 2 : 1,
          ].fold<int>(0, (a, b) => a + b);
      expect(t.yard.remainingCargoCount, expectedCount);
      expect(expectedCount, greaterThan(previous));
      previous = expectedCount;
      expect(g.placements.length, expectedCount);
      expect(
        g.placements.values.map((p) => p.layer).reduce((a, b) => a > b ? a : b),
        recipe.maximumLayers - 1,
      );
      expect(g.placements.values.where((p) => p.isMystery), hasLength(1));
      expect(c.consequence, isNotNull);
      expect(c.transformation, isNotNull);
      expect(c.futureMove, isNotNull);
      expect(c.linkedCargo, isNotNull);
      expect(t.hasCargoBalance, isTrue);
      expect(w.physicalCertificate!.costs['transformationRights'], 3);
      final blue = t.fleet.activeShips.singleWhere(
        (s) => s.id.value.endsWith('/ship-blue'),
      );
      final red = t.fleet.activeShips.singleWhere(
        (s) => s.id.value.endsWith('/ship-red'),
      );
      expect(blue.capacity.totalUnits, 3 + 2 * recipe.blueDepth);
      expect(blue.capacity.maxWeight, blue.capacity.totalUnits);
      expect(red.capacity.totalUnits, 2 + recipe.redDepth);
      expect(red.capacity.maxWeight, red.capacity.totalUnits);
      for (final cargo in t.allCargo) {
        final p = g.placements[cargo.id]!;
        expect(p.footprint.area, cargo.capacityUnits * 100);
        if (p.layer > 0) expect(g.supports[cargo.id], isNotEmpty);
      }
      final decoded = const PhysicalLayoutCodec().restoreYard(
        t.yard.physicalLayoutData!,
        trustedTrains: t.yard.trains,
      );
      expect(decoded.physicalLayoutData, t.yard.physicalLayoutData);
    }
  });

  test(
    'seed controls supported long/small counts and replay is deterministic',
    () {
      final r = PhysicalAdvancedGenerationRecipe(seed: 16, stage: 3);
      final a = verified(r), b = verified(r);
      final other = verified(
        PhysicalAdvancedGenerationRecipe(seed: 31, stage: 3),
      );
      expect(a.configuration.initialCargoIds, hasLength(19));
      expect(other.configuration.initialCargoIds, hasLength(15));
      expect(a.configuration.id, b.configuration.id);
      expect(
        a.configuration.initialTransfer.yard.physicalLayoutData,
        b.configuration.initialTransfer.yard.physicalLayoutData,
      );
      expect(a.physicalCertificate!.toJson(), b.physicalCertificate!.toJson());
      expect(
        a.physicalCertificate!.verify(
          physicalEndlessProofState(other.configuration),
        ),
        isFalse,
      );
      // Odd seed prefers a rotated whole blue tower; a failed rotated proof may
      // select the explicitly versioned unrotated fallback instead.
      final g =
          other.configuration.initialTransfer.yard.physicalIndex!.geometry;
      final tower = g.placements.values.where(
        (p) =>
            p.cargoId.value.endsWith('/blue') ||
            p.cargoId.value.contains('/blue-cover-'),
      );
      final axes = tower.map((p) => p.footprint.longAxis.x == 0).toSet();
      expect(axes, hasLength(1));
      expect(axes.single, other.configuration.id.value.endsWith('/0'));
    },
  );

  test(
    'manual balance and direct area route remain real generated obligations',
    () {
      final w = verified(
        PhysicalAdvancedGenerationRecipe(
          seed: 17,
          stage: 3,
          manualBalance: true,
          holding: false,
        ),
      );
      final c = w.configuration;
      final ship = c.initialTransfer.fleet.activeShips.singleWhere(
        (s) => s.balance != null,
      );
      expect(ship.balance!.configuration.manualPlacement, isTrue);
      expect(
        c.consequence!.transferPoints.single.policy,
        AreaTransferPolicy.direct,
      );
      expect(w.physicalCertificate!.costs['transformationRights'], 3);
    },
  );

  test('mechanic families keep only their explicitly selected policies', () {
    for (final family in PhysicalAdvancedGenerationFamily.values) {
      final recipe = PhysicalAdvancedGenerationRecipe(
        seed: 18,
        stage: 1,
        family: family,
      );
      final w = verified(recipe);
      final c = w.configuration;
      expect(c.consequence != null, recipe.areas);
      expect(c.transformation != null, recipe.transformations);
      expect(c.futureMove != null, recipe.combined);
      expect(c.linkedCargo != null, recipe.combined);
      expect(c.initialTransfer.hasCargoBalance, recipe.combined);
      expect(
        c.initialTransfer.yard.physicalIndex!.geometry.hasMystery,
        recipe.mysteryCargo,
      );
    }
    expect(
      () => PhysicalAdvancedGenerationRecipe(seed: -1, stage: 0),
      throwsArgumentError,
    );
    expect(
      () => PhysicalAdvancedGenerationRecipe(seed: 17, stage: 4),
      throwsArgumentError,
    );
    expect(
      () => PhysicalAdvancedGenerationRecipe(
        seed: 17,
        stage: 0,
        family: PhysicalAdvancedGenerationFamily.areasOnly,
        manualBalance: true,
      ),
      throwsArgumentError,
    );
    expect(
      () => PhysicalAdvancedGenerationRecipe(
        seed: 17,
        stage: 0,
        family: PhysicalAdvancedGenerationFamily.transformationOnly,
        bidirectional: true,
      ),
      throwsArgumentError,
    );
  });

  test(
    'finite generated identity does not alter the existing rolling preset',
    () {
      final before = PhysicalAllMechanicsDevelopment.endless(
        liveRenewal: true,
        earlyRenewal: true,
        mysteryCargo: true,
        rollingRenewal: true,
      );
      final w = verified(PhysicalAdvancedGenerationRecipe(seed: 17, stage: 2));
      final after = PhysicalAllMechanicsDevelopment.endless(
        liveRenewal: true,
        earlyRenewal: true,
        mysteryCargo: true,
        rollingRenewal: true,
      );
      expect(before.id, after.id);
      expect(before.endless!.provider.id, after.endless!.provider.id);
      expect(
        before.initialTransfer.yard.physicalLayoutData,
        after.initialTransfer.yard.physicalLayoutData,
      );
      expect(after.initialCargoIds, hasLength(8));
      expect(w.configuration.id, isNot(after.id));
    },
  );
}
