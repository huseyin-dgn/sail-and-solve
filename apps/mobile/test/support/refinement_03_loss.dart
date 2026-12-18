import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/arena_layout.dart';
import 'package:mobile/development/dense_arena_levels.dart';

/// Legal isolated no-move regression configuration. This is not Journey 2.
({DenseArenaLevel level, HarborSession session}) noLegalMovesScene() {
  EntityId id(String s) => EntityId('deadlock-proof/$s');
  final small = CargoSize(id: id('small'), capacityUnits: 1, weight: 1);
  CargoContainer cargo(String name, String color) => CargoContainer(
    id: id(name),
    size: small,
    properties: CargoProperties(colorId: id(color)),
  );
  final c = GameConfiguration(
    id: id('level'),
    mode: GameMode.journey,
    groups: (_) => CargoGroupStatus.independent,
    matchingCatalog: MatchingCatalog(
      colorIds: [id('red'), id('blue')],
      categoryIds: [id('tools')],
      sizeIds: [small.id],
      conditions: [
        MatchCondition(id: id('red-rule'), expression: ColorMatch(id('red'))),
        MatchCondition(id: id('blue-rule'), expression: ColorMatch(id('blue'))),
      ],
    ),
    initialTransfer: CargoTransferState(
      yard: TrainYard(
        trains: [
          Train.initial(
            id: id('train'),
            wagons: [
              Wagon(
                id: id('wagon'),
                gridSize: GridSize(width: 200, height: 240),
                cargo: [cargo('remaining', 'blue')],
                access: [
                  WagonCargoAccess(
                    cargoId: id('remaining'),
                    position: GridPosition(column: 60, row: 60),
                    layer: 0,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      fleet: ShipFleet(
        loadingPoints: [
          LoadingPoint(id: id('dock-empty-a')),
          LoadingPoint(id: id('dock-empty-b')),
          LoadingPoint(
            id: id('dock'),
            ship: Ship(
              id: id('ship'),
              capacity: ShipCapacity(totalUnits: 3, maxWeight: 10),
              acceptanceConditionIds: [id('red-rule')],
            ),
          ),
        ],
        queue: ShipQueue(ships: []),
      ),
      storage: TemporaryStorage(
        id: id('storage'),
        capacity: 1,
        cargo: [cargo('stored', 'blue')],
      ),
      remainingRetrievals: 0,
    ),
    transformation: TransformationConfiguration(
      enabled: true,
      candidateBudget: 20,
      undoPolicy: TransformationUndoPolicy.preserveSpentRights,
      recipes: [
        TransformationRecipe(
          id: id('convert'),
          version: 1,
          kind: TransformationKind.convert,
          inputConditionIds: [id('red-rule')],
          outputs: [
            TransformationOutputSpec(
              size: small,
              properties: CargoProperties(
                colorId: id('blue'),
                categoryId: id('tools'),
              ),
            ),
          ],
          rightCost: 1,
          requiredCapacity: 1,
          sources: {TransformationSource.activeWagon},
          outputPolicy: TransformationOutputPolicy.stationBay,
          outputTransport: TransformationOutputTransport.immediate,
          groupPolicy: TransformationGroupPolicy.independentOnly,
          consumeMove: true,
          advanceTurn: true,
          visibility: MatchVisibility.visible,
        ),
      ],
      stations: [
        TransformationStation(
          id: id('station'),
          enabled: true,
          capacityUnits: 1,
          outputCapacityUnits: 1,
          rights: 1,
          recipeIds: [id('convert')],
          areaIds: {},
        ),
      ],
    ),
  );
  final level = DenseArenaLevel(
    ArenaExample.simple,
    c,
    ArenaLayout(
      configuration: c,
      size: GridSize(width: 200, height: 240),
      placements: [
        ArenaPlacement(
          cargoId: id('remaining'),
          anchor: GridPosition(column: 60, row: 60),
          footprint: GridSize(width: 80, height: 60),
          visualHeight: 10,
          rotation: CargoRotation.degrees0,
          drawOrder: 0,
          layer: 0,
        ),
      ],
    ),
    const [],
  );
  return (
    level: level,
    session: HarborSession(configuration: c, autoTick: false),
  );
}
