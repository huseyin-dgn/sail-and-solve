part of 'game_engine.dart';

/// A read-only candidate, not a GameState successor. The finite Journey
/// configuration contains the complete retained inventory and the new wave.
/// Only a later engine transaction may publish a new Endless state.
final class PhysicalRenewalPlan {
  PhysicalRenewalPlan._(
    this._source,
    this.configuration,
    this.certificate,
    this.offset,
    Iterable<ShipArrival> arrivals,
  ) : arrivals = List.unmodifiable(arrivals);

  final GameState _source;
  final GameConfiguration configuration;
  final SolutionCertificate certificate;
  final PhysicalPoint offset;
  final List<ShipArrival> arrivals;
  CargoTransferState get transfer => configuration.initialTransfer;

  /// Identity fence, including rewind, resume and any intervening command.
  bool isCurrent(GameState state) => identical(state, _source);
}

/// GP-02.04D3A: bounded ordinary physical renewal admission planning.
/// Old authored footprints (including receipts) remain reserved. New stacks
/// are translated as a unit; they cannot use an old stack as support. Lateral
/// interaction is computed by the real index, never by projected rectangles.
/// No provider, journal, counters, rights or live state are mutated here.
final class PhysicalRenewalPlanner {
  const PhysicalRenewalPlanner();
  static const maximumOffsets = 32;
  static const maximumRetainedPlacements = 48;
  static const maximumProofBytes = 8 * 1024 * 1024;

  /// A null result means no admitted candidate within these bounds, not that
  /// the level is unsolvable. Offsets are tried in supplied order. The opt-in
  /// blocker flag is for offline candidate evaluation, not a live policy switch.
  PhysicalRenewalPlan? plan(
    GameState current,
    EndlessWave wave, {
    Iterable<PhysicalPoint> offsets = const [PhysicalPoint(0, 0)],
    bool allowAdditionalBlockers = false,
  }) {
    final c = current.configuration, p = c.endless, old = current.transfer;
    final geometry = old.yard.physicalIndex?.geometry;
    final batch = wave.configuration, added = batch.initialTransfer;
    final incoming = added.yard.physicalIndex?.geometry;
    if (current.status != GameSessionStatus.active ||
        current.runtime.ended ||
        current.runtime.endlessIssue != null ||
        p == null ||
        p.provider is! PhysicalEndlessContentProvider ||
        !_physicalOrdinary(
          c,
          allowBalance: p.provider is BalancedPhysicalEndlessContentProvider,
          allowFuture: p.provider is FuturePhysicalEndlessContentProvider,
          allowLinked: p.provider is LinkedPhysicalEndlessContentProvider,
        ) ||
        !_physicalBalancePolicyMatches(old, p) ||
        !_physicalFuturePolicyMatches(c, p) ||
        !_physicalLinkedPolicyMatches(c, p) ||
        !_physicalFutureLedgerMatches(current, p) ||
        geometry == null ||
        incoming == null ||
        c.arenaProfile == null ||
        batch.arenaProfile == null ||
        !_samePhysicalProfile(geometry.profile, c.arenaProfile!) ||
        !_samePhysicalProfile(geometry.profile, incoming.profile) ||
        !_samePhysicalCatalog(c, batch) ||
        old.yard.remainingCargoCount == 0 ||
        !old.storage.isEmpty ||
        current.futureMoves.pending.isNotEmpty ||
        old.cargoIds.length != geometry.placements.length ||
        !old.cargoIds.containsAll(geometry.placements.keys) ||
        !c.initialCargoIds.containsAll(old.cargoIds) ||
        c.initialCargoIds.length != old.cargoIds.length ||
        batch.mode != GameMode.journey ||
        batch.endless != null ||
        wave.placements.isNotEmpty ||
        wave.blockers.isNotEmpty ||
        wave.consequence != null ||
        geometry.placements.length + incoming.placements.length >
            maximumRetainedPlacements ||
        old.yard.remainingCargoCount + added.yard.remainingCargoCount >
            p.activeCargoLimit ||
        old.yard.remainingCapacityUnits + added.yard.remainingCapacityUnits >
            p.arenaCapacityUnits ||
        old.fleet.knownShips.length + added.fleet.knownShips.length >
            maximumRetainedPlacements ||
        (current.movesRemaining != null &&
            current.movesRemaining! <
                old.yard.remainingCargoCount +
                    added.yard.remainingCargoCount)) {
      return null;
    }
    final namespace = 'endless/${p.seed}/${current.runtime.sequence}/';
    final oldIds = _physicalWaveIdentities(old).toSet();
    final newIds = _physicalWaveIdentities(added).toList();
    if (newIds.toSet().length != newIds.length ||
        newIds.any(
          (id) => !id.value.startsWith(namespace) || oldIds.contains(id),
        ) ||
        added.allCargo.any(
          (cargo) => c.groupStatus(cargo) != CargoGroupStatus.independent,
        )) {
      return null;
    }
    final candidates = offsets.take(maximumOffsets + 1).toList();
    if (candidates.isEmpty || candidates.length > maximumOffsets) return null;
    try {
      _validatePhysicalBatch(batch, p, wave.physicalCertificate);
    } on ArgumentError {
      return null;
    }
    final enqueued = const ShipFlow().enqueue(
      old.fleet,
      added.fleet.activeShips,
    );
    if (!enqueued.isSuccess) return null;
    final arrivals = const ShipFlow().fillVacancies(enqueued.fleet);
    if (!arrivals.isSuccess ||
        arrivals.fleet.queue.ships.length > p.queueLimit) {
      return null;
    }
    for (final offset in candidates) {
      if (offset.x.abs() > 100000 || offset.y.abs() > 100000) continue;
      try {
        final moved = [
          for (final item in incoming.placements.values)
            PhysicalCargoPlacement(
              cargoId: item.cargoId,
              layer: item.layer,
              footprint: PhysicalFootprint(
                origin: item.footprint.origin + offset,
                longAxis: item.footprint.longAxis,
                sideAxis: item.footprint.sideAxis,
              ),
            ),
        ];
        // Reserve the entire old footprint column, even when a receipt no
        // longer occupies it. This forbids implicit cross-wave supports and
        // preserves the exact authored geometry of every retained source.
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
        if (!allowAdditionalBlockers &&
            old.yard.activeTrains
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
          fleet: arrivals.fleet,
          storage: old.storage,
          remainingRetrievals: old.remainingRetrievals,
        );
        final finite = GameConfiguration(
          id: batch.id,
          mode: GameMode.journey,
          arenaProfile: geometry.profile,
          initialTransfer: transfer,
          matchingCatalog: c.matching.catalog,
          groups: c.groups,
          futureMove: _physicalProofFuture(
            _mergeFuture(c.futureMove, batch.futureMove),
            transfer,
          ),
          linkedCargo: _physicalProofLinked(
            _mergeLinked(c.linkedCargo, batch.linkedCargo),
            transfer,
          ),
        );
        final proof = _physicalRenewalWitness(finite);
        if (proof == null ||
            (current.movesRemaining != null &&
                (proof.costs['moves'] ?? 0) > current.movesRemaining!))
          continue;
        return PhysicalRenewalPlan._(
          current,
          finite,
          proof,
          offset,
          arrivals.arrivals,
        );
      } on ArgumentError {
        // Out-of-bounds / invalid geometry / invalid inventory: no proposal.
      }
    }
    return null;
  }
}

/// A finite direct-load witness for the MERGED board, not merely its incoming
/// batch. No helper, undo, clock tick, or recursive Endless renewal. Choose
/// the first legal target in canonical dock order; a failed greedy route is
/// rejected, never labeled unsolvable. Replay independently before admission.
SolutionCertificate? _physicalRenewalWitness(GameConfiguration c) {
  if (c.linkedCargo != null) return _physicalLinkedWitness(c);
  if (c.futureMove != null) return _physicalFutureWitness(c);
  final initial = physicalEndlessProofState(c);
  var state = initial;
  final count = c.initialTransfer.yard.remainingCargoCount;
  if (count < 1 ||
      count > PhysicalRenewalPlanner.maximumRetainedPlacements ||
      state.status != GameSessionStatus.active)
    return null;
  final first = gameStateFingerprint(initial);
  var bytes = first.length * 4;
  final steps = <Map<String, Object?>>[];
  final commands = <GameCommand>[];
  final results = <GameCommandResult>[];
  const engine = GameEngine(), queries = GameQueries();
  for (var i = 0; i < count; i++) {
    TransferCargo? command;
    for (final cargo
        in state.transfer.yard.activeTrains
            .expand((t) => t.activeWagons)
            .expand((w) => w.cargo)) {
      final source = state.transfer.locate(cargo.id);
      if (source == null ||
          !source.isAccessible ||
          source.kind != CargoLocationKind.activeWagon)
        continue;
      final targets = queries.selectCargo(state, cargo.id).targets;
      if (targets.isEmpty) continue;
      command = TransferCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: CargoTransferCommand(
          cargoId: cargo.id,
          source: source.address,
          destination: CargoDestination.ship(targets.first.shipId),
        ),
      );
      break;
    }
    if (command == null) return null;
    final result = engine.execute(state, command);
    if (!result.isApplied ||
        result.state.transfer.yard.remainingCargoCount != count - i - 1)
      return null;
    state = result.state;
    final after = gameStateFingerprint(state);
    bytes += after.length * 2 + 2048;
    if (bytes > PhysicalRenewalPlanner.maximumProofBytes) return null;
    commands.add(command);
    results.add(result);
    steps.add({'command': encodeGameCommand(command), 'after': after});
  }
  if (state.status != GameSessionStatus.won) return null;
  final last = gameStateFingerprint(state);
  if (bytes + last.length * 2 > PhysicalRenewalPlanner.maximumProofBytes)
    return null;
  final proof = SolutionCertificate(
    levelId: c.id,
    levelVersion: 1,
    initialFingerprint: first,
    finalFingerprint: last,
    steps: steps,
    budget: SolverBudget(
      maxVisited: count + 1,
      maxExpanded: count,
      maxDepth: count,
      maxBytes: PhysicalRenewalPlanner.maximumProofBytes,
      strategy: SolverStrategy.greedy,
    ),
    optimal: false,
    costs: _certificateCosts(initial, commands, results),
    finiteHorizon: false,
  );
  return proof.verify(initial) ? proof : null;
}
