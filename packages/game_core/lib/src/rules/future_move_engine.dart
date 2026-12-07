part of 'game_engine.dart';

final class WaitFutureMove extends GameCommand {
  const WaitFutureMove({
    required super.sessionId,
    required int super.expectedVersion,
    this.untilNext = false,
  });
  final bool untilNext;
}

final class CancelFutureMove extends GameCommand {
  const CancelFutureMove({
    required super.sessionId,
    required int super.expectedVersion,
    required this.operationId,
  });
  final EntityId operationId;
}

/// Scheduling is part of GameEngine. Source removal, admission and flow remain
/// exclusively CargoTransfers operations; no trial transfer is executed.
extension _FutureMoveEngine on GameEngine {
  GameCommandResult _futureTransfer(GameState state, TransferCargo command) {
    final transfers = state.configuration.transfersFor(
      state,
      deferShipDepartures: true,
    );
    final plan = transfers.prepare(state.transfer, command.transfer);
    if (!plan.isValid) {
      final rejection = plan.rejection!;
      final status = switch (rejection.issue) {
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
        transfer: rejection,
      );
    }
    final delay =
        state.configuration.futureMove?.delayFor(command.transfer.cargoId) ?? 0;
    if (delay > 0 && plan.shipId != null) {
      // The issuing command commits turn T+1. Delay D expires at T+1+D;
      // scheduling never completes itself, including for D=1.
      final issued = state.turn + 1, due = state.turn + 1 + delay;
      final sequence = state.futureMoves.nextSequence;
      if (issued <= state.turn || due <= issued || sequence + 1 <= sequence) {
        return GameCommandResult._(
          state,
          GameCommandStatus.rejected,
          issue: GameCommandIssue.counterOverflow,
        );
      }
      final source = plan.source!;
      final operation = PendingCargoTransfer(
        areaId: plan.areaId,
        id: EntityId('future-$sequence'),
        sequence: sequence,
        cargoId: source.cargo.id,
        source: source.address,
        shipId: plan.shipId!,
        pointId: state.transfer.fleet.pointForShip(plan.shipId!)!.id,
        issuedTurn: issued,
        completionTurn: due,
        reservedCapacity: source.cargo.capacityUnits,
        reservedWeight: source.cargo.weight,
        balanceReservation: transfers.allocateBalance(
          state.transfer,
          {source.cargo.id: plan.shipId!},
          regions: {
            if (command.transfer.balanceRegion != null)
              source.cargo.id: command.transfer.balanceRegion!,
          },
        )[source.cargo.id],
      );
      final ledger = FutureMoveState(
        operations: [...state.futureMoves.operations, operation],
        cancellationsRemaining: state.futureMoves.cancellationsRemaining,
        nextSequence: sequence + 1,
      );
      return _futureStep(
        state,
        ledger: ledger,
        events: [
          GameEvent(
            GameEventKind.futureMoveScheduled,
            subjectId: operation.id,
            ownerId: operation.groupId ?? operation.cargoId,
            value: due,
          ),
        ],
      );
    }
    final result = transfers.execute(state.transfer, command.transfer);
    if (!result.isExecuted)
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.transferRejected,
        transfer: result,
      );
    return _futureStep(
      state,
      consumeMove: transfers
          .costFor(state.transfer, command.transfer)!
          .consumeMove,
      advanceTurn: transfers
          .costFor(state.transfer, command.transfer)!
          .advanceTurn,
      transfer: result.state,
      records: [result],
      events: _transferEvents(result),
    );
  }

  GameCommandResult _futureCommand(GameState state, GameCommand command) {
    GameCommandResult reject(GameCommandIssue issue) =>
        GameCommandResult._(state, GameCommandStatus.rejected, issue: issue);
    final config = state.configuration.futureMove;
    if (config?.enabled != true)
      return reject(GameCommandIssue.futureMoveDisabled);
    if (state.futureMoves.pending.isEmpty)
      return reject(GameCommandIssue.noPendingTransfer);
    if (command is CancelFutureMove) {
      final operation = state.futureMoves.pending
          .where((p) => p.id == command.operationId)
          .firstOrNull;
      if (operation == null) return reject(GameCommandIssue.noPendingTransfer);
      if (state.futureMoves.cancellationsRemaining == 0)
        return reject(GameCommandIssue.cancellationExhausted);
      final cost = config!.cancellationConsumesMove;
      if (cost == null)
        return reject(GameCommandIssue.cancellationPolicyRequired);
      if (cost && state.moveLimitReached)
        return reject(GameCommandIssue.moveLimitReached);
      return _futureStep(
        state,
        consumeMove: cost,
        ledger: FutureMoveState(
          operations: state.futureMoves.operations.map(
            (p) => identical(p, operation)
                ? p.withStatus(PendingTransferStatus.cancelled)
                : p,
          ),
          cancellationsRemaining: state.futureMoves.cancellationsRemaining - 1,
          nextSequence: state.futureMoves.nextSequence,
        ),
        events: [
          GameEvent(
            GameEventKind.futureMoveCancelled,
            subjectId: operation.id,
            ownerId: operation.groupId ?? operation.cargoId,
          ),
        ],
      );
    }
    if (state.moveLimitReached)
      return reject(GameCommandIssue.moveLimitReached);
    final wait = command as WaitFutureMove;
    final target = wait.untilNext
        ? state.futureMoves.pending
              .map((p) => p.completionTurn)
              .reduce((a, b) => a < b ? a : b)
        : state.turn + 1;
    var current = state;
    final events = <GameEvent>[];
    final records = <CargoTransferResult>[];
    while (current.turn < target &&
        !current.moveLimitReached &&
        !current.isTerminal) {
      final step = _futureStep(current);
      if (!step.isApplied)
        return events.isEmpty
            ? step
            : GameCommandResult._(
                current,
                GameCommandStatus.applied,
                events: events,
                transfers: records,
                transfer: records.lastOrNull,
              );
      current = step.state;
      events.addAll(step.events);
      records.addAll(step.transfers);
    }
    return GameCommandResult._(
      current,
      GameCommandStatus.applied,
      events: events,
      transfers: records,
      transfer: records.lastOrNull,
    );
  }

  GameState _futureSnapshot(
    GameState state,
    CargoTransferState transfer,
    FutureMoveState ledger,
    int turn,
    int moves,
    int version,
  ) => GameState._(
    runtime: state.runtime,
    activeElapsedMilliseconds: state.activeElapsedMilliseconds,
    sessionId: state.sessionId,
    configuration: state.configuration,
    transfer: transfer,
    futureMoves: ledger,
    status: GameSessionStatus.active,
    turn: turn,
    movesUsed: moves,
    version: version,
    undoRemaining: state.undoRemaining,
    history: null,
    checkpoint: null,
    undoBarrierVersion: version,
    checkpointRestoresUsed: state.checkpointRestoresUsed,
    lineage: state._lineage,
    requiresTransferVersion: true,
  );

  GameCommandResult _futureStep(
    GameState state, {
    FutureMoveState? ledger,
    CargoTransferState? transfer,
    bool consumeMove = true,
    bool advanceTurn = true,
    TransformationResult? transformation,
    List<CargoTransferResult> records = const [],
    List<GameEvent> events = const [],
  }) {
    final turn = state.turn + (advanceTurn ? 1 : 0),
        version = state.version + 1;
    final moves = state.movesUsed + (consumeMove ? 1 : 0);
    if ((advanceTurn && turn <= state.turn) ||
        version <= state.version ||
        (consumeMove && moves <= state.movesUsed)) {
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.counterOverflow,
      );
    }
    var nextLedger = ledger ?? state.futureMoves;
    var nextTransfer = transfer ?? state.transfer;
    final allRecords = [...records], allEvents = [...events];
    final due =
        nextLedger.pending.where((p) => p.completionTurn <= turn).toList()
          ..sort((a, b) {
            final time = a.completionTurn.compareTo(b.completionTurn);
            return time != 0 ? time : a.sequence.compareTo(b.sequence);
          });
    for (final operation in due) {
      FutureMoveState settled(PendingTransferStatus status) => FutureMoveState(
        operations: nextLedger.operations.map(
          (p) => p.id == operation.id ? p.withStatus(status) : p,
        ),
        cancellationsRemaining: nextLedger.cancellationsRemaining,
        nextSequence: nextLedger.nextSequence,
      );
      // Release only this reservation in the private proposal. Other reservations
      // still constrain admission and hold their ships against departure/FIFO.
      final proposal = settled(PendingTransferStatus.completed);
      final context = _futureSnapshot(
        state,
        nextTransfer,
        proposal,
        turn,
        moves,
        version,
      );
      CargoTransferResult? result;
      final completingBalance = {
        for (final member in operation.members)
          if (member.balanceReservation != null)
            member.cargoId: member.balanceReservation!,
      };
      if (operation.groupId != null) {
        if (operation.members.every(
          (member) =>
              nextTransfer.fleet.pointById(member.pointId)?.ship?.id ==
              member.shipId,
        )) {
          result = state.configuration
              .transfersFor(
                context,
                deferShipDepartures: true,
                completingBalanceReservations: completingBalance,
              )
              .executeGroup(
                nextTransfer,
                LinkedCargoTransferCommand(
                  groupId: operation.groupId!,
                  areaId: operation.areaId,
                  sources: {
                    for (final member in operation.members)
                      member.cargoId: member.source,
                  },
                  assignments: {
                    for (final member in operation.members)
                      member.cargoId: member.shipId,
                  },
                ),
              );
        }
      } else {
        final point = nextTransfer.fleet.pointById(operation.pointId);
        if (point?.ship?.id == operation.shipId) {
          result = state.configuration
              .transfersFor(
                context,
                deferShipDepartures: true,
                completingBalanceReservations: completingBalance,
              )
              .execute(
                nextTransfer,
                CargoTransferCommand(
                  areaId: operation.areaId,
                  cargoId: operation.cargoId,
                  source: operation.source,
                  destination: CargoDestination.ship(operation.shipId),
                ),
              );
        }
      }
      if (result?.isExecuted == true) {
        nextLedger = proposal;
        nextTransfer = result!.state;
        allRecords.add(result);
        allEvents.addAll(_transferEvents(result));
        allEvents.add(
          GameEvent(
            GameEventKind.futureMoveCompleted,
            subjectId: operation.id,
            ownerId: operation.groupId ?? operation.cargoId,
          ),
        );
      } else {
        // Atomic transfer rejection leaves the original owner untouched. Failed
        // operations release their lock/reservation and can be submitted anew.
        nextLedger = settled(PendingTransferStatus.failed);
        allEvents.add(
          GameEvent(
            GameEventKind.futureMoveFailed,
            subjectId: operation.id,
            ownerId: operation.groupId ?? operation.cargoId,
          ),
        );
      }
    }
    if (allRecords.any((record) => record.shipFlow != null)) {
      final context = _futureSnapshot(
        state,
        nextTransfer,
        nextLedger,
        turn,
        moves,
        version,
      );
      final settled = state.configuration
          .transfersFor(context)
          .settleShipDepartures(allRecords.last);
      nextTransfer = settled.state;
      allRecords[allRecords.length - 1] = settled;
      allEvents.addAll(
        _transferEvents(settled).where(
          (event) =>
              event.kind == GameEventKind.shipDeparted ||
              event.kind == GameEventKind.shipArrived,
        ),
      );
    }
    allEvents.addAll([
      if (consumeMove) GameEvent(GameEventKind.moveConsumed, value: moves),
      if (advanceTurn) GameEvent(GameEventKind.turnAdvanced, value: turn),
      if (state.configuration.moveLimit == moves)
        const GameEvent(GameEventKind.moveLimitReached),
      const GameEvent(GameEventKind.undoBarrier),
    ]);
    final candidate = _futureSnapshot(
      state,
      nextTransfer,
      nextLedger,
      turn,
      moves,
      version,
    );
    final result = _complete(
      candidate,
      events: allEvents,
      transformation: transformation,
      transfer: allRecords.lastOrNull,
    );
    return GameCommandResult._(
      result.state,
      result.status,
      events: result.events,
      transformation: transformation,
      transfer: allRecords.lastOrNull,
      transfers: allRecords,
    );
  }
}
