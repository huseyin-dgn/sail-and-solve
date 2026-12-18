import '../entities/cargo_transfer_state.dart';
import '../entities/entity_id.dart';
import '../entities/linked_cargo.dart';
import '../entities/transformation.dart';
import '../modes/game_mode.dart';
import 'cargo_acceptance.dart';
import 'cargo_accessibility.dart';
import 'cargo_transfers.dart';
import 'game_engine.dart';
import 'ship_flow.dart';

/// Continuation/recovery signals for later mechanics; no help or pending queue
/// is implemented. Supplied checks must be pure, deterministic and authoritative.
enum OutcomeContinuation { none, pending, recoveryAvailable, incomplete }

enum JourneyGoalStatus { satisfied, unsatisfied, incomplete }

typedef OutcomeContinuationCheck = OutcomeContinuation Function(
  GameState state,
);
typedef JourneyGoalCheck = JourneyGoalStatus Function(GameState state);

enum GameOutcomeKind { canContinue, recoveryAvailable, incomplete, won, lost }

enum GameOutcomeReason {
  timeLimitReached,
  legalMoveAvailable,
  allCargoShipped,
  noLegalMoves,
  moveLimitReached,
  evaluationIncomplete,
  inventoryMismatch,
  emptyInventory,
  partialShipCompletionUndetermined,
  departurePending,
  objectiveUndetermined,
  sessionNotActive,
  endlessPolicyUndetermined,
  continuationPending,
  irrecoverableShipBalance,
  remainingCargoUnshippable,
}

/// Counts of immediately legal choices, not future paths or a solvability proof.
/// No Ship, condition ID or matching diagnosis is exposed to the player.
final class GameLegalMoves {
  const GameLegalMoves({
    this.transformations = 0,
    this.stationToShip = 0,
    this.wagonToShip = 0,
    this.wagonToStorage = 0,
    this.storageToShip = 0,
    this.shipToStorage = 0,
    this.linkedGroups = 0,
    this.areaTransfers = 0,
    this.transferPointToShip = 0,
    this.transferPointToStorage = 0,
    this.futureWait = 0,
    this.futureCancel = 0,
    this.isIncomplete = false,
  });
  final int transformations, stationToShip;
  final int wagonToShip;
  final int wagonToStorage;
  final int storageToShip;
  final int shipToStorage;
  final int linkedGroups;
  final int areaTransfers, transferPointToShip, transferPointToStorage;
  final int futureWait, futureCancel;
  final bool isIncomplete;
  int get count =>
      transformations +
      stationToShip +
      wagonToShip +
      wagonToStorage +
      storageToShip +
      shipToStorage +
      linkedGroups +
      areaTransfers +
      transferPointToShip +
      transferPointToStorage +
      futureWait +
      futureCancel;
  bool get hasLegalMove => count > 0;
}

final class GameRecoveryOptions {
  const GameRecoveryOptions({
    this.undo = false,
    this.checkpoint = false,
    this.external = false,
  });
  final bool undo;
  final bool checkpoint;
  final bool external;
  bool get isAvailable => undo || checkpoint || external;
}

/// Safe, immutable report for a future result screen. Shipped means in a
/// departed manifest; loaded on an active ship is a separate remaining metric.
final class GameOutcome {
  const GameOutcome({
    this.physicalCargoCount = 0,
    this.completedGoalCount = 0,
    required this.mode,
    required this.sessionId,
    required this.configurationId,
    required this.kind,
    required this.reason,
    required this.initialCargoCount,
    required this.shippedCargoCount,
    required this.remainingCargoCount,
    required this.activeShipCargoCount,
    required this.departedShipCount,
    required this.movesUsed,
    required this.turn,
    required this.legalMoves,
    required this.recovery,
  });
  final int physicalCargoCount, completedGoalCount;
  final GameMode mode;
  final EntityId sessionId;
  final EntityId configurationId;
  final GameOutcomeKind kind;
  final GameOutcomeReason reason;
  final int initialCargoCount;
  final int shippedCargoCount;
  final int remainingCargoCount;
  final int activeShipCargoCount;
  final int departedShipCount;
  final int movesUsed;
  final int turn;
  final GameLegalMoves legalMoves;
  final GameRecoveryOptions recovery;
  bool get isTerminal =>
      kind == GameOutcomeKind.won || kind == GameOutcomeKind.lost;
}

/// Uses read-only queries and conservative finite-Journey impossibility proofs;
/// never executes trial transfers, advances flows or searches move sequences.
final class GameOutcomeEvaluator {
  const GameOutcomeEvaluator();

  GameOutcomeReason? _finiteImpossibility(GameState state) {
    final config = state.configuration;
    // Renewal, assistance and pending commands may change ownership/resources.
    // Unmodelled policies must never be interpreted as a proof of loss.
    if (state.mode != GameMode.journey ||
        config.endless != null ||
        config.assistance != null ||
        state.futureMoves.pending.isNotEmpty)
      return null;
    final fleet = state.transfer.fleet;
    for (final ship in fleet.activeShips) {
      // Existing assignments survive every load. No command moves cargo within
      // a ship, transforms ship cargo, or grants retrievals without assistance.
      // A full, unbalanced manifest with no retrievals therefore cannot change.
      // Every live root must depart, so this manifest is mandatory for Journey.
      if (ship.remainingCapacity == 0 &&
          ship.balance?.isBalanced == false &&
          state.transfer.remainingRetrievals == 0 &&
          const ShipFlow()
                  .readiness(
                    fleet,
                    ship.id,
                    conditions: config.departureConditions,
                  )
                  .issue ==
              ShipReadinessIssue.cargoUnbalanced) {
        return GameOutcomeReason.irrecoverableShipBalance;
      }
    }

    // Once ALL wagons (including not-yet-arrived ones) are empty, no supported
    // transfer route can put cargo back into a wagon. If every recipe requires
    // wagon inputs, transformations are permanently unreachable, not merely
    // unavailable in this area/turn. Other recipe sources deliberately defer.
    final transformations = config.transformation;
    if (transformations?.enabled != true ||
        state.transfer.yard.remainingCargoCount != 0 ||
        transformations!.recipes.any(
          (r) =>
              r.sources.length != 1 ||
              !r.sources.contains(TransformationSource.activeWagon),
        ))
      return null;
    final possibleShips = [...fleet.activeShips, ...fleet.queue.ships];
    if (possibleShips.isEmpty) return null;
    for (final cargo in state.transfer.allCargo) {
      final source = state.transfer.locate(cargo.id)!;
      if (source.kind == CargoLocationKind.departedShip ||
          source.kind == CargoLocationKind.activeShip)
        continue;
      // Matching depends only on immutable cargo properties and ship rules.
      // Ignore capacity, accessibility, areas, FIFO/LIFO and all current loads:
      // this gives the player MORE options, so rejection by every active and
      // queued ship is a permanent obstruction. Unknown matching is not proof.
      if (possibleShips.every(
        (ship) =>
            config.matching.check(ship, cargo) ==
            CargoMatchingDecision.rejected,
      )) {
        return GameOutcomeReason.remainingCargoUnshippable;
      }
    }
    return null;
  }

  GameLegalMoves legalMoves(GameState state) {
    final base = _baseLegalMoves(state);
    if (state.status != GameSessionStatus.active ||
        state.configuration.transformation?.enabled != true)
      return base;
    final transformations = const GameEngine().transformationOptions(state);
    var outputLoads = 0;
    if (!state.moveLimitReached) {
      for (final output in state.transfer.transformation!.outputs) {
        final options = state.configuration
            .transfersFor(state)
            .options(state.transfer, output.cargo.id, areaId: output.areaId);
        outputLoads += options.targets?.validTargets.length ?? 0;
      }
    }
    return GameLegalMoves(
      transformations: transformations.choices.length,
      stationToShip: outputLoads,
      wagonToShip: base.wagonToShip,
      wagonToStorage: base.wagonToStorage,
      storageToShip: base.storageToShip,
      shipToStorage: base.shipToStorage,
      linkedGroups: base.linkedGroups,
      areaTransfers: base.areaTransfers,
      transferPointToShip: base.transferPointToShip,
      transferPointToStorage: base.transferPointToStorage,
      futureWait: base.futureWait,
      futureCancel: base.futureCancel,
      isIncomplete: base.isIncomplete || transformations.isIncomplete,
    );
  }

  GameLegalMoves _baseLegalMoves(GameState state) {
    if (state.status != GameSessionStatus.active) return const GameLegalMoves();
    if (state.configuration.consequence?.enabled == true)
      return _areaLegalMoves(state);
    var wagonShip = 0;
    var wagonStorage = 0;
    var storageShip = 0;
    var retrieval = 0;
    final linked = _linkedLegalMoves(state);
    var incomplete = linked.$2;
    final transfers = state.configuration.transfersFor(state);
    void inspect(EntityId id, {bool storage = false}) {
      if (state.configuration.linkedCargo?.groupFor(id) != null) return;
      final options = transfers.options(state.transfer, id);
      switch (options.decision) {
        case CargoMoveDecision.automaticShip || CargoMoveDecision.shipChoice:
          final count = options.targets!.validTargets.length;
          if (storage) {
            storageShip += count;
          } else {
            wagonShip += count;
          }
        case CargoMoveDecision.storageConfirmation:
          wagonStorage++;
        case CargoMoveDecision.retrieval:
          retrieval++;
        case CargoMoveDecision.incomplete:
          incomplete = true;
        case CargoMoveDecision.invalid:
          // Unsupported group mechanics and invalid data cannot prove deadlock.
          if (options.issue == CargoTransferIssue.linkedCargoUnsupported ||
              options.issue == CargoTransferIssue.linkedCargoNotRetrievable ||
              options.issue == CargoTransferIssue.globalIntegrity)
            incomplete = true;
        case CargoMoveDecision.noOption:
          break;
      }
    }

    for (final source in const CargoAccessibility().accessibleCargo(
      state.transfer.yard,
    )) {
      inspect(source.cargoId);
    }
    final top = state.transfer.storage.top;
    if (top != null) inspect(top.id, storage: true);
    // Retrieval does not consult ship acceptance. CargoTransfers applies the
    // separate retrieval allowance, group guard and storage capacity.
    for (final ship in state.transfer.fleet.activeShips) {
      for (final cargo in ship.loadedCargo) {
        inspect(cargo.id);
      }
    }
    return GameLegalMoves(
      linkedGroups: linked.$1,
      wagonToShip: state.moveLimitReached ? 0 : wagonShip,
      wagonToStorage: state.moveLimitReached ? 0 : wagonStorage,
      storageToShip: state.moveLimitReached ? 0 : storageShip,
      shipToStorage: state.moveLimitReached ? 0 : retrieval,
      futureWait:
          state.futureMoves.pending.isNotEmpty && !state.moveLimitReached
          ? 1
          : 0,
      futureCancel:
          state.futureMoves.cancellationsRemaining > 0 &&
              state.configuration.futureMove?.cancellationConsumesMove !=
                  null &&
              (state.configuration.futureMove!.cancellationConsumesMove ==
                      false ||
                  !state.moveLimitReached)
          ? state.futureMoves.pending.length
          : 0,
      isIncomplete: incomplete,
    );
  }

  GameLegalMoves _areaLegalMoves(GameState state) {
    final transfers = state.configuration.transfersFor(state);
    var wagonShip = 0, wagonStorage = 0, storageShip = 0, retrieval = 0;
    var areaTransfers = 0, pointShip = 0, pointStorage = 0;
    final linked = _linkedLegalMoves(state);
    var incomplete =
        linked.$2 || state.configuration.consequence!.hasUnresolvedPolicy;
    for (final cargo in state.transfer.allCargo) {
      if (state.configuration.linkedCargo?.groupFor(cargo.id) != null) continue;
      final source = state.transfer.locate(cargo.id)!;
      if (source.kind == CargoLocationKind.stationOutput) continue;
      if (!source.isActive ||
          !source.isAccessible ||
          state.futureMoves.isLocked(cargo.id))
        continue;
      for (final area in transfers.sourceAreas(state.transfer, source)) {
        final options = transfers.options(
          state.transfer,
          cargo.id,
          areaId: area.id,
        );
        final cost = transfers.costFor(
          state.transfer,
          CargoTransferCommand(
            cargoId: cargo.id,
            source: source.address,
            destination: const CargoDestination.ship(),
            areaId: area.id,
          ),
        );
        if (cost != null && (!state.moveLimitReached || !cost.consumeMove)) {
          switch (options.decision) {
            case CargoMoveDecision.automaticShip ||
                CargoMoveDecision.shipChoice:
              final count = options.targets!.validTargets.length;
              if (source.kind == CargoLocationKind.storage)
                storageShip += count;
              else if (source.kind == CargoLocationKind.transferPoint)
                pointShip += count;
              else
                wagonShip += count;
            case CargoMoveDecision.storageConfirmation:
              if (source.kind == CargoLocationKind.transferPoint)
                pointStorage++;
              else
                wagonStorage++;
            case CargoMoveDecision.retrieval:
              retrieval++;
            case CargoMoveDecision.incomplete:
              incomplete = true;
            case CargoMoveDecision.invalid:
              if (options.issue == CargoTransferIssue.linkedCargoUnsupported ||
                  options.issue == CargoTransferIssue.globalIntegrity ||
                  options.issue == CargoTransferIssue.areaPolicyRequired)
                incomplete = true;
            case CargoMoveDecision.noOption:
              break;
          }
        }
        final crossings = transfers.areaOptions(
          state.transfer,
          cargo.id,
          areaId: area.id,
        );
        incomplete = incomplete || crossings.isIncomplete;
        areaTransfers += crossings.targets
            .where(
              (t) =>
                  !state.moveLimitReached ||
                  state.configuration.consequence!
                          .point(t.pointId)!
                          .cost!
                          .consumeMove ==
                      false,
            )
            .length;
      }
    }
    return GameLegalMoves(
      linkedGroups: linked.$1,
      wagonToShip: wagonShip,
      wagonToStorage: wagonStorage,
      storageToShip: storageShip,
      shipToStorage: retrieval,
      areaTransfers: areaTransfers,
      transferPointToShip: pointShip,
      transferPointToStorage: pointStorage,
      futureWait:
          state.futureMoves.pending.isNotEmpty && !state.moveLimitReached
          ? 1
          : 0,
      futureCancel:
          state.futureMoves.cancellationsRemaining > 0 &&
              state.configuration.futureMove?.cancellationConsumesMove !=
                  null &&
              (state.configuration.futureMove!.cancellationConsumesMove ==
                      false ||
                  !state.moveLimitReached)
          ? state.futureMoves.pending.length
          : 0,
      isIncomplete: incomplete,
    );
  }

  (int, bool) _linkedLegalMoves(GameState state) {
    var count = 0, incomplete = false;
    for (final group
        in state.configuration.linkedCargo?.groups ?? <LinkedCargoGroup>[]) {
      final options = state.configuration
          .transfersFor(state)
          .groupOptions(state.transfer, group.id);
      if (options.canMove &&
          (!state.moveLimitReached ||
              state.configuration.linkedCargo!.cost!.consumeMove == false)) {
        count += options.distributions.length;
      }
      if (options.decision == LinkedCargoDecision.incomplete) incomplete = true;
    }
    return (count, incomplete);
  }

  GameOutcome evaluate(GameState state) {
    if (state.isTerminal && state.outcome != null) return state.outcome!;
    final initial = state.configuration.initialCargoIds;
    final actual = <EntityId>{};
    var duplicate = false;
    for (final cargo in state.transfer.allCargo) {
      if (!actual.add(cargo.id)) duplicate = true;
    }
    final expected = state.transfer.transformation?.lineage.liveIds ?? initial;
    final shipped = <EntityId>{
      for (final ship in state.transfer.fleet.departedShips)
        for (final cargo in ship.loadedCargo)
          if (expected.contains(cargo.id)) cargo.id,
    };
    final loaded = state.transfer.fleet.activeShips.fold<int>(
      0,
      (count, ship) =>
          count + ship.loadedCargo.where((c) => expected.contains(c.id)).length,
    );
    final completed =
        state.transfer.transformation?.lineage.completedRoots(shipped) ??
        shipped;
    GameOutcome report(
      GameOutcomeKind kind,
      GameOutcomeReason reason, {
      GameLegalMoves moves = const GameLegalMoves(),
      GameRecoveryOptions recovery = const GameRecoveryOptions(),
    }) => GameOutcome(
      mode: state.mode,
      sessionId: state.sessionId,
      configurationId: state.configuration.id,
      kind: kind,
      reason: reason,
      physicalCargoCount: expected.length + state.runtime.archive.shipped,
      completedGoalCount: completed.length + state.runtime.archive.goals,
      initialCargoCount: initial.length + state.runtime.archive.goals,
      shippedCargoCount: shipped.length + state.runtime.archive.shipped,
      remainingCargoCount: expected.length - shipped.length,
      activeShipCargoCount: loaded,
      departedShipCount:
          state.transfer.fleet.departedShips.length +
          state.runtime.archive.ships,
      movesUsed: state.movesUsed,
      turn: state.turn,
      legalMoves: moves,
      recovery: recovery,
    );
    if (duplicate ||
        actual.length != expected.length ||
        !actual.containsAll(expected) ||
        (state.transfer.transformation != null &&
            (state.transfer.transformation!.lineage.initialIds.length !=
                    initial.length ||
                !state.transfer.transformation!.lineage.initialIds.containsAll(
                  initial,
                ))))
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.inventoryMismatch,
      );
    if (state.status != GameSessionStatus.active)
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.sessionNotActive,
      );
    final deadline = state.configuration.timePolicy?.limitMilliseconds == null
        ? null
        : state.configuration.timePolicy!.limitMilliseconds! +
              state.runtime.extraMilliseconds;
    if (deadline != null && state.activeElapsedMilliseconds > deadline)
      return report(GameOutcomeKind.lost, GameOutcomeReason.timeLimitReached);
    final continuation =
        state.configuration.outcomeContinuation?.call(state) ??
        OutcomeContinuation.none;
    final allShipped = initial.isNotEmpty && completed.length == initial.length;
    final goal = state.mode == GameMode.journey
        ? state.configuration.journeyGoal?.call(state) ??
              JourneyGoalStatus.satisfied
        : JourneyGoalStatus.satisfied;
    if (state.mode == GameMode.journey && allShipped) {
      if (goal == JourneyGoalStatus.satisfied &&
          (continuation == OutcomeContinuation.none ||
              continuation == OutcomeContinuation.recoveryAvailable))
        return report(GameOutcomeKind.won, GameOutcomeReason.allCargoShipped);
      return report(
        GameOutcomeKind.incomplete,
        continuation == OutcomeContinuation.pending
            ? GameOutcomeReason.continuationPending
            : GameOutcomeReason.objectiveUndetermined,
      );
    }
    if (state.configuration.endless != null &&
        state.runtime.endlessIssue != null) {
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.evaluationIncomplete,
      );
    }
    final moves = legalMoves(state);
    const engine = GameEngine();
    final checkpoint = state.checkpoint;
    final recovery = GameRecoveryOptions(
      undo: engine.undoIssue(state) == null,
      checkpoint:
          checkpoint != null &&
          engine.checkpointRecoveryIssue(state, checkpoint) == null,
      external:
          continuation == OutcomeContinuation.recoveryAvailable ||
          (!moves.hasLegalMove && const AssistanceQueries().hasRecovery(state)),
    );
    if (!recovery.isAvailable &&
        !moves.isIncomplete &&
        goal != JourneyGoalStatus.incomplete &&
        continuation == OutcomeContinuation.none) {
      final impossible = _finiteImpossibility(state);
      if (impossible != null) {
        return report(GameOutcomeKind.lost, impossible, moves: moves);
      }
    }
    if (moves.hasLegalMove)
      return report(
        GameOutcomeKind.canContinue,
        GameOutcomeReason.legalMoveAvailable,
        moves: moves,
        recovery: recovery,
      );
    final blockedReason = state.moveLimitReached
        ? GameOutcomeReason.moveLimitReached
        : GameOutcomeReason.noLegalMoves;
    if (recovery.isAvailable)
      return report(
        GameOutcomeKind.recoveryAvailable,
        blockedReason,
        moves: moves,
        recovery: recovery,
      );
    if (continuation == OutcomeContinuation.pending)
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.continuationPending,
        moves: moves,
      );
    if (moves.isIncomplete ||
        goal == JourneyGoalStatus.incomplete ||
        continuation == OutcomeContinuation.incomplete)
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.evaluationIncomplete,
        moves: moves,
      );
    if (initial.isEmpty)
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.emptyInventory,
        moves: moves,
      );
    if (state.mode == GameMode.endless && state.configuration.endless != null)
      return report(GameOutcomeKind.lost, blockedReason, moves: moves);
    if (state.mode == GameMode.endless)
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.endlessPolicyUndetermined,
        moves: moves,
      );
    for (final ship in state.transfer.fleet.activeShips) {
      final readiness = const ShipFlow().readiness(
        state.transfer.fleet,
        ship.id,
        conditions: state.configuration.departureConditions,
      );
      if (readiness.readiness != ShipReadiness.notReady)
        return report(
          GameOutcomeKind.incomplete,
          GameOutcomeReason.departurePending,
          moves: moves,
        );
    }
    // All remaining cargo loaded but not departed: the final partial-ship
    // completion policy is unresolved. Never invent departure or completion.
    if (loaded == expected.length - shipped.length)
      return report(
        GameOutcomeKind.incomplete,
        GameOutcomeReason.partialShipCompletionUndetermined,
        moves: moves,
      );
    return report(GameOutcomeKind.lost, blockedReason, moves: moves);
  }
}
