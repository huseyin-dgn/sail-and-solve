import 'package:game_core/game_core.dart';

import 'arena_layout.dart';

enum ArenaExample { simple, medium, hard }

final class DenseArenaLevel {
  const DenseArenaLevel(
    this.example,
    this.configuration,
    this.layout,
    this.walkthrough,
  );
  final ArenaExample example;
  final GameConfiguration configuration;
  final ArenaLayout layout;

  /// Authored successful command order, not a solver or suggested in-game hint.
  final List<(EntityId, EntityId)> walkthrough;
}

abstract final class DenseArenaExamples {
  static EntityId id(String value) => EntityId(value);
  static EntityId cargoId(ArenaExample example, int wagon, int item) =>
      id('dense-${example.name}-$wagon-$item');
  static DenseArenaLevel build(ArenaExample example, {int? moveLimit}) {
    final count = switch (example) {
      ArenaExample.simple => 2,
      ArenaExample.medium => 4,
      ArenaExample.hard => 6,
    };
    // Distinct portrait layouts; cargo IDs and authored dependency graphs
    // remain unchanged. Direct blockers have actual visual intersections.
    final size = switch (example) {
      ArenaExample.simple => GridSize(width: 370, height: 460),
      ArenaExample.medium => GridSize(width: 395, height: 490),
      ArenaExample.hard => GridSize(width: 360, height: 615),
    };
    final small = CargoSize(id: id('small'), capacityUnits: 1, weight: 1);
    final large = CargoSize(id: id('large'), capacityUnits: 2, weight: 3);
    const colors = ['red', 'blue', 'gold', 'red', 'blue', 'gold'];
    const units = [1, 2, 1, 2, 1, 2];
    final placements = <ArenaPlacement>[];
    final wagons = <Wagon>[];
    final patterns = switch (example) {
      ArenaExample.simple => const [
        [
          (94, 372, 91, 80, 0),
          (91, 273, 68, 131, 1),
          (50, 254, 73, 96, 1),
          (232, 284, 131, 79, 0),
          (196, 327, 73, 96, 1),
          (180, 230, 68, 131, 1),
        ],
        [
          (10, 150, 91, 80, 0),
          (17, 40, 68, 131, 1),
          (57, 10, 73, 96, 1),
          (177, 79, 131, 79, 0),
          (180, 22, 73, 96, 1),
          (184, 99, 68, 131, 1),
        ],
      ],
      ArenaExample.medium => const [
        [
          (43, 316, 62, 82, 1),
          (41, 278, 112, 67, 0),
          (86, 224, 62, 82, 1),
          (116, 274, 58, 112, 1),
          (112, 367, 62, 82, 1),
          (26, 409, 112, 67, 0),
        ],
        [
          (174, 395, 62, 82, 1),
          (196, 325, 58, 112, 1),
          (224, 404, 78, 68, 0),
          (242, 311, 58, 112, 1),
          (275, 331, 78, 68, 0),
          (257, 276, 112, 67, 0),
        ],
        [
          (120, 8, 78, 68, 0),
          (86, 56, 112, 67, 0),
          (74, 6, 62, 82, 1),
          (45, 105, 112, 67, 0),
          (6, 113, 62, 82, 1),
          (24, 154, 112, 67, 0),
        ],
        [
          (261, 127, 78, 68, 0),
          (233, 164, 58, 112, 1),
          (274, 167, 78, 68, 0),
          (198, 176, 58, 112, 1),
          (158, 191, 62, 82, 1),
          (158, 124, 58, 112, 1),
        ],
      ],
      ArenaExample.hard => const [
        [
          (161, 10, 59, 78, 1),
          (145, 57, 55, 106, 1),
          (84, 64, 74, 65, 0),
          (93, 117, 106, 64, 0),
          (59, 71, 59, 78, 1),
          (56, 100, 55, 106, 1),
        ],
        [
          (17, 307, 74, 65, 0),
          (61, 298, 106, 64, 0),
          (36, 255, 59, 78, 1),
          (111, 214, 55, 106, 1),
          (64, 219, 74, 65, 0),
          (8, 206, 106, 64, 0),
        ],
        [
          (267, 491, 59, 78, 1),
          (220, 456, 106, 64, 0),
          (200, 497, 74, 65, 0),
          (152, 438, 106, 64, 0),
          (159, 484, 59, 78, 1),
          (186, 537, 106, 64, 0),
        ],
        [
          (93, 364, 74, 65, 0),
          (96, 401, 55, 106, 1),
          (49, 408, 59, 78, 1),
          (26, 478, 106, 64, 0),
          (6, 428, 59, 78, 1),
          (15, 372, 55, 106, 1),
        ],
        [
          (166, 188, 59, 78, 1),
          (186, 209, 106, 64, 0),
          (218, 159, 74, 65, 0),
          (264, 174, 55, 106, 1),
          (275, 130, 59, 78, 1),
          (200, 120, 106, 64, 0),
        ],
        [
          (168, 278, 59, 78, 1),
          (210, 281, 106, 64, 0),
          (218, 311, 59, 78, 1),
          (278, 314, 55, 106, 1),
          (238, 360, 74, 65, 0),
          (168, 374, 106, 64, 0),
        ],
      ],
    };
    for (var w = 0; w < count; w++) {
      List<int> blockers(int i) => switch (example) {
        ArenaExample.simple => switch (i) {
          1 => [0],
          4 => [3],
          2 => [1],
          5 => [4],
          _ => [],
        },
        ArenaExample.medium => switch (i) {
          1 => [0, 3],
          4 => [3],
          2 => [1],
          5 => [4],
          _ => [],
        },
        ArenaExample.hard => switch (i) {
          1 => [0, 3],
          4 => [3],
          2 => [1, 4],
          5 => [2, 4],
          _ => [],
        },
      };
      final access = <WagonCargoAccess>[];
      for (var i = 0; i < 6; i++) {
        final hard = example == ArenaExample.hard;
        final layer = hard
            ? switch (i) {
                0 || 3 => 4,
                1 || 4 => 3,
                2 => 2,
                _ => 1,
              }
            : (i == 0 || i == 3)
            ? (example == ArenaExample.simple ? 2 : 3)
            : (i == 1 || i == 4)
            ? (example == ArenaExample.simple ? 1 : 2)
            : (example == ArenaExample.simple ? 0 : 1);
        final (x, y, projectedWidth, projectedHeight, axis) = patterns[w][i];
        final rotation = axis == 1
            ? CargoRotation.degrees90
            : CargoRotation.degrees0;
        final visualHeight = 10 + i % 3 * 3;
        final width = axis == 1
            ? projectedHeight - visualHeight
            : projectedWidth;
        final depth = axis == 1
            ? projectedWidth
            : projectedHeight - visualHeight;
        final anchor = GridPosition(column: x, row: y + layer * 6);
        final cargo = cargoId(example, w, i);
        placements.add(
          ArenaPlacement(
            cargoId: cargo,
            anchor: anchor,
            layer: layer,
            footprint: GridSize(width: width, height: depth),
            visualHeight: 10 + i % 3 * 3,
            rotation: rotation,
            drawOrder: layer * 100000 + anchor.row * 100 + anchor.column,
          ),
        );
        access.add(
          WagonCargoAccess(
            cargoId: cargo,
            position: anchor,
            layer: layer,
            blockedBy: blockers(i).map((b) => cargoId(example, w, b)),
          ),
        );
      }
      wagons.add(
        Wagon(
          id: id('source-$w'),
          gridSize: size,
          access: access,
          cargo: [
            for (var i = 0; i < 6; i++)
              CargoContainer(
                id: cargoId(example, w, i),
                sourceWagonId: id('source-$w'),
                size: units[i] == 1 ? small : large,
                properties: CargoProperties(colorId: id(colors[i])),
              ),
          ],
        ),
      );
    }
    Ship ship(String name, String color) => Ship(
      id: id(name),
      capacity: ShipCapacity(totalUnits: 6, targetUnits: 6, maxWeight: 8),
      acceptanceConditionIds: [id('accept-$color')],
    );
    final configuration = GameConfiguration(
      id: id('dense-${example.name}'),
      arenaProfile: ArenaProfile(
        size: size,
        layerLimit: 5,
        difficultyKey: example.name,
        narrow: example == ArenaExample.hard,
        allowFullyCoveredCargo: true,
      ),
      mode: GameMode.journey,
      moveLimit: moveLimit ?? count * 6 + 12,
      undoLimit: 3,
      groups: (_) => CargoGroupStatus.independent,
      matchingCatalog: MatchingCatalog(
        colorIds: ['red', 'blue', 'gold'].map(id),
        sizeIds: [small.id, large.id],
        conditions: [
          for (final color in ['red', 'blue', 'gold'])
            MatchCondition(
              id: id('accept-$color'),
              expression: ColorMatch(id(color)),
            ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [Train.initial(id: id('arena-train'), wagons: wagons)],
        ),
        fleet: ShipFleet(
          loadingPoints: [
            LoadingPoint(id: id('dock-a'), ship: ship('red-a', 'red')),
            LoadingPoint(id: id('dock-b'), ship: ship('red-b', 'red')),
            LoadingPoint(id: id('dock-c'), ship: ship('blue-a', 'blue')),
          ],
          queue: ShipQueue(
            ships: [
              ship('gold-a', 'gold'),
              if (count >= 4) ...[
                ship('blue-b', 'blue'),
                ship('gold-b', 'gold'),
              ],
              if (count >= 6) ...[
                ship('red-c', 'red'),
                ship('blue-c', 'blue'),
                ship('gold-c', 'gold'),
              ],
            ],
          ),
        ),
        storage: TemporaryStorage(id: id('arena-storage'), capacity: 5),
        remainingRetrievals: 2,
      ),
    );
    final walkthrough = <(EntityId, EntityId)>[
      for (var wave = 0; wave < count ~/ 2; wave++)
        for (var color = 0; color < 3; color++)
          for (var w = wave * 2; w < wave * 2 + 2; w++)
            for (final i in [color, color + 3])
              (
                cargoId(example, w, i),
                id('${colors[color]}-${String.fromCharCode(97 + wave)}'),
              ),
    ];
    return DenseArenaLevel(
      example,
      configuration,
      ArenaLayout(
        size: size,
        placements: placements,
        configuration: configuration,
      ),
      List.unmodifiable(walkthrough),
    );
  }
}
