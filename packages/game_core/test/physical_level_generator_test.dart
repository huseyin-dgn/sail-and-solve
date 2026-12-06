import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const generator = PhysicalLevelGenerator();

List<PhysicalGenerationShape> shapes() => [
  PhysicalGenerationShape(
    size: CargoSize(id: EntityId('small'), capacityUnits: 1, weight: 2),
    length: 10,
    width: 10,
  ),
  PhysicalGenerationShape(
    size: CargoSize(id: EntityId('long'), capacityUnits: 2, weight: 3),
    length: 20,
    width: 10,
  ),
];

PhysicalGenerationRecipe recipe({
  int seed = 17,
  int cargoCount = 6,
  int layers = 3,
  int colors = 3,
  int wagons = 2,
  int width = 300,
  int length = 200,
  int fill = 0,
  int? moves,
  SolverBudget? budget,
  List<PhysicalGenerationShape>? catalog,
}) => PhysicalGenerationRecipe(
  seed: seed,
  cargoCount: cargoCount,
  profile: ArenaProfile(
    size: GridSize(width: width, height: length),
    layerLimit: 5,
    difficultyKey: 'physical-generator-test',
  ),
  shapes: catalog ?? shapes(),
  maxLayers: layers,
  colorCount: colors,
  wagonCount: wagons,
  minimumGroundFillPercent: fill,
  moveLimit: moves,
  solverBudget: budget,
);

PhysicalGeneratedLevel verified(PhysicalGenerationRecipe r) {
  final result = generator.generate(r);
  expect(result.status, GenerationStatus.verified, reason: result.detail);
  return result.level!;
}

void main() {
  test(
    'generated level uses real physical inventory and a replayable proof',
    () {
      final level = verified(recipe());
      final state = level.startedState();
      expect(level.yard.physicalIndex, isNotNull);
      expect(level.yard.activeCargoCount, 6);
      expect(level.yard.blockers, isEmpty);
      expect(level.yard.trains.single.wagons, hasLength(2));
      expect(state.transfer.fleet.loadingPoints, hasLength(3));
      expect(state.transfer.fleet.activeShips, hasLength(3));
      expect(level.certificate.verify(state), isTrue);
      expect(level.certificate.costs['transfers'], greaterThanOrEqualTo(6));
    },
  );

  test(
    'seeded generation and materialization reproduce exact state and proof',
    () {
      final r = recipe();
      final first = verified(r), second = verified(recipe());
      expect(first.attempt, second.attempt);
      expect(first.yard.physicalLayoutData, second.yard.physicalLayoutData);
      expect(first.certificate.toJson(), second.certificate.toJson());
      final rebuilt = generator.materialize(
        r,
        first.attempt,
        first.certificate,
      );
      expect(
        gameStateFingerprint(rebuilt.startedState()),
        gameStateFingerprint(first.startedState()),
      );
      expect(rebuilt.groundArea, first.groundArea);
      expect(
        () => generator.materialize(
          recipe(seed: 18),
          first.attempt,
          first.certificate,
        ),
        throwsArgumentError,
      );
      expect(
        () => generator.materialize(r, -1, first.certificate),
        throwsArgumentError,
      );
    },
  );

  test(
    'five supported layers are generated without any manual blocker edges',
    () {
      final level = verified(recipe(cargoCount: 5, layers: 5, colors: 1));
      final geometry = level.yard.physicalIndex!.geometry;
      expect(level.maximumLayer, 4);
      expect(geometry.placements.values.map((p) => p.layer).toSet(), {
        0,
        1,
        2,
        3,
        4,
      });
      for (final p in geometry.placements.values.where((p) => p.layer > 0)) {
        expect(geometry.supports[p.cargoId], hasLength(1));
      }
      expect(level.certificate.verify(level.startedState()), isTrue);
    },
  );

  test('mixed sizes and exact diagonal rotations preserve area and units', () {
    final level = verified(recipe(cargoCount: 8, layers: 1));
    final geometry = level.yard.physicalIndex!.geometry;
    final orientations = <String>{};
    final sizes = <EntityId>{};
    for (final p in geometry.placements.values) {
      final item = level.yard.sourceOf(p.cargoId)!.cargo!;
      final a = p.footprint.longAxis;
      final b = p.footprint.sideAxis;
      orientations.add(
        a.y == 0
            ? 'horizontal'
            : a.x == 0
            ? 'vertical'
            : 'diagonal',
      );
      sizes.add(item.size.id);
      expect(p.footprint.area, item.capacityUnits * 100);
      expect(a.x * b.x + a.y * b.y, 0);
    }
    expect(orientations, {'horizontal', 'vertical', 'diagonal'});
    expect(sizes, hasLength(2));
    expect(
      level.groundArea,
      geometry.placements.values.fold<int>(0, (n, p) => n + p.footprint.area),
    );
  });

  test(
    'narrow region cannot emit an overlapping or out-of-bounds candidate',
    () {
      final result = generator.generate(recipe(width: 5, length: 5));
      expect(result.status, GenerationStatus.rejected);
      expect(result.level, isNull);
      expect(result.attempts, 4);
    },
  );

  test(
    'unmet ground density rejects instead of claiming successful generation',
    () {
      final result = generator.generate(recipe(fill: 100));
      expect(result.status, GenerationStatus.rejected);
      expect(result.level, isNull);
    },
  );

  test('solver budget failure publishes no candidate', () {
    final result = generator.generate(
      recipe(budget: SolverBudget(maxDepth: 0)),
    );
    expect(result.status, GenerationStatus.budgetExhausted);
    expect(result.level, isNull);
  });

  test(
    'invalid lattice, inconsistent area mapping and invalid recipe reject',
    () {
      expect(
        () => PhysicalGenerationShape(
          size: shapes().first.size,
          length: 11,
          width: 10,
        ),
        throwsArgumentError,
      );
      expect(
        () => recipe(
          catalog: [
            shapes().first,
            PhysicalGenerationShape(
              size: CargoSize(
                id: EntityId('wrong'),
                capacityUnits: 3,
                weight: 1,
              ),
              length: 20,
              width: 10,
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(() => recipe(seed: -1), throwsArgumentError);
      expect(() => recipe(cargoCount: 513), throwsArgumentError);
    },
  );

  test(
    'physical codec restores generated geometry without changing certificate',
    () {
      final level = verified(recipe());
      final decoded = const PhysicalLayoutCodec().restoreYard(
        level.yard.physicalLayoutData,
        trustedTrains: level.yard.trains,
      );
      expect(decoded.physicalLayoutData, level.yard.physicalLayoutData);
      for (final id in decoded.physicalIndex!.geometry.placements.keys) {
        expect(decoded.blockingCargoIds(id), level.yard.blockingCargoIds(id));
      }
    },
  );
}
