import 'package:game_core/game_core.dart';

import 'dense_arena_levels.dart';

/// Development policies only; the three recipes are necessary to ship raw cargo.
abstract final class TransformationDevelopmentLevel {
  static EntityId id(String value) => EntityId(value);
  static EntityId cargoId(int index) =>
      DenseArenaExamples.cargoId(ArenaExample.medium, index ~/ 6, index % 6);
  static DenseArenaLevel build({bool combined = false}) {
    final base = DenseArenaExamples.build(ArenaExample.medium);
    final old = base.configuration.initialTransfer;
    final small = CargoSize(id: id('ct-small'), capacityUnits: 1, weight: 1);
    final merged = CargoSize(id: id('ct-merged'), capacityUnits: 3, weight: 3);
    final special = {
      cargoId(0): 'raw-merge',
      cargoId(3): 'raw-merge',
      cargoId(9): 'raw-split',
      cargoId(12): 'raw-convert',
    };
    final wagons = [
      for (final wagon in old.yard.trains.single.wagons)
        Wagon(
          id: wagon.id,
          gridSize: wagon.gridSize,
          access: wagon.access,
          cargo: [
            for (final c in wagon.cargo)
              CargoContainer(
                id: c.id,
                sourceWagonId: c.sourceWagonId,
                size: c.size,
                properties: CargoProperties(
                  colorId: special[c.id] == 'raw-convert'
                      ? id('purple')
                      : special[c.id] == 'raw-split'
                      ? id('blue')
                      : c.properties.colorId,
                  categoryId: id(special[c.id] ?? 'ready'),
                ),
              ),
          ],
        ),
    ];
    final recipes = [
      TransformationRecipe(
        id: id('merge'),
        version: 1,
        kind: TransformationKind.merge,
        inputConditionIds: [id('input-merge'), id('input-merge')],
        outputs: [
          TransformationOutputSpec(
            size: merged,
            properties: CargoProperties(
              colorId: id('red'),
              categoryId: id('ready'),
            ),
          ),
        ],
        rightCost: 1,
        requiredCapacity: 3,
        sources: {TransformationSource.activeWagon},
        outputPolicy: TransformationOutputPolicy.stationBay,
        outputTransport: TransformationOutputTransport.immediate,
        groupPolicy: combined
            ? TransformationGroupPolicy.completeGroupsToIndependent
            : TransformationGroupPolicy.independentOnly,
        consumeMove: true,
        advanceTurn: true,
        visibility: MatchVisibility.visible,
      ),
      TransformationRecipe(
        id: id('split'),
        version: 1,
        kind: TransformationKind.split,
        inputConditionIds: [id('input-split')],
        outputs: [
          for (var i = 0; i < 2; i++)
            TransformationOutputSpec(
              size: small,
              properties: CargoProperties(
                colorId: id('blue'),
                categoryId: id('ready'),
              ),
            ),
        ],
        rightCost: 1,
        requiredCapacity: 2,
        sources: {
          TransformationSource.activeWagon,
          TransformationSource.stationOutput,
        },
        outputPolicy: TransformationOutputPolicy.stationBay,
        outputTransport: TransformationOutputTransport.immediate,
        groupPolicy: TransformationGroupPolicy.independentOnly,
        consumeMove: true,
        advanceTurn: true,
        visibility: MatchVisibility.visible,
      ),
      TransformationRecipe(
        id: id('convert'),
        version: 1,
        kind: TransformationKind.convert,
        inputConditionIds: [id('input-convert')],
        outputs: [
          TransformationOutputSpec(
            size: small,
            properties: CargoProperties(
              colorId: id('red'),
              categoryId: id('ready'),
            ),
          ),
        ],
        rightCost: 1,
        requiredCapacity: 1,
        sources: {
          TransformationSource.activeWagon,
          TransformationSource.stationOutput,
        },
        outputPolicy: TransformationOutputPolicy.stationBay,
        outputTransport: TransformationOutputTransport.immediate,
        groupPolicy: TransformationGroupPolicy.independentOnly,
        consumeMove: true,
        advanceTurn: true,
        visibility: MatchVisibility.visible,
      ),
    ];
    final areas = !combined
        ? null
        : ConsequenceConfiguration(
            enabled: true,
            storagePolicy: ConsequenceStoragePolicy.shared,
            areas: [
              for (final name in ['a', 'b'])
                CargoArea(
                  id: id('area-$name'),
                  trainIds: [id('train-$name')],
                  loadingPointIds:
                      (name == 'a'
                              ? ['dock-a', 'dock-b']
                              : ['dock-b', 'dock-c'])
                          .map(id),
                  storageId: old.storage.id,
                  transferPointIds: [id('bridge')],
                ),
            ],
            transferPoints: [
              AreaTransferPoint(
                id: id('bridge'),
                fromAreaId: id('area-a'),
                toAreaId: id('area-b'),
                direction: AreaTransferDirection.bidirectional,
                policy: AreaTransferPolicy.unlimitedHolding,
                cost: const ConsequenceActionCost(
                  consumeMove: true,
                  advanceTurn: true,
                ),
                releaseCost: const ConsequenceActionCost(
                  consumeMove: true,
                  advanceTurn: true,
                ),
                releaseOrder: TransferReleaseOrder.any,
                releaseTargets: TransferReleaseTargets.shipOrStorage,
              ),
            ],
          );
    Ship ship(String name, String color, int units) => Ship(
      id: id(name),
      capacity: ShipCapacity(totalUnits: units, maxWeight: 20),
      acceptanceConditionIds: [id('accept-$color')],
    );
    final configuration = GameConfiguration(
      arenaProfile: base.configuration.arenaProfile,
      id: id(
        combined
            ? 'development-transformation-combined'
            : 'development-transformation',
      ),
      mode: GameMode.journey,
      moveLimit: 100,
      undoLimit: 5,
      groups: (_) => CargoGroupStatus.independent,
      cargoBalance: combined
          ? CargoBalanceConfiguration(
              loadingOrder: const [
                CargoRegion.frontLeft,
                CargoRegion.rearRight,
                CargoRegion.frontRight,
                CargoRegion.rearLeft,
              ],
              frontRearTolerance: 8,
              leftRightTolerance: 8,
              vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
            )
          : null,
      futureMove: combined
          ? FutureMoveConfiguration(
              enabled: true,
              delays: {cargoId(1): 2},
              maxPending: 3,
              cancellationLimit: 2,
              cancellationConsumesMove: true,
              balanceReservationOrder:
                  CargoBalanceReservationOrder.issueSequence,
            )
          : null,
      linkedCargo: combined
          ? LinkedCargoConfiguration(
              enabled: true,
              cost: const LinkedCargoCost(consumeMove: true, advanceTurn: true),
              groups: [
                LinkedCargoGroup(
                  id: id('raw-group'),
                  memberIds: [cargoId(0), cargoId(3)],
                  initialWagonId: id('source-0'),
                  rules: LinkedCargoRules(
                    colorId: id('red'),
                    categoryId: id('raw-merge'),
                  ),
                ),
              ],
            )
          : null,
      transformation: TransformationConfiguration(
        enabled: true,
        recipes: recipes,
        stations: [
          TransformationStation(
            id: id('station'),
            enabled: true,
            capacityUnits: 3,
            outputCapacityUnits: 6,
            rights: 3,
            recipeIds: recipes.map((r) => r.id),
            areaIds: combined ? [id('area-a'), id('area-b')] : [],
          ),
        ],
        candidateBudget: 1000,
        undoPolicy: TransformationUndoPolicy.preserveSpentRights,
      ),
      matchingCatalog: MatchingCatalog(
        colorIds: ['red', 'blue', 'gold', 'purple'].map(id),
        categoryIds: ['ready', 'raw-merge', 'raw-split', 'raw-convert'].map(id),
        sizeIds: {small.id, merged.id, ...old.allCargo.map((c) => c.size.id)},
        conditions: [
          for (final color in ['red', 'blue', 'gold'])
            MatchCondition(
              id: id('accept-$color'),
              expression: CombinedMatch(
                combination: MatchCombination.all,
                children: [ColorMatch(id(color)), CategoryMatch(id('ready'))],
              ),
            ),
          for (final name in ['merge', 'split', 'convert'])
            MatchCondition(
              id: id('input-$name'),
              expression: CategoryMatch(id('raw-$name')),
            ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: combined
              ? [
                  Train.initial(id: id('train-a'), wagons: wagons.take(2)),
                  Train.initial(id: id('train-b'), wagons: wagons.skip(2)),
                ]
              : [Train.initial(id: id('arena-train'), wagons: wagons)],
        ),
        fleet: ShipFleet(
          loadingPoints: [
            LoadingPoint(id: id('dock-a'), ship: ship('red-a', 'red', 5)),
            LoadingPoint(id: id('dock-b'), ship: ship('red-b', 'red', 5)),
            LoadingPoint(id: id('dock-c'), ship: ship('blue-a', 'blue', 7)),
          ],
          queue: ShipQueue(
            ships: [
              ship('gold-a', 'gold', 6),
              ship('blue-b', 'blue', 7),
              ship('gold-b', 'gold', 6),
            ],
          ),
        ),
        storage: old.storage,
        remainingRetrievals: old.remainingRetrievals,
        consequence: areas == null
            ? null
            : ConsequenceCargoState(configuration: areas),
      ),
    );
    // After merge, split, convert (versions 2,3,4), deterministic outputs are known.
    final walkthrough = <(EntityId, EntityId)>[
      (id('ct/2/0/0'), id('red-a')),
      (cargoId(15), id('red-a')),
      (id('ct/4/2/0'), id('red-b')),
      for (final index in [6, 18, 21]) (cargoId(index), id('red-b')),
      for (final index in [1, 4, 7, 13]) (cargoId(index), id('blue-a')),
      (id('ct/3/1/0'), id('blue-b')),
      (id('ct/3/1/1'), id('blue-b')),
      for (final index in [10, 16, 19, 22]) (cargoId(index), id('blue-b')),
      for (final index in [2, 5, 8, 11]) (cargoId(index), id('gold-a')),
      for (final index in [14, 17, 20, 23]) (cargoId(index), id('gold-b')),
    ];
    return DenseArenaLevel(
      base.example,
      configuration,
      base.layout,
      walkthrough,
    );
  }
}
