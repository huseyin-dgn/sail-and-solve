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
    final columns = example == ArenaExample.hard ? 3 : 2;
    final size = GridSize(
      width: columns * 245 + 60,
      height: count > columns ? 600 : 340,
    );
    final small = CargoSize(id: id('small'), capacityUnits: 1, weight: 1);
    final large = CargoSize(id: id('large'), capacityUnits: 2, weight: 3);
    const colors = ['red', 'blue', 'gold', 'red', 'blue', 'gold'];
    const units = [1, 2, 1, 2, 1, 2];
    final placements = <ArenaPlacement>[];
    final wagons = <Wagon>[];
    final origins = switch (example) {
      ArenaExample.simple => [(25, 20), (290, 42)],
      ArenaExample.medium => [(30, 24), (292, 70), (82, 315), (327, 340)],
      ArenaExample.hard => [
        (18, 20),
        (273, 52),
        (535, 12),
        (48, 310),
        (318, 330),
        (565, 302),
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
        final (x, y) = switch (i) {
          0 => (0, 25),
          3 => (95, 20),
          1 => (0, 75),
          4 => (115, 80),
          2 => hard ? (60, 125) : (5, 125),
          _ => hard ? (45, 166) : (115, 125),
        };
        final (width, depth) = switch (i) {
          0 => (80, 46),
          3 => (110, 52),
          1 => (example == ArenaExample.simple ? 86 : 110, 50),
          4 => (80, 48),
          2 => (hard ? 115 : 95, 50),
          _ => (hard ? 150 : 100, 58),
        };
        final anchor = GridPosition(
          column: origins[w].$1 + x,
          row: origins[w].$2 + y + layer * 6,
        );
        final cargo = cargoId(example, w, i);
        final rotation = hard && i == 0
            ? CargoRotation.degrees90
            : i.isOdd
            ? CargoRotation.degrees180
            : CargoRotation.degrees0;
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
