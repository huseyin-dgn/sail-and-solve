import '../entities/cargo_container.dart';
import '../entities/cargo_transfer_state.dart';
import '../entities/entity_id.dart';
import '../entities/matching_rules.dart';
import '../entities/transformation.dart';
import 'cargo_acceptance.dart';
import 'cargo_matching.dart';
import 'cargo_transfers.dart';
import 'game_engine.dart';
import 'game_queries.dart';

/// Advice, never a second move validator or an automatic recovery command.
/// Core commands and outcomes remain authoritative; declining advice does not
/// consume a move, rights, history, random state or an economy transaction.
final class TransformationSafetyWarning {
  TransformationSafetyWarning(
    Iterable<EntityId> cargoIds, {
    this.endsRun = false,
  }) : cargoIds = List.unmodifiable(cargoIds);
  final List<EntityId> cargoIds;
  final bool endsRun;
}

final class TransformationSafetyQueries {
  const TransformationSafetyQueries();

  List<TransformationRecipe> _recipes(GameState state, CargoContainer cargo) =>
      [
        for (final recipe
            in state.configuration.transformation?.recipes ??
                <TransformationRecipe>[])
          if (recipe.visibility == MatchVisibility.visible &&
              recipe.inputConditionIds.any(
                (id) =>
                    state.configuration.matching
                        .evaluateCondition(id, cargo)
                        .status ==
                    CargoMatchStatus.matched,
              ))
            recipe,
      ];

  List<EntityId> strandedInputs(GameState state) {
    if (state.configuration.transformation?.enabled != true) return const [];
    final ships = [
      ...state.transfer.fleet.activeShips,
      ...state.transfer.fleet.queue.ships,
    ];
    if (ships.isEmpty) return const [];
    return [
      for (final cargo in state.transfer.allCargo)
        if (_stranded(
          state,
          cargo,
          ships.every(
            (ship) =>
                state.configuration.matching.check(ship, cargo) ==
                CargoMatchingDecision.rejected,
          ),
        ))
          cargo.id,
    ];
  }

  bool _stranded(GameState state, CargoContainer cargo, bool noShipAccepts) {
    if (!noShipAccepts || state.futureMoves.isLocked(cargo.id)) return false;
    final source = state.transfer.locate(cargo.id);
    final kind = switch (source?.kind) {
      CargoLocationKind.storage => TransformationSource.storage,
      CargoLocationKind.transferPoint => TransformationSource.transferPoint,
      _ => null,
    };
    if (kind == null) return false;
    final recipes = _recipes(state, cargo);
    // A supported alternative source deliberately defers to the real recipe
    // planner (including its area, group, accessibility and rights policies).
    return recipes.isNotEmpty &&
        recipes.every((r) => !r.sources.contains(kind));
  }

  TransformationSafetyWarning? beforeTransfer(
    GameState state,
    CargoTransferCommand command,
  ) {
    if (state.configuration.transformation?.enabled != true ||
        command.destination.kind == CargoDestinationKind.ship ||
        command.destination.kind == CargoDestinationKind.transformation ||
        command.destination.kind == CargoDestinationKind.wagon)
      return null;
    final source = state.transfer.locate(command.cargoId);
    if (source == null || _recipes(state, source.cargo).isEmpty) return null;
    final preview = const GameEngine().execute(
      state,
      TransferCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: command,
      ),
    );
    if (!preview.isApplied || const GameQueries().canUndo(preview.state))
      return null;
    return strandedInputs(preview.state).contains(command.cargoId)
        ? TransformationSafetyWarning([
            command.cargoId,
          ], endsRun: preview.state.isTerminal)
        : null;
  }

  /// Old saves may already contain displaced raw inputs. Preview uses the
  /// actual immutable engine transition, not a timer or a hand-written move
  /// count. It never adopts the preview as the live session state.
  TransformationSafetyWarning? beforeTransformation(
    GameState state,
    TransformCargo command,
  ) => beforeCommand(state, command);

  TransformationSafetyWarning? beforeCommand(
    GameState state,
    GameCommand command,
  ) {
    final stranded = strandedInputs(state);
    if (stranded.isEmpty) return null;
    final preview = const GameEngine().execute(state, command);
    return preview.isApplied && preview.state.status == GameSessionStatus.lost
        ? TransformationSafetyWarning(stranded, endsRun: true)
        : null;
  }
}
