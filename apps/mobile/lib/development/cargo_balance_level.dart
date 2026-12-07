import 'package:game_core/game_core.dart';

import 'dense_arena_levels.dart';
import 'linked_cargo_level.dart';

/// Authored development policies only; no production balance defaults.
abstract final class CargoBalanceDevelopmentLevel {
  static DenseArenaLevel build({
    bool combined = false,
    bool manualPlacement = false,
    int? moveLimit,
    int undoLimit = 5,
  }) {
    final base = combined
        ? LinkedCargoDevelopmentLevel.build(consequence: true)
        : DenseArenaExamples.build(ArenaExample.medium);
    final original = base.configuration, initial = original.initialTransfer;
    final sizes = <EntityId>{};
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
                      CargoContainer(
                        id: cargo.id,
                        sourceWagonId: cargo.sourceWagonId,
                        properties: cargo.properties,
                        size: (() {
                          final weight =
                              int.parse(wagon.id.value.split('-').last).isEven
                              ? 1
                              : 3;
                          final size = CargoSize(
                            id: EntityId(
                              'balance-${cargo.capacityUnits}-$weight',
                            ),
                            capacityUnits: cargo.capacityUnits,
                            weight: weight,
                          );
                          sizes.add(size.id);
                          return size;
                        })(),
                      ),
                  ],
                ),
            ],
          ),
      ],
    );
    final catalog = original.matching.catalog;
    return DenseArenaLevel(
      base.example,
      GameConfiguration(
        arenaProfile: original.arenaProfile,
        id: EntityId(
          manualPlacement
              ? (combined
                    ? 'development-manual-balance-combined'
                    : 'development-manual-cargo-balance')
              : (combined
                    ? 'development-balance-combined'
                    : 'development-cargo-balance'),
        ),
        mode: original.mode,
        groups: original.groups,
        undoLimit: undoLimit,
        moveLimit: moveLimit ?? 100,
        cargoBalance: CargoBalanceConfiguration(
          manualPlacement: manualPlacement,
          loadingOrder: const [
            CargoRegion.frontLeft,
            CargoRegion.rearRight,
            CargoRegion.frontRight,
            CargoRegion.rearLeft,
          ],
          frontRearTolerance: 2,
          leftRightTolerance: 2,
          vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
        ),
        linkedCargo: original.linkedCargo,
        futureMove: combined
            ? FutureMoveConfiguration(
                enabled: true,
                delays: {
                  DenseArenaExamples.cargoId(ArenaExample.medium, 0, 2): 1,
                },
                maxPending: 3,
                cancellationLimit: 2,
                cancellationConsumesMove: true,
                balanceReservationOrder:
                    CargoBalanceReservationOrder.issueSequence,
              )
            : null,
        matchingCatalog: MatchingCatalog(
          colorIds: catalog.colorIds,
          categoryIds: catalog.categoryIds,
          featureIds: catalog.featureIds,
          sizeIds: sizes,
          conceptIds: catalog.conceptIds,
          relations: catalog.relations,
          conditions: catalog.conditions.values,
        ),
        initialTransfer: CargoTransferState(
          yard: yard,
          fleet: initial.fleet,
          storage: initial.storage,
          consequence: initial.consequence,
          remainingRetrievals: initial.remainingRetrievals,
        ),
      ),
      base.layout,
      base.walkthrough,
    );
  }
}
