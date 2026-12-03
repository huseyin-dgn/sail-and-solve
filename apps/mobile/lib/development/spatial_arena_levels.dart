import 'package:game_core/game_core.dart';

import 'arena_layout.dart';
import 'dense_arena_levels.dart';

/// Separate v1 development fixtures. Existing PRO-02/Journey rules are intact.
enum SpatialArenaExample { normal, narrow, dense }

abstract final class SpatialArenaExamples {
  static EntityId id(String s) => EntityId(s);

  /// Red A opens blue and wins; red B is legal but immediately deadlocks.
  static DenseArenaLevel tactical() {
    final size = GridSize(width: 300, height: 250);
    final profile = ArenaProfile(
      size: size,
      layerLimit: 2,
      difficultyKey: 'tactical',
      narrow: true,
    );
    final small = CargoSize(
      id: id('tactical-size'),
      capacityUnits: 1,
      weight: 1,
    );
    final gold = CargoSize(
      id: id('tactical-gold-size'),
      capacityUnits: 2,
      weight: 2,
    );
    const names = ['red-a', 'blue', 'red-b', 'gold'];
    const colors = ['red', 'blue', 'red', 'gold'];
    final placements = <ArenaPlacement>[];
    final wagons = <Wagon>[];
    for (var i = 0; i < 4; i++) {
      final layer = i.isEven ? 1 : 0;
      final anchor = GridPosition(
        column: 24 + (i ~/ 2) * 140 + (i.isOdd ? 16 : 0),
        row: 64 + (i.isOdd ? 35 : 0) + layer * 6,
      );
      placements.add(
        ArenaPlacement(
          cargoId: id('tactical-${names[i]}'),
          anchor: anchor,
          layer: layer,
          footprint: GridSize(width: 94, height: 66),
          visualHeight: 8,
          rotation: CargoRotation.degrees0,
          drawOrder: layer * 100 + i,
        ),
      );
      wagons.add(
        Wagon(
          id: id('tactical-wagon-$i'),
          cargo: [
            CargoContainer(
              id: id('tactical-${names[i]}'),
              size: i == 1 ? small : gold,
              properties: CargoProperties(colorId: id(colors[i])),
            ),
          ],
          access: [
            WagonCargoAccess(
              cargoId: id('tactical-${names[i]}'),
              layer: layer,
              position: anchor,
            ),
          ],
        ),
      );
    }
    Ship ship(String name, String color) => Ship(
      id: id(name),
      capacity: ShipCapacity(
        totalUnits: color == 'blue' ? 1 : 2,
        targetUnits: color == 'blue' ? 1 : 2,
        maxWeight: 2,
      ),
      acceptanceConditionIds: [id('tactical-$color')],
    );
    final config = GameConfiguration(
      id: id('spatial-tactical-v1'),
      mode: GameMode.journey,
      arenaProfile: profile,
      groups: (_) => CargoGroupStatus.independent,
      matchingCatalog: MatchingCatalog(
        colorIds: ['red', 'blue', 'gold'].map(id),
        sizeIds: [small.id, gold.id],
        conditions: [
          for (final c in ['red', 'blue', 'gold'])
            MatchCondition(
              id: id('tactical-$c'),
              expression: ColorMatch(id(c)),
            ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [Train.initial(id: id('tactical-train'), wagons: wagons)],
          blockers: [
            ArenaBlocker(
              cargoId: id('tactical-blue'),
              blockerId: id('tactical-red-a'),
            ),
            ArenaBlocker(
              cargoId: id('tactical-gold'),
              blockerId: id('tactical-red-b'),
            ),
          ],
        ),
        fleet: ShipFleet(
          loadingPoints: [
            LoadingPoint(
              id: id('tactical-dock-a'),
              ship: ship('tactical-red', 'red'),
            ),
            LoadingPoint(
              id: id('tactical-dock-b'),
              ship: ship('tactical-blue', 'blue'),
            ),
            LoadingPoint(
              id: id('tactical-dock-c'),
              ship: ship('tactical-blue-unused', 'blue'),
            ),
          ],
          queue: ShipQueue(
            ships: [
              ship('tactical-blue-next', 'blue'),
              ship('tactical-red-next', 'red'),
              ship('tactical-gold', 'gold'),
            ],
          ),
        ),
        storage: TemporaryStorage(id: id('tactical-storage'), capacity: 1),
        remainingRetrievals: 0,
      ),
    );
    return DenseArenaLevel(
      ArenaExample.hard,
      config,
      ArenaLayout(size: size, placements: placements, configuration: config),
      [
        (id('tactical-red-a'), id('tactical-red')),
        (id('tactical-blue'), id('tactical-blue')),
        (id('tactical-red-b'), id('tactical-red-next')),
        (id('tactical-gold'), id('tactical-gold')),
      ],
    );
  }

  static DenseArenaLevel build(SpatialArenaExample example) {
    final (stacks, depth, columns) = switch (example) {
      SpatialArenaExample.normal => (5, 6, 3),
      SpatialArenaExample.narrow => (4, 12, 2),
      SpatialArenaExample.dense => (4, 24, 2),
    };
    final size = GridSize(
      width: columns * 124 + 16,
      height: ((stacks + columns - 1) ~/ columns) * 142 + 20,
    );
    final profile = ArenaProfile(
      size: size,
      layerLimit: depth,
      allowFullyCoveredCargo: true,
      usableRegions: example == SpatialArenaExample.normal
          ? [
              ArenaRegion(column: 0, row: 0, width: size.width, length: 152),
              ArenaRegion(
                column: 0,
                row: 152,
                width: 264,
                length: size.height - 152,
              ),
            ]
          : null,
      difficultyKey: example.name,
      narrow: example != SpatialArenaExample.normal,
    );
    final placements = <ArenaPlacement>[];
    final cargo = <List<CargoContainer>>[[], [], []];
    final access = <List<WagonCargoAccess>>[[], [], []];
    final edges = <ArenaBlocker>[];
    final walkthrough = <(EntityId, EntityId)>[];
    final small = CargoSize(
      id: id('spatial-small'),
      capacityUnits: 1,
      weight: 1,
    );
    final long = CargoSize(id: id('spatial-long'), capacityUnits: 2, weight: 2);
    EntityId cid(int stack, int layer) =>
        id('spatial-${example.name}-$stack-$layer');
    for (var stack = 0; stack < stacks; stack++) {
      for (var layer = 0; layer < depth; layer++) {
        final vertical = layer.isOdd;
        final big = layer % 3 == 0;
        final x =
            16 + stack % columns * 124 + (vertical ? 26 : 0) + layer % 3 * 3;
        final y = 18 + stack ~/ columns * 142 + layer % 4 * 8;
        final anchor = GridPosition(column: x, row: y + layer * 6);
        final p = ArenaPlacement(
          cargoId: cid(stack, layer),
          anchor: anchor,
          layer: layer,
          footprint: GridSize(width: big ? 96 : 68, height: 58),
          visualHeight: 8,
          rotation: vertical ? CargoRotation.degrees90 : CargoRotation.degrees0,
          drawOrder: layer * 1000 + stack,
        );
        placements.add(p);
        final owner = layer % 3;
        cargo[owner].add(
          CargoContainer(
            id: p.cargoId,
            size: big ? long : small,
            sourceWagonId: id('spatial-wagon-$owner'),
            properties: CargoProperties(colorId: id('red')),
          ),
        );
        access[owner].add(
          WagonCargoAccess(cargoId: p.cargoId, position: anchor, layer: layer),
        );
        if (layer + 1 < depth)
          edges.add(
            ArenaBlocker(cargoId: p.cargoId, blockerId: cid(stack, layer + 1)),
          );
        if (layer + 2 < depth)
          edges.add(
            ArenaBlocker(cargoId: p.cargoId, blockerId: cid(stack, layer + 2)),
          );
      }
      for (var layer = depth - 1; layer >= 0; layer--) {
        walkthrough.add((cid(stack, layer), id('spatial-ship-0')));
      }
    }
    final total = cargo.expand((c) => c).fold(0, (n, c) => n + c.capacityUnits);
    final config = GameConfiguration(
      id: id('spatial-${example.name}-v1'),
      mode: GameMode.journey,
      arenaProfile: profile,
      groups: (_) => CargoGroupStatus.independent,
      undoLimit: 3,
      checkpointPolicy: CheckpointPolicy(
        restoreLimit: 2,
        authorize: (_, _, moves) => moves,
      ),
      matchingCatalog: MatchingCatalog(
        colorIds: [id('red')],
        sizeIds: [small.id, long.id],
        conditions: [
          MatchCondition(
            id: id('spatial-red'),
            expression: ColorMatch(id('red')),
          ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          blockers: edges,
          trains: [
            Train.initial(
              id: id('spatial-train'),
              wagons: [
                for (var w = 0; w < 3; w++)
                  Wagon(
                    id: id('spatial-wagon-$w'),
                    cargo: cargo[w],
                    access: access[w],
                  ),
              ],
            ),
          ],
        ),
        fleet: ShipFleet(
          loadingPoints: [
            for (var i = 0; i < 3; i++)
              LoadingPoint(
                id: id('spatial-dock-$i'),
                ship: Ship(
                  id: id('spatial-ship-$i'),
                  capacity: ShipCapacity(
                    totalUnits: total,
                    targetUnits: total,
                    maxWeight: total,
                  ),
                  acceptanceConditionIds: [id('spatial-red')],
                ),
              ),
          ],
          queue: ShipQueue(),
        ),
        storage: TemporaryStorage(id: id('spatial-storage'), capacity: 2),
        remainingRetrievals: 0,
      ),
    );
    return DenseArenaLevel(
      ArenaExample.hard,
      config,
      ArenaLayout(size: size, placements: placements, configuration: config),
      List.unmodifiable(walkthrough),
    );
  }
}

/// Measured inputs for future difficulty work; deliberately no scalar score.
final class ArenaDifficultyFacts {
  ArenaDifficultyFacts(DenseArenaLevel level) {
    final c = level.configuration, yard = c.initialTransfer.yard;
    final counts = <EntityId, int>{};
    int depth(EntityId id) => counts.putIfAbsent(id, () {
      final blockers = yard.blockingCargoIds(id);
      return blockers.isEmpty
          ? 0
          : 1 + blockers.map(depth).reduce((a, b) => a > b ? a : b);
    });
    final cargo = c.initialTransfer.allCargo.toList();
    cargoCount = cargo.length;
    physicalArea =
        c.arenaProfile?.usableArea ??
        level.layout.size.width * level.layout.size.height;
    footprintArea = level.layout.placements.fold(
      0.0,
      (n, p) => n + p.footprint.width * p.footprint.height,
    );
    layers = level.layout.placements.map((p) => p.layer).toSet().length;
    graphDepth = cargo.map((c) => depth(c.id)).fold(0, (a, b) => a > b ? a : b);
    maxDirectBlockers = cargo
        .map((c) => yard.blockingCargoIds(c.id).length)
        .fold(0, (a, b) => a > b ? a : b);
    initiallyAccessible = const CargoAccessibility()
        .accessibleCargo(yard)
        .length;
    colorDiversity = cargo
        .map((c) => c.properties.colorId)
        .whereType<EntityId>()
        .toSet()
        .length;
    categoryDiversity = cargo
        .map((c) => c.properties.categoryId)
        .whereType<EntityId>()
        .toSet()
        .length;
    shipQueue = List.unmodifiable(
      c.initialTransfer.fleet.queue.ships.map((s) => s.id),
    );
    queuedShips = shipQueue.length;
    allowances = Map.unmodifiable({
      'undo': c.undoLimit,
      'retrieval': c.initialTransfer.remainingRetrievals,
      'futureCancellation': c.futureMove?.cancellationLimit ?? 0,
      'checkpointRestore': c.checkpointPolicy?.restoreLimit ?? 0,
      'transformation':
          c.initialTransfer.transformation?.remainingRights.values.fold<int>(
            0,
            (a, b) => a + b,
          ) ??
          0,
    });
    storageCapacity = c.initialTransfer.storage.capacity;
    undoAllowance = c.undoLimit;
    retrievalAllowance = c.initialTransfer.remainingRetrievals;
    mechanics = Set.unmodifiable({
      if (c.futureMove?.enabled == true) 'futureMove',
      if (c.consequence?.enabled == true) 'consequence',
      if (c.linkedCargo?.enabled == true) 'linkedCargo',
      if (c.initialTransfer.hasCargoBalance) 'cargoBalance',
      if (c.transformation?.enabled == true) 'transformation',
    });
  }
  late final int cargoCount,
      physicalArea,
      layers,
      graphDepth,
      maxDirectBlockers,
      initiallyAccessible,
      colorDiversity,
      categoryDiversity,
      queuedShips,
      storageCapacity,
      undoAllowance,
      retrievalAllowance;
  late final double footprintArea;
  late final Set<String> mechanics;
  late final List<EntityId> shipQueue;
  late final Map<String, int> allowances;
  double get density => footprintArea / physicalArea;
  double get initialAccessibleRatio =>
      cargoCount == 0 ? 0 : initiallyAccessible / cargoCount;
}
