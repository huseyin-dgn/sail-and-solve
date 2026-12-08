import 'dart:convert';

import '../entities/arena_profile.dart';
import '../entities/cargo_balance.dart';
import '../entities/cargo_collection.dart';
import '../entities/cargo_container.dart';
import '../entities/cargo_transfer_state.dart';
import '../entities/consequence.dart';
import '../entities/entity_id.dart';
import '../entities/future_move.dart';
import '../entities/game_time.dart';
import '../entities/grid.dart';
import '../entities/journey.dart';
import '../entities/journey_stars.dart';
import '../entities/linked_cargo.dart';
import '../entities/matching_rules.dart';
import '../entities/physical_access.dart';
import '../entities/physical_arena.dart';
import '../entities/physical_layout_codec.dart';
import '../entities/ship.dart';
import '../entities/ship_fleet.dart';
import '../entities/ship_queue.dart';
import '../entities/temporary_storage.dart';
import '../entities/train.dart';
import '../entities/train_yard.dart';
import '../entities/transformation.dart';
import '../modes/game_mode.dart';
import 'cargo_accessibility.dart';
import 'cargo_matching.dart';
import 'cargo_transfers.dart';
import 'game_outcome.dart';
import 'game_queries.dart';
import 'physical_level_generator.dart' show ProceduralPhysicalEndlessProvider;
import 'ship_flow.dart';
import 'storage_flow.dart';
import 'train_flow.dart';

part 'endless_engine.dart';
part 'assistance_engine.dart';
part 'session_snapshot.dart';
part 'solver_engine.dart';
part 'level_generator.dart';
part 'state_checkpoint.dart';
part 'endless_archive.dart';
part 'physical_endless.dart';
part 'physical_partial_renewal.dart';
part 'physical_renewal_planner.dart';
part 'physical_balance_endless.dart';
part 'physical_future_endless.dart';
part 'physical_linked_endless.dart';
part 'physical_advanced_endless.dart';
part 'physical_advanced_procedural.dart';
part 'physical_advanced_renewal_preview.dart';
part 'physical_advanced_live_renewal.dart';
part 'physical_flow_mystery_development.dart';
part 'future_move_engine.dart';
part 'linked_cargo_engine.dart';
part 'transformation_engine.dart';

enum GameConfigurationIssue {
  unsupportedTimePolicy,
  invalidFutureMove,
  invalidMoveLimit,
  invalidUndoLimit,
  invalidShipRules,
  invalidCargoIdentity,
  invalidLoadedCargo,
  unsupportedCargoBalanceCombination,
  cargoBalanceReservationPolicyRequired,
}

final class GameConfigurationException extends ArgumentError {
  GameConfigurationException(this.issue, {this.matchingIssue})
    : super(issue.name);
  final GameConfigurationIssue issue;
  final CargoMatchIssue? matchingIssue;
}

/// Immutable level/session input. Existing train/ship/storage configuration stays
/// exclusively in initialTransfer. Policies must remain pure and deterministic.
final class GameConfiguration {
  GameConfiguration({
    required this.id,
    required this.mode,
    required CargoTransferState initialTransfer,
    CargoBalanceConfiguration? cargoBalance,
    required MatchingCatalog matchingCatalog,
    this.endless,
    this.assistance,
    this.arenaProfile,
    this.timePolicy,
    this.transformation,
    this.futureMove,
    this.linkedCargo,
    this.moveLimit,
    this.undoLimit = 0,
    this.checkpointPolicy,
    this.groups,
    this.departureConditions,
    this.journeyGoal,
    this.outcomeContinuation,
    // Internal authoring capability; never read from content or a save.
    Object? advancedMysteryPermit,
  }) : initialTransfer = _withTransformation(
         _withCargoBalance(initialTransfer, cargoBalance),
         transformation,
         CargoMatchingEngine(matchingCatalog),
       ),
       matching = CargoMatchingEngine(matchingCatalog),
       initialCargoIds = initialTransfer.cargoIds {
    if (this.initialTransfer.yard.physicalIndex != null &&
        mode != GameMode.journey &&
        (mode != GameMode.endless ||
            endless?.provider is! PhysicalEndlessContentProvider)) {
      throw ArgumentError('Physical mode requires a supported policy');
    }
    if (endless != null && mode != GameMode.endless)
      throw ArgumentError("Endless policy requires Endless mode");
    // Arbitrary policy combinations remain rejected. The authored advanced
    // provider opts in through an internal capability, not a save field.
    final mysteryProvider = endless?.provider;
    final certifiedAdvancedMystery =
        identical(advancedMysteryPermit, _advancedMysteryPermit) &&
        assistance == null &&
        (endless == null ||
            mysteryProvider is PhysicalAdvancedEndlessProvider &&
                mysteryProvider.mysteryCargo);
    if (this.initialTransfer.yard.physicalIndex?.geometry.hasMystery == true &&
        (mode != GameMode.journey ||
            endless != null ||
            futureMove != null ||
            linkedCargo != null ||
            transformation != null ||
            this.initialTransfer.consequence != null ||
            this.initialTransfer.hasCargoBalance ||
            assistance != null) &&
        !certifiedAdvancedMystery) {
      throw ArgumentError('Mystery requires ordinary physical Journey');
    }
    endless?.validate(this);
    if (timePolicy != null && mode != GameMode.journey && endless == null)
      throw GameConfigurationException(
        GameConfigurationIssue.unsupportedTimePolicy,
      );
    if (this.initialTransfer.hasCargoBalance &&
        futureMove?.enabled == true &&
        futureMove?.balanceReservationOrder == null)
      throw GameConfigurationException(
        GameConfigurationIssue.cargoBalanceReservationPolicyRequired,
      );
    linkedCargo?.validate(initialTransfer, futureMove);
    if (futureMove != null &&
        futureMove!.delays.keys.any((id) {
          final location = initialTransfer.locate(id);
          return location == null ||
              (location.kind != CargoLocationKind.activeWagon &&
                  location.kind != CargoLocationKind.notArrivedWagon &&
                  location.kind != CargoLocationKind.storage &&
                  location.kind != CargoLocationKind.transferPoint);
        }))
      throw GameConfigurationException(
        GameConfigurationIssue.invalidFutureMove,
      );
    if (moveLimit != null && moveLimit! <= 0)
      throw GameConfigurationException(GameConfigurationIssue.invalidMoveLimit);
    if (undoLimit < 0)
      throw GameConfigurationException(GameConfigurationIssue.invalidUndoLimit);
    for (final ship in initialTransfer.fleet.knownShips) {
      final issue = matching.validateShip(ship);
      if (issue != null)
        throw GameConfigurationException(
          GameConfigurationIssue.invalidShipRules,
          matchingIssue: issue,
        );
    }
    for (final cargo in initialTransfer.allCargo) {
      final issues = matching.validateCargoIdentities(cargo);
      if (issues.isNotEmpty)
        throw GameConfigurationException(
          GameConfigurationIssue.invalidCargoIdentity,
          matchingIssue: issues.first,
        );
    }
    for (final ship in initialTransfer.fleet.knownShips) {
      for (final cargo in ship.loadedCargo) {
        final result = matching.evaluate(ship, cargo);
        if (result.status != CargoMatchStatus.matched)
          throw GameConfigurationException(
            GameConfigurationIssue.invalidLoadedCargo,
            matchingIssue: result.issues.firstOrNull,
          );
      }
    }
  }
  GameConfiguration._flow(
    GameConfiguration old,
    CargoTransferState transfer,
    GameConfiguration added,
    ArenaProfile? profile,
  ) : id = old.id,
      mode = old.mode,
      initialTransfer = transfer,
      initialCargoIds = Set.unmodifiable({
        ...old.initialCargoIds,
        ...added.initialCargoIds,
      }),
      endless = old.endless,
      assistance = old.assistance,
      arenaProfile = profile,
      matching = CargoMatchingEngine(
        _mergeCatalog(old.matching.catalog, added.matching.catalog),
      ),
      timePolicy = old.timePolicy,
      moveLimit = old.moveLimit,
      undoLimit = old.undoLimit,
      checkpointPolicy = old.checkpointPolicy,
      groups = old.groups,
      departureConditions = old.departureConditions,
      journeyGoal = old.journeyGoal,
      outcomeContinuation = old.outcomeContinuation,
      futureMove = _mergeFuture(old.futureMove, added.futureMove),
      linkedCargo = _mergeLinked(old.linkedCargo, added.linkedCargo),
      transformation = _mergeTransformation(
        old.transformation,
        added.transformation,
      );

  GameConfiguration._provider(
    GameConfiguration old,
    EndlessConfiguration policy,
  ) : id = old.id,
      mode = old.mode,
      initialTransfer = old.initialTransfer,
      initialCargoIds = old.initialCargoIds,
      endless = policy,
      assistance = old.assistance,
      arenaProfile = old.arenaProfile,
      matching = old.matching,
      timePolicy = old.timePolicy,
      moveLimit = old.moveLimit,
      undoLimit = old.undoLimit,
      checkpointPolicy = old.checkpointPolicy,
      groups = old.groups,
      departureConditions = old.departureConditions,
      journeyGoal = old.journeyGoal,
      outcomeContinuation = old.outcomeContinuation,
      futureMove = old.futureMove,
      linkedCargo = old.linkedCargo,
      transformation = old.transformation;

  GameConfiguration._checkpoint(
    GameConfiguration trusted, {
    required this.initialTransfer,
    required this.initialCargoIds,
    required this.arenaProfile,
    required this.matching,
    required this.futureMove,
    required this.linkedCargo,
    required this.transformation,
    bool finiteRenewalProof = false,
  }) : id = trusted.id,
       mode = finiteRenewalProof ? GameMode.journey : trusted.mode,
       endless = finiteRenewalProof ? null : trusted.endless,
       assistance = trusted.assistance,
       timePolicy = trusted.timePolicy,
       moveLimit = trusted.moveLimit,
       undoLimit = trusted.undoLimit,
       checkpointPolicy = trusted.checkpointPolicy,
       groups = trusted.groups,
       departureConditions = trusted.departureConditions,
       journeyGoal = trusted.journeyGoal,
       outcomeContinuation = trusted.outcomeContinuation;

  ConsequenceConfiguration? get consequence =>
      initialTransfer.consequence?.configuration;
  final EndlessConfiguration? endless;
  final AssistancePolicy? assistance;
  final ArenaProfile? arenaProfile;
  final GameTimePolicy? timePolicy;
  final TransformationConfiguration? transformation;
  final LinkedCargoConfiguration? linkedCargo;
  final FutureMoveConfiguration? futureMove;
  final EntityId id;
  final GameMode mode;
  final CargoTransferState initialTransfer;
  final Set<EntityId> initialCargoIds;
  final JourneyGoalCheck? journeyGoal;
  final OutcomeContinuationCheck? outcomeContinuation;
  final int? moveLimit;

  /// Omitted allowance grants no undo; no production allowance is assumed.
  final int undoLimit;
  final CheckpointPolicy? checkpointPolicy;
  final CargoMatchingEngine matching;
  final CargoGroupCheck? groups;
  final ShipDepartureCheck? departureConditions;
  CargoGroupStatus groupStatus(CargoContainer cargo) =>
      transformation?.enabled == true && cargo.id.value.startsWith('ct/')
      ? CargoGroupStatus.independent
      : linkedCargo?.groupFor(cargo.id) != null
      ? CargoGroupStatus.linked
      : groups?.call(cargo) ?? CargoGroupStatus.unknown;
  CargoTransfers transfersFor(
    GameState state, {
    bool deferShipDepartures = false,
    Map<EntityId, CargoBalanceReservation> completingBalanceReservations =
        const {},
  }) => CargoTransfers(
    matching: matching.check,
    groups: groupStatus,
    linked: linkedCargo,
    departureConditions: departureConditions,
    futureConfiguration: futureMove,
    futureState: state.futureMoves,
    deferShipDepartures: deferShipDepartures,
    completingBalanceReservations: completingBalanceReservations,
  );
  CargoTransfers get transfers => CargoTransfers(
    matching: matching.check,
    groups: groupStatus,
    linked: linkedCargo,
    departureConditions: departureConditions,
  );
}

/// The level default covers every authored ship, including FIFO replacements.
CargoTransferState _withCargoBalance(
  CargoTransferState transfer,
  CargoBalanceConfiguration? configuration,
) {
  if (configuration == null) return transfer;
  return CargoTransferState(
    yard: transfer.yard,
    storage: transfer.storage,
    remainingRetrievals: transfer.remainingRetrievals,
    consequence: transfer.consequence,
    transformation: transfer.transformation,
    fleet: ShipFleet(
      loadingPoints: transfer.fleet.loadingPoints.map(
        (point) => point.withShip(point.ship?.withCargoBalance(configuration)),
      ),
      queue: ShipQueue(
        ships: transfer.fleet.queue.ships.map(
          (ship) => ship.withCargoBalance(configuration),
        ),
      ),
      departedShips: transfer.fleet.departedShips.map(
        (ship) => ship.withCargoBalance(configuration),
      ),
    ),
  );
}

enum GameSessionStatus { ready, active, paused, won, lost }

/// Only GameEngine can construct a successor. No public counter/owner copyWith.
final class GameState {
  GameState.initial({required this.sessionId, required this.configuration})
    : runtime = const SessionRuntime(),
      futureMoves = FutureMoveState(
        cancellationsRemaining:
            configuration.futureMove?.cancellationLimit ?? 0,
      ),
      transfer = configuration.initialTransfer,
      status = GameSessionStatus.ready,
      activeElapsedMilliseconds = 0,
      turn = 0,
      movesUsed = 0,
      version = 0,
      undoRemaining = configuration.undoLimit,
      history = null,
      undoBarrierVersion = null,
      checkpoint = null,
      checkpointRestoresUsed = 0,
      _lineage = Object(),
      _requiresTransferVersion = false,
      outcome = null;
  const GameState._({
    this.runtime = const SessionRuntime(),
    required this.activeElapsedMilliseconds,
    this.outcome,
    required this.sessionId,
    required this.configuration,
    required this.transfer,
    required this.futureMoves,
    required this.status,
    required this.turn,
    required this.movesUsed,
    required this.version,
    required this.undoRemaining,
    required this.history,
    required this.undoBarrierVersion,
    required this.checkpoint,
    required this.checkpointRestoresUsed,
    required Object lineage,
    required bool requiresTransferVersion,
  }) : _lineage = lineage,
       _requiresTransferVersion = requiresTransferVersion;
  final SessionRuntime runtime;
  final EntityId sessionId;
  final GameConfiguration configuration;
  final CargoTransferState transfer;
  final FutureMoveState futureMoves;
  final GameSessionStatus status;
  final int activeElapsedMilliseconds;
  int? get remainingMilliseconds =>
      configuration.timePolicy?.limitMilliseconds == null
      ? null
      : (configuration.timePolicy!.limitMilliseconds! +
                runtime.extraMilliseconds -
                activeElapsedMilliseconds)
            .clamp(
              0,
              configuration.timePolicy!.limitMilliseconds! +
                  runtime.extraMilliseconds,
            );
  final int turn;
  final int movesUsed;
  final int version;
  final GameOutcome? outcome;
  bool get isTerminal =>
      status == GameSessionStatus.won || status == GameSessionStatus.lost;
  final int undoRemaining;
  final UndoHistoryEntry? history;
  final int? undoBarrierVersion;
  final GameCheckpoint? checkpoint;
  final int checkpointRestoresUsed;
  final Object _lineage;
  final bool _requiresTransferVersion;
  int get historyLength => history?.length ?? 0;
  GameMode get mode => configuration.mode;
  int? get movesRemaining => configuration.moveLimit == null
      ? null
      : (configuration.moveLimit! + runtime.extraMoves - movesUsed).clamp(
          0,
          configuration.moveLimit! + runtime.extraMoves,
        );
  bool get moveLimitReached => movesRemaining == 0;
}

/// Persistent stack: one node per reversible move, sharing the exact prior state.
/// Constructors are private so callers cannot inject snapshots or forged history.
final class UndoHistoryEntry {
  UndoHistoryEntry._(
    this.before,
    this.command,
    this.result, {
    this.moveCost = 1,
    this.turnCost = 1,
    this.transformation,
  }) : length = before.historyLength + 1;
  final GameState before;
  final GameCommand command;
  final CargoTransferResult? result;
  final TransformationResult? transformation;
  final int length;
  final int moveCost, turnCost;
}

/// Explicit integration policy, not a default checkpoint economy. The validator
/// must settle external move/time constraints; null denies restoration. Its cost
/// cannot discount the ordinary undo rights needed to rewind these moves.
final class CheckpointPolicy {
  CheckpointPolicy({required this.restoreLimit, required this.authorize}) {
    if (restoreLimit < 0)
      throw ArgumentError.value(restoreLimit, 'restoreLimit');
  }
  final int restoreLimit;
  final int? Function(GameState current, GameCheckpoint checkpoint, int moves)
  authorize;
}

/// Opaque, session-local capability. No public constructor or serialization.
final class GameCheckpoint {
  const GameCheckpoint._(this.snapshot);
  final GameState snapshot;
  EntityId get sessionId => snapshot.sessionId;
  EntityId get configurationId => snapshot.configuration.id;
}

sealed class GameCommand {
  const GameCommand({required this.sessionId, this.expectedVersion});
  final EntityId sessionId;
  final int? expectedVersion;
}

final class AdvanceGameTime extends GameCommand {
  const AdvanceGameTime({
    required super.sessionId,
    required super.expectedVersion,
    required this.activeMilliseconds,
  });
  final int activeMilliseconds;
}

final class StartGame extends GameCommand {
  const StartGame({required super.sessionId, super.expectedVersion});
}

final class PauseGame extends GameCommand {
  const PauseGame({required super.sessionId, super.expectedVersion});
}

final class ResumeGame extends GameCommand {
  const ResumeGame({required super.sessionId, super.expectedVersion});
}

final class TransferCargo extends GameCommand {
  const TransferCargo({
    required super.sessionId,
    super.expectedVersion,
    required this.transfer,
  });
  final CargoTransferCommand transfer;
}

final class UndoCommand extends GameCommand {
  const UndoCommand({
    required super.sessionId,
    required int super.expectedVersion,
  });
}

final class CreateCheckpoint extends GameCommand {
  const CreateCheckpoint({
    required super.sessionId,
    required int super.expectedVersion,
  });
}

final class RestoreCheckpoint extends GameCommand {
  const RestoreCheckpoint({
    required super.sessionId,
    required int super.expectedVersion,
    required this.checkpoint,
  });
  final GameCheckpoint checkpoint;
}

enum GameCommandStatus {
  applied,
  selectionRequired,
  storageConfirmationRequired,
  rejected,
}

enum GameCommandIssue {
  sessionCompleted,
  sessionMismatch,
  staleVersion,
  sessionNotActive,
  invalidTransition,
  moveLimitReached,
  counterOverflow,
  transferRejected,
  versionRequired,
  undoExhausted,
  emptyHistory,
  departureBarrier,
  invalidHistory,
  checkpointPolicyRequired,
  checkpointLimitReached,
  checkpointMismatch,
  checkpointNotAncestor,
  checkpointNotRewind,
  checkpointNotAuthorized,
  checkpointUnsafeCost,
  futureMoveDisabled,
  noPendingTransfer,
  cancellationExhausted,
  cancellationPolicyRequired,
  futureMoveUndoUnsupported,
  transformationRejected,
  transformationUndoPolicyRequired,
  persistenceBudgetReached,
  transactionPending,
  assistanceUnavailable,
  invalidTime,
  timeLimitReached,
}

enum GameEventKind {
  mechanicUsed,
  assistanceUsed,
  endlessRefilled,
  endlessContentFailed,
  timeExpired,
  cargoTransformed,
  sessionStarted,
  paused,
  resumed,
  cargoMoved,
  cargoOpened,
  wagonEmptied,
  wagonDeparted,
  wagonActivated,
  shipDeparted,
  shipArrived,
  moveConsumed,
  turnAdvanced,
  moveLimitReached,
  undoBarrier,
  undoCompleted,
  undoRightConsumed,
  stateRestored,
  checkpointCreated,
  checkpointRestored,
  futureMoveScheduled,
  futureMoveCompleted,
  futureMoveCancelled,
  futureMoveFailed,
  gameWon,
  gameLost,
}

/// Small ordered result records, not an event bus. Detailed immutable manifests
/// and flow records remain available in GameCommandResult.transfer.
final class GameEvent {
  const GameEvent(this.kind, {this.subjectId, this.ownerId, this.value});
  final GameEventKind kind;
  final EntityId? subjectId;
  final EntityId? ownerId;
  final int? value;
}

final class GameCommandResult {
  GameCommandResult._(
    this.state,
    this.status, {
    this.issue,
    this.transformationIssue,
    this.transformation,
    this.transfer,
    this.checkpoint,
    Iterable<GameEvent> events = const [],
    Iterable<CargoTransferResult>? transfers,
  }) : events = List.unmodifiable(events),
       transfers = List.unmodifiable(
         transfers ?? (transfer == null ? <CargoTransferResult>[] : [transfer]),
       );
  final GameState state;
  final GameCommandStatus status;
  final GameCommandIssue? issue;
  final TransformationIssue? transformationIssue;
  final TransformationResult? transformation;
  final CargoTransferResult? transfer;
  final List<CargoTransferResult> transfers;
  final GameCheckpoint? checkpoint;
  final List<GameEvent> events;
  GameOutcome? get outcome => state.outcome;
  bool get isApplied => status == GameCommandStatus.applied;
  int get movesConsumed =>
      events.where((e) => e.kind == GameEventKind.moveConsumed).length;
  int get turnsAdvanced =>
      events.where((e) => e.kind == GameEventKind.turnAdvanced).length;
  bool get preventsUndo =>
      transfers.any((t) => t.preventsUndo) ||
      events.any((e) => e.kind == GameEventKind.undoBarrier);
  bool get moveLimitReached => state.moveLimitReached;
}

/// The single session transition boundary. CargoTransfers owns all source/target
/// and automatic train/ship flows; this coordinator never runs them a second time.
final class GameEngine {
  const GameEngine({this.transformationCommitCheck});
  final bool Function(CargoTransferState proposal)? transformationCommitCheck;
  GameCommandResult execute(
    GameState state,
    GameCommand command, {
    int? activeElapsedMilliseconds,
  }) {
    GameCommandResult reject(GameCommandIssue issue) =>
        GameCommandResult._(state, GameCommandStatus.rejected, issue: issue);
    if (command.sessionId != state.sessionId)
      return reject(GameCommandIssue.sessionMismatch);
    if (command.expectedVersion != null &&
        command.expectedVersion != state.version)
      return reject(GameCommandIssue.staleVersion);
    if (state.isTerminal || state.runtime.ended)
      return reject(GameCommandIssue.sessionCompleted);
    final elapsed = command is AdvanceGameTime
        ? command.activeMilliseconds
        : activeElapsedMilliseconds;
    if (elapsed != null &&
        state.configuration.timePolicy != null &&
        state.status == GameSessionStatus.active) {
      if (elapsed < state.activeElapsedMilliseconds)
        return reject(GameCommandIssue.invalidTime);
      if (elapsed != state.activeElapsedMilliseconds)
        state = _withTime(state, elapsed);
      final limit = state.configuration.timePolicy!.limitMilliseconds == null
          ? null
          : state.configuration.timePolicy!.limitMilliseconds! +
                state.runtime.extraMilliseconds;
      if (limit != null && elapsed > limit) {
        final expired = _complete(
          state,
          events: [const GameEvent(GameEventKind.timeExpired)],
        );
        return command is AdvanceGameTime
            ? expired
            : GameCommandResult._(
                expired.state,
                GameCommandStatus.rejected,
                issue: GameCommandIssue.timeLimitReached,
                events: expired.events,
              );
      }
    }
    if (command is UseAssistance) return _assist(state, command);
    if (command is RetryEndlessContent) {
      if (state.status != GameSessionStatus.active)
        return reject(GameCommandIssue.sessionNotActive);
      return _complete(
        _runtimeCopy(
          state,
          runtime: state.runtime.copy(endlessIssue: null),
          version: state.version + 1,
        ),
      );
    }
    if (command is EndEndlessRun) {
      if (state.configuration.endless == null)
        return reject(GameCommandIssue.invalidTransition);
      return GameCommandResult._(
        _runtimeCopy(
          state,
          runtime: state.runtime.copy(ended: true),
          status: GameSessionStatus.paused,
          version: state.version + 1,
        ),
        GameCommandStatus.applied,
      );
    }
    if (command is AdvanceGameTime) {
      if (state.status != GameSessionStatus.active ||
          state.configuration.timePolicy == null)
        return reject(GameCommandIssue.invalidTransition);
      return _complete(state);
    }
    // Legacy unversioned transfers remain supported until the first rewind.
    // Afterwards even reconstructed old commands must prove freshness.
    if (command is TransferCargo &&
        command.expectedVersion == null &&
        (state._requiresTransferVersion ||
            state.configuration.consequence?.enabled == true))
      return reject(GameCommandIssue.versionRequired);
    if (command is UndoCommand ||
        command is CreateCheckpoint ||
        command is RestoreCheckpoint) {
      if (state.status != GameSessionStatus.active)
        return reject(GameCommandIssue.sessionNotActive);
      if (state.version + 1 <= state.version)
        return reject(GameCommandIssue.counterOverflow);
      return _restoreCommand(state, command);
    }
    if (command is WaitFutureMove || command is CancelFutureMove) {
      if (state.status != GameSessionStatus.active)
        return reject(GameCommandIssue.sessionNotActive);
      if (state.version + 1 <= state.version)
        return reject(GameCommandIssue.counterOverflow);
      return _futureCommand(state, command);
    }
    if (command is TransformCargo) {
      if (state.status != GameSessionStatus.active)
        return reject(GameCommandIssue.sessionNotActive);
      if (state.version + 1 <= state.version)
        return reject(GameCommandIssue.counterOverflow);
      return _transform(state, command);
    }
    if (command is TransferCargoGroup) {
      if (state.status != GameSessionStatus.active)
        return reject(GameCommandIssue.sessionNotActive);
      return _linkedTransfer(state, command);
    }
    final actionCost = command is TransferCargo
        ? state.configuration
              .transfersFor(state)
              .costFor(state.transfer, command.transfer)
        : null;
    if (command is TransferCargo &&
        (state.futureMoves.pending.isNotEmpty ||
            (command.transfer.destination.kind == CargoDestinationKind.ship &&
                (state.configuration.futureMove?.delayFor(
                          command.transfer.cargoId,
                        ) ??
                        0) >
                    0))) {
      if (state.status != GameSessionStatus.active)
        return reject(GameCommandIssue.sessionNotActive);
      if (state.moveLimitReached && actionCost?.consumeMove == true)
        return reject(GameCommandIssue.moveLimitReached);
      return _futureTransfer(state, command);
    }
    GameSessionStatus? nextStatus;
    GameEventKind? lifecycleEvent;
    switch (command) {
      case UseAssistance() || RetryEndlessContent() || EndEndlessRun():
        throw StateError("Extension command already handled");
      case StartGame():
        if (state.status != GameSessionStatus.ready)
          return reject(GameCommandIssue.invalidTransition);
        nextStatus = GameSessionStatus.active;
        lifecycleEvent = GameEventKind.sessionStarted;
      case PauseGame():
        if (state.status != GameSessionStatus.active)
          return reject(GameCommandIssue.invalidTransition);
        nextStatus = GameSessionStatus.paused;
        lifecycleEvent = GameEventKind.paused;
      case ResumeGame():
        if (state.status != GameSessionStatus.paused)
          return reject(GameCommandIssue.invalidTransition);
        nextStatus = GameSessionStatus.active;
        lifecycleEvent = GameEventKind.resumed;
      case AdvanceGameTime():
        throw StateError('Clock command already handled');
      case TransformCargo():
        throw StateError('Transformation already handled');
      case TransferCargoGroup():
        throw StateError('Linked command already handled');
      case WaitFutureMove() || CancelFutureMove():
        throw StateError('Future command already handled');
      case UndoCommand() || CreateCheckpoint() || RestoreCheckpoint():
        throw StateError('Restoration command already handled');
      case TransferCargo():
        if (state.status != GameSessionStatus.active)
          return reject(GameCommandIssue.sessionNotActive);
        if (state.moveLimitReached && actionCost?.consumeMove == true)
          return reject(GameCommandIssue.moveLimitReached);
    }
    final version = state.version + 1;
    if (version <= state.version)
      return reject(GameCommandIssue.counterOverflow);
    if (nextStatus != null) {
      final next = GameState._(
        runtime: state.runtime,
        activeElapsedMilliseconds: state.activeElapsedMilliseconds,
        sessionId: state.sessionId,
        configuration: state.configuration,
        futureMoves: state.futureMoves,
        transfer: state.transfer,
        status: nextStatus,
        turn: state.turn,
        movesUsed: state.movesUsed,
        version: version,
        undoRemaining: state.undoRemaining,
        history: state.history,
        undoBarrierVersion: state.undoBarrierVersion,
        checkpoint: state.checkpoint,
        checkpointRestoresUsed: state.checkpointRestoresUsed,
        lineage: state._lineage,
        requiresTransferVersion: state._requiresTransferVersion,
      );
      return _complete(
        next,
        events: [GameEvent(lifecycleEvent!, subjectId: state.sessionId)],
      );
    }
    final turnCost = actionCost?.advanceTurn == true ? 1 : 0;
    final moveCost = actionCost?.consumeMove == true ? 1 : 0;
    final turn = state.turn + turnCost;
    final moves = state.movesUsed + moveCost;
    if ((turnCost > 0 && turn <= state.turn) ||
        (moveCost > 0 && moves <= state.movesUsed))
      return reject(GameCommandIssue.counterOverflow);
    final transfer = state.configuration
        .transfersFor(state)
        .execute(state.transfer, (command as TransferCargo).transfer);
    if (!transfer.isExecuted) {
      final status = switch (transfer.issue) {
        CargoTransferIssue.targetSelectionRequired =>
          GameCommandStatus.selectionRequired,
        CargoTransferIssue.storageConfirmationRequired =>
          GameCommandStatus.storageConfirmationRequired,
        _ => GameCommandStatus.rejected,
      };
      return GameCommandResult._(
        state,
        status,
        issue: status == GameCommandStatus.rejected
            ? GameCommandIssue.transferRejected
            : null,
        transfer: transfer,
      );
    }
    return _commitTransfer(
      state,
      command,
      transfer,
      moveCost: moveCost,
      turnCost: turnCost,
    );
  }

  GameCommandResult _commitTransfer(
    GameState state,
    GameCommand command,
    CargoTransferResult transfer, {
    int moveCost = 1,
    int turnCost = 1,
  }) {
    final version = state.version + 1,
        turn = state.turn + turnCost,
        moves = state.movesUsed + moveCost;
    if (version <= state.version ||
        (moveCost > 0 && moves <= state.movesUsed) ||
        (turnCost > 0 && turn <= state.turn)) {
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.counterOverflow,
      );
    }
    final next = GameState._(
      runtime: state.runtime,
      activeElapsedMilliseconds: state.activeElapsedMilliseconds,
      sessionId: state.sessionId,
      configuration: state.configuration,
      futureMoves: state.futureMoves,
      transfer: transfer.state,
      status: GameSessionStatus.active,
      turn: turn,
      movesUsed: moves,
      version: version,
      undoRemaining: state.undoRemaining,
      history: transfer.preventsUndo
          ? null
          : UndoHistoryEntry._(
              state,
              command,
              transfer,
              moveCost: moveCost,
              turnCost: turnCost,
            ),
      undoBarrierVersion: transfer.preventsUndo
          ? version
          : state.undoBarrierVersion,
      checkpoint: transfer.preventsUndo ? null : state.checkpoint,
      checkpointRestoresUsed: state.checkpointRestoresUsed,
      lineage: state._lineage,
      requiresTransferVersion: state._requiresTransferVersion,
    );
    final events = <GameEvent>[
      ..._transferEvents(transfer),
      if (moveCost > 0) GameEvent(GameEventKind.moveConsumed, value: moves),
      if (turnCost > 0) GameEvent(GameEventKind.turnAdvanced, value: turn),
      if (next.moveLimitReached)
        const GameEvent(GameEventKind.moveLimitReached),
      if (transfer.preventsUndo) const GameEvent(GameEventKind.undoBarrier),
    ];
    return _complete(next, transfer: transfer, events: events);
  }

  List<GameEvent> _transferEvents(CargoTransferResult transfer) => [
    if (transfer.groupId != null)
      GameEvent(GameEventKind.mechanicUsed, subjectId: EntityId('linkedCargo')),
    if (transfer.before?.areaId != transfer.after?.areaId &&
        transfer.before?.areaId != null &&
        transfer.after?.areaId != null)
      GameEvent(GameEventKind.mechanicUsed, subjectId: EntityId('consequence')),
    if (transfer.after != null &&
        transfer.state.fleet
                .shipById(transfer.after!.address.ownerId)
                ?.balance !=
            null)
      GameEvent(
        GameEventKind.mechanicUsed,
        subjectId: EntityId('cargoBalance'),
        value: transfer.movedCargoIds.length,
      ),
    for (final id in transfer.movedCargoIds)
      GameEvent(GameEventKind.cargoMoved, subjectId: id),
    for (final source in transfer.newlyAccessible)
      GameEvent(
        GameEventKind.cargoOpened,
        subjectId: source.cargoId,
        ownerId: source.wagon.id,
      ),
    if (transfer.emptiedWagonId != null)
      GameEvent(GameEventKind.wagonEmptied, subjectId: transfer.emptiedWagonId),
    for (final wagonId in transfer.trainFlow?.departedWagonIds ?? <EntityId>[])
      GameEvent(GameEventKind.wagonDeparted, subjectId: wagonId),
    for (final wagonId in transfer.trainFlow?.activatedWagonIds ?? <EntityId>[])
      GameEvent(GameEventKind.wagonActivated, subjectId: wagonId),
    for (final departure
        in transfer.shipFlow?.departures ?? <ShipDeparture>[]) ...[
      GameEvent(
        GameEventKind.shipDeparted,
        subjectId: departure.ship.id,
        ownerId: departure.pointId,
      ),
      if (departure.replacement != null)
        GameEvent(
          GameEventKind.shipArrived,
          subjectId: departure.replacement!.id,
          ownerId: departure.pointId,
        ),
    ],
  ];

  /// Shared read-only preflight used by GameQueries and command execution.
  GameCommandIssue? undoIssue(GameState state) {
    if (state.futureMoves.pending.isNotEmpty ||
        (state.history == null && state.futureMoves.operations.isNotEmpty))
      return GameCommandIssue.futureMoveUndoUnsupported;
    if (state.status != GameSessionStatus.active)
      return GameCommandIssue.sessionNotActive;
    if (state.undoRemaining == 0) return GameCommandIssue.undoExhausted;
    final entry = state.history;
    if (entry == null)
      return state.undoBarrierVersion != null
          ? GameCommandIssue.departureBarrier
          : GameCommandIssue.emptyHistory;
    return _historyIssue(state, entry);
  }

  GameCommandIssue? _historyIssue(GameState state, UndoHistoryEntry entry) {
    final before = entry.before;
    if (entry.transformation != null &&
        state.configuration.transformation?.undoPolicy == null) {
      return GameCommandIssue.transformationUndoPolicyRequired;
    }
    final resultState = entry.result?.state ?? entry.transformation?.state;
    if (resultState == null) return GameCommandIssue.invalidHistory;
    if (!identical(before.futureMoves, state.futureMoves))
      return GameCommandIssue.futureMoveUndoUnsupported;
    if (!identical(before._lineage, state._lineage) ||
        !identical(before.configuration, state.configuration) ||
        before.sessionId != state.sessionId ||
        before.version >= state.version ||
        (entry.result != null && !entry.result!.isExecuted) ||
        entry.result?.preventsUndo == true ||
        entry.command.sessionId != state.sessionId ||
        !identical(resultState.yard, state.transfer.yard) ||
        !identical(resultState.fleet, state.transfer.fleet) ||
        !identical(resultState.storage, state.transfer.storage) ||
        before.movesUsed + entry.moveCost != state.movesUsed ||
        before.turn + entry.turnCost != state.turn ||
        !identical(resultState.consequence, state.transfer.consequence) ||
        !identical(
          resultState.transformation?.lineage,
          state.transfer.transformation?.lineage,
        ))
      return GameCommandIssue.invalidHistory;
    if (before.undoBarrierVersion != state.undoBarrierVersion ||
        !_sameDepartures(before, state))
      return GameCommandIssue.departureBarrier;
    return null;
  }

  bool _sameDepartures(GameState a, GameState b) {
    final x = a.transfer.fleet.departedShips;
    final y = b.transfer.fleet.departedShips;
    if (x.length != y.length) return false;
    for (var i = 0; i < x.length; i++) {
      if (!identical(x[i], y[i])) return false;
    }
    return true;
  }

  GameCommandIssue? checkpointCreationIssue(GameState state) {
    if (state.futureMoves.pending.isNotEmpty)
      return GameCommandIssue.futureMoveUndoUnsupported;
    if (state.status != GameSessionStatus.active)
      return GameCommandIssue.sessionNotActive;
    final policy = state.configuration.checkpointPolicy;
    if (state.mode != GameMode.journey || policy == null)
      return GameCommandIssue.checkpointPolicyRequired;
    if (state.checkpointRestoresUsed >= policy.restoreLimit)
      return GameCommandIssue.checkpointLimitReached;
    return null;
  }

  /// No policy callback is run by queries. Authorization is evaluated once at
  /// execution; this preflight reports only structural/resource availability.
  GameCommandIssue? checkpointRestoreIssue(
    GameState state,
    GameCheckpoint checkpoint,
  ) {
    final creation = checkpointCreationIssue(state);
    if (creation != null) return creation;
    if (!identical(checkpoint.snapshot._lineage, state._lineage) ||
        checkpoint.sessionId != state.sessionId ||
        !identical(checkpoint.snapshot.configuration, state.configuration))
      return GameCommandIssue.checkpointMismatch;
    if (checkpoint.snapshot.undoBarrierVersion != state.undoBarrierVersion ||
        !_sameDepartures(checkpoint.snapshot, state))
      return GameCommandIssue.departureBarrier;
    if (!identical(checkpoint, state.checkpoint))
      return GameCommandIssue.checkpointMismatch;
    final moves = _checkpointDistance(state, checkpoint);
    if (moves == null) return GameCommandIssue.checkpointNotAncestor;
    if (moves == 0) return GameCommandIssue.checkpointNotRewind;
    if (state.undoRemaining < moves) return GameCommandIssue.undoExhausted;
    return null;
  }

  int? _checkpointDistance(GameState state, GameCheckpoint checkpoint) {
    var cursor = state;
    var distance = 0;
    final target = checkpoint.snapshot;
    while (true) {
      if (identical(cursor.history, target.history) &&
          identical(cursor.transfer.yard, target.transfer.yard) &&
          identical(cursor.transfer.fleet, target.transfer.fleet) &&
          identical(cursor.transfer.storage, target.transfer.storage) &&
          identical(cursor.transfer.consequence, target.transfer.consequence) &&
          cursor.turn == target.turn &&
          cursor.movesUsed == target.movesUsed)
        return distance;
      final entry = cursor.history;
      if (entry == null || _historyIssue(cursor, entry) != null) return null;
      cursor = entry.before;
      distance++;
    }
  }

  GameState _restored(
    GameState current,
    GameState snapshot, {
    required int undoCost,
    required GameCheckpoint? checkpoint,
    required int restoresUsed,
    bool isRestoration = true,
  }) {
    final old = snapshot.transfer;
    // Retrieval-refund policy is unresolved: never refund a spent right.
    final transfer =
        old.remainingRetrievals <= current.transfer.remainingRetrievals
        ? old
        : CargoTransferState(
            yard: old.yard,
            fleet: old.fleet,
            storage: old.storage,
            consequence: old.consequence,
            transformation: old.transformation,
            remainingRetrievals: current.transfer.remainingRetrievals,
          );
    final oldTransformation = transfer.transformation;
    final currentTransformation = current.transfer.transformation;
    final adjusted = oldTransformation == null || currentTransformation == null
        ? transfer
        : CargoTransferState(
            yard: transfer.yard,
            fleet: transfer.fleet,
            storage: transfer.storage,
            consequence: transfer.consequence,
            remainingRetrievals: transfer.remainingRetrievals,
            transformation: TransformationState(
              lineage: oldTransformation.lineage,
              outputs: oldTransformation.outputs,
              remainingRights: {
                for (final e in oldTransformation.remainingRights.entries)
                  e.key: e.value < currentTransformation.remainingRights[e.key]!
                      ? e.value
                      : currentTransformation.remainingRights[e.key]!,
              },
            ),
          );
    return GameState._(
      runtime: current.runtime.copy(
        settledMechanics: snapshot.runtime.settledMechanics,
      ),
      activeElapsedMilliseconds: current.activeElapsedMilliseconds,
      sessionId: current.sessionId,
      configuration: current.configuration,
      futureMoves: snapshot.futureMoves,
      transfer: adjusted,
      status: current.status,
      turn: snapshot.turn,
      movesUsed: snapshot.movesUsed,
      version: current.version + 1,
      undoRemaining: current.undoRemaining - undoCost,
      history: snapshot.history,
      undoBarrierVersion: current.undoBarrierVersion,
      checkpoint: checkpoint,
      checkpointRestoresUsed: restoresUsed,
      lineage: current._lineage,
      requiresTransferVersion:
          current._requiresTransferVersion || isRestoration,
    );
  }

  GameCommandResult _restoreCommand(GameState state, GameCommand command) {
    GameCommandResult reject(GameCommandIssue issue) =>
        GameCommandResult._(state, GameCommandStatus.rejected, issue: issue);
    if (command is UndoCommand) {
      final issue = undoIssue(state);
      if (issue != null) return reject(issue);
      final next = _restored(
        state,
        state.history!.before,
        undoCost: 1,
        checkpoint: state.checkpoint,
        restoresUsed: state.checkpointRestoresUsed,
      );
      return _complete(
        next,
        events: [
          GameEvent(GameEventKind.undoRightConsumed, value: next.undoRemaining),
          const GameEvent(GameEventKind.stateRestored),
          const GameEvent(GameEventKind.undoCompleted),
        ],
      );
    }
    if (command is CreateCheckpoint) {
      final issue = checkpointCreationIssue(state);
      if (issue != null) return reject(issue);
      final checkpoint = GameCheckpoint._(state);
      final next = _restored(
        state,
        state,
        undoCost: 0,
        isRestoration: false,
        checkpoint: checkpoint,
        restoresUsed: state.checkpointRestoresUsed,
      );
      return _complete(
        next,
        checkpoint: checkpoint,
        events: [const GameEvent(GameEventKind.checkpointCreated)],
      );
    }
    final checkpoint = (command as RestoreCheckpoint).checkpoint;
    final (issue, cost) = _checkpointAuthorization(state, checkpoint);
    if (issue != null) return reject(issue);
    final next = _restored(
      state,
      checkpoint.snapshot,
      undoCost: cost!,
      checkpoint: null,
      restoresUsed: state.checkpointRestoresUsed + 1,
    );
    return _complete(
      next,
      events: [
        GameEvent(GameEventKind.undoRightConsumed, value: next.undoRemaining),
        const GameEvent(GameEventKind.stateRestored),
        const GameEvent(GameEventKind.checkpointRestored),
      ],
    );
  }

  /// Full, read-only recovery validation including the configured pure policy.
  /// Unlike structural GC-08 queries this may invoke authorization, never restore.
  GameCommandIssue? checkpointRecoveryIssue(
    GameState state,
    GameCheckpoint checkpoint,
  ) => _checkpointAuthorization(state, checkpoint).$1;

  (GameCommandIssue?, int?) _checkpointAuthorization(
    GameState state,
    GameCheckpoint checkpoint,
  ) {
    final issue = checkpointRestoreIssue(state, checkpoint);
    if (issue != null) return (issue, null);
    final distance = _checkpointDistance(state, checkpoint)!;
    final cost = state.configuration.checkpointPolicy!.authorize(
      state,
      checkpoint,
      distance,
    );
    if (cost == null) return (GameCommandIssue.checkpointNotAuthorized, null);
    if (cost < distance) return (GameCommandIssue.checkpointUnsafeCost, null);
    if (cost > state.undoRemaining)
      return (GameCommandIssue.undoExhausted, null);
    return (null, cost);
  }

  GameState _withTime(GameState s, int elapsed) => GameState._(
    runtime: s.runtime,
    activeElapsedMilliseconds: elapsed,
    sessionId: s.sessionId,
    configuration: s.configuration,
    transfer: s.transfer,
    futureMoves: s.futureMoves,
    status: s.status,
    turn: s.turn,
    movesUsed: s.movesUsed,
    version: s.version,
    undoRemaining: s.undoRemaining,
    history: s.history,
    undoBarrierVersion: s.undoBarrierVersion,
    checkpoint: s.checkpoint,
    checkpointRestoresUsed: s.checkpointRestoresUsed,
    lineage: s._lineage,
    requiresTransferVersion: s._requiresTransferVersion,
  );

  GameCommandResult _complete(
    GameState candidate, {
    CargoTransferResult? transfer,
    TransformationResult? transformation,
    GameCheckpoint? checkpoint,
    Iterable<GameEvent> events = const [],
  }) {
    final eventList = events.toList();
    candidate = _recordUsage(candidate, eventList);
    if (candidate.configuration.endless != null &&
        candidate.historyLength >
            candidate.configuration.endless!.maxUndoHistory) {
      candidate = _runtimeCopy(candidate, barrier: true);
      eventList.add(const GameEvent(GameEventKind.undoBarrier));
    }
    if (candidate.configuration.endless != null &&
        candidate.status == GameSessionStatus.active) {
      final provider = candidate.configuration.endless!.provider;
      final advancedLive =
          provider is PhysicalAdvancedEndlessProvider && provider.liveRenewal;
      final refill = _refillEndless(
        candidate,
        attemptPartial: eventList.any(
          (e) =>
              e.kind == GameEventKind.cargoMoved ||
              (advancedLive &&
                  (e.kind == GameEventKind.cargoTransformed ||
                      e.kind == GameEventKind.futureMoveScheduled)),
        ),
      );
      candidate = refill.$1;
      eventList.addAll(refill.$2);
    }
    final outcome = const GameOutcomeEvaluator().evaluate(candidate);
    final status = switch (outcome.kind) {
      GameOutcomeKind.won => GameSessionStatus.won,
      GameOutcomeKind.lost => GameSessionStatus.lost,
      _ => candidate.status,
    };
    final next = GameState._(
      runtime: candidate.runtime,
      activeElapsedMilliseconds: candidate.activeElapsedMilliseconds,
      sessionId: candidate.sessionId,
      configuration: candidate.configuration,
      futureMoves: candidate.futureMoves,
      transfer: candidate.transfer,
      status: status,
      turn: candidate.turn,
      movesUsed: candidate.movesUsed,
      version: candidate.version,
      undoRemaining: candidate.undoRemaining,
      history: candidate.history,
      undoBarrierVersion: candidate.undoBarrierVersion,
      checkpoint: candidate.checkpoint,
      checkpointRestoresUsed: candidate.checkpointRestoresUsed,
      lineage: candidate._lineage,
      requiresTransferVersion: candidate._requiresTransferVersion,
      outcome: outcome,
    );
    return GameCommandResult._(
      next,
      GameCommandStatus.applied,
      transfer: transfer,
      transformation: transformation,
      checkpoint: checkpoint,
      events: [
        ...eventList,
        if (outcome.kind == GameOutcomeKind.won)
          const GameEvent(GameEventKind.gameWon),
        if (outcome.kind == GameOutcomeKind.lost)
          const GameEvent(GameEventKind.gameLost),
      ],
    );
  }
}
