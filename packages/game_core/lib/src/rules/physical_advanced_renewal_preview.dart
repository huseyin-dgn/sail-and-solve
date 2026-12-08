part of 'game_engine.dart';

/// A finite, isolated proof proposal, not an admission transaction.
/// Only the opt-in live preset may publish it after checkpoint validation.
final class PhysicalAdvancedRenewalPlan {
  const PhysicalAdvancedRenewalPlan._(
    this._source,
    this._initial,
    this.certificate,
    this.offset,
    this.arrivals,
  );
  final GameState _source, _initial;
  final SolutionCertificate certificate;
  final PhysicalPoint offset;
  final List<ShipArrival> arrivals;
  CargoTransferState get transfer => _initial.transfer;
  FutureMoveState get futureMoves => _initial.futureMoves;
  Set<EntityId> get rootIds => _initial.configuration.initialCargoIds;
  bool isCurrent(GameState state) => identical(state, _source);
  bool verify() => certificate.verify(_initial);
}

/// GP-02 advanced partial-renewal preflight: one retained wave plus one new
/// certified wave. Clone exact live state (including reservations and lineage),
/// not GameState.initial, and prove the entire merged board in finite Journey
/// mode. No provider publishing, archive, mutation, or clock/reset of rights.
final class PhysicalAdvancedRenewalPlanner {
  const PhysicalAdvancedRenewalPlanner();
  static const maximumSteps = 32;

  /// Offline/technical acceptance only, not a player hint. Certify exactly the
  /// retained board without triggering additional Endless refills. The caller
  /// must rebind/execute commands through the live engine; a refill invalidates
  /// the remaining suffix. Never consume live moves or change rights.
  (GameState, SolutionCertificate)? certifyRetained(GameState current) {
    final config = current.configuration;
    final provider = config.endless?.provider;
    final waves = current.runtime.waveRoots;
    if (provider is! PhysicalAdvancedEndlessProvider ||
        (!provider.liveRenewal && !provider.proceduralWaves) ||
        current.status != GameSessionStatus.active ||
        current.runtime.ended ||
        current.runtime.endlessIssue != null ||
        waves.isEmpty ||
        waves.length > 2)
      return null;
    final policy = config.transformation!;
    final finitePolicy = TransformationConfiguration(
      enabled: policy.enabled,
      recipes: policy.recipes,
      stations: [
        for (final station in policy.stations)
          TransformationStation(
            id: station.id,
            enabled: station.enabled,
            capacityUnits: station.capacityUnits,
            outputCapacityUnits: station.outputCapacityUnits,
            rights: station.rights * waves.length,
            recipeIds: station.recipeIds,
            areaIds: station.areaIds,
          ),
      ],
      candidateBudget: policy.candidateBudget,
      undoPolicy: policy.undoPolicy,
    );
    final finite = GameConfiguration._checkpoint(
      config,
      initialTransfer: current.transfer,
      initialCargoIds: config.initialCargoIds,
      arenaProfile: config.arenaProfile,
      matching: config.matching,
      futureMove: config.futureMove,
      linkedCargo: config.linkedCargo,
      transformation: finitePolicy,
      finiteRenewalProof: true,
    );
    final initial = _runtimeCopy(
      current,
      configuration: finite,
      transfer: current.transfer,
      runtime: current.runtime.copy(hint: null),
      barrier: true,
    );
    final proof = _advancedPhysicalWitnessFrom(
      initial,
      limit: provider.denseWaves
          ? 96
          : provider.proceduralWaves
          ? 64
          : maximumSteps,
      isolateWaves: true,
      retainedRoots: waves.first,
    );
    return proof == null ? null : (initial, proof);
  }

  PhysicalAdvancedRenewalPlan? plan(
    GameState current, {
    Iterable<PhysicalPoint>? offsets,
  }) {
    final automaticOffsets = offsets == null;
    offsets ??= const [
      PhysicalPoint(0, 15),
      PhysicalPoint(0, -15),
      PhysicalPoint(0, 0),
    ];
    final config = current.configuration, p = config.endless;
    if (p == null ||
        p.provider is! PhysicalAdvancedEndlessProvider ||
        current.status != GameSessionStatus.active ||
        current.runtime.ended ||
        current.runtime.endlessIssue != null ||
        current.moveLimitReached ||
        current.runtime.waveRoots.length != 1 ||
        _physicalSettled(current))
      return null;
    final provider = p.provider as PhysicalAdvancedEndlessProvider;
    if (current.transfer.yard.remainingCargoCount >
        provider.partialRefillThreshold)
      return null;
    final old = current.transfer;
    final geometry = old.yard.physicalIndex?.geometry;
    if (geometry == null ||
        old.fleet.queue.ships.isNotEmpty ||
        geometry.placements.isEmpty)
      return null;
    final candidates =
        (provider.rollingRenewal && automaticOffsets
                ? const [PhysicalPoint(0, 0)]
                : offsets)
            .take(PhysicalRenewalPlanner.maximumOffsets + 1)
            .toList();
    if (candidates.isEmpty ||
        candidates.length > PhysicalRenewalPlanner.maximumOffsets)
      return null;
    if (provider.rollingRenewal &&
        candidates.any((offset) => offset.x != 0 || offset.y != 0))
      return null;
    try {
      final wave = provider.waveFor(
        seed: p.seed,
        sequence: current.runtime.sequence,
      );
      if (wave == null) return null;
      final batch = wave.configuration, added = batch.initialTransfer;
      _validateAdvancedPhysicalBatch(
        batch,
        p,
        wave.physicalCertificate,
        current.runtime.sequence,
      );
      final incoming = added.yard.physicalIndex!.geometry;
      if (automaticOffsets && !provider.rollingRenewal) {
        // Align the incoming top with retained footprint edges before trying
        // fixed-gap offsets. A gap can block BOTH lateral clearance bands.
        final edges =
            geometry.placements.values
                .expand((p) => p.footprint.vertices)
                .map((v) => v.y)
                .toSet()
                .toList()
              ..sort();
        final top = _partialBounds(incoming).$2;
        candidates.insertAll(
          0,
          edges
              .skip(1)
              .map((y) => PhysicalPoint(0, y - top))
              .take(PhysicalRenewalPlanner.maximumOffsets - candidates.length),
        );
      }
      if (!_samePhysicalProfile(geometry.profile, incoming.profile) ||
          !_samePhysicalCatalog(config, batch) ||
          geometry.placements.length + incoming.placements.length >
              (provider.denseWaves
                  ? 58
                  : PhysicalRenewalPlanner.maximumRetainedPlacements))
        return null;
      final known = _physicalWaveIdentities(old).toSet();
      final freshIds = _physicalWaveIdentities(added).toList();
      if (freshIds.toSet().length != freshIds.length ||
          freshIds.any(known.contains))
        return null;
      final enqueued = const ShipFlow().enqueue(
        old.fleet,
        added.fleet.activeShips,
      );
      if (!enqueued.isSuccess) return null;
      final filled = const ShipFlow().fillVacancies(enqueued.fleet);
      if (!filled.isSuccess || filled.fleet.queue.ships.length > p.queueLimit)
        return null;
      // Existing stations are shared; the finite proposal grants exactly the
      // incoming wave's authored rights, never resets previous expenditure.
      final prior = old.transformation, fresh = added.transformation;
      if ((prior == null) != (fresh == null)) return null;
      // The checkpoint codec creates all roots first, then replays records.
      // Live admission must use the same iteration order for the lineage maps
      // and live IDs. Keep the exact cargo/record objects and archived sequence.
      var lineage = prior?.lineage.addingRoots(added.allCargo);
      if (provider.liveRenewal && lineage != null) {
        final retained = lineage;
        var ordered = CargoLineage.initial(
          retained.initialIds.map((id) => retained.cargoById[id]!),
          archivedRecords: retained.archivedRecords,
        );
        for (final record in retained.records) {
          ordered = ordered.append(record);
        }
        lineage = ordered;
      }
      final transformation = prior == null
          ? null
          : TransformationState(
              lineage: lineage!,
              remainingRights: {
                for (final e in prior.remainingRights.entries)
                  e.key: e.value + (fresh!.remainingRights[e.key] ?? 0),
              },
              outputs: prior.outputs,
            );
      final policy = config.transformation;
      final finitePolicy = policy == null
          ? null
          : TransformationConfiguration(
              enabled: policy.enabled,
              recipes: policy.recipes,
              stations: [
                for (final station in policy.stations)
                  TransformationStation(
                    id: station.id,
                    enabled: station.enabled,
                    capacityUnits: station.capacityUnits,
                    outputCapacityUnits: station.outputCapacityUnits,
                    rights:
                        station.rights +
                        (fresh!.remainingRights[station.id] ?? 0),
                    recipeIds: station.recipeIds,
                    areaIds: station.areaIds,
                  ),
              ],
              candidateBudget: policy.candidateBudget,
              undoPolicy: policy.undoPolicy,
            );
      for (final offset in candidates) {
        if (offset.x.abs() > 100000 || offset.y.abs() > 100000) continue;
        try {
          final moved = [
            for (final item in incoming.placements.values)
              PhysicalCargoPlacement(
                cargoId: item.cargoId,
                layer: item.layer,
                isMystery: item.isMystery,
                footprint: PhysicalFootprint(
                  origin: item.footprint.origin + offset,
                  longAxis: item.footprint.longAxis,
                  sideAxis: item.footprint.sideAxis,
                ),
              ),
          ];
          // Keep every retained receipt footprint and prevent cross-wave support.
          if (moved.any(
            (a) => geometry.placements.values.any(
              (b) => a.footprint.overlapsInterior(b.footprint),
            ),
          ))
            continue;
          final merged = PhysicalArenaGeometry(
            profile: geometry.profile,
            placements: [...geometry.placements.values, ...moved],
          );
          final yard = TrainYard(
            trains: [...old.yard.trains, ...added.yard.trains],
            physicalIndex: PhysicalObstructionIndex(merged),
          );
          if (old.yard.activeTrains
              .expand((t) => t.activeWagons)
              .expand((w) => w.cargo)
              .any(
                (cargo) => !old.yard
                    .blockingCargoIds(cargo.id)
                    .toSet()
                    .containsAll(yard.blockingCargoIds(cargo.id)),
              ))
            continue;
          final transfer = CargoTransferState(
            yard: yard,
            fleet: filled.fleet,
            storage: old.storage,
            remainingRetrievals: old.remainingRetrievals,
            consequence: _mergeAreas(old.consequence, added.consequence),
            transformation: transformation,
          );
          final flowed = GameConfiguration._flow(
            config,
            transfer,
            batch,
            config.arenaProfile,
          );
          final finite = GameConfiguration._checkpoint(
            flowed,
            initialTransfer: transfer,
            initialCargoIds: flowed.initialCargoIds,
            arenaProfile: flowed.arenaProfile,
            matching: flowed.matching,
            futureMove: flowed.futureMove,
            linkedCargo: flowed.linkedCargo,
            transformation: finitePolicy,
            finiteRenewalProof: true,
          );
          final initial = _runtimeCopy(
            current,
            configuration: finite,
            transfer: transfer,
            runtime: current.runtime.copy(hint: null),
            barrier: true,
          );
          final proof = _advancedPhysicalWitnessFrom(
            initial,
            limit: provider.denseWaves
                ? 96
                : provider.proceduralWaves
                ? 64
                : maximumSteps,
            isolateWaves: true,
            retainedRoots: provider.earlyRenewal
                ? config.initialCargoIds
                : const {},
          );
          if (proof == null) continue;
          return PhysicalAdvancedRenewalPlan._(
            current,
            initial,
            proof,
            offset,
            List.unmodifiable(filled.arrivals),
          );
        } on ArgumentError {
          // A bad candidate is not a failed move or an unsolvable board.
        }
      }
    } on ArgumentError {
      return null;
    }
    return null;
  }
}
