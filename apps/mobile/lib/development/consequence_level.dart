import 'package:game_core/game_core.dart';

import 'dense_arena_levels.dart';

/// GC-11 fixture, never production content. Reuses the same authored cargos,
/// irregular placements and multi-blockers; only owner connections change.
abstract final class ConsequenceDevelopmentLevel {
  static DenseArenaLevel build({
    bool sharedStorage = true,
    bool bidirectional = true,
    bool direct = false,
    bool futureMove = true,
  }) {
    final base = DenseArenaExamples.build(ArenaExample.medium);
    final original = base.configuration;
    final transfer = original.initialTransfer;
    final wagons = transfer.yard.trains.single.wagons;
    final west = EntityId('area-a'),
        east = EntityId('area-b'),
        bridge = EntityId('bridge');
    const cost = ConsequenceActionCost(consumeMove: true, advanceTurn: true);
    final areas = ConsequenceConfiguration(
      enabled: true,
      storagePolicy: sharedStorage
          ? ConsequenceStoragePolicy.shared
          : ConsequenceStoragePolicy.separate,
      areas: [
        CargoArea(
          id: west,
          trainIds: [EntityId('west-train')],
          loadingPointIds: [EntityId('dock-a'), EntityId('dock-b')],
          storageId: transfer.storage.id,
          transferPointIds: [bridge],
        ),
        CargoArea(
          id: east,
          trainIds: [EntityId('east-train')],
          loadingPointIds: [
            if (!bidirectional) EntityId('dock-a'),
            EntityId('dock-b'),
            EntityId('dock-c'),
          ],
          storageId: sharedStorage
              ? transfer.storage.id
              : EntityId('east-storage'),
          transferPointIds: [bridge],
        ),
      ],
      transferPoints: [
        AreaTransferPoint(
          id: bridge,
          fromAreaId: west,
          toAreaId: east,
          direction: bidirectional
              ? AreaTransferDirection.bidirectional
              : AreaTransferDirection.forward,
          policy: direct
              ? AreaTransferPolicy.direct
              : AreaTransferPolicy.unlimitedHolding,
          cost: cost,
          releaseCost: cost,
          releaseOrder: TransferReleaseOrder.any,
          releaseTargets: TransferReleaseTargets.shipOrStorage,
          directTarget: DirectTransferTarget.selectedShip,
        ),
      ],
    );
    final configuration = GameConfiguration(
      arenaProfile: base.configuration.arenaProfile,
      id: EntityId('development-consequence'),
      mode: original.mode,
      matchingCatalog: original.matching.catalog,
      groups: original.groups,
      moveLimit: 100,
      undoLimit: original.undoLimit,
      futureMove: futureMove
          ? FutureMoveConfiguration(
              enabled: true,
              delays: {
                DenseArenaExamples.cargoId(ArenaExample.medium, 0, 0): 2,
                DenseArenaExamples.cargoId(ArenaExample.medium, 0, 1): 1,
              },
              maxPending: 2,
              cancellationLimit: 2,
              cancellationConsumesMove: true,
            )
          : null,
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [
            Train.initial(id: EntityId('west-train'), wagons: wagons.take(2)),
            Train.initial(id: EntityId('east-train'), wagons: wagons.skip(2)),
          ],
        ),
        fleet: transfer.fleet,
        storage: transfer.storage,
        remainingRetrievals: transfer.remainingRetrievals,
        consequence: ConsequenceCargoState(
          configuration: areas,
          additionalStorages: sharedStorage
              ? const []
              : [TemporaryStorage(id: EntityId('east-storage'), capacity: 5)],
        ),
      ),
    );
    return DenseArenaLevel(
      base.example,
      configuration,
      base.layout,
      base.walkthrough,
    );
  }
}
