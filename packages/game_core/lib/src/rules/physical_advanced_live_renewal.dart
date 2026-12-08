part of 'game_engine.dart';

/// Opt-in two-wave admission. A rejected candidate never changes the committed
/// player move. The finite plan has already been independently replayed.
(GameState, List<GameEvent>) _refillAdvancedLive(
  GameState s,
  EndlessConfiguration p,
) {
  final provider = p.provider as PhysicalAdvancedEndlessProvider;
  if (provider.rollingRenewal && s.runtime.waveRoots.length == 2) {
    try {
      final archived = _archiveSettledWaves(s);
      if (!identical(archived, s)) {
        final barrier = _runtimeCopy(
          archived,
          version: s.version + 1,
          barrier: true,
          runtime: archived.runtime.copy(hint: null),
        );
        _validateAdvancedLiveCheckpoint(barrier, s.configuration);
        _validateCheckpointState(barrier);
        final (next, events) = _admitAdvancedLive(barrier, p);
        return (next, [const GameEvent(GameEventKind.undoBarrier), ...events]);
      }
    } catch (_) {
      // Archive is optional: retain the entire committed pair on rejection.
      return (s, const []);
    }
  }
  return _admitAdvancedLive(s, p);
}

(GameState, List<GameEvent>) _admitAdvancedLive(
  GameState s,
  EndlessConfiguration p,
) {
  final provider = p.provider as PhysicalAdvancedEndlessProvider;
  if (!provider.liveRenewal || s.runtime.waveRoots.length != 1) {
    return (s, const []);
  }
  // The new profile also tries a bounded proof at the first dock vacancy.
  // Preserve the old late boundary and always retain the settled fallback.
  final remaining = s.transfer.yard.remainingCargoCount;
  final lateBoundary =
      remaining <= 3 && (remaining == 0 || s.futureMoves.pending.isNotEmpty);
  final earlyBoundary =
      provider.earlyRenewal &&
      remaining <= provider.partialRefillThreshold &&
      s.transfer.fleet.activeShips.length < 3;
  if (!lateBoundary && !earlyBoundary) {
    return (s, const []);
  }
  try {
    final plan = const PhysicalAdvancedRenewalPlanner().plan(s);
    if (plan == null || !plan.isCurrent(s)) return (s, const []);
    final finite = plan._initial.configuration;
    final incoming = plan.rootIds.difference(s.configuration.initialCargoIds);
    if (incoming.length !=
            provider._waveCount(p.seed, s.runtime.sequence + 1) ||
        incoming.length > p.refillAmount ||
        plan.transfer.yard.remainingCargoCount > p.activeCargoLimit ||
        plan.transfer.yard.remainingCapacityUnits > p.arenaCapacityUnits) {
      return (s, const []);
    }
    // The station's authored rights are a per-wave grant. Preserve the live
    // remaining-rights ledger, not the finite proof's aggregate policy.
    final config = GameConfiguration._checkpoint(
      s.configuration,
      initialTransfer: plan.transfer,
      initialCargoIds: plan.rootIds,
      arenaProfile: finite.arenaProfile,
      matching: finite.matching,
      futureMove: finite.futureMove,
      linkedCargo: finite.linkedCargo,
      transformation: s.configuration.transformation,
    );
    final next = _runtimeCopy(
      s,
      configuration: config,
      transfer: plan.transfer,
      futureMoves: plan.futureMoves,
      runtime: s.runtime.copy(
        sequence: s.runtime.sequence + 1,
        waveRoots: [...s.runtime.waveRoots, incoming],
        hint: null,
        placements: const [],
      ),
      version: s.version + 1,
      barrier: true,
    );
    // Check the same authored identity/inventory invariants used by local save
    // hydration BEFORE publishing. No live proposal may evade checkpoint rules.
    _validateAdvancedLiveCheckpoint(next, s.configuration);
    _validateCheckpointState(next);
    return (
      next,
      [
        GameEvent(GameEventKind.endlessRefilled, value: incoming.length),
        for (final arrival in plan.arrivals)
          GameEvent(
            GameEventKind.shipArrived,
            subjectId: arrival.ship.id,
            ownerId: arrival.pointId,
          ),
        const GameEvent(GameEventKind.undoBarrier),
      ],
    );
  } catch (_) {
    // Optional admission is a private proposal. The settled path still reports
    // a genuine provider failure when no old playable inventory remains.
    return (s, const []);
  }
}

/// Checkpoint identity for the separate live preset. Retain whole pairs until
/// both settle, so mixed manifests and interleaved lineage remain intact.
/// Reconstruct every retained authored wave rather than trusting saved roots,
/// policies, train/ship definitions or translated geometry.
void _validateAdvancedLiveCheckpoint(GameState s, GameConfiguration trusted) {
  final p = trusted.endless!,
      provider = p.provider as PhysicalAdvancedEndlessProvider;
  final c = s.configuration, t = s.transfer, r = s.runtime;
  final ids = c.initialCargoIds;
  final count = r.waveRoots.length;
  final geometry = t.yard.physicalIndex!.geometry;
  Never invalid() =>
      throw const EndlessSnapshotException('checkpointAdvancedLiveInvariant');
  if (!provider.liveRenewal ||
      !provider.combined ||
      r.sequence < 0 ||
      !provider._stageMatches(s) ||
      r.archive.waves < 0 ||
      r.placements.isNotEmpty ||
      count > 2 ||
      r.archive.waves + count != r.sequence + 1 ||
      r.archive.goals !=
          provider._archivedCargoCount(p.seed, r.archive.waves) ||
      r.archive.shipped != r.archive.goals ||
      r.archive.ships != r.archive.waves * 3 ||
      ids.length !=
          provider._archivedCargoCount(p.seed, r.archive.waves + count) -
              r.archive.goals ||
      geometry.placements.length != ids.length ||
      !ids.containsAll(geometry.placements.keys) ||
      c.arenaProfile == null ||
      !_samePhysicalProfile(c.arenaProfile!, trusted.arenaProfile!) ||
      !_samePhysicalProfile(c.arenaProfile!, geometry.profile) ||
      !_samePhysicalCatalog(c, trusted) ||
      t.remainingRetrievals != 0 ||
      t.fleet.knownShips.length != count * 3 ||
      t.fleet.queue.ships.length > p.queueLimit)
    invalid();

  final reference = provider._batch(p.seed, r.sequence - 1);
  if (reference == null) invalid();
  final authored = <GameConfiguration>[];
  final originals = <EntityId, CargoContainer>{};
  final rootOwners = <EntityId, int>{};
  final trains = <EntityId, Train>{};
  final ships = <EntityId, Ship>{};
  final groups = <EntityId, LinkedCargoGroup>{};
  final delays = <String, int>{};
  final sourceAreas = <EntityId, EntityId>{};
  final sourceWagons = <EntityId, EntityId>{};
  for (var i = 0; i < count; i++) {
    final ordinal = r.archive.waves + i;
    final batch = provider._batch(p.seed, ordinal - 1);
    if (batch == null ||
        r.waveRoots[i].length != batch.initialCargoIds.length ||
        !r.waveRoots[i].containsAll(batch.initialCargoIds))
      invalid();
    authored.add(batch);
    final b = batch.initialTransfer;
    final layout = b.yard.physicalIndex!.geometry;
    (int, int)? offset;
    for (final original in b.allCargo) {
      final id = original.id;
      if (originals.containsKey(id) || !ids.contains(id)) invalid();
      originals[id] = original;
      rootOwners[id] = i;
      final source = b.yard.sourceOf(id)!;
      sourceAreas[id] = b.consequence!.configuration
          .areaForTrain(source.train.id)!
          .id;
      sourceWagons[id] = source.wagon.id;
      final want = layout.placements[id]!, have = geometry.placements[id];
      if (have == null ||
          have.layer != want.layer ||
          have.isMystery != want.isMystery ||
          have.footprint.longAxis.x != want.footprint.longAxis.x ||
          have.footprint.longAxis.y != want.footprint.longAxis.y ||
          have.footprint.sideAxis.x != want.footprint.sideAxis.x ||
          have.footprint.sideAxis.y != want.footprint.sideAxis.y)
        invalid();
      final delta = (
        have.footprint.origin.x - want.footprint.origin.x,
        have.footprint.origin.y - want.footprint.origin.y,
      );
      offset ??= delta;
      if (offset != delta ||
          ((i == 0 || provider.rollingRenewal) && delta != (0, 0)))
        invalid();
    }
    trains.addEntries(b.yard.trains.map((x) => MapEntry(x.id, x)));
    ships.addEntries(b.fleet.knownShips.map((x) => MapEntry(x.id, x)));
    groups.addEntries(batch.linkedCargo!.groups.map((x) => MapEntry(x.id, x)));
    delays.addEntries(
      batch.futureMove!.delays.entries.map(
        (x) => MapEntry(x.key.value, x.value),
      ),
    );
  }
  if (originals.length != ids.length || t.yard.trains.length != trains.length)
    invalid();
  final placements = geometry.placements.values.toList();
  for (var i = 0; i < placements.length; i++) {
    final a = placements[i];
    if (geometry.supports[a.cargoId]!.any(
      (id) => rootOwners[id] != rootOwners[a.cargoId],
    ))
      invalid();
    for (final b in placements.skip(i + 1)) {
      if (rootOwners[a.cargoId] != rootOwners[b.cargoId] &&
          a.footprint.overlapsInterior(b.footprint))
        invalid();
    }
  }

  final policy = _checkpointPolicy(c), wanted = _checkpointPolicy(reference);
  (wanted['future'] as Map)['delays'] = delays;
  for (final area in (wanted['consequence'] as Map)['areas'] as List) {
    final id = EntityId(area['id'] as String);
    area['trains'] = [
      for (final batch in authored)
        for (final train in batch.consequence!.area(id)!.trainIds) train.value,
    ];
  }
  for (final key in ['future', 'linked', 'consequence', 'transformation']) {
    if (!_advancedSame(policy[key], wanted[key])) invalid();
  }
  final refTransfer = reference.initialTransfer;
  if (!_advancedSame(
        t.storages.map((x) => [x.id.value, x.capacity]).toList(),
        refTransfer.storages.map((x) => [x.id.value, x.capacity]).toList(),
      ) ||
      !_advancedSame(
        t.fleet.loadingPoints.map((x) => x.id.value).toList(),
        refTransfer.fleet.loadingPoints.map((x) => x.id.value).toList(),
      ))
    invalid();
  for (final train in t.yard.trains) {
    final want = trains[train.id];
    if (want == null ||
        train.wagons.length != want.wagons.length ||
        train.flowPolicy.activeWagonLimit != want.flowPolicy.activeWagonLimit)
      invalid();
    for (final wagon in train.wagons) {
      final w = want.wagons.where((x) => x.id == wagon.id).firstOrNull;
      if (w == null) invalid();
      final roots = {...wagon.cargo.map((x) => x.id), ...wagon.removedCargoIds};
      if (roots.length != w.cargo.length ||
          !roots.containsAll(w.cargo.map((x) => x.id)))
        invalid();
      for (final cargo in wagon.cargo) {
        final a = wagon.accessFor(cargo.id)!, b = w.accessFor(cargo.id)!;
        if (a.isVisible != b.isVisible || a.layer != b.layer) invalid();
      }
    }
  }
  for (final ship in t.fleet.knownShips) {
    final want = ships[ship.id], status = t.fleet.statusOf(ship.id);
    if (want == null ||
        ship.capacity.totalUnits != want.capacity.totalUnits ||
        ship.capacity.targetUnits != want.capacity.targetUnits ||
        ship.capacity.maxWeight != want.capacity.maxWeight ||
        ship.acceptanceCombination != want.acceptanceCombination ||
        ship.departureConditionIds.isNotEmpty ||
        !_combinedShipMatches(ship, want, status) ||
        !_advancedSame(
          ship.acceptanceConditionIds.map((x) => x.value).toList(),
          want.acceptanceConditionIds.map((x) => x.value).toList(),
        ) ||
        (status == ShipLifecycle.departed && !ship.capacityTargetReached) ||
        ship.loadedCargo.any(
          (cargo) =>
              c.matching.evaluate(ship, cargo).status !=
              CargoMatchStatus.matched,
        ))
      invalid();
    if (authored.isNotEmpty && status == ShipLifecycle.active) {
      final point = authored.first.initialTransfer.fleet.pointForShip(ship.id);
      if (provider.rollingRenewal) {
        // Once the first wave is retired, blue/gold may occupy either B
        // dock, according to the actual FIFO arrival order. Red stays in A.
        final actual = t.fleet.pointForShip(ship.id)!.id;
        final red = ship.id.value.endsWith('/ship-red');
        if (red
            ? actual != PhysicalAdvancedEndlessProvider._stable('dock-0')
            : actual != PhysicalAdvancedEndlessProvider._stable('dock-1') &&
                  actual != PhysicalAdvancedEndlessProvider._stable('dock-2'))
          invalid();
      } else if (point != null &&
          t.fleet.pointForShip(ship.id)?.id != point.id) {
        invalid();
      }
    }
  }
  // FIFO waiting ships are an unconsumed suffix of the second wave's authored
  // queue. First-wave ships already occupied the fixed docks on admission.
  final queue = t.fleet.queue.ships.map((x) => x.id).toList();
  if (queue.isNotEmpty) {
    if (count != 2 ||
        queue.length > 3 ||
        (provider.rollingRenewal && queue.length > 2))
      invalid();
    final order = authored.last.initialTransfer.fleet.activeShips
        .map((x) => x.id)
        .toList();
    if (!_advancedSame(
      queue.map((x) => x.value).toList(),
      order.skip(order.length - queue.length).map((x) => x.value).toList(),
    ))
      invalid();
  }

  final tf = t.transformation;
  if (tf == null ||
      tf.lineage.initialIds.length != ids.length ||
      !ids.containsAll(tf.lineage.initialIds) ||
      tf.lineage.archivedRecords != r.archive.waves * 3 ||
      tf.lineage.records.length > count * 3 ||
      tf.remainingRights.length != 1 ||
      tf.remainingRights[reference.transformation!.stations.single.id] !=
          count * 3 - tf.lineage.records.length)
    invalid();
  final lineage = tf.lineage;
  for (final entry in originals.entries) {
    final cargo = lineage.cargoById[entry.key];
    if (cargo == null || !_advancedSameCargo(cargo, entry.value)) invalid();
  }
  final station = reference.transformation!.stations.single;
  final recipesUsed = <EntityId, int>{};
  for (final record in lineage.records) {
    final recipe = reference.transformation!.recipeById(record.recipeId);
    if (recipe == null ||
        record.recipeVersion != recipe.version ||
        record.stationId != station.id ||
        record.rightCost != 1 ||
        record.retiredGroupIds.isNotEmpty ||
        record.stateVersion > s.version ||
        record.id.value != 'ct/${record.stateVersion}/${record.sequence}' ||
        record.inputIds.length != recipe.inputConditionIds.length ||
        record.outputs.length != recipe.outputs.length)
      invalid();
    recipesUsed.update(recipe.id, (n) => n + 1, ifAbsent: () => 1);
    if (recipesUsed[recipe.id]! > count) invalid();
    for (var i = 0; i < record.inputIds.length; i++) {
      final id = record.inputIds[i], input = originals[id];
      if (input == null ||
          record.sourceAddresses[i] !=
              CargoAddress(CargoLocationKind.activeWagon, sourceWagons[id]!) ||
          record.areaId != sourceAreas[id] ||
          c.matching
                  .evaluateCondition(recipe.inputConditionIds[i], input)
                  .status !=
              CargoMatchStatus.matched)
        invalid();
    }
    for (var i = 0; i < record.outputs.length; i++) {
      final out = record.outputs[i], spec = recipe.outputs[i];
      if (out.id.value != '${record.id.value}/$i' ||
          out.size != spec.size ||
          out.properties != spec.properties ||
          out.sourceWagonId != null)
        invalid();
    }
  }
  for (final output in tf.outputs) {
    final record = lineage.records
        .where((r) => r.outputs.any((x) => x.id == output.cargo.id))
        .firstOrNull;
    if (record == null ||
        output.stationId != record.stationId ||
        output.areaId != record.areaId)
      invalid();
  }
  if (tf.outputs.fold<int>(0, (n, x) => n + x.cargo.capacityUnits) >
      station.outputCapacityUnits)
    invalid();

  final ledger = s.futureMoves, linked = c.linkedCargo;
  if (linked == null ||
      linked.groups.length != groups.length ||
      ledger.cancellationsRemaining != 0 ||
      ledger.operations.length > count ||
      ledger.nextSequence != r.archive.waves + ledger.operations.length)
    invalid();
  final seen = <EntityId>{};
  for (final g in linked.groups) {
    final want = groups[g.id];
    if (want == null ||
        g.initialWagonId != want.initialWagonId ||
        g.rules.colorId != want.rules.colorId ||
        g.rules.categoryId != want.rules.categoryId ||
        g.delayTurns != want.delayTurns ||
        !_advancedSame(
          g.memberIds.map((x) => x.value).toList(),
          want.memberIds.map((x) => x.value).toList(),
        ))
      invalid();
    final op = ledger.operations.where((x) => x.groupId == g.id).firstOrNull;
    if (op == null) {
      if (g.memberIds.any(
        (id) =>
            t.locate(id)?.address !=
            CargoAddress(CargoLocationKind.activeWagon, g.initialWagonId),
      ))
        invalid();
      continue;
    }
    if (!seen.add(op.id) ||
        op.id.value != 'future-${op.sequence}' ||
        op.sequence < r.archive.waves ||
        op.issuedTurn > s.turn ||
        op.completionTurn - op.issuedTurn != 2 ||
        op.areaId != PhysicalAdvancedEndlessProvider._stable('area-b') ||
        !_advancedSame(
          op.members.map((m) => m.cargoId.value).toList(),
          g.memberIds.map((id) => id.value).toList(),
        ) ||
        (op.status != PendingTransferStatus.pending &&
            op.status != PendingTransferStatus.completed) ||
        (op.status == PendingTransferStatus.completed &&
            op.completionTurn > s.turn))
      invalid();
    for (final m in op.members) {
      final original = originals[m.cargoId]!, loc = t.locate(m.cargoId);
      final ship = t.fleet.shipById(m.shipId), res = m.balanceReservation;
      if (loc == null ||
          ship == null ||
          ship.balance == null ||
          res == null ||
          m.source !=
              CargoAddress(CargoLocationKind.activeWagon, g.initialWagonId) ||
          m.areaId != op.areaId ||
          !c.consequence!
              .area(op.areaId!)!
              .loadingPointIds
              .contains(m.pointId) ||
          m.reservedCapacity != original.capacityUnits ||
          m.reservedWeight != original.weight ||
          res.sequence < 0 ||
          res.sequence >= 4 ||
          (!provider.manualBalance &&
              res.region !=
                  _combinedBalancePolicy().loadingOrder[res.sequence]) ||
          (op.status == PendingTransferStatus.pending
              ? loc.address != m.source ||
                    t.fleet.pointForShip(m.shipId)?.id != m.pointId
              : (loc.kind != CargoLocationKind.activeShip &&
                        loc.kind != CargoLocationKind.departedShip) ||
                    loc.address.ownerId != m.shipId ||
                    ship.balance!.loadingSequences[m.cargoId] != res.sequence ||
                    ship.balance!.assignments[m.cargoId] != res.region))
        invalid();
    }
  }
  if (seen.length != ledger.operations.length) invalid();
}
