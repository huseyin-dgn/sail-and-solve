import '../../game_core.dart';

/// Explicit development template sequence; no production balancing or solver.
final class DevelopmentEndlessProvider
    implements EndlessArchiveCompatibleProvider {
  const DevelopmentEndlessProvider();
  @override
  String get id => 'development-authored-waves';
  @override
  int get version => 1;
  @override
  EndlessWave provide(EndlessRequest request) {
    final wave = batch(
      namespace: request.namespace,
      seed: request.seed + request.sequence % 3,
      stage: request.stage,
      cargoRequested: request.cargoRequested,
      shipCount: request.shipSlots < 3 ? request.shipSlots : 3,
      shipOffset:
          request.state.transfer.fleet.knownShips.length +
          request.state.runtime.archive.ships,
    );

    final areas = request.state.configuration.consequence;
    if (areas == null) return wave;
    final newTrains = wave.configuration.initialTransfer.yard.trains.map(
      (t) => t.id,
    );
    return EndlessWave(
      configuration: wave.configuration,
      placements: wave.placements,
      consequence: ConsequenceConfiguration(
        enabled: areas.enabled,
        storagePolicy: areas.storagePolicy,
        transferPoints: areas.transferPoints,
        areas: [
          for (var i = 0; i < areas.areas.length; i++)
            CargoArea(
              id: areas.areas[i].id,
              trainIds: {...areas.areas[i].trainIds, if (i == 0) ...newTrains},
              loadingPointIds: areas.areas[i].loadingPointIds,
              storageId: areas.areas[i].storageId,
              transferPointIds: areas.areas[i].transferPointIds,
            ),
        ],
      ),
    );
  }

  static EntityId eid(String s) => EntityId(s);
  static EndlessWave batch({
    required String namespace,
    required int seed,
    required int stage,
    bool cargoRequested = true,
    int shipCount = 6,
    int shipOffset = 0,
  }) {
    final depth = stage == 0 ? 3 : 6, stacks = stage == 1 ? 1 : 2;
    final profile = ArenaProfile(
      size: GridSize(width: 300, height: 260),
      layerLimit: 6,
      difficultyKey: stage == 0 ? 'normal' : 'dense',
      narrow: stage > 0,
      allowFullyCoveredCargo: true,
    );
    final small = CargoSize(
      id: eid('endless-small'),
      capacityUnits: 1,
      weight: 1,
    );
    final heavy = CargoSize(
      id: eid('endless-heavy'),
      capacityUnits: 1,
      weight: 2,
    );
    final cargo = <CargoContainer>[],
        access = <WagonCargoAccess>[],
        positions = <EndlessPlacement>[];
    final wagons = <Wagon>[], blockers = <ArenaBlocker>[];
    const colors = ['gold', 'blue', 'red'];
    if (cargoRequested) {
      for (var stack = 0; stack < stacks; stack++) {
        for (var layer = 0; layer < depth; layer++) {
          final cid = eid('${namespace}cargo-$stack-$layer');
          final wid = eid('${namespace}wagon-$stack-$layer');
          final p = EndlessPlacement(
            cargoId: cid,
            column: 20 + stack * 142 + layer % 2 * 8,
            row: 70 + layer * 12 + (seed % 3) * 4,
            layer: layer,
            width: 92,
            length: 62,
            vertical: (seed + layer).isOdd,
          );
          final item = CargoContainer(
            id: cid,
            sourceWagonId: wid,
            size: stage > 0 && layer.isOdd ? heavy : small,
            properties: CargoProperties(
              colorId: eid(colors[layer * 3 ~/ depth]),
              categoryId: eid(layer.isEven ? 'tools' : 'food'),
            ),
          );
          cargo.add(item);
          final a = WagonCargoAccess(
            cargoId: cid,
            position: GridPosition(column: p.column, row: p.row),
            layer: layer,
          );
          access.add(a);
          positions.add(p);
          wagons.add(Wagon(id: wid, cargo: [item], access: [a]));
          if (layer + 1 < depth)
            blockers.add(
              ArenaBlocker(
                cargoId: cid,
                blockerId: eid('${namespace}cargo-$stack-${layer + 1}'),
              ),
            );
          if (layer + 2 < depth)
            blockers.add(
              ArenaBlocker(
                cargoId: cid,
                blockerId: eid('${namespace}cargo-$stack-${layer + 2}'),
              ),
            );
        }
      }
    }
    const order = ['red', 'blue', 'gold'];
    final ships = [
      for (var i = 0; i < shipCount; i++)
        Ship(
          id: eid('${namespace}ship-$i'),
          capacity: ShipCapacity(totalUnits: 2, targetUnits: 2, maxWeight: 8),
          acceptanceConditionIds: [
            eid('endless-${order[(shipOffset + i) % 3]}'),
          ],
        ),
    ];
    final config = GameConfiguration(
      id: eid('${namespace}batch'),
      mode: GameMode.endless,
      arenaProfile: profile,
      groups: (_) => CargoGroupStatus.independent,
      matchingCatalog: MatchingCatalog(
        colorIds: order.map(eid),
        categoryIds: ['tools', 'food'].map(eid),
        sizeIds: [small.id, heavy.id],
        conditions: [
          for (final c in order)
            MatchCondition(
              id: eid('endless-$c'),
              expression: ColorMatch(eid(c)),
            ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [
            if (wagons.isNotEmpty)
              Train.initial(id: eid('${namespace}train'), wagons: wagons),
          ],
          blockers: blockers,
        ),
        fleet: ShipFleet(
          loadingPoints: [
            for (var i = 0; i < 3; i++)
              LoadingPoint(
                id: eid('endless-dock-$i'),
                ship: i < ships.length ? ships[i] : null,
              ),
          ],
          queue: ShipQueue(ships: ships.skip(3)),
        ),
        storage: TemporaryStorage(id: eid('endless-storage'), capacity: 2),
        remainingRetrievals: 1,
      ),
    );
    return EndlessWave(configuration: config, placements: positions);
  }
}

abstract final class EndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    AssistancePolicy? assistance,
    GameConfiguration? initial,
    List<EndlessPlacement>? placements,
    EndlessContentProvider provider = const DevelopmentEndlessProvider(),
    int journalLimit = 20000,
    int? checkpointInterval = 128,
  }) {
    final first = DevelopmentEndlessProvider.batch(
      namespace: 'endless/$seed/initial/',
      seed: seed,
      stage: 0,
    );
    final c = initial ?? first.configuration, old = c.initialTransfer;
    final raw = CargoTransferState(
      yard: old.yard,
      fleet: old.fleet,
      storage: old.storage,
      consequence: old.consequence,
      remainingRetrievals: old.remainingRetrievals,
    );
    return GameConfiguration(
      id: EntityId('development-endless'),
      mode: GameMode.endless,
      arenaProfile: c.arenaProfile,
      initialTransfer: raw,
      matchingCatalog: c.matching.catalog,
      groups: c.groups,
      futureMove: c.futureMove,
      linkedCargo: c.linkedCargo,
      transformation: c.transformation,
      departureConditions: c.departureConditions,
      undoLimit: c.undoLimit == 0 ? 3 : c.undoLimit,
      checkpointPolicy: c.checkpointPolicy,
      assistance: assistance,
      moveLimit: c.moveLimit,
      timePolicy:
          c.timePolicy ??
          GameTimePolicy(
            limitMilliseconds: null,
            animationTime: GameAnimationTime.exclude,
            backgroundTime: GameBackgroundTime.pause,
            deadlineRule: GameDeadlineRule.inclusiveCommands,
            expiryRule: GameExpiryRule.freezePendingAndLose,
            rewind: GameTimeRewind.preserveElapsed,
          ),
      endless: EndlessConfiguration(
        id: 'development-endless',
        version: 1,
        seed: seed,
        provider: provider,
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: 12,
        activeCargoLimit: 96,
        arenaCapacityUnits: 192,
        queueMinimum: 2,
        queueLimit: 6,
        historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
        maxJournalEntries: journalLimit,
        maxUndoHistory: 64,
        checkpointEvery:
            checkpointInterval != null && journalLimit > checkpointInterval
            ? checkpointInterval
            : null,
        archivePolicy: provider is EndlessArchiveCompatibleProvider
            ? EndlessArchivePolicy.settledPrefixWaves
            : EndlessArchivePolicy.retainDetails,
        initialPlacements: placements ?? first.placements,
        stages: [
          EndlessStage(id: 'first', shipped: 0),
          EndlessStage(id: 'layered', shipped: 6),
          EndlessStage(id: 'dense', shipped: 18),
        ],
      ),
    );
  }

  static AssistancePolicy assistance({int paidHintLimit = 0}) =>
      AssistancePolicy(
        paidHintLimit: paidHintLimit,
        modes: [GameMode.journey, GameMode.endless],
        rewindPolicy: AssistanceRewindPolicy.preserveSpentAndBarrierOnGrant,
        includeUndo: true,
        includeCheckpoint: true,
        grants: {
          AssistanceKind.hint: AssistanceGrant(uses: 3, amount: 0, maximum: 3),
          AssistanceKind.storageCapacity: AssistanceGrant(
            uses: 1,
            amount: 2,
            maximum: 8,
          ),
          AssistanceKind.retrieval: AssistanceGrant(
            uses: 1,
            amount: 1,
            maximum: 4,
          ),
          AssistanceKind.moves: AssistanceGrant(uses: 1, amount: 5, maximum: 5),
          AssistanceKind.time: AssistanceGrant(
            uses: 1,
            amount: 30000,
            maximum: 30000,
          ),
        },
      );
}
