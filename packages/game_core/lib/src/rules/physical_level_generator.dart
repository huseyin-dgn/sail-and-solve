import 'dart:math' as math;

import '../entities/arena_profile.dart';
import '../entities/cargo_container.dart';
import '../entities/cargo_transfer_state.dart';
import '../entities/entity_id.dart';
import '../entities/grid.dart';
import '../entities/matching_rules.dart';
import '../entities/physical_access.dart';
import '../entities/physical_arena.dart';
import '../entities/physical_layout_codec.dart';
import '../entities/ship.dart';
import '../entities/ship_fleet.dart';
import '../entities/temporary_storage.dart';
import '../entities/train.dart';
import '../entities/train_yard.dart';
import '../modes/game_mode.dart';
import 'cargo_transfers.dart';
import 'game_engine.dart';
import 'game_queries.dart';

part 'physical_endless_generator.dart';

/// Integer-lattice dimensions. Multiples of five permit exact 3-4-5 diagonal
/// rotations without changing physical area, capacity or weight.
final class PhysicalGenerationShape {
  PhysicalGenerationShape({
    required this.size,
    required this.length,
    required this.width,
  }) {
    if ([length, width].any((v) => v < 5 || v > 1000 || v % 5 != 0) ||
        size.capacityUnits > 1000000 ||
        size.weight > 1000000 ||
        size.weight % 1 != 0 ||
        size.id.value.length > PhysicalLayoutCodec.maximumStringLength) {
      throw ArgumentError('Physical generation shape outside lattice budget');
    }
  }
  final CargoSize size;
  final int length, width;
  int get area => length * width;
}

/// Opt-in ordinary Journey generation. Not a migration of generator v1.
/// The bounded recipe is intended for offline content creation, not UI builds.
final class PhysicalGenerationRecipe {
  PhysicalGenerationRecipe({
    required this.seed,
    required this.cargoCount,
    required this.profile,
    required Iterable<PhysicalGenerationShape> shapes,
    this.maxLayers = 3,
    this.colorCount = 3,
    this.wagonCount = 1,
    this.activeWagonLimit,
    this.maximumGap = 2,
    this.minimumGroundFillPercent = 0,
    this.maxAttempts = 4,
    this.storageCapacity = 2,
    this.retrievals = 1,
    this.moveLimit,
    SolverBudget? solverBudget,
  }) : shapes = List.unmodifiable(shapes.take(65)),
       solverBudget =
           solverBudget ??
           SolverBudget(
             strategy: SolverStrategy.greedy,
             maxVisited: 10000,
             maxExpanded: 2000,
             maxDepth: cargoCount * 4 + 10,
             maxBytes: 64 * 1024 * 1024,
           ) {
    if (seed < 0 ||
        seed > 2147483646 ||
        cargoCount < 1 ||
        cargoCount > PhysicalArenaGeometry.maximumPlacements ||
        maxLayers < 1 ||
        maxLayers > profile.layerLimit ||
        profile.layerLimit > PhysicalLayoutCodec.maximumLayers ||
        profile.size.width > PhysicalLayoutCodec.maximumDimension ||
        profile.size.height > PhysicalLayoutCodec.maximumDimension ||
        profile.usableRegions.length > PhysicalLayoutCodec.maximumRegions ||
        profile.difficultyKey.length >
            PhysicalLayoutCodec.maximumStringLength ||
        colorCount < 1 ||
        colorCount > 3 ||
        colorCount > cargoCount ||
        wagonCount < 1 ||
        wagonCount > cargoCount ||
        (activeWagonLimit != null &&
            (activeWagonLimit! < 1 || activeWagonLimit! > wagonCount)) ||
        maximumGap < 0 ||
        maximumGap > 100 ||
        minimumGroundFillPercent < 0 ||
        minimumGroundFillPercent > 100 ||
        maxAttempts < 1 ||
        maxAttempts > 32 ||
        storageCapacity < 1 ||
        storageCapacity > 1000000 ||
        retrievals < 0 ||
        retrievals > 1000000 ||
        (moveLimit != null && moveLimit! <= 0) ||
        this.shapes.isEmpty ||
        this.shapes.length > 64 ||
        this.shapes.map((s) => s.size.id).toSet().length !=
            this.shapes.length) {
      throw ArgumentError('Invalid physical generation recipe');
    }
    final first = this.shapes.first;
    if (this.shapes.any(
      (s) =>
          s.area * first.size.capacityUnits !=
          first.area * s.size.capacityUnits,
    )) {
      throw ArgumentError(
        'All shapes must use the same area per capacity unit',
      );
    }
  }
  final int seed,
      cargoCount,
      maxLayers,
      colorCount,
      wagonCount,
      maximumGap,
      minimumGroundFillPercent,
      maxAttempts,
      storageCapacity,
      retrievals;
  final int? moveLimit;
  final int? activeWagonLimit;
  final ArenaProfile profile;
  final List<PhysicalGenerationShape> shapes;
  final SolverBudget solverBudget;
}

final class PhysicalGeneratedLevel {
  const PhysicalGeneratedLevel._(
    this.configuration,
    this.certificate,
    this.seed,
    this.attempt,
    this.groundArea,
    this.maximumLayer,
  );
  static const generatorVersion = 1;
  final GameConfiguration configuration;
  final SolutionCertificate certificate;
  final int seed, attempt, groundArea, maximumLayer;
  TrainYard get yard => configuration.initialTransfer.yard;
  double get groundFillRatio =>
      groundArea / yard.physicalIndex!.geometry.profile.usableArea;
  GameState startedState() => _start(configuration, seed);
}

final class PhysicalGenerationResult {
  const PhysicalGenerationResult(
    this.status, {
    this.level,
    this.attempts = 0,
    this.detail,
    this.solverStatus,
  });
  final GenerationStatus status;
  final PhysicalGeneratedLevel? level;
  final int attempts;
  final String? detail;
  final SolverStatus? solverStatus;
}

/// Deterministic shelf packing, layered supported rectangles and real-engine
/// certification. Reciprocal side relations are not traversed as a DAG.
final class PhysicalLevelGenerator {
  const PhysicalLevelGenerator();

  PhysicalGenerationResult generate(PhysicalGenerationRecipe recipe) {
    SolverStatus? lastSolver;
    var exhausted = false;
    String? detail;
    for (var attempt = 0; attempt < recipe.maxAttempts; attempt++) {
      try {
        final (configuration, area, layer) = _candidate(recipe, attempt);
        final started = _start(configuration, recipe.seed);
        if (started.status != GameSessionStatus.active) {
          detail = 'Physical candidate not active at startup';
          continue;
        }
        final solved = const PuzzleSolver().solve(
          started,
          budget: recipe.solverBudget,
          levelVersion: 1,
        );
        lastSolver = solved.status;
        if (solved.status == SolverStatus.budgetExhausted) exhausted = true;
        final proof = solved.certificate;
        if (solved.status != SolverStatus.solved ||
            proof == null ||
            !proof.verify(started)) {
          detail =
              'Physical candidate has no verified solution: ${solved.status.name}';
          continue;
        }
        return PhysicalGenerationResult(
          GenerationStatus.verified,
          level: PhysicalGeneratedLevel._(
            configuration,
            proof,
            recipe.seed,
            attempt,
            area,
            layer,
          ),
          attempts: attempt + 1,
          solverStatus: solved.status,
        );
      } on ArgumentError catch (e) {
        detail = e.message.toString();
      }
    }
    return PhysicalGenerationResult(
      exhausted ? GenerationStatus.budgetExhausted : GenerationStatus.rejected,
      attempts: recipe.maxAttempts,
      detail: detail,
      solverStatus: lastSolver,
    );
  }

  /// Rebuild only the selected deterministic candidate and replay its proof.
  /// No trust in serialized difficulty, placements or a claimed solved flag.
  PhysicalGeneratedLevel materialize(
    PhysicalGenerationRecipe recipe,
    int attempt,
    SolutionCertificate certificate,
  ) {
    if (attempt < 0 ||
        attempt >= recipe.maxAttempts ||
        certificate.levelVersion != 1) {
      throw ArgumentError('Invalid physical candidate version or attempt');
    }
    final (configuration, area, layer) = _candidate(recipe, attempt);
    final started = _start(configuration, recipe.seed);
    if (started.status != GameSessionStatus.active ||
        !certificate.verify(started)) {
      throw ArgumentError('Physical candidate proof mismatch');
    }
    return PhysicalGeneratedLevel._(
      configuration,
      certificate,
      recipe.seed,
      attempt,
      area,
      layer,
    );
  }
}

GameState _start(GameConfiguration configuration, int seed) {
  final ready = GameState.initial(
    configuration: configuration,
    sessionId: EntityId('physical-generated-$seed'),
  );
  return const GameEngine()
      .execute(ready, StartGame(sessionId: ready.sessionId))
      .state;
}

// Park-Miller arithmetic stays within JS's exact integer range. Do not rely
// on the platform Random implementation for long-lived content identity.
final class _Seed {
  _Seed(int seed, int attempt)
    : value = (seed + attempt * 104729) % 2147483646 + 1;
  int value;
  int next(int bound) {
    value = (value * 48271) % 2147483647;
    return value % bound;
  }
}

/// Four exact orientations: 0, 90, +53.13 and -53.13 degrees.
/// The diagonal angle is a generator implementation choice, not player input.
(PhysicalPoint, PhysicalPoint) _axes(PhysicalGenerationShape s, int angle) =>
    switch (angle) {
      0 => (PhysicalPoint(s.length, 0), PhysicalPoint(0, s.width)),
      1 => (PhysicalPoint(0, s.length), PhysicalPoint(-s.width, 0)),
      2 => (
        PhysicalPoint(s.length ~/ 5 * 3, s.length ~/ 5 * 4),
        PhysicalPoint(-s.width ~/ 5 * 4, s.width ~/ 5 * 3),
      ),
      _ => (
        PhysicalPoint(s.length ~/ 5 * 3, -s.length ~/ 5 * 4),
        PhysicalPoint(s.width ~/ 5 * 4, s.width ~/ 5 * 3),
      ),
    };

final class _Shelf {
  _Shelf(this.region) : x = region.column, y = region.row;
  final ArenaRegion region;
  int x, y, rowHeight = 0;

  PhysicalPoint? place(PhysicalPoint a, PhysicalPoint b, int gap) {
    final xs = [0, a.x, b.x, a.x + b.x], ys = [0, a.y, b.y, a.y + b.y];
    final left = xs.reduce(math.min), top = ys.reduce(math.min);
    final w = xs.reduce(math.max) - left, h = ys.reduce(math.max) - top;
    var px = x, py = y, height = rowHeight;
    if (px + w > region.column + region.width) {
      px = region.column;
      py += height + gap;
      height = 0;
    }
    if (px + w > region.column + region.width ||
        py + h > region.row + region.length)
      return null;
    x = px + w + gap;
    y = py;
    rowHeight = math.max(height, h);
    return PhysicalPoint(px - left, py - top);
  }
}

(GameConfiguration, int, int) _candidate(
  PhysicalGenerationRecipe r,
  int attempt, {
  String? endlessNamespace,
  bool endlessSafePacking = false,
}) {
  final rng = _Seed(r.seed, attempt);
  final prefix = endlessNamespace ?? 'physical-v1/${r.seed}/$attempt/';
  EntityId id(String name) => EntityId('$prefix$name');
  EntityId ruleId(EntityId color) => endlessNamespace == null
      ? id('rule-${color.value}')
      : EntityId('physical-endless-v1/rule-${color.value}');
  final palette = [
    'red',
    'blue',
    'gold',
  ].take(r.colorCount).map(EntityId.new).toList();
  final shelves = r.profile.usableRegions.map(_Shelf.new).toList();
  final placements = <PhysicalCargoPlacement>[];
  final cargo = <CargoContainer>[];
  final wagonIds = List.generate(r.wagonCount, (i) => id('wagon-$i'));
  final shapeOffset = rng.next(r.shapes.length), angleOffset = rng.next(4);
  var stack = 0, ground = 0, maximumLayer = 0;
  while (cargo.length < r.cargoCount) {
    PhysicalGenerationShape? base;
    PhysicalPoint? origin;
    var angle = 0;
    final gap = endlessSafePacking ? 20 : rng.next(r.maximumGap + 1);
    // Try each shape/orientation once per shelf; only successful placements
    // mutate shelf cursors. Never loop over unbounded coordinates.
    for (final shelf in shelves) {
      for (var s = 0; s < r.shapes.length && origin == null; s++) {
        final shape = r.shapes[(shapeOffset + stack + s) % r.shapes.length];
        for (var a = 0; a < 4; a++) {
          final rotation = endlessSafePacking
              ? 0
              : (angleOffset + stack + a) % 4;
          final (u, v) = _axes(shape, rotation);
          final point = shelf.place(u, v, gap);
          if (point != null) {
            origin = point;
            base = shape;
            angle = rotation;
            break;
          }
        }
      }
      if (origin != null) break;
    }
    if (origin == null || base == null)
      throw ArgumentError('Physical arena full');
    ground += base.area;
    // Reserve at least one base for each still-unassigned sequential wagon.
    final remainingWagons = r.activeWagonLimit == null
        ? 0
        : math.max(0, r.wagonCount - stack - 1);
    final available = math.min(
      r.maxLayers,
      r.cargoCount - cargo.length - remainingWagons,
    );
    final height = stack == 0 || endlessSafePacking
        ? available
        : 1 + rng.next(available);
    PhysicalGenerationShape shape = base;
    for (var layer = 0; layer < height; layer++) {
      if (layer > 0) {
        final lower = shape;
        final fits = r.shapes
            .where((s) => s.length <= lower.length && s.width <= lower.width)
            .toList();
        shape = fits[rng.next(fits.length)];
      }
      final index = cargo.length;
      final cargoId = id('cargo-$index');
      final (u, v) = _axes(shape, angle);
      placements.add(
        PhysicalCargoPlacement(
          cargoId: cargoId,
          layer: layer,
          footprint: PhysicalFootprint(
            origin: origin,
            longAxis: u,
            sideAxis: v,
          ),
        ),
      );
      // Every declared color appears at least once; later colors are seeded.
      final color =
          palette[index < palette.length ? index : rng.next(palette.length)];
      cargo.add(
        CargoContainer(
          id: cargoId,
          size: shape.size,
          properties: CargoProperties(colorId: color),
          sourceWagonId:
              wagonIds[(r.activeWagonLimit == null ? index : stack) %
                  wagonIds.length],
        ),
      );
      maximumLayer = math.max(maximumLayer, layer);
    }
    stack++;
  }
  if (ground * 100 < r.profile.usableArea * r.minimumGroundFillPercent) {
    throw ArgumentError('Physical ground density target unmet');
  }
  final geometry = PhysicalArenaGeometry(
    profile: r.profile,
    placements: placements,
  );
  final yard = TrainYard(
    physicalIndex: PhysicalObstructionIndex(geometry),
    trains: [
      Train.initial(
        id: id('train'),
        flowPolicy: r.activeWagonLimit == null
            ? const WagonFlowPolicy.allAtStart()
            : WagonFlowPolicy.sequential(activeWagonLimit: r.activeWagonLimit!),
        wagons: [
          for (final wagonId in wagonIds)
            Wagon(
              id: wagonId,
              cargo: cargo.where((c) => c.sourceWagonId == wagonId),
              access: [
                for (final c in cargo.where((c) => c.sourceWagonId == wagonId))
                  WagonCargoAccess(
                    cargoId: c.id,
                    layer: geometry.placements[c.id]!.layer,
                  ),
              ],
            ),
        ],
      ),
    ],
  );
  // Fixed matching obligations guarantee no target-capacity ambiguity. Puzzle
  // difficulty here comes from physical access, not a FIFO or economy policy.
  final ships = [
    for (final color in palette)
      Ship(
        id: id('ship-${color.value}'),
        capacity: ShipCapacity(
          totalUnits: cargo
              .where((c) => c.properties.colorId == color)
              .fold<int>(0, (n, c) => n + c.capacityUnits),
          maxWeight: cargo
              .where((c) => c.properties.colorId == color)
              .fold<num>(0, (n, c) => n + c.weight),
        ),
        acceptanceConditionIds: [ruleId(color)],
      ),
  ];
  return (
    GameConfiguration(
      id: id('level'),
      mode: GameMode.journey,
      arenaProfile: r.profile,
      initialTransfer: CargoTransferState(
        yard: yard,
        fleet: ShipFleet(
          loadingPoints: [
            for (var i = 0; i < 3; i++)
              LoadingPoint(
                id: id('dock-$i'),
                ship: i < ships.length ? ships[i] : null,
              ),
          ],
        ),
        storage: TemporaryStorage(
          id: id('storage'),
          capacity: r.storageCapacity,
        ),
        remainingRetrievals: r.retrievals,
      ),
      matchingCatalog: MatchingCatalog(
        colorIds: palette,
        sizeIds: r.shapes.map((s) => s.size.id),
        conditions: [
          for (final color in palette)
            MatchCondition(id: ruleId(color), expression: ColorMatch(color)),
        ],
      ),
      groups: (_) => CargoGroupStatus.independent,
      moveLimit: r.moveLimit,
    ),
    ground,
    maximumLayer,
  );
}
