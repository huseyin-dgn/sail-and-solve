part of 'game_engine.dart';

/// Opt-in provider contract. V1 delays exactly the layer-one cargo, two turns.
/// All other physical providers keep their original admission policy.
abstract interface class FuturePhysicalEndlessContentProvider
    implements PartialPhysicalEndlessContentProvider {}

FutureMoveConfiguration _physicalFuturePolicy(PhysicalArenaGeometry geometry) =>
    FutureMoveConfiguration(
      enabled: true,
      delays: {
        for (final p in geometry.placements.values)
          if (p.layer == 1) p.cargoId: 2,
      },
      maxPending: 2,
      cancellationLimit: 3,
      cancellationConsumesMove: true,
      balanceReservationOrder: CargoBalanceReservationOrder.issueSequence,
    );

bool _physicalFuturePolicyMatches(GameConfiguration c, EndlessConfiguration p) {
  final f = c.futureMove;
  if (p.provider is! FuturePhysicalEndlessContentProvider) return f == null;
  final geometry = c.initialTransfer.yard.physicalIndex?.geometry;
  if (f == null || geometry == null) return false;
  final expected = _physicalFuturePolicy(geometry);
  return f.enabled &&
      f.maxPending == expected.maxPending &&
      f.cancellationLimit == expected.cancellationLimit &&
      f.cancellationConsumesMove == expected.cancellationConsumesMove &&
      f.balanceReservationOrder == expected.balanceReservationOrder &&
      f.delays.length == expected.delays.length &&
      expected.delays.entries.every((e) => f.delays[e.key] == e.value);
}

/// A finite proof never retrieves cargo already on a ship. The public Journey
/// constructor forbids delay entries for these owners, so strip only those
/// entries in the proof configuration; live policy/ledger are never rewritten.
FutureMoveConfiguration? _physicalProofFuture(
  FutureMoveConfiguration? f,
  CargoTransferState t,
) {
  if (f == null) return null;
  return FutureMoveConfiguration(
    enabled: f.enabled,
    delays: {
      for (final e in f.delays.entries)
        if (t.yard.sourceOf(e.key)?.cargo != null ||
            t.locate(e.key)?.kind == CargoLocationKind.storage)
          e.key: e.value,
    },
    maxPending: f.maxPending,
    cancellationLimit: f.cancellationLimit,
    cancellationConsumesMove: f.cancellationConsumesMove,
    balanceReservationOrder: f.balanceReservationOrder,
  );
}

/// Preserve the old direct witness contract. Future V1 also permits bounded
/// wait-until-next commands, exactly one direct transfer per original cargo.
bool _physicalFutureProofShape(SolutionCertificate proof, int count) {
  var transfers = 0, waits = 0;
  for (final step in proof.steps) {
    final cmd = step['command'];
    if (cmd is! Map) return false;
    if (cmd['kind'] == 'wait' && cmd['next'] == true) {
      waits++;
    } else if (cmd['kind'] == 'transfer') {
      final source = cmd['source'], target = cmd['target'];
      if (source is! Map ||
          source['kind'] != CargoLocationKind.activeWagon.name ||
          target is! Map ||
          target['kind'] != CargoDestinationKind.ship.name) {
        return false;
      }
      transfers++;
    } else {
      return false;
    }
  }
  return transfers == count && waits <= count;
}

bool _physicalFutureLedgerMatches(GameState s, EndlessConfiguration p) {
  if (p.provider is! FuturePhysicalEndlessContentProvider) {
    return s.futureMoves.operations.isEmpty;
  }
  final f = s.configuration.futureMove;
  final ledger = s.futureMoves;
  if (f == null ||
      ledger.cancellationsRemaining < 0 ||
      ledger.cancellationsRemaining > f.cancellationLimit ||
      ledger.pending.length > f.maxPending ||
      ledger.nextSequence < 0)
    return false;
  // Retained completed/cancelled receipts belong to retained geometry. Archive
  // removes only settled-wave receipts and retains monotonic sequence/rights.
  for (final op in ledger.operations) {
    if (op.groupId != null ||
        op.additionalMembers.isNotEmpty ||
        op.areaId != null ||
        op.id.value != 'future-${op.sequence}' ||
        !s.configuration.initialCargoIds.contains(op.cargoId) ||
        f.delayFor(op.cargoId) != 2 ||
        op.completionTurn - op.issuedTurn != 2 ||
        op.issuedTurn > s.turn ||
        (op.status == PendingTransferStatus.pending &&
            (s.transfer.fleet.shipById(op.shipId)?.balance != null) !=
                (op.balanceReservation != null)))
      return false;
  }
  return true;
}

/// Serial direct-load witness: wait for each scheduled cargo before issuing
/// another one. This does not constrain the player's two concurrent reservations.
/// No search frontier, helper, cancel, storage, retrieval or recursive refill.
SolutionCertificate? _physicalFutureWitness(GameConfiguration c) {
  final initial = physicalEndlessProofState(c);
  var state = initial;
  final count = c.initialTransfer.yard.remainingCargoCount;
  if (count < 1 ||
      count > PhysicalRenewalPlanner.maximumRetainedPlacements ||
      state.status != GameSessionStatus.active)
    return null;
  final first = gameStateFingerprint(initial);
  var bytes = first.length * 4;
  final commands = <GameCommand>[];
  final results = <GameCommandResult>[];
  final steps = <Map<String, Object?>>[];
  const engine = GameEngine(), queries = GameQueries();
  while (state.status == GameSessionStatus.active &&
      commands.length < count * 2) {
    GameCommand? command;
    if (state.futureMoves.pending.isNotEmpty) {
      command = WaitFutureMove(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        untilNext: true,
      );
    } else {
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
    }
    if (command == null) return null;
    final result = engine.execute(state, command);
    if (!result.isApplied ||
        result.events.any((e) => e.kind == GameEventKind.futureMoveFailed))
      return null;
    state = result.state;
    final after = gameStateFingerprint(state);
    bytes += after.length * 2 + 2048;
    if (bytes > PhysicalRenewalPlanner.maximumProofBytes) return null;
    commands.add(command);
    results.add(result);
    steps.add({'command': encodeGameCommand(command), 'after': after});
  }
  if (state.status != GameSessionStatus.won ||
      state.futureMoves.pending.isNotEmpty)
    return null;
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
      maxVisited: count * 2 + 1,
      maxExpanded: count * 2,
      maxDepth: count * 2,
      maxBytes: PhysicalRenewalPlanner.maximumProofBytes,
      strategy: SolverStrategy.greedy,
    ),
    optimal: false,
    costs: _certificateCosts(initial, commands, results),
    finiteHorizon: false,
  );
  return _physicalFutureProofShape(proof, count) && proof.verify(initial)
      ? proof
      : null;
}

/// Reuse D2 physical geometry and catalog; re-certify with delays enabled.
class ProceduralFuturePhysicalEndlessProvider
    implements FuturePhysicalEndlessContentProvider {
  const ProceduralFuturePhysicalEndlessProvider();
  @override
  String get id => 'development-physical-future-waves';
  @override
  int get version => 1;
  @override
  int get partialRefillThreshold => 3;
  EndlessWave? waveFor({
    required int seed,
    required int sequence,
    required int stage,
  }) {
    final source = this is BalancedPhysicalEndlessContentProvider
        ? const ProceduralBalancedPhysicalEndlessProvider().waveFor(
            seed: seed,
            sequence: sequence,
            stage: stage,
          )
        : const ProceduralPhysicalEndlessProvider().waveFor(
            seed: seed,
            sequence: sequence,
            stage: stage,
          );
    if (source == null) return null;
    final old = source.configuration;
    final batch = GameConfiguration(
      id: old.id,
      mode: GameMode.journey,
      arenaProfile: old.arenaProfile,
      initialTransfer: old.initialTransfer,
      matchingCatalog: old.matching.catalog,
      groups: old.groups,
      futureMove: _physicalFuturePolicy(
        old.initialTransfer.yard.physicalIndex!.geometry,
      ),
    );
    final proof = _physicalFutureWitness(batch);
    if (proof == null) return null;
    return EndlessWave(
      configuration: batch,
      placements: const [],
      physicalCertificate: proof,
    );
  }

  @override
  EndlessWave? provide(EndlessRequest request) {
    if (!request.cargoRequested ||
        request.shipSlots < 3 ||
        request.sequence < 0)
      return null;
    return waveFor(
      seed: request.seed,
      sequence: request.sequence,
      stage: request.stage,
    );
  }
}

final class ProceduralFutureBalancedPhysicalEndlessProvider
    extends ProceduralFuturePhysicalEndlessProvider
    implements BalancedPhysicalEndlessContentProvider {
  const ProceduralFutureBalancedPhysicalEndlessProvider();
  @override
  String get id => 'development-physical-future-balance-waves';
  @override
  CargoBalanceConfiguration get balancePolicy =>
      const ProceduralBalancedPhysicalEndlessProvider().balancePolicy;
}

/// Separate save identities for normal Future and Future+Balance presets.
abstract final class PhysicalFutureEndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    int journalLimit = 20000,
    int checkpointInterval = 128,
    bool balance = false,
  }) {
    final provider = balance
        ? const ProceduralFutureBalancedPhysicalEndlessProvider()
        : const ProceduralFuturePhysicalEndlessProvider();
    final first = provider.waveFor(seed: seed, sequence: -1, stage: 0);
    if (first == null)
      throw ArgumentError('No certified initial physical Future wave');
    final batch = first.configuration;
    return GameConfiguration(
      id: batch.id,
      mode: GameMode.endless,
      arenaProfile: batch.arenaProfile,
      initialTransfer: batch.initialTransfer,
      matchingCatalog: batch.matching.catalog,
      groups: batch.groups,
      futureMove: batch.futureMove,
      endless: EndlessConfiguration(
        id: balance
            ? 'development-physical-future-balance-endless'
            : 'development-physical-future-endless',
        version: 1,
        seed: seed,
        provider: provider,
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: 24,
        activeCargoLimit: PhysicalRenewalPlanner.maximumRetainedPlacements,
        arenaCapacityUnits: 192,
        queueMinimum: 0,
        queueLimit: 3,
        stages: balance
            ? [
                EndlessStage(id: 'balance-starter', shipped: 0),
                EndlessStage(id: 'balance-dense', shipped: 24),
              ]
            : [
                EndlessStage(id: 'starter', shipped: 0),
                EndlessStage(id: 'easy', shipped: 6),
                EndlessStage(id: 'medium', shipped: 30),
                EndlessStage(id: 'dense', shipped: 84),
              ],
        initialPlacements: const [],
        historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
        maxJournalEntries: journalLimit,
        maxUndoHistory: 8,
        checkpointEvery: checkpointInterval,
        archivePolicy: EndlessArchivePolicy.settledPrefixWaves,
        initialPhysicalCertificate: first.physicalCertificate,
      ),
    );
  }
}
