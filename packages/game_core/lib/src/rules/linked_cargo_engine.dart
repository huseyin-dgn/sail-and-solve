part of 'game_engine.dart';

final class TransferCargoGroup extends GameCommand {
  const TransferCargoGroup({
    required super.sessionId,
    required int super.expectedVersion,
    required this.transfer,
  });
  final LinkedCargoTransferCommand transfer;
}

extension _LinkedCargoEngine on GameEngine {
  GameCommandResult _linkedTransfer(
    GameState state,
    TransferCargoGroup command,
  ) {
    final transfers = state.configuration.transfersFor(
      state,
      deferShipDepartures: state.futureMoves.pending.isNotEmpty,
    );
    final issue = transfers.groupCommandIssue(state.transfer, command.transfer);
    if (issue != null)
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.transferRejected,
        transfer: transfers.executeGroup(state.transfer, command.transfer),
      );
    final options = transfers.groupOptions(
      state.transfer,
      command.transfer.groupId,
      areaId: command.transfer.areaId,
    );
    final cost = state.configuration.linkedCargo!.cost!;
    if (cost.consumeMove && state.moveLimitReached)
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.moveLimitReached,
      );
    if (options.delayTurns > 0) {
      final issued = state.turn + 1, due = issued + options.delayTurns;
      final sequence = state.futureMoves.nextSequence;
      if (issued <= state.turn || due <= issued || sequence + 1 <= sequence) {
        return GameCommandResult._(
          state,
          GameCommandStatus.rejected,
          issue: GameCommandIssue.counterOverflow,
        );
      }
      final balanceAllocations = transfers.allocateBalance(
        state.transfer,
        command.transfer.assignments,
        regions: command.transfer.balanceRegions,
      );
      final members = options.group!.memberIds.map((id) {
        final source = state.transfer.locate(id)!,
            ship = command.transfer.assignments[id]!;
        return PendingCargoMember(
          cargoId: id,
          source: source.address,
          shipId: ship,
          pointId: state.transfer.fleet.pointForShip(ship)!.id,
          areaId: options.areaId,
          reservedCapacity: source.cargo.capacityUnits,
          reservedWeight: source.cargo.weight,
          balanceReservation: balanceAllocations[id],
        );
      }).toList();
      final first = members.first;
      final operation = PendingCargoTransfer(
        id: EntityId('future-$sequence'),
        groupId: options.group!.id,
        sequence: sequence,
        cargoId: first.cargoId,
        source: first.source,
        shipId: first.shipId,
        pointId: first.pointId,
        areaId: first.areaId,
        issuedTurn: issued,
        completionTurn: due,
        reservedCapacity: first.reservedCapacity,
        reservedWeight: first.reservedWeight,
        additionalMembers: members.skip(1),
        balanceReservation: first.balanceReservation,
      );
      return _futureStep(
        state,
        ledger: FutureMoveState(
          operations: [...state.futureMoves.operations, operation],
          cancellationsRemaining: state.futureMoves.cancellationsRemaining,
          nextSequence: sequence + 1,
        ),
        events: [
          GameEvent(
            GameEventKind.futureMoveScheduled,
            subjectId: operation.id,
            ownerId: options.group!.id,
            value: due,
          ),
        ],
      );
    }
    final result = transfers.executeGroup(state.transfer, command.transfer);
    if (!result.isExecuted)
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.transferRejected,
        transfer: result,
      );
    if (state.futureMoves.pending.isNotEmpty)
      return _futureStep(
        state,
        transfer: result.state,
        consumeMove: cost.consumeMove,
        advanceTurn: cost.advanceTurn,
        records: [result],
        events: _transferEvents(result),
      );
    return _commitTransfer(
      state,
      command,
      result,
      moveCost: cost.consumeMove ? 1 : 0,
      turnCost: cost.advanceTurn ? 1 : 0,
    );
  }
}
