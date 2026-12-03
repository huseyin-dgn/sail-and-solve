import 'package:game_core/game_core.dart';

import 'consequence_level.dart';
import 'dense_arena_levels.dart';

/// GC-12 fixture only; retains the existing 24 cargo IDs and authored geometry.
abstract final class LinkedCargoDevelopmentLevel {
  static DenseArenaLevel build({
    bool futureMove = true,
    bool consequence = false,
  }) {
    final base = consequence
        ? ConsequenceDevelopmentLevel.build(futureMove: false)
        : DenseArenaExamples.build(ArenaExample.medium);
    final original = base.configuration, initial = original.initialTransfer;
    final category = EntityId('linked-tools');
    final blueWagon = consequence ? 2 : 1;
    EntityId id(int wagon, int item) =>
        DenseArenaExamples.cargoId(ArenaExample.medium, wagon, item);
    final definitions = [
      LinkedCargoGroup(
        id: EntityId('linked-red'),
        memberIds: [id(0, 0), id(0, 3)],
        initialWagonId: EntityId('source-0'),
        rules: LinkedCargoRules(colorId: EntityId('red'), categoryId: category),
      ),
      LinkedCargoGroup(
        id: EntityId('linked-blue'),
        memberIds: [id(blueWagon, 1), id(blueWagon, 4)],
        initialWagonId: EntityId('source-$blueWagon'),
        rules: LinkedCargoRules(
          colorId: EntityId('blue'),
          categoryId: category,
        ),
        delayTurns: futureMove ? 2 : null,
      ),
    ];
    final members = definitions.expand((g) => g.memberIds).toSet();
    final yard = TrainYard(
      trains: [
        for (final train in initial.yard.trains)
          Train.initial(
            id: train.id,
            flowPolicy: train.flowPolicy,
            wagons: [
              for (final wagon in train.wagons)
                Wagon(
                  id: wagon.id,
                  gridSize: wagon.gridSize,
                  access: wagon.access,
                  cargo: [
                    for (final cargo in wagon.cargo)
                      if (!members.contains(cargo.id))
                        cargo
                      else
                        CargoContainer(
                          id: cargo.id,
                          size: cargo.size,
                          sourceWagonId: cargo.sourceWagonId,
                          properties: CargoProperties(
                            colorId: cargo.properties.colorId,
                            categoryId: category,
                            wordId: cargo.properties.wordId,
                            featureIds: cargo.properties.featureIds,
                          ),
                        ),
                  ],
                ),
            ],
          ),
      ],
    );
    final catalog = original.matching.catalog;
    final configuration = GameConfiguration(
      arenaProfile: base.configuration.arenaProfile,
      id: EntityId('development-linked-cargo'),
      mode: original.mode,
      initialTransfer: CargoTransferState(
        yard: yard,
        fleet: initial.fleet,
        storage: initial.storage,
        consequence: initial.consequence,
        remainingRetrievals: initial.remainingRetrievals,
      ),
      matchingCatalog: MatchingCatalog(
        colorIds: catalog.colorIds,
        categoryIds: {...catalog.categoryIds, category},
        featureIds: catalog.featureIds,
        sizeIds: catalog.sizeIds,
        conceptIds: catalog.conceptIds,
        relations: catalog.relations,
        conditions: catalog.conditions.values,
      ),
      groups: original.groups,
      undoLimit: 3,
      moveLimit: 100,
      linkedCargo: LinkedCargoConfiguration(
        enabled: true,
        groups: definitions,
        cost: const LinkedCargoCost(consumeMove: true, advanceTurn: true),
      ),
      futureMove: futureMove
          ? FutureMoveConfiguration(
              enabled: true,
              delays: {},
              maxPending: 2,
              cancellationLimit: 2,
              cancellationConsumesMove: true,
            )
          : null,
    );
    return DenseArenaLevel(
      base.example,
      configuration,
      base.layout,
      base.walkthrough,
    );
  }
}
