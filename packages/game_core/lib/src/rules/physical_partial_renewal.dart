part of 'game_engine.dart';

const _maximumPartialWaves = 2;

String _partialWaveNamespace(EndlessConfiguration p, int ordinal) =>
    ordinal == 0
    ? 'endless/${p.seed}/initial/'
    : 'endless/${p.seed}/${ordinal - 1}/';

void _validatePartialPhysicalInitial(
  GameConfiguration c,
  EndlessConfiguration p,
) {
  final provider = p.provider as PartialPhysicalEndlessContentProvider;
  final ids = _physicalWaveIdentities(c.initialTransfer).toList();
  if (provider.partialRefillThreshold < 1 ||
      provider.partialRefillThreshold >= p.activeCargoLimit ||
      p.activeCargoLimit > PhysicalRenewalPlanner.maximumRetainedPlacements ||
      p.queueLimit > 3 ||
      ids.toSet().length != ids.length ||
      ids.any((id) => !id.value.startsWith(_partialWaveNamespace(p, 0)))) {
    throw ArgumentError('Invalid partial physical Endless policy');
  }
}

/// Only a contiguous prefix can be compacted. If manifests mix waves, wait
/// for both waves to settle; no ship or cargo identity is silently detached.
Set<EntityId> _partialPhysicalArchiveRoots(
  GameState s,
  Set<EntityId> eligible,
) {
  final roots = s.runtime.waveRoots;
  if (roots.isEmpty || eligible.isEmpty) return <EntityId>{};
  if (_physicalSettled(s) &&
      eligible.containsAll(s.configuration.initialCargoIds)) {
    return eligible;
  }
  final first = roots.first;
  if (!eligible.containsAll(first)) return <EntityId>{};
  final p = s.configuration.endless!;
  final ns = _partialWaveNamespace(p, s.runtime.archive.waves);
  final fleet = s.transfer.fleet;
  final ships = fleet.knownShips
      .where((ship) => ship.id.value.startsWith(ns))
      .toList();
  if (ships.isEmpty ||
      ships.any(
        (ship) =>
            fleet.statusOf(ship.id) != ShipLifecycle.departed ||
            !ship.loadedCargo.every((cargo) => first.contains(cargo.id)),
      )) {
    return <EntityId>{};
  }
  if (fleet.knownShips.any(
    (ship) =>
        !ship.id.value.startsWith(ns) &&
        ship.loadedCargo.any((cargo) => first.contains(cargo.id)),
  )) {
    return <EntityId>{};
  }
  if (s.transfer.yard.trains
      .where((train) => train.id.value.startsWith(ns))
      .expand((train) => train.wagons)
      .any((w) => w.status != WagonStatus.departed)) {
    return <EntityId>{};
  }
  return first.toSet();
}

(int, int, int, int) _partialBounds(PhysicalArenaGeometry geometry) {
  final points = geometry.placements.values.expand((p) => p.footprint.vertices);
  final first = points.first;
  var left = first.x, right = first.x, top = first.y, bottom = first.y;
  for (final point in points) {
    if (point.x < left) left = point.x;
    if (point.x > right) right = point.x;
    if (point.y < top) top = point.y;
    if (point.y > bottom) bottom = point.y;
  }
  return (left, top, right, bottom);
}

/// Deterministic bounded whole-batch translations, not arbitrary placement or
/// proof of exhaustive packing. The planner validates all retained footprints.
List<PhysicalPoint> _partialOffsets(
  PhysicalArenaGeometry old,
  PhysicalArenaGeometry added,
) {
  final (left, top, right, bottom) = _partialBounds(old);
  final (aLeft, aTop, aRight, aBottom) = _partialBounds(added);
  final offsets = <(int, int)>{(0, 0)};
  for (final r in old.profile.usableRegions) {
    for (final x in [right - aLeft + 1, left - aRight - 1]) {
      for (final y in [
        0,
        top - aTop,
        r.row - aTop,
        r.row + r.length - aBottom,
      ]) {
        offsets.add((x, y));
      }
    }
    for (final y in [bottom - aTop + 1, top - aBottom - 1]) {
      for (final x in [
        0,
        left - aLeft,
        r.column - aLeft,
        r.column + r.width - aRight,
      ]) {
        offsets.add((x, y));
      }
    }
    for (final x in [r.column - aLeft, r.column + r.width - aRight]) {
      for (final y in [r.row - aTop, r.row + r.length - aBottom]) {
        offsets.add((x, y));
      }
    }
    if (offsets.length >= PhysicalRenewalPlanner.maximumOffsets) break;
  }
  return offsets
      .take(PhysicalRenewalPlanner.maximumOffsets)
      .map((offset) => PhysicalPoint(offset.$1, offset.$2))
      .toList();
}

/// Optional partial admission after a committed cargo move. Failure to pack
/// or prove a candidate is a deferral, not a deadlock or a failed player move.
/// The existing settled-wave path remains mandatory when the arena clears.
(GameState, List<GameEvent>) _refillPartialPhysicalEndless(
  GameState s,
  EndlessConfiguration p,
) {
  final provider = p.provider as PartialPhysicalEndlessContentProvider;
  final remaining = s.transfer.yard.remainingCargoCount;
  if (remaining == 0 ||
      remaining > provider.partialRefillThreshold ||
      !s.transfer.storage.isEmpty ||
      s.futureMoves.pending.isNotEmpty ||
      s.moveLimitReached)
    return (s, const []);
  try {
    // Archive only inside the private proposal. A failed renewal publishes
    // neither the archive nor a new batch; journal compaction can archive later.
    final base = _archiveSettledWaves(s);
    if (base.runtime.waveRoots.length != 1 ||
        base.transfer.yard.remainingCargoCount >= p.activeCargoLimit) {
      return (s, const []);
    }
    final slots = p.queueLimit - base.transfer.fleet.queue.ships.length;
    if (slots <= 0) return (s, const []);
    final wave = provider.provide(
      EndlessRequest(
        base,
        p.seed,
        base.runtime.sequence,
        base.runtime.stage,
        true,
        slots,
      ),
    );
    final incoming =
        wave?.configuration.initialTransfer.yard.physicalIndex?.geometry;
    if (wave == null || incoming == null || incoming.placements.isEmpty) {
      return (s, const []);
    }
    final old = base.transfer.yard.physicalIndex!.geometry;
    final plan = const PhysicalRenewalPlanner().plan(
      base,
      wave,
      offsets: _partialOffsets(old, incoming),
    );
    if (plan == null || !plan.isCurrent(base)) return (s, const []);
    final config = GameConfiguration._flow(
      base.configuration,
      plan.transfer,
      wave.configuration,
      base.configuration.arenaProfile,
    );
    final next = _runtimeCopy(
      base,
      configuration: config,
      transfer: plan.transfer,
      runtime: base.runtime.copy(
        sequence: base.runtime.sequence + 1,
        waveRoots: [
          ...base.runtime.waveRoots,
          wave.configuration.initialCargoIds,
        ],
        hint: null,
        placements: const [],
      ),
      version: s.version + 1,
      barrier: true,
    );
    return (
      next,
      [
        GameEvent(
          GameEventKind.endlessRefilled,
          value: wave.configuration.initialCargoIds.length,
        ),
        for (final arrival in plan.arrivals)
          GameEvent(
            GameEventKind.shipArrived,
            subjectId: arrival.ship.id,
            ownerId: arrival.pointId,
          ),
        const GameEvent(GameEventKind.undoBarrier),
      ],
    );
  } on ArgumentError {
    return (s, const []);
  } catch (_) {
    // An optional provider failure does not corrupt a successful cargo move.
    // At a settled boundary the standard D1 path reports provider failures.
    return (s, const []);
  }
}

List<int> _partialPlacementTuple(PhysicalCargoPlacement p) => [
  p.layer,
  p.footprint.origin.x,
  p.footprint.origin.y,
  p.footprint.longAxis.x,
  p.footprint.longAxis.y,
  p.footprint.sideAxis.x,
  p.footprint.sideAxis.y,
];

/// Materialized local-save validation for the opt-in partial provider. Existing
/// settled-wave checkpoint validation is unchanged. Retained roots are a
/// disjoint chronological suffix, and each footprint belongs to exactly one.
void _validatePartialPhysicalCheckpoint(
  GameState s,
  GameConfiguration trusted,
) {
  final c = s.configuration, t = s.transfer, r = s.runtime;
  final p = trusted.endless!, ids = c.initialCargoIds;
  final geometry = t.yard.physicalIndex!.geometry;
  Never invalid() => throw const EndlessSnapshotException(
    'checkpointPartialPhysicalInvariant',
  );
  if (!_physicalOrdinary(
        c,
        allowBalance: p.provider is BalancedPhysicalEndlessContentProvider,
        allowFuture: p.provider is FuturePhysicalEndlessContentProvider,
        allowLinked: p.provider is LinkedPhysicalEndlessContentProvider,
      ) ||
      !_physicalBalancePolicyMatches(t, p) ||
      !_physicalFuturePolicyMatches(c, p) ||
      !_physicalLinkedPolicyMatches(c, p) ||
      c.arenaProfile == null ||
      !_samePhysicalProfile(c.arenaProfile!, trusted.arenaProfile!) ||
      !_samePhysicalProfile(c.arenaProfile!, geometry.profile) ||
      !_samePhysicalCatalog(c, trusted) ||
      r.placements.isNotEmpty ||
      r.sequence < 0 ||
      r.archive.waves < 0 ||
      r.waveRoots.length > _maximumPartialWaves ||
      r.archive.waves + r.waveRoots.length != r.sequence + 1 ||
      r.archive.shipped != r.archive.goals ||
      r.archive.goals < r.archive.waves ||
      geometry.placements.length != ids.length ||
      ids.length > PhysicalRenewalPlanner.maximumRetainedPlacements ||
      !ids.containsAll(geometry.placements.keys) ||
      t.cargoIds.length != ids.length ||
      !ids.containsAll(t.cargoIds) ||
      !_physicalFutureLedgerMatches(s, p) ||
      t.fleet.knownShips.length > 3 * r.waveRoots.length ||
      !_physicalSupportedGroups(c, t))
    invalid();
  final owners = <EntityId, int>{};
  final namespaces = <String>[];
  for (var i = 0; i < r.waveRoots.length; i++) {
    final ordinal = r.archive.waves + i;
    final ns = _partialWaveNamespace(p, ordinal);
    namespaces.add(ns);
    final root = r.waveRoots[i];
    if (root.isEmpty || root.length > p.refillAmount) invalid();
    for (final id in root) {
      if (!id.value.startsWith(ns) ||
          !ids.contains(id) ||
          owners.containsKey(id))
        invalid();
      owners[id] = i;
    }
    final ships = t.fleet.knownShips
        .where((ship) => ship.id.value.startsWith(ns))
        .toList();
    if (ships.isEmpty ||
        ships.length > 3 ||
        ships.any((ship) => ship.departureConditionIds.isNotEmpty))
      invalid();
    final units = t.allCargo
        .where((cargo) => root.contains(cargo.id))
        .fold<int>(0, (sum, cargo) => sum + cargo.capacityUnits);
    if (units !=
        ships.fold<int>(0, (sum, ship) => sum + ship.capacity.targetUnits))
      invalid();
    if (ordinal == 0) {
      if (root.length != trusted.initialCargoIds.length ||
          !root.containsAll(trusted.initialCargoIds))
        invalid();
      final initial = trusted.initialTransfer.yard.physicalIndex!.geometry;
      for (final id in root) {
        if (jsonEncode(_partialPlacementTuple(initial.placements[id]!)) !=
            jsonEncode(_partialPlacementTuple(geometry.placements[id]!)))
          invalid();
      }
    }
  }
  if (owners.length != ids.length ||
      _physicalWaveIdentities(t)
          .any((id) => !namespaces.any((ns) => id.value.startsWith(ns))))
    invalid();
  for (final train in t.yard.trains) {
    final ns = namespaces.singleWhere((ns) => train.id.value.startsWith(ns));
    for (final wagon in train.wagons) {
      if (!wagon.id.value.startsWith(ns) ||
          wagon.cargo.any((cargo) => !cargo.id.value.startsWith(ns)) ||
          wagon.removedCargoIds.any((id) => !id.value.startsWith(ns)))
        invalid();
    }
  }
  final placements = geometry.placements.values.toList();
  for (var i = 0; i < placements.length; i++) {
    final a = placements[i];
    if (geometry.supports[a.cargoId]!.any(
      (id) => owners[id] != owners[a.cargoId],
    ))
      invalid();
    for (final b in placements.skip(i + 1)) {
      if (owners[a.cargoId] != owners[b.cargoId] &&
          a.footprint.overlapsInterior(b.footprint))
        invalid();
    }
  }
}
