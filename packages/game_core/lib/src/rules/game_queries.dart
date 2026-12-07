import '../entities/cargo_balance.dart';
import '../entities/cargo_container.dart';
import '../entities/cargo_transfer_state.dart';
import '../entities/consequence.dart';
import '../entities/entity_id.dart';
import '../entities/future_move.dart';
import '../entities/linked_cargo.dart';
import '../entities/matching_rules.dart';
import '../entities/ship.dart';
import '../entities/ship_queue.dart';
import '../entities/temporary_storage.dart';
import '../entities/train.dart';
import '../entities/train_yard.dart';
import '../entities/transformation.dart';
import '../modes/game_mode.dart';
import 'cargo_accessibility.dart';
import 'cargo_matching.dart';
import 'cargo_transfers.dart';
import 'game_engine.dart';
import 'game_outcome.dart';

/// Small public balance summary; no matching conditions or allocation ledger.
final class GameBalanceView {
  GameBalanceView._(CargoBalanceEvaluation balance)
    : front = balance.front,
      manualPlacement = balance.configuration.manualPlacement,
      regionWeights = Map.unmodifiable(balance.regionWeights),
      rear = balance.rear,
      left = balance.left,
      right = balance.right,
      frontRearTolerance = balance.configuration.frontRearTolerance,
      leftRightTolerance = balance.configuration.leftRightTolerance,
      isBalanced = balance.isBalanced;
  final num front, rear, left, right;
  final bool manualPlacement;
  final Map<CargoRegion, num> regionWeights;
  final num frontRearTolerance, leftRightTolerance;
  final bool isBalanced;
}

final class GameRecipeView {
  GameRecipeView(TransformationRecipe recipe)
    : id = recipe.id,
      kind = recipe.kind,
      inputCount = recipe.inputConditionIds.length,
      outputs = recipe.outputs,
      rightCost = recipe.rightCost,
      consumeMove = recipe.consumeMove,
      advanceTurn = recipe.advanceTurn;
  final EntityId id;
  final TransformationKind kind;
  final int inputCount, rightCost;
  final bool consumeMove, advanceTurn;
  final List<TransformationOutputSpec> outputs;
}

final class GameTransformationSelection {
  const GameTransformationSelection({
    required this.isValid,
    required this.issue,
    required this.missingInputs,
    required this.recipe,
  });
  final bool isValid;
  final TransformationIssue? issue;
  final int missingInputs;
  final GameRecipeView? recipe;
}

final class GameStationView {
  GameStationView(
    GameState state,
    TransformationStation station,
    EntityId? areaId,
  ) : id = station.id,
      rights = state.transfer.transformation!.remainingRights[station.id]!,
      reachable =
          station.enabled &&
          (state.configuration.consequence?.enabled != true ||
              station.areaIds.contains(areaId)),
      outputCapacity = station.outputCapacityUnits,
      outputs = List.unmodifiable(
        state.transfer.transformation!.outputs.where(
          (e) =>
              e.stationId == station.id &&
              (areaId == null || e.areaId == areaId),
        ),
      ),
      recipes = List.unmodifiable(
        state.configuration.transformation!.recipes
            .where(
              (r) =>
                  station.recipeIds.contains(r.id) &&
                  r.visibility == MatchVisibility.visible,
            )
            .map(GameRecipeView.new),
      );
  final EntityId id;
  final int rights, outputCapacity;
  final bool reachable;
  final List<TransformationOutput> outputs;
  final List<GameRecipeView> recipes;
}

final class GameTargetView {
  const GameTargetView({
    required this.shipId,
    required this.pointId,
    this.manualBalance = false,
  });
  final EntityId shipId;
  final EntityId pointId;
  final bool manualBalance;
  List<CargoRegion> get balanceRegions =>
      manualBalance ? CargoRegion.values : const [];
}

final class GameSelection {
  GameSelection._(
    CargoMoveOptions options, {
    CargoAreaTransferOptions? areaOptions,
  }) : areaTargets = areaOptions?.targets ?? const [],
       decision = options.decision,
       issue = options.issue,
       location = options.location,
       targets = List.unmodifiable(
         options.decision != CargoMoveDecision.automaticShip &&
                 options.decision != CargoMoveDecision.shipChoice
             ? <GameTargetView>[]
             : options.targets?.validTargets.map(
                     (c) => GameTargetView(
                       shipId: c.ship.id,
                       pointId: c.point.id,
                       manualBalance:
                           c.ship.balance?.configuration.manualPlacement ==
                           true,
                     ),
                   ) ??
                   <GameTargetView>[],
       );
  final List<CargoAreaTransferTarget> areaTargets;
  final CargoMoveDecision decision;
  final CargoTransferIssue? issue;
  final CargoLocation? location;
  final List<GameTargetView> targets;
  GameTargetView? get automaticTarget =>
      decision == CargoMoveDecision.automaticShip ? targets.single : null;
}

/// Player projection, never a Ship object containing private rule references.
final class GameShipView {
  GameShipView._(
    Ship ship,
    this.matching,
    ShipReservation? reservation,
    CargoBalanceProjection? projection,
  ) : balance = ship.balance == null ? null : GameBalanceView._(ship.balance!),
      projectedBalance = projection == null
          ? null
          : GameBalanceView._(projection),
      departureBlockedByBalance =
          ship.capacityTargetReached && ship.balance?.isBalanced == false,
      reservedCapacity = reservation?.capacity ?? 0,
      reservedWeight = reservation?.weight ?? 0,
      id = ship.id,
      totalCapacity = ship.totalCapacity,
      usedCapacity = ship.usedCapacity,
      remainingCapacity = ship.remainingCapacity,
      targetUnits = ship.capacity.targetUnits,
      totalWeight = ship.totalWeight,
      maxWeight = ship.capacity.maxWeight,
      remainingWeight = ship.remainingWeight,
      loadedCargo = ship.loadedCargo;
  final GameBalanceView? balance, projectedBalance;
  final bool departureBlockedByBalance;
  final int reservedCapacity;
  final num reservedWeight;
  final EntityId id;
  final int totalCapacity;
  final int usedCapacity;
  final int remainingCapacity;
  final int targetUnits;
  final num totalWeight;
  final num maxWeight;
  final num remainingWeight;
  final List<CargoContainer> loadedCargo;
  final ShipMatchingView matching;
}

final class GameDockView {
  const GameDockView._(this.id, this.ship, {this.reachable = true});
  final bool reachable;
  final EntityId id;
  final GameShipView? ship;
}

final class GamePlayerView {
  GamePlayerView._(GameState state, {EntityId? areaId})
    : activeElapsedMilliseconds = state.activeElapsedMilliseconds,
      remainingMilliseconds = state.remainingMilliseconds,
      stations = List.unmodifiable(
        (state.configuration.transformation?.stations ??
                <TransformationStation>[])
            .map((s) => GameStationView(state, s, areaId)),
      ),
      linkedGroups = List.unmodifiable(
        (state.configuration.linkedCargo?.groups ?? <LinkedCargoGroup>[])
            .where(
              (g) =>
                  g.memberIds.every((id) => state.transfer.locate(id) != null),
            )
            .map((group) => LinkedCargoPlayerView._(state, group, areaId)),
      ),
      consequence = GameConsequenceView._(state, areaId),
      futureMove = FutureMovePlayerView._(state),
      sessionId = state.sessionId,
      configurationId = state.configuration.id,
      mode = state.mode,
      outcome = const GameQueries().outcome(state),
      status = state.status,
      turn = state.turn,
      movesUsed = state.movesUsed,
      movesRemaining = state.movesRemaining,
      version = state.version,
      retrievalsRemaining = state.transfer.remainingRetrievals,
      undoRemaining = state.undoRemaining,
      undoIssue = const GameEngine().undoIssue(state),
      hasUndoBarrier = state.undoBarrierVersion != null,
      checkpointCreationIssue = const GameEngine().checkpointCreationIssue(
        state,
      ),
      hasCheckpoint = state.checkpoint != null,
      activeTrains = List.unmodifiable(
        state.transfer.yard.activeTrains.where(
          (t) =>
              areaId == null ||
              state.configuration.consequence?.enabled != true ||
              state.configuration.consequence!
                  .area(areaId)!
                  .trainIds
                  .contains(t.id),
        ),
      ),
      activeWagons = List.unmodifiable(
        state.transfer.yard.activeTrains
            .where(
              (t) =>
                  areaId == null ||
                  state.configuration.consequence?.enabled != true ||
                  state.configuration.consequence!
                      .area(areaId)!
                      .trainIds
                      .contains(t.id),
            )
            .expand((t) => t.activeWagons),
      ),
      accessibleCargo = List.unmodifiable(
        const CargoAccessibility()
            .accessibleCargo(state.transfer.yard)
            .where(
              (source) =>
                  !state.futureMoves.isLocked(source.cargoId) &&
                  (areaId == null ||
                      state.configuration.consequence?.enabled != true ||
                      state.configuration.consequence!
                          .area(areaId)!
                          .trainIds
                          .contains(source.train.id)),
            ),
      ),
      blockedCargo = List.unmodifiable([
        for (final train in state.transfer.yard.activeTrains)
          for (final wagon in train.activeWagons)
            for (final item in wagon.cargo)
              if (state.transfer.yard.blockingCargoIds(item.id).isNotEmpty)
                const CargoAccessibility().inspect(
                  state.transfer.yard,
                  item.id,
                ),
      ]),
      loadingPoints = List.unmodifiable([
        for (final point in state.transfer.fleet.loadingPoints)
          GameDockView._(
            point.id,
            point.ship == null
                ? null
                : GameShipView._(
                    point.ship!,
                    state.configuration.matching.playerView(point.ship!),
                    state.futureMoves.reservations[point.ship!.id],
                    state.futureMoves.projectedBalance(point.ship!),
                  ),
            reachable:
                areaId == null ||
                state.configuration.consequence?.enabled != true ||
                state.configuration.consequence!
                    .area(areaId)!
                    .loadingPointIds
                    .contains(point.id),
          ),
      ]),
      nextShips = state.transfer.fleet.queue.preview,
      storage =
          areaId == null || state.configuration.consequence?.enabled != true
          ? state.transfer.storage
          : state.transfer.storageById(
              state.configuration.consequence!.area(areaId)!.storageId,
            )!;
  final int activeElapsedMilliseconds;
  final int? remainingMilliseconds;
  final List<GameStationView> stations;
  final List<LinkedCargoPlayerView> linkedGroups;
  final GameConsequenceView consequence;
  final FutureMovePlayerView futureMove;
  final EntityId sessionId;
  final EntityId configurationId;
  final GameMode mode;
  final GameOutcome outcome;
  final GameSessionStatus status;
  final int turn;
  final int movesUsed;
  final int? movesRemaining;
  final int version;
  final int retrievalsRemaining;
  final int undoRemaining;
  final GameCommandIssue? undoIssue;
  final bool hasUndoBarrier;
  final GameCommandIssue? checkpointCreationIssue;
  final bool hasCheckpoint;
  bool get canUndo => undoIssue == null;
  bool get canCreateCheckpoint => checkpointCreationIssue == null;
  final List<Train> activeTrains;
  final List<Wagon> activeWagons;
  final List<CargoSource> accessibleCargo;
  final List<CargoAccessResult> blockedCargo;
  final List<GameDockView> loadingPoints;
  final List<ShipPreview> nextShips;
  final TemporaryStorage storage;
  List<GameShipView> get activeShips => List.unmodifiable(
    loadingPoints.map((p) => p.ship).whereType<GameShipView>(),
  );
}

final class LinkedCargoPlayerView {
  LinkedCargoPlayerView._(GameState state, this.group, EntityId? areaId)
    : options = const GameQueries().linkedGroup(
        state,
        group.id,
        areaId: areaId,
      ),
      pending = state.futureMoves.pending
          .where((p) => p.groupId == group.id)
          .firstOrNull,
      remainingTurns =
          state.futureMoves.pending
              .where((p) => p.groupId == group.id)
              .map((p) => p.completionTurn - state.turn)
              .firstOrNull ??
          0,
      locations = List.unmodifiable(
        group.memberIds.map((id) => state.transfer.locate(id)!),
      );
  final LinkedCargoGroup group;
  final LinkedCargoOptions options;
  final PendingCargoTransfer? pending;
  final int remainingTurns;
  final List<CargoLocation> locations;
  LinkedCargoStatus get status => pending != null
      ? LinkedCargoStatus.pending
      : locations.every((l) => l.isShipped)
      ? LinkedCargoStatus.shipped
      : locations.every(
          (l) => l.kind == CargoLocationKind.activeShip || l.isShipped,
        )
      ? LinkedCargoStatus.loaded
      : options.canMove
      ? LinkedCargoStatus.available
      : options.decision == LinkedCargoDecision.blocked
      ? LinkedCargoStatus.blocked
      : LinkedCargoStatus.unavailable;
}

/// Existing owner references and public connection policies only.
final class GameConsequenceView {
  GameConsequenceView._(GameState state, this.activeAreaId)
    : enabled = state.configuration.consequence?.enabled ?? false,
      areas = state.configuration.consequence?.areas ?? const [],
      transferPoints =
          state.configuration.consequence?.transferPoints ?? const [],
      heldCargo = List.unmodifiable(
        (state.transfer.consequence?.cargo ?? <TransferPointCargo>[]).where(
          (entry) => activeAreaId == null || entry.areaId == activeAreaId,
        ),
      ),
      storagePolicy = state.configuration.consequence?.storagePolicy;
  final bool enabled;
  final EntityId? activeAreaId;
  final List<CargoArea> areas;
  final List<AreaTransferPoint> transferPoints;
  final List<TransferPointCargo> heldCargo;
  final ConsequenceStoragePolicy? storagePolicy;
}

/// Public scheduling metadata only; contains no match expressions or diagnoses.
final class FutureMovePlayerView {
  FutureMovePlayerView._(GameState state)
    : enabled = state.configuration.futureMove?.enabled ?? false,
      delays = state.configuration.futureMove?.delays ?? const {},
      pending = state.futureMoves.pending,
      turn = state.turn,
      cancellationsRemaining = state.futureMoves.cancellationsRemaining,
      canWait = const GameOutcomeEvaluator().legalMoves(state).futureWait > 0,
      canCancel =
          const GameOutcomeEvaluator().legalMoves(state).futureCancel > 0;
  final bool enabled, canWait, canCancel;
  final Map<EntityId, int> delays;
  final List<PendingCargoTransfer> pending;
  final int turn, cancellationsRemaining;
  bool isLocked(EntityId cargoId) =>
      pending.any((p) => p.members.any((m) => m.cargoId == cargoId));
  int delayFor(EntityId cargoId) => enabled ? delays[cargoId] ?? 0 : 0;
  int remainingTurns(PendingCargoTransfer operation) =>
      operation.completionTurn > turn ? operation.completionTurn - turn : 0;
}

/// Read-only in ready/active/paused states, even after move exhaustion. Queries
/// never start a session, move cargo, confirm storage or consume any counter.
final class GameQueries {
  const GameQueries();
  TransformationOptions transformations(
    GameState state, {
    EntityId? areaId,
    EntityId? stationId,
    EntityId? recipeId,
    Set<EntityId> selectedIds = const {},
  }) => const GameEngine().transformationOptions(
    state,
    areaId: areaId,
    stationId: stationId,
    recipeId: recipeId,
    selectedIds: selectedIds,
    visibleOnly: true,
  );
  GameTransformationSelection transformationSelection(
    GameState state,
    TransformCargo command,
  ) {
    final recipe = state.configuration.transformation?.recipeById(
      command.recipeId,
    );
    if (recipe == null || recipe.visibility != MatchVisibility.visible)
      return const GameTransformationSelection(
        isValid: false,
        issue: TransformationIssue.recipeNotFound,
        missingInputs: 0,
        recipe: null,
      );
    final plan = const GameEngine().prepareTransformation(state, command);
    return GameTransformationSelection(
      isValid: plan.isValid,
      issue: plan.issue,
      missingInputs: (recipe.inputConditionIds.length - command.sources.length)
          .clamp(0, recipe.inputConditionIds.length),
      recipe: GameRecipeView(recipe),
    );
  }

  GameOutcome outcome(GameState state) =>
      state.outcome ?? const GameOutcomeEvaluator().evaluate(state);
  GameLegalMoves legalMoves(GameState state) =>
      const GameOutcomeEvaluator().legalMoves(state);
  int undoRemaining(GameState state) => state.undoRemaining;
  GameCommandIssue? undoIssue(GameState state) =>
      const GameEngine().undoIssue(state);
  bool canUndo(GameState state) => undoIssue(state) == null;
  bool hasUndoBarrier(GameState state) => state.undoBarrierVersion != null;
  GameCommandIssue? checkpointCreationIssue(GameState state) =>
      const GameEngine().checkpointCreationIssue(state);
  bool canCreateCheckpoint(GameState state) =>
      checkpointCreationIssue(state) == null;
  GameCommandIssue? checkpointRestoreIssue(
    GameState state,
    GameCheckpoint checkpoint,
  ) => const GameEngine().checkpointRestoreIssue(state, checkpoint);

  /// Structural availability only; explicit policy authorization still runs once
  /// inside GameEngine.execute. No callback or hidden policy data reaches UI.
  bool canRestoreCheckpoint(GameState state, GameCheckpoint checkpoint) =>
      checkpointRestoreIssue(state, checkpoint) == null;
  GamePlayerView snapshot(GameState state, {EntityId? areaId}) =>
      GamePlayerView._(state, areaId: areaId);
  GameSelection selectCargo(
    GameState state,
    EntityId cargoId, {
    EntityId? areaId,
  }) => GameSelection._(
    state.configuration
        .transfersFor(state)
        .options(state.transfer, cargoId, areaId: areaId),
    areaOptions: areaTransfers(state, cargoId, areaId: areaId),
  );
  LinkedCargoOptions linkedGroup(
    GameState state,
    EntityId groupId, {
    EntityId? areaId,
  }) {
    final options = state.configuration
        .transfersFor(state)
        .groupOptions(state.transfer, groupId, areaId: areaId);
    if (state.moveLimitReached &&
        state.configuration.linkedCargo?.cost?.consumeMove == true &&
        options.canMove) {
      return LinkedCargoOptions(
        decision: LinkedCargoDecision.unavailable,
        group: options.group,
        issue: LinkedCargoIssue.moveLimitReached,
      );
    }
    return options;
  }

  CargoAreaTransferOptions areaTransfers(
    GameState state,
    EntityId cargoId, {
    EntityId? areaId,
  }) {
    final options = state.configuration
        .transfersFor(state)
        .areaOptions(state.transfer, cargoId, areaId: areaId);
    return CargoAreaTransferOptions(
      options.targets.where(
        (target) =>
            !state.moveLimitReached ||
            state.configuration.consequence!
                    .point(target.pointId)!
                    .cost!
                    .consumeMove ==
                false,
      ),
      isIncomplete: options.isIncomplete,
    );
  }

  /// Forecast an already validated single command or atomic group distribution.
  /// Includes existing reservations, without moving owners or consuming a turn.
  Map<EntityId, GameBalanceView> previewBalance(
    GameState state,
    Map<EntityId, EntityId> assignments, {
    EntityId? areaId,
    EntityId? groupId,
    Map<EntityId, CargoRegion> balanceRegions = const {},
    CargoDestination? directDestination,
  }) {
    if (directDestination != null &&
        (groupId != null ||
            directDestination.kind != CargoDestinationKind.areaTransfer ||
            assignments.length != 1 ||
            directDestination.directShipId != assignments.values.single)) {
      return const {};
    }
    final transfers = state.configuration.transfersFor(state);
    if (!transfers.validBalanceChoices(
      state.transfer,
      assignments,
      balanceRegions,
    ))
      return const {};
    if (groupId != null) {
      final options = linkedGroup(state, groupId, areaId: areaId);
      if (!options.distributions.any((d) => d.sameAs(assignments)))
        return const {};
    } else {
      if (assignments.length != 1 || state.moveLimitReached) return const {};
      final entry = assignments.entries.single;
      final source = state.transfer.locate(entry.key);
      if (source == null ||
          !transfers
              .prepare(
                state.transfer,
                CargoTransferCommand(
                  cargoId: entry.key,
                  source: source.address,
                  destination:
                      directDestination ?? CargoDestination.ship(entry.value),
                  areaId: areaId,
                  balanceRegion: balanceRegions[entry.key],
                ),
              )
              .isValid)
        return const {};
    }
    final allocations = transfers.allocateBalance(
      state.transfer,
      assignments,
      regions: balanceRegions,
    );
    final views = <EntityId, GameBalanceView>{};
    for (final shipId in assignments.values.toSet()) {
      final ship = state.transfer.fleet.shipById(shipId)!;
      final projection = state.futureMoves.projectedBalance(ship);
      if (projection == null) continue;
      final weights = {...projection.regionWeights};
      for (final entry in assignments.entries.where((e) => e.value == shipId)) {
        final region = allocations[entry.key]!.region;
        weights[region] =
            weights[region]! + state.transfer.locate(entry.key)!.cargo.weight;
      }
      views[shipId] = GameBalanceView._(
        CargoBalanceProjection(
          configuration: projection.configuration,
          regionWeights: weights,
          reservations: const {},
        ),
      );
    }
    return Map.unmodifiable(views);
  }

  CargoLocation? locate(GameState state, EntityId cargoId) =>
      state.transfer.locate(cargoId);
  CargoMatchPlayerResult? matching(
    GameState state,
    EntityId shipId,
    EntityId cargoId,
  ) {
    final ship = state.transfer.fleet.pointForShip(shipId)?.ship;
    final cargo = state.transfer.locate(cargoId)?.cargo;
    if (ship == null || cargo == null) return null;
    return state.configuration.matching.evaluate(ship, cargo).playerResult;
  }
}
