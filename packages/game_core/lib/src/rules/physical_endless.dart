part of 'game_engine.dart';

/// The complete profile, including region order, is part of physical identity.
bool _samePhysicalProfile(ArenaProfile a, ArenaProfile b) =>
    a.size.width == b.size.width &&
    a.size.height == b.size.height &&
    a.layerLimit == b.layerLimit &&
    a.difficultyKey == b.difficultyKey &&
    a.narrow == b.narrow &&
    a.allowFullyCoveredCargo == b.allowFullyCoveredCargo &&
    jsonEncode([
          for (final r in a.usableRegions) [r.column, r.row, r.width, r.length],
        ]) ==
        jsonEncode([
          for (final r in b.usableRegions) [r.column, r.row, r.width, r.length],
        ]);

bool _samePhysicalCatalog(GameConfiguration a, GameConfiguration b) =>
    jsonEncode(_ordered(_checkpointPolicy(a)['matching'])) ==
    jsonEncode(_ordered(_checkpointPolicy(b)['matching']));

bool _physicalOrdinary(
  GameConfiguration c, {
  bool allowBalance = false,
  bool allowFuture = false,
  bool allowLinked = false,
}) =>
    (allowFuture || c.futureMove == null) &&
    (allowLinked || c.linkedCargo == null) &&
    c.transformation == null &&
    c.consequence == null &&
    (allowBalance || !c.initialTransfer.hasCargoBalance) &&
    c.checkpointPolicy == null &&
    c.departureConditions == null &&
    c.journeyGoal == null &&
    c.outcomeContinuation == null;

/// A portable proof starts in an ordinary finite Journey state, never an
/// Endless session. Run-specific clocks, spent rights and move limits are not
/// reset by admission of a wave. A direct-loading witness must not use them.
GameState physicalEndlessProofState(GameConfiguration batch) {
  if (batch.initialTransfer.yard.physicalIndex != null &&
      (batch.consequence != null || batch.transformation != null)) {
    return _advancedPhysicalProofState(batch);
  }
  if (batch.initialTransfer.yard.physicalIndex == null ||
      !_physicalOrdinary(
        batch,
        allowBalance: true,
        allowFuture: true,
        allowLinked: true,
      )) {
    throw ArgumentError('Physical Endless proof requires supported geometry');
  }
  final configuration = GameConfiguration(
    id: batch.id,
    mode: GameMode.journey,
    initialTransfer: batch.initialTransfer,
    arenaProfile: batch.arenaProfile,
    matchingCatalog: batch.matching.catalog,
    groups: batch.groups,
    futureMove: _physicalProofFuture(batch.futureMove, batch.initialTransfer),
    linkedCargo: _physicalProofLinked(batch.linkedCargo, batch.initialTransfer),
  );
  final ready = GameState.initial(
    sessionId: EntityId('physical-endless-proof-v1'),
    configuration: configuration,
  );
  return const GameEngine()
      .execute(ready, StartGame(sessionId: ready.sessionId))
      .state;
}

void _validatePhysicalBatch(
  GameConfiguration c,
  EndlessConfiguration p,
  SolutionCertificate? proof,
) {
  final t = c.initialTransfer, physical = t.yard.physicalIndex;
  final n = t.yard.remainingCargoCount;
  final profile = c.arenaProfile;
  if (!_physicalOrdinary(
        c,
        allowBalance: p.provider is BalancedPhysicalEndlessContentProvider,
        allowFuture: p.provider is FuturePhysicalEndlessContentProvider,
        allowLinked: p.provider is LinkedPhysicalEndlessContentProvider,
      ) ||
      !_physicalBalancePolicyMatches(t, p, fresh: true) ||
      !_physicalFuturePolicyMatches(c, p) ||
      !_physicalLinkedPolicyMatches(c, p) ||
      physical == null ||
      physical.geometry.hasMystery ||
      profile == null ||
      !_samePhysicalProfile(physical.geometry.profile, profile) ||
      n < 1 ||
      n > p.refillAmount ||
      n > p.activeCargoLimit ||
      t.yard.remainingCapacityUnits > p.arenaCapacityUnits ||
      physical.geometry.placements.length != n ||
      t.cargoIds.length != n ||
      !t.storage.isEmpty ||
      t.fleet.departedShips.isNotEmpty ||
      t.fleet.queue.ships.isNotEmpty ||
      t.fleet.activeShips.isEmpty ||
      t.fleet.activeShips.length > p.queueLimit ||
      t.fleet.activeShips.any(
        (sh) =>
            sh.loadedCargo.isNotEmpty || sh.departureConditionIds.isNotEmpty,
      ) ||
      t.fleet.activeShips.fold<int>(
            0,
            (sum, sh) => sum + sh.capacity.targetUnits,
          ) !=
          t.yard.remainingCapacityUnits ||
      !_physicalSupportedGroups(c, t)) {
    throw ArgumentError('Invalid physical Endless batch');
  }
  if (p.provider is LinkedPhysicalEndlessContentProvider) {
    if (proof == null ||
        proof.levelVersion != 1 ||
        proof.finiteHorizon ||
        proof.steps.length > n * 2 ||
        !_physicalLinkedProofShape(proof, c) ||
        !proof.verify(physicalEndlessProofState(c))) {
      throw ArgumentError(
        'Physical Linked wave requires a group/load/wait proof',
      );
    }
    return;
  }
  // The Future opt-in adds bounded waits, not storage or helper actions.
  if (p.provider is FuturePhysicalEndlessContentProvider) {
    if (proof == null ||
        proof.levelVersion != 1 ||
        proof.finiteHorizon ||
        proof.steps.length > n * 2 ||
        !_physicalFutureProofShape(proof, n) ||
        !proof.verify(physicalEndlessProofState(c))) {
      throw ArgumentError('Physical Future wave requires a load/wait proof');
    }
    return;
  }
  // Ordinary and balance-only waves retain the original direct-load contract.
  if (proof == null ||
      proof.levelVersion != 1 ||
      proof.finiteHorizon ||
      proof.steps.length != n ||
      proof.steps.any((step) {
        final cmd = step['command'];
        if (cmd is! Map || cmd['kind'] != 'transfer') return true;
        final source = cmd['source'], target = cmd['target'];
        return source is! Map ||
            source['kind'] != CargoLocationKind.activeWagon.name ||
            target is! Map ||
            target['kind'] != CargoDestinationKind.ship.name;
      }) ||
      !proof.verify(physicalEndlessProofState(c))) {
    throw ArgumentError('Physical Endless wave requires a direct-load proof');
  }
}

Iterable<EntityId> _physicalWaveIdentities(CargoTransferState t) sync* {
  yield* t.yard.trains.map((train) => train.id);
  yield* t.yard.trains.expand((train) => train.wagons).map((w) => w.id);
  yield* t.allCargo.map((cargo) => cargo.id);
  yield* t.fleet.knownShips.map((ship) => ship.id);
}

void _validatePhysicalEndlessInitial(
  GameConfiguration c,
  EndlessConfiguration p,
) {
  if (p.provider is! PhysicalEndlessContentProvider ||
      p.measure != EndlessRefillMeasure.clearedWave ||
      p.refillThreshold != 0 ||
      p.queueMinimum != 0 ||
      p.allowNewBlockersOnExistingCargo ||
      p.archivePolicy != EndlessArchivePolicy.settledPrefixWaves ||
      p.activeCargoLimit > PhysicalArenaGeometry.maximumPlacements ||
      p.initialPlacements.isNotEmpty ||
      p.checkpointEvery == null ||
      _physicalWaveIdentities(
        c.initialTransfer,
      ).any((id) => RegExp('^endless/${p.seed}/[0-9]+/').hasMatch(id.value))) {
    throw ArgumentError('Unsupported physical Endless policy');
  }
  if (p.provider is PartialPhysicalEndlessContentProvider) {
    _validatePartialPhysicalInitial(c, p);
  }
  if (p.provider is PhysicalAdvancedEndlessProvider) {
    _validateAdvancedPhysicalBatch(c, p, p.initialPhysicalCertificate, -1);
  } else {
    _validatePhysicalBatch(c, p, p.initialPhysicalCertificate);
  }
}

bool _physicalSettled(GameState s) =>
    s.transfer.yard.remainingCargoCount == 0 &&
    s.transfer.storages.every((storage) => storage.isEmpty) &&
    s.transfer.consequence?.cargo.isNotEmpty != true &&
    s.transfer.transformation?.outputs.isNotEmpty != true &&
    s.transfer.fleet.activeShips.isEmpty &&
    s.transfer.fleet.queue.isEmpty &&
    s.futureMoves.pending.isEmpty &&
    _completedIds(s).containsAll(s.configuration.initialCargoIds);

/// Only a settled wave can reuse coordinates. Keep the original state as the
/// failure result: archive and replacement are one private atomic proposal.
(GameState, List<GameEvent>) _refillPhysicalEndless(
  GameState s,
  EndlessConfiguration p,
) {
  if (!_physicalSettled(s)) return (s, const []);
  (GameState, List<GameEvent>) fail(EndlessContentIssue issue) => (
    _runtimeCopy(s, runtime: s.runtime.copy(endlessIssue: issue)),
    [const GameEvent(GameEventKind.endlessContentFailed)],
  );
  try {
    final request = EndlessRequest(
      s,
      p.seed,
      s.runtime.sequence,
      s.runtime.stage,
      true,
      p.queueLimit,
    );
    final wave = p.provider.provide(request);
    if (wave == null) return fail(EndlessContentIssue.unavailable);
    final c = wave.configuration, added = c.initialTransfer;
    if (c.mode != GameMode.journey ||
        c.endless != null ||
        wave.consequence != null ||
        wave.blockers.isNotEmpty ||
        wave.placements.isNotEmpty ||
        c.arenaProfile == null ||
        !_samePhysicalProfile(c.arenaProfile!, s.configuration.arenaProfile!) ||
        !_samePhysicalCatalog(s.configuration, c) ||
        _physicalWaveIdentities(added)
            .any((id) => !id.value.startsWith(request.namespace)) ||
        added.allCargo.any(
          (cargo) =>
              s.configuration.groupStatus(cargo) !=
              CargoGroupStatus.independent,
        )) {
      throw ArgumentError('Incompatible physical Endless wave');
    }
    if (p.provider is PhysicalAdvancedEndlessProvider) {
      _validateAdvancedPhysicalBatch(
        c,
        p,
        wave.physicalCertificate,
        request.sequence,
      );
    } else {
      _validatePhysicalBatch(c, p, wave.physicalCertificate);
    }
    final base = _archiveSettledWaves(s);
    final old = base.transfer;
    if (base.configuration.initialCargoIds.isNotEmpty ||
        old.cargoIds.isNotEmpty ||
        old.fleet.knownShips.isNotEmpty ||
        old.yard.physicalIndex!.geometry.placements.isNotEmpty ||
        base.runtime.waveRoots.isNotEmpty) {
      throw ArgumentError('Physical archive boundary is not empty');
    }
    final flow = const ShipFlow().enqueue(old.fleet, added.fleet.activeShips);
    if (!flow.isSuccess) throw ArgumentError('Invalid physical wave ships');
    final arrivals = const ShipFlow().fillVacancies(flow.fleet);
    final transfer = p.provider is PhysicalAdvancedEndlessProvider
        ? _advancedPhysicalRefill(old, added, arrivals.fleet)
        : CargoTransferState(
            yard: added.yard,
            fleet: arrivals.fleet,
            storage: old.storage,
            remainingRetrievals: old.remainingRetrievals,
          );
    final config = GameConfiguration._flow(
      base.configuration,
      transfer,
      c,
      c.arenaProfile,
    );
    final next = _runtimeCopy(
      base,
      configuration: config,
      transfer: transfer,
      runtime: base.runtime.copy(
        sequence: s.runtime.sequence + 1,
        waveRoots: [c.initialCargoIds],
        hint: null,
        placements: const [],
      ),
      version: s.version + 1,
      barrier: true,
    );
    return (
      next,
      [
        GameEvent(GameEventKind.endlessRefilled, value: added.cargoIds.length),
        for (final a in arrivals.arrivals)
          GameEvent(
            GameEventKind.shipArrived,
            subjectId: a.ship.id,
            ownerId: a.pointId,
          ),
      ],
    );
  } on ArgumentError {
    return fail(EndlessContentIssue.invalidContent);
  } catch (_) {
    return fail(EndlessContentIssue.providerFailed);
  }
}

/// Local save integrity, not an anti-cheat or authentication mechanism. The
/// original content policy is trusted; a checkpoint may not switch geometry
/// modes, grow the catalog, invent extra waves, or change the arena profile.
void _validatePhysicalCheckpoint(GameState s, GameConfiguration trusted) {
  final provider = trusted.endless!.provider;
  if (s.transfer.yard.physicalIndex!.geometry.hasMystery &&
      (provider is! PhysicalAdvancedEndlessProvider ||
          !provider.mysteryCargo)) {
    throw const EndlessSnapshotException('checkpointMysteryPolicy');
  }
  if (provider is PhysicalAdvancedEndlessProvider) {
    if (provider.liveRenewal) {
      _validateAdvancedLiveCheckpoint(s, trusted);
    } else {
      _validateAdvancedPhysicalCheckpoint(s, trusted);
    }
    return;
  }
  if (trusted.endless!.provider is PartialPhysicalEndlessContentProvider) {
    _validatePartialPhysicalCheckpoint(s, trusted);
    return;
  }
  final c = s.configuration, t = s.transfer, r = s.runtime;
  final ids = c.initialCargoIds;
  final geometry = t.yard.physicalIndex!.geometry;
  final p = trusted.endless!;
  if (p.provider is! PhysicalEndlessContentProvider ||
      !_physicalOrdinary(c) ||
      c.arenaProfile == null ||
      !_samePhysicalProfile(c.arenaProfile!, trusted.arenaProfile!) ||
      !_samePhysicalProfile(c.arenaProfile!, geometry.profile) ||
      !_samePhysicalCatalog(c, trusted) ||
      r.placements.isNotEmpty ||
      geometry.placements.length != ids.length ||
      ids.length > p.activeCargoLimit ||
      ids.length > p.refillAmount ||
      r.archive.waves != r.sequence + (ids.isEmpty ? 1 : 0) ||
      !ids.containsAll(geometry.placements.keys) ||
      t.cargoIds.length != ids.length ||
      !ids.containsAll(t.cargoIds) ||
      t.allCargo.any(
        (cargo) => c.groupStatus(cargo) != CargoGroupStatus.independent,
      ) ||
      t.fleet.queue.ships.isNotEmpty ||
      t.fleet.knownShips.length > p.queueLimit ||
      t.fleet.knownShips.length > 3 ||
      s.futureMoves.operations.isNotEmpty ||
      (ids.isEmpty
          ? r.waveRoots.isNotEmpty || t.fleet.knownShips.isNotEmpty
          : r.waveRoots.length != 1 ||
                r.waveRoots.single.length != ids.length ||
                !r.waveRoots.single.containsAll(ids))) {
    throw const EndlessSnapshotException('checkpointPhysicalInvariant');
  }
  // A new wave is always exactly the most recently issued namespace. Initial
  // content has no numeric wave namespace. This prevents resurrecting an old
  // archived identity through an inconsistent local checkpoint.
  if (r.sequence == 0) {
    if (!trusted.initialCargoIds.containsAll(ids) ||
        (ids.isNotEmpty &&
            (ids.length != trusted.initialCargoIds.length ||
                jsonEncode(t.yard.physicalLayoutData) !=
                    jsonEncode(
                      trusted.initialTransfer.yard.physicalLayoutData,
                    )))) {
      throw const EndlessSnapshotException('checkpointPhysicalInitialIds');
    }
  } else if (_physicalWaveIdentities(
    t,
  ).any((id) => !id.value.startsWith('endless/${p.seed}/${r.sequence - 1}/'))) {
    throw const EndlessSnapshotException('checkpointPhysicalNamespace');
  }
}
