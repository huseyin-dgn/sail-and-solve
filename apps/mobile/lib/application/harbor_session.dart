import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../development/harbor_development_level.dart';
import 'audio_service.dart';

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
  HarborSession({
    GameConfiguration? configuration,
    this.audio,
    this.endlessJournal,
    GameClock? clock,
    EntityId? firstSessionId,
    bool autoTick = true,
  }) : configuration =
           endlessJournal?.state.configuration ??
           configuration ??
           HarborDevelopmentLevel.configuration() {
    _clock = clock ?? StopwatchGameClock();
    _firstSessionId = firstSessionId;
    _start();
    if (this.configuration.timePolicy != null && autoTick)
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => pulseTime());
  }
  final GameAudioService? audio;
  late final GameClock _clock;
  Timer? _ticker;
  EntityId? _firstSessionId;
  int _lastClock = 0, _measured = 0;
  bool _presentationIntro = false;
  int _sampleTime() {
    final now = _clock.milliseconds;
    final delta = now >= _lastClock ? now - _lastClock : 0;
    // A regressing injected clock never grants time; retain its high-water mark.
    if (now > _lastClock) _lastClock = now;
    if (!_presentationIntro &&
        _state.status == GameSessionStatus.active &&
        (!busy ||
            configuration.timePolicy?.animationTime == GameAnimationTime.count))
      _measured += delta;
    return _measured;
  }

  /// A one-shot visual gate for a freshly opened Journey screen. The animation
  /// is not a command and must not consume the player's active time or rights.
  bool beginPresentationIntro() {
    if (!canInteract || _state.movesUsed != 0) return false;
    _sampleTime();
    _presentationIntro = true;
    return true;
  }

  void finishPresentationIntro({bool notify = true}) {
    if (_disposed || !_presentationIntro) return;
    _sampleTime();
    _presentationIntro = false;
    if (notify) notifyListeners();
  }

  void pulseTime() {
    if (_disposed ||
        _economyPending ||
        configuration.timePolicy == null ||
        _state.status != GameSessionStatus.active)
      return;
    final elapsed = _sampleTime();
    if (elapsed == _state.activeElapsedMilliseconds) return;
    final clockCommand = AdvanceGameTime(
      sessionId: _state.sessionId,
      expectedVersion: _state.version,
      activeMilliseconds: elapsed,
    );
    final r =
        endlessJournal?.execute(clockCommand) ??
        engine.execute(_state, clockCommand);
    if (r.isApplied) {
      _state = r.state;
      lastResult = r;
      _lastCommand = clockCommand;
      configuration = _state.configuration;
      _view = null;
      notifyListeners();
    }
  }

  static int _nextSession = 0;
  GameConfiguration configuration;
  final EndlessJournal? endlessJournal;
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
    if (configuration.consequence?.area(areaId) == null || !canInteract) return;
    _interactionAreaId = areaId;
    _view = null;
    notifyListeners();
  }

  GameOutcome get outcome => queries.outcome(_state);
  HarborTransition? transition;
  GameCommandResult? lastResult;
  // Read-only presentation evidence, paired with lastResult. No rule changes.
  GameCommand? _lastCommand;
  GameCommand? get lastCommand => _lastCommand;
  int _serial = 0;
  bool _disposed = false;
  bool _ownerValid = true;
  bool _economyPending = false;
  bool _pauseAfterEconomy = false;
  int get economyElapsed => configuration.timePolicy == null
      ? _state.activeElapsedMilliseconds
      : _measured;
  bool beginEconomy() {
    if (!canInteract) return false;
    _sampleTime();
    _economyPending = true;
    notifyListeners();
    return true;
  }

  void commitEconomy(GameCommandResult result) {
    if (_disposed) return;
    if (!_economyPending ||
        !result.isApplied ||
        !identical(result.state, endlessJournal?.state) ||
        result.state.sessionId != _state.sessionId)
      throw StateError('Invalid staged economy result');
    final before = _state;
    _state = result.state;
    configuration = _state.configuration;
    _view = null;
    _measured = _state.activeElapsedMilliseconds;
    _lastClock = _clock.milliseconds;
    lastResult = result;
    _lastCommand = null;
    audio?.result(before, result);
  }

  void endEconomy() {
    _economyPending = false;
    _lastClock = _clock.milliseconds;
    final pause = _pauseAfterEconomy;
    _pauseAfterEconomy = false;
    if (!_disposed &&
        _ownerValid &&
        pause &&
        _state.status == GameSessionStatus.active) {
      _execute(
        PauseGame(sessionId: _state.sessionId, expectedVersion: _state.version),
      );
    } else if (!_disposed) {
      notifyListeners();
    }
  }

  bool get busy => transition != null;
  bool get canInteract =>
      !_disposed &&
      _ownerValid &&
      !_economyPending &&
      !_presentationIntro &&
      !busy &&
      _state.status == GameSessionStatus.active;

  void _start() {
    _presentationIntro = false;
    _measured = 0;
    _lastClock = _clock.milliseconds;
    _view = null;
    _interactionAreaId = configuration.consequence?.areas.firstOrNull?.id;
    if (endlessJournal != null) {
      _state = endlessJournal!.state;
      _measured = _state.activeElapsedMilliseconds;
      return;
    }
    final initial = GameState.initial(
      sessionId: _firstSessionId ?? EntityId('prototype-${++_nextSession}'),
      configuration: configuration,
    );
    _firstSessionId = null;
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
    audio?.play(
      location?.isAccessible == true ? AudioCue.select : AudioCue.blocked,
      haptic: HapticCue.light,
    );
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
    CargoRegion? balanceRegion,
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
          balanceRegion: balanceRegion,
        ),
      ),
      animate: true,
    );
  }

  GameCommandResult? moveGroup(
    HarborSelection selection,
    LinkedCargoDistribution distribution, {
    Map<EntityId, CargoRegion> balanceRegions = const {},
  }) {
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
          balanceRegions: balanceRegions,
        ),
      ),
      animate: true,
    );
  }

  GameCommandResult? useAssistance(AssistanceKind kind) => canInteract
      ? _execute(
          UseAssistance(
            sessionId: state.sessionId,
            expectedVersion: state.version,
            kind: kind,
            areaId: interactionAreaId,
          ),
          animate:
              kind == AssistanceKind.undo || kind == AssistanceKind.checkpoint,
        )
      : null;

  /// Consume the configured hint allowance only after Core verifies a proof
  /// produced offline or by a bounded background developer request.
  GameCommandResult? useProvenHint(SolutionCertificate proof) => canInteract
      ? _execute(
          UseAssistance(
            sessionId: state.sessionId,
            expectedVersion: state.version,
            kind: AssistanceKind.hint,
            areaId: interactionAreaId,
            solutionProof: proof.toJson(),
          ),
        )
      : null;
  GameCommandResult? retryEndless() => canInteract
      ? _execute(
          RetryEndlessContent(
            sessionId: state.sessionId,
            expectedVersion: state.version,
          ),
          animate: true,
        )
      : null;
  GameCommandResult? endEndless() =>
      !_disposed && _ownerValid && configuration.endless != null
      ? _execute(
          EndEndlessRun(
            sessionId: state.sessionId,
            expectedVersion: state.version,
          ),
        )
      : null;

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

  GameCommandResult? createCheckpoint() => canInteract
      ? _execute(
          CreateCheckpoint(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
          ),
        )
      : null;
  GameCommandResult? restoreCheckpoint([GameCheckpoint? checkpoint]) {
    final selected = checkpoint ?? _state.checkpoint;
    return canInteract && selected != null
        ? _execute(
            RestoreCheckpoint(
              sessionId: _state.sessionId,
              expectedVersion: _state.version,
              checkpoint: selected,
            ),
            animate: true,
          )
        : null;
  }

  GameCommandResult? transform(TransformCargo command) =>
      canInteract ? _execute(command, animate: true) : null;

  GameCommandResult? pause() {
    if (_economyPending) {
      _pauseAfterEconomy = true;
      return null;
    }
    // Back navigation/backgrounding must still pause during an intro.
    finishPresentationIntro(notify: false);
    return canInteract
        ? _execute(
            PauseGame(
              sessionId: _state.sessionId,
              expectedVersion: _state.version,
            ),
          )
        : null;
  }

  GameCommandResult? resume() =>
      !_disposed && _ownerValid && _state.status == GameSessionStatus.paused
      ? _execute(
          ResumeGame(
            sessionId: _state.sessionId,
            expectedVersion: _state.version,
          ),
        )
      : null;

  GameCommandResult _execute(GameCommand command, {bool animate = false}) {
    if (_economyPending) throw StateError('Economy transaction in progress');
    final before = _state;
    final elapsed = configuration.timePolicy == null ? null : _sampleTime();
    final result =
        endlessJournal?.execute(command, activeElapsedMilliseconds: elapsed) ??
        engine.execute(before, command, activeElapsedMilliseconds: elapsed);
    audio?.result(before, result);
    lastResult = result;
    _lastCommand = command;
    if (!identical(result.state, before)) {
      _state = result.state;
      configuration = _state.configuration;
      _view = null;
    }
    if (result.isApplied) {
      _state = result.state;
      configuration = _state.configuration;
      _view = null;
      if (animate) transition = HarborTransition(++_serial, before, result);
    }
    notifyListeners();
    return result;
  }

  void finishAnimation(int serial) {
    if (_disposed || transition?.serial != serial) return;
    _sampleTime();
    transition = null;
    notifyListeners();
  }

  void restart() {
    if (_disposed || !_ownerValid || _economyPending) return;
    if (endlessJournal != null)
      throw StateError('Create a confirmed independent Endless run');
    _serial++;
    transition = null;
    lastResult = null;
    _lastCommand = null;
    audio?.endSession();
    _start();
    notifyListeners();
  }

  /// A profile change revokes this session even during a committed animation.
  void invalidateOwner() {
    if (_disposed || !_ownerValid) return;
    _ownerValid = false;
    finishPresentationIntro(notify: false);
    _serial++;
    transition = null;
    if (_state.status == GameSessionStatus.active && !_economyPending) {
      _execute(
        PauseGame(sessionId: _state.sessionId, expectedVersion: _state.version),
      );
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    audio?.endSession();
    _disposed = true;
    _serial++;
    transition = null;
    super.dispose();
  }
}

final class StopwatchGameClock implements GameClock {
  final Stopwatch _watch = Stopwatch()..start();
  @override
  int get milliseconds => _watch.elapsedMilliseconds;
}
