part of 'game_engine.dart';

final class EndlessArchiveTotals {
  const EndlessArchiveTotals({
    this.shipped = 0,
    this.goals = 0,
    this.ships = 0,
    this.waves = 0,
  });
  final int shipped, goals, ships, waves;
  bool get isEmpty => shipped == 0 && goals == 0 && ships == 0 && waves == 0;
  Map<String, int> toJson() => {
    'shipped': shipped,
    'goals': goals,
    'ships': ships,
    'waves': waves,
  };
}

int _totalShipped(GameState s) =>
    s.runtime.archive.shipped + _shippedIds(s).length;
int _totalCompleted(GameState s) =>
    s.runtime.archive.goals + _completedIds(s).length;
int _totalShips(GameState s) =>
    s.runtime.archive.ships + s.transfer.fleet.departedShips.length;
int _totalWaves(GameState s) =>
    s.runtime.archive.waves +
    s.runtime.waveRoots
        .where((roots) => _completedIds(s).containsAll(roots))
        .length;

/// Archive complete wave components only. Mixed manifests, mixed lineage or
/// non-prefix records defer compaction rather than discard meaningful details.
GameState _archiveSettledWaves(GameState s) {
  // Opaque state callbacks may inspect old manifests. A provider capability
  // alone cannot prove those callbacks independent of historical details.
  if (s.configuration.journeyGoal != null ||
      s.configuration.outcomeContinuation != null ||
      s.configuration.checkpointPolicy != null)
    return s;
  if (s.configuration.endless!.archivePolicy !=
      EndlessArchivePolicy.settledPrefixWaves)
    return s;
  // Mixed manifests and interleaved recipes can tie the two retained waves.
  // Archive the entire live pair only when all owners and reservations settle.
  final provider = s.configuration.endless!.provider;
  final rollingPrefix =
      provider is PhysicalAdvancedEndlessProvider &&
      provider.rollingRenewal &&
      !_physicalSettled(s);
  if (provider is PhysicalAdvancedEndlessProvider &&
      provider.liveRenewal &&
      !rollingPrefix &&
      !_physicalSettled(s))
    return s;
  final completed = _completedIds(s),
      lineage = s.transfer.transformation?.lineage;
  var roots = {
    for (final wave in s.runtime.waveRoots)
      if (wave.isNotEmpty && completed.containsAll(wave)) ...wave,
  };
  if (roots.isEmpty) return s;
  Set<EntityId> idsFor(Set<EntityId> roots) => lineage == null
      ? roots
      : {
          for (final e in lineage.rootsById.entries)
            if (e.value.isNotEmpty && roots.containsAll(e.value)) e.key,
        };
  Set<EntityId> rootsFor(EntityId id) => lineage?.rootsById[id] ?? {id};
  var changed = true;
  while (changed && roots.isNotEmpty) {
    final before = roots.length, ids = idsFor(roots);
    for (final ship in s.transfer.fleet.departedShips) {
      if (ship.loadedCargo.any((c) => ids.contains(c.id)) &&
          ship.loadedCargo.any((c) => !ids.contains(c.id))) {
        for (final c in ship.loadedCargo) {
          roots.removeAll(rootsFor(c.id));
        }
      }
    }
    if (lineage != null) {
      for (final component in lineage.rootsById.values) {
        if (component.any(roots.contains) && !roots.containsAll(component))
          roots.removeAll(component);
      }
    }
    for (final wave in s.runtime.waveRoots) {
      if (wave.any(roots.contains) && !roots.containsAll(wave))
        roots.removeAll(wave);
    }
    changed = before != roots.length;
  }
  if (s.configuration.endless!.provider
      is PartialPhysicalEndlessContentProvider) {
    roots = _partialPhysicalArchiveRoots(s, roots);
  }
  if (rollingPrefix) roots = _advancedRollingArchiveRoots(s, roots);
  if (roots.isEmpty) return s;
  final ids = idsFor(roots), shipped = _shippedIds(s);
  final liveArchived = lineage == null
      ? ids
      : ids.intersection(lineage.liveIds);
  if (!shipped.containsAll(liveArchived) ||
      s.futureMoves.pending.any(
        (p) => p.members.any((m) => ids.contains(m.cargoId)),
      ))
    return s;
  CargoLineage? retainedLineage;
  if (lineage != null) {
    try {
      retainedLineage = lineage.withoutArchivedRoots(roots);
    } on ArgumentError {
      return s;
    }
  }
  final old = s.transfer;
  final retainedTrains = <Train>[];
  for (final train in old.yard.trains) {
    final wagons = <Wagon>[];
    for (final w in train.wagons) {
      final receipts = w.removedCargoIds.difference(ids);
      if (w.status == WagonStatus.departed &&
          w.cargo.isEmpty &&
          receipts.isEmpty)
        continue;
      wagons.add(
        Wagon(
          id: w.id,
          cargo: w.cargo,
          access: w.access,
          status: w.status,
          removedCargoIds: receipts,
        ),
      );
    }
    if (wagons.isNotEmpty)
      retainedTrains.add(
        Train(id: train.id, wagons: wagons, flowPolicy: train.flowPolicy),
      );
  }
  final physical = old.yard.physicalIndex;
  if (physical != null && !ids.containsAll(physical.geometry.placements.keys)) {
    if ((!rollingPrefix &&
            provider is! PartialPhysicalEndlessContentProvider) ||
        physical.geometry.supports.entries.any(
          (e) => !ids.contains(e.key) && e.value.any(ids.contains),
        )) {
      return s;
    }
  }
  final yard = TrainYard(
    physicalIndex: physical == null
        ? null
        : PhysicalObstructionIndex(
            PhysicalArenaGeometry(
              profile: physical.geometry.profile,
              placements: physical.geometry.placements.values.where(
                (placement) => !ids.contains(placement.cargoId),
              ),
            ),
          ),
    trains: retainedTrains,
    blockers: old.yard.blockers.where(
      (e) => !ids.contains(e.cargoId) && !ids.contains(e.blockerId),
    ),
  );
  final departed = old.fleet.departedShips
      .where((ship) => !ship.loadedCargo.every((c) => ids.contains(c.id)))
      .toList();
  final fleet = ShipFleet(
    loadingPoints: old.fleet.loadingPoints,
    queue: old.fleet.queue,
    departedShips: departed,
  );
  final trainIds = retainedTrains.map((t) => t.id).toSet(), a = old.consequence;
  final areas = a == null
      ? null
      : ConsequenceCargoState(
          configuration: ConsequenceConfiguration(
            enabled: a.configuration.enabled,
            storagePolicy: a.configuration.storagePolicy,
            transferPoints: a.configuration.transferPoints,
            areas: a.configuration.areas.map(
              (ar) => CargoArea(
                id: ar.id,
                trainIds: ar.trainIds.intersection(trainIds),
                loadingPointIds: ar.loadingPointIds,
                storageId: ar.storageId,
                transferPointIds: ar.transferPointIds,
              ),
            ),
          ),
          additionalStorages: a.additionalStorages,
          cargo: a.cargo,
        );
  final transfer = CargoTransferState(
    yard: yard,
    fleet: fleet,
    storage: old.storage,
    remainingRetrievals: old.remainingRetrievals,
    consequence: areas,
    transformation: old.transformation == null
        ? null
        : TransformationState(
            lineage: retainedLineage!,
            remainingRights: old.transformation!.remainingRights,
            outputs: old.transformation!.outputs,
          ),
  );
  final c = s.configuration, f = c.futureMove, l = c.linkedCargo;
  final configuration = GameConfiguration._checkpoint(
    c,
    initialTransfer: transfer,
    initialCargoIds: Set.unmodifiable(c.initialCargoIds.difference(roots)),
    arenaProfile: c.arenaProfile,
    matching: c.matching,
    transformation: c.transformation,
    futureMove: f == null
        ? null
        : FutureMoveConfiguration(
            enabled: f.enabled,
            delays: {
              for (final e in f.delays.entries)
                if (!ids.contains(e.key)) e.key: e.value,
            },
            maxPending: f.maxPending,
            cancellationLimit: f.cancellationLimit,
            cancellationConsumesMove: f.cancellationConsumesMove,
            balanceReservationOrder: f.balanceReservationOrder,
          ),
    linkedCargo: l == null
        ? null
        : LinkedCargoConfiguration(
            enabled: l.enabled,
            cost: l.cost,
            groups: l.groups.where((g) => !g.memberIds.every(ids.contains)),
          ),
  );
  final removedWaves = s.runtime.waveRoots
      .where((w) => w.isNotEmpty && roots.containsAll(w))
      .length;
  final archive = s.runtime.archive;
  final runtime = s.runtime.copy(
    archive: EndlessArchiveTotals(
      shipped: archive.shipped + liveArchived.length,
      goals: archive.goals + roots.length,
      ships: archive.ships + old.fleet.departedShips.length - departed.length,
      waves: archive.waves + removedWaves,
    ),
    waveRoots: s.runtime.waveRoots.where((w) => !roots.containsAll(w)).toList(),
    placements: s.runtime.placements
        .where((p) => !ids.contains(p.cargoId))
        .toList(),
  );
  final future = FutureMoveState(
    cancellationsRemaining: s.futureMoves.cancellationsRemaining,
    nextSequence: s.futureMoves.nextSequence,
    operations: s.futureMoves.operations.where(
      (p) => !p.members.every((m) => ids.contains(m.cargoId)),
    ),
  );
  final candidate = _runtimeCopy(
    s,
    configuration: configuration,
    transfer: transfer,
    futureMoves: future,
    runtime: runtime,
    outcome: s.outcome,
  );
  if (rollingPrefix) {
    try {
      _validateAdvancedLiveCheckpoint(candidate, s.configuration);
      _validateCheckpointState(candidate);
    } catch (_) {
      return s;
    }
  }
  return candidate;
}

/// Archive only the first of two complete, independently owned components.
/// A mixed ship, recipe, non-prefix operation or retained wagon defers release.
Set<EntityId> _advancedRollingArchiveRoots(
  GameState s,
  Set<EntityId> eligible,
) {
  final waves = s.runtime.waveRoots;
  if (waves.length != 2 || !eligible.containsAll(waves.first)) return {};
  final first = waves.first;
  final lineage = s.transfer.transformation!.lineage;
  final ids = {
    for (final entry in lineage.rootsById.entries)
      if (entry.value.isNotEmpty && first.containsAll(entry.value)) entry.key,
  };
  final namespace = _partialWaveNamespace(
    s.configuration.endless!,
    s.runtime.archive.waves,
  );
  final fleet = s.transfer.fleet;
  final ships = fleet.knownShips
      .where((sh) => sh.id.value.startsWith(namespace))
      .toList();
  if (ships.length != 3 ||
      ships.any(
        (sh) =>
            fleet.statusOf(sh.id) != ShipLifecycle.departed ||
            !sh.loadedCargo.every((cargo) => ids.contains(cargo.id)),
      ))
    return {};
  if (fleet.knownShips.any(
    (sh) =>
        !sh.id.value.startsWith(namespace) &&
        sh.loadedCargo.any((cargo) => ids.contains(cargo.id)),
  ))
    return {};
  if (s.transfer.yard.trains
      .where((t) => t.id.value.startsWith(namespace))
      .expand((t) => t.wagons)
      .any((w) => w.status != WagonStatus.departed))
    return {};
  final operations = s.futureMoves.operations
      .where((op) => op.members.any((m) => ids.contains(m.cargoId)))
      .toList();
  if (operations.length != 1 ||
      operations.single.sequence != s.runtime.archive.waves ||
      operations.single.status != PendingTransferStatus.completed ||
      !operations.single.members.every((m) => ids.contains(m.cargoId)))
    return {};
  try {
    final remainder = lineage.withoutArchivedRoots(first);
    if (remainder.archivedRecords != lineage.archivedRecords + 3) return {};
  } on ArgumentError {
    return {};
  }
  return first.toSet();
}

/// Equivalence intentionally excludes archived detail and rewind stacks. Both
/// operands must be compared at the same explicit refill/resume/compaction
/// barrier; cumulative statistics and all retained live facts remain exact.
String endlessSemanticFingerprint(GameState s) {
  final normalized = _archiveSettledWaves(s);
  final data = canonicalGameState(normalized);
  for (final key in ['historyLength', 'checkpoint', 'barrier']) {
    data.remove(key);
  }
  return jsonEncode(_ordered(data));
}
