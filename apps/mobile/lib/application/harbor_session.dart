import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../development/harbor_development_level.dart';

/// Captures the exact session/version/source presented by a dialog. No cached
/// selection is authoritative: GameEngine revalidates every submitted command.
final class HarborSelection {
  const HarborSelection(
    this.sessionId,
    this.version,
    this.cargoId,
    this.source,
    this.options, [
    this.areaId,
    this.linkedGroup,
  ]);
  final EntityId sessionId;
  final int version;
  final EntityId cargoId;
  final CargoAddress source;
  final EntityId? areaId;
  final LinkedCargoOptions? linkedGroup;
  final GameSelection options;
}

final class HarborTransition {
  const HarborTransition(this.serial, this.before, this.result);
  final int serial;
  final GameState before;
  final GameCommandResult result;
}

/// Presentation coordinator. All state, moves, rights and outcomes come from
/// GameEngine. Animation completion only releases the input gate.
final class HarborSession extends ChangeNotifier {
  HarborSession({GameConfiguration? configuration})
    : configuration = configuration ?? HarborDevelopmentLevel.configuration() {
    _start();
  }
  static int _nextSession = 0;
  final GameConfiguration configuration;
  static const engine = GameEngine();
  static const queries = GameQueries();
  late GameState _state;
  GameState get state => _state;
  GamePlayerView? _view;
  EntityId? _interactionAreaId;
  EntityId? get interactionAreaId => _interactionAreaId;
  GamePlayerView get view =>
      _view ??= queries.snapshot(_state, areaId: _interactionAreaId);
  void setInteractionArea(EntityId areaId) {
    if (configuration.consequence?.area(areaId) == null || busy) return;
    _interactionAreaId = areaId;
    _view = null;
    notifyListeners();
  }

  GameOutcome get outcome => queries.outcome(_state);
  HarborTransition? transition;
  GameCommandResult? lastResult;
  int _serial = 0;
  bool _disposed = false;
  bool get busy => transition != null;
  bool get canInteract =>
      !_disposed && !busy && _state.status == GameSessionStatus.active;

  void _start() {
    _view = null;
    _interactionAreaId = configuration.consequence?.areas.firstOrNull?.id;
    final initial = GameState.initial(
      sessionId: EntityId('prototype-${++_nextSession}'),
      configuration: configuration,
    );
    _state = engine
        .execute(
          initial,
          StartGame(sessionId: initial.sessionId, expectedVersion: 0),
        )
        .state;
  }

  HarborSelection? select(EntityId id) {
    if (!canInteract) return null;
    final location = queries.locate(_state, id);
    if (location == null) return null;
    return HarborSelection(
      _state.sessionId,
      _state.version,
      id,
      location.address,
      queries.selectCargo(_state, id, areaId: _interactionAreaId),
      _interactionAreaId,
      configuration.linkedCargo?.groupFor(id) == null
          ? null
          : queries.linkedGroup(
              _state,
              configuration.linkedCargo!.groupFor(id)!.id,
              areaId: _interactionAreaId,
            ),
    );
  }

  bool isCurrent(HarborSelection selection) =>
      canInteract &&
      selection.sessionId == _state.sessionId &&
      selection.version == _state.version &&
      selection.areaId == _interactionAreaId;

  GameCommandResult? move(
    HarborSelection selection,
    CargoDestination destination, {
    bool confirmStorage = false,
  }) {
    if (!canInteract) return null;
    return _execute(
      TransferCargo(
        sessionId: selection.sessionId,
        expectedVersion: selection.version,
        transfer: CargoTransferCommand(
          areaId: selection.areaId,
          cargoId: selection.cargoId,
          source: selection.source,
          destination: destination,
          confirmStorage: confirmStorage,
        ),
      ),
      animate: true,
    );
  }

  GameCommandResult? moveGroup(
    HarborSelection selection,
    LinkedCargoDistribution distribution,
  ) {
    if (!canInteract || selection.linkedGroup?.group == null) return null;
    return _execute(
      TransferCargoGroup(
        sessionId: selection.sessionId,
        expectedVersion: selection.version,
        transfer: LinkedCargoTransferCommand(
          groupId: selection.linkedGroup!.group!.id,
          sources: selection.linkedGroup!.sources,
          assignments: distribution.assignments,
          areaId: selection.areaId,
        ),
      ),
      animate: true,
    );
  }

  GameCommandResult? undo() => canInteract
      ? _execute(
          UndoCommand(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
          ),
          animate: true,
        )
      : null;
  GameCommandResult? waitFutureMove({bool untilNext = false}) => canInteract
      ? _execute(
          WaitFutureMove(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
            untilNext: untilNext,
          ),
          animate: true,
        )
      : null;
  GameCommandResult? cancelFutureMove(EntityId operationId) => canInteract
      ? _execute(
          CancelFutureMove(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
            operationId: operationId,
          ),
          animate: true,
        )
      : null;

  GameCommandResult? transform(TransformCargo command) =>
      canInteract ? _execute(command, animate: true) : null;

  GameCommandResult? pause() => canInteract
      ? _execute(
          PauseGame(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
          ),
        )
      : null;
  GameCommandResult? resume() =>
      !_disposed && _state.status == GameSessionStatus.paused
      ? _execute(
          ResumeGame(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
          ),
        )
      : null;

  GameCommandResult _execute(GameCommand command, {bool animate = false}) {
    final before = _state;
    final result = engine.execute(before, command);
    lastResult = result;
    if (result.isApplied) {
      _state = result.state;
      _view = null;
      if (animate) transition = HarborTransition(++_serial, before, result);
    }
    notifyListeners();
    return result;
  }

  void finishAnimation(int serial) {
    if (_disposed || transition?.serial != serial) return;
    transition = null;
    notifyListeners();
  }

  void restart() {
    if (_disposed) return;
    _serial++;
    transition = null;
    lastResult = null;
    _start();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _serial++;
    transition = null;
    super.dispose();
  }
}
