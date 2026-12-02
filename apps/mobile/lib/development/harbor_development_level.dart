import 'package:game_core/game_core.dart';

/// Authored development content only, not production progression or a solver.
abstract final class HarborDevelopmentLevel {
  static const colors = ['red', 'blue', 'gold', 'teal'];
  static const cargoColors = [
    'red',
    'blue',
    'gold',
    'teal',
    'red',
    'blue',
    'gold',
    'teal',
  ];
  static const units = [1, 2, 1, 2, 2, 1, 2, 1];
  static EntityId id(String value) => EntityId(value);
  static EntityId cargoId(int wagon, int item) => id('cargo-$wagon-$item');

  static GameConfiguration configuration({int moveLimit = 36}) {
    final small = CargoSize(id: id('small'), capacityUnits: 1, weight: 1);
    final large = CargoSize(id: id('large'), capacityUnits: 2, weight: 3);
    final wagons = [
      for (var w = 0; w < 4; w++)
        Wagon(
          id: id('wagon-$w'),
          gridSize: GridSize(width: 8, height: 4),
          cargo: [
            for (var i = 0; i < 8; i++)
              CargoContainer(
                id: cargoId(w, i),
                sourceWagonId: id('wagon-$w'),
                size: units[i] == 1 ? small : large,
                properties: CargoProperties(colorId: id(cargoColors[i])),
              ),
          ],
          access: [
            for (var i = 0; i < 8; i++)
              WagonCargoAccess(
                cargoId: cargoId(w, i),
                blockedBy: i.isOdd ? [cargoId(w, i - 1)] : [],
                position: GridPosition(column: i % 4 * 2, row: i ~/ 4),
                layer: i % 3,
              ),
          ],
        ),
    ];
    Ship ship(String name, String color) => Ship(
      id: id(name),
      capacity: ShipCapacity(totalUnits: 6, targetUnits: 6, maxWeight: 8),
      acceptanceConditionIds: [id('accept-$color')],
    );
    return GameConfiguration(
      id: id('development-harbor-01'),
      mode: GameMode.journey,
      moveLimit: moveLimit,
      undoLimit: 3,
      groups: (_) => CargoGroupStatus.independent,
      matchingCatalog: MatchingCatalog(
        colorIds: colors.map(id),
        sizeIds: [small.id, large.id],
        conditions: [
          for (final color in colors)
            MatchCondition(
              id: id('accept-$color'),
              expression: ColorMatch(id(color)),
            ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [
            Train.initial(
              id: id('harbor-train'),
              wagons: wagons,
              flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 3),
            ),
          ],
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
              ship('teal-a', 'teal'),
              ship('blue-b', 'blue'),
              ship('gold-b', 'gold'),
              ship('teal-b', 'teal'),
            ],
          ),
        ),
        storage: TemporaryStorage(id: id('harbor-storage'), capacity: 5),
        remainingRetrievals: 2,
      ),
    );
  }
}
