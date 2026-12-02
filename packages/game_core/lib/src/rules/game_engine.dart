import '../entities/cargo_transfer_state.dart';
import '../entities/entity_id.dart';
import '../entities/matching_rules.dart';
import '../modes/game_mode.dart';
import 'cargo_matching.dart';
import 'cargo_transfers.dart';
import 'ship_flow.dart';

enum GameConfigurationIssue {
  invalidMoveLimit,
  invalidShipRules,
  invalidCargoIdentity,
  invalidLoadedCargo,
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
    required this.initialTransfer,
    required MatchingCatalog matchingCatalog,
    this.moveLimit,
    this.groups,
    this.departureConditions,
  }) : matching = CargoMatchingEngine(matchingCatalog) {
    if (moveLimit != null && moveLimit! <= 0)
      throw GameConfigurationException(GameConfigurationIssue.invalidMoveLimit);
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
  final EntityId id;
  final GameMode mode;
  final CargoTransferState initialTransfer;
  final int? moveLimit;
  final CargoMatchingEngine matching;
  final CargoGroupCheck? groups;
  final ShipDepartureCheck? departureConditions;
  CargoTransfers get transfers => CargoTransfers(
    matching: matching.check,
    groups: groups,
    departureConditions: departureConditions,
  );
}

enum GameSessionStatus { ready, active, paused }

/// Only GameEngine can construct a successor. No public counter/owner copyWith.
final class GameState {
  GameState.initial({required this.sessionId, required this.configuration})
    : transfer = configuration.initialTransfer,
      status = GameSessionStatus.ready,
      turn = 0,
      movesUsed = 0,
      version = 0;
  const GameState._({
    required this.sessionId,
    required this.configuration,
    required this.transfer,
    required this.status,
    required this.turn,
    required this.movesUsed,
    required this.version,
  });
  final EntityId sessionId;
  final GameConfiguration configuration;
  final CargoTransferState transfer;
  final GameSessionStatus status;
  final int turn;
  final int movesUsed;
  final int version;
  GameMode get mode => configuration.mode;
  int? get movesRemaining => configuration.moveLimit == null
      ? null
      : configuration.moveLimit! - movesUsed;
  bool get moveLimitReached => movesRemaining == 0;
}

sealed class GameCommand {
  const GameCommand({required this.sessionId, this.expectedVersion});
  final EntityId sessionId;
  final int? expectedVersion;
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

enum GameCommandStatus {
  applied,
  selectionRequired,
  storageConfirmationRequired,
  rejected,
}

enum GameCommandIssue {
  sessionMismatch,
  staleVersion,
  sessionNotActive,
  invalidTransition,
  moveLimitReached,
  counterOverflow,
  transferRejected,
}

enum GameEventKind {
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
    this.transfer,
    Iterable<GameEvent> events = const [],
  }) : events = List.unmodifiable(events);
  final GameState state;
  final GameCommandStatus status;
  final GameCommandIssue? issue;
  final CargoTransferResult? transfer;
  final List<GameEvent> events;
  bool get isApplied => status == GameCommandStatus.applied;
  int get movesConsumed => transfer?.isExecuted == true ? 1 : 0;
  int get turnsAdvanced => movesConsumed;
  bool get preventsUndo => transfer?.preventsUndo ?? false;
  bool get moveLimitReached => state.moveLimitReached;
}

/// The single session transition boundary. CargoTransfers owns all source/target
/// and automatic train/ship flows; this coordinator never runs them a second time.
final class GameEngine {
  const GameEngine();
  GameCommandResult execute(GameState state, GameCommand command) {
    GameCommandResult reject(GameCommandIssue issue) =>
        GameCommandResult._(state, GameCommandStatus.rejected, issue: issue);
    if (command.sessionId != state.sessionId)
      return reject(GameCommandIssue.sessionMismatch);
    if (command.expectedVersion != null &&
        command.expectedVersion != state.version)
      return reject(GameCommandIssue.staleVersion);
    GameSessionStatus? nextStatus;
    GameEventKind? lifecycleEvent;
    switch (command) {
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
      case TransferCargo():
        if (state.status != GameSessionStatus.active)
          return reject(GameCommandIssue.sessionNotActive);
        if (state.moveLimitReached)
          return reject(GameCommandIssue.moveLimitReached);
    }
    final version = state.version + 1;
    if (version <= state.version)
      return reject(GameCommandIssue.counterOverflow);
    if (nextStatus != null) {
      final next = GameState._(
        sessionId: state.sessionId,
        configuration: state.configuration,
        transfer: state.transfer,
        status: nextStatus,
        turn: state.turn,
        movesUsed: state.movesUsed,
        version: version,
      );
      return GameCommandResult._(
        next,
        GameCommandStatus.applied,
        events: [GameEvent(lifecycleEvent!, subjectId: state.sessionId)],
      );
    }
    final turn = state.turn + 1;
    final moves = state.movesUsed + 1;
    if (turn <= state.turn || moves <= state.movesUsed)
      return reject(GameCommandIssue.counterOverflow);
    final transfer = state.configuration.transfers.execute(
      state.transfer,
      (command as TransferCargo).transfer,
    );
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
    final next = GameState._(
      sessionId: state.sessionId,
      configuration: state.configuration,
      transfer: transfer.state,
      status: GameSessionStatus.active,
      turn: turn,
      movesUsed: moves,
      version: version,
    );
    final events = <GameEvent>[
      GameEvent(GameEventKind.cargoMoved, subjectId: transfer.cargoId),
      for (final source in transfer.newlyAccessible)
        GameEvent(
          GameEventKind.cargoOpened,
          subjectId: source.cargoId,
          ownerId: source.wagon.id,
        ),
      if (transfer.emptiedWagonId != null)
        GameEvent(
          GameEventKind.wagonEmptied,
          subjectId: transfer.emptiedWagonId,
        ),
      for (final wagonId
          in transfer.trainFlow?.departedWagonIds ?? <EntityId>[])
        GameEvent(GameEventKind.wagonDeparted, subjectId: wagonId),
      for (final wagonId
          in transfer.trainFlow?.activatedWagonIds ?? <EntityId>[])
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
      GameEvent(GameEventKind.moveConsumed, value: moves),
      GameEvent(GameEventKind.turnAdvanced, value: turn),
      if (next.moveLimitReached)
        const GameEvent(GameEventKind.moveLimitReached),
      if (transfer.preventsUndo) const GameEvent(GameEventKind.undoBarrier),
    ];
    return GameCommandResult._(
      next,
      GameCommandStatus.applied,
      transfer: transfer,
      events: events,
    );
  }
}
