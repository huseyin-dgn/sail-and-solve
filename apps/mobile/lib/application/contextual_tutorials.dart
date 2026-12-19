part of 'tutorial_controller.dart';

/// Presentation definitions: IDs never encode a Journey level number.
enum ContextualLesson {
  selection('T01'),
  shipping('T02'),
  layers('T03'),
  balance('T04'),
  storage('T05'),
  transfer('T06'),
  linked('T07'),
  future('T08'),
  undo('T09'),
  outcome('T10');

  const ContextualLesson(this.id);
  final String id;
}

final class TutorialCue {
  const TutorialCue(
    this.lesson,
    this.targetKey, {
    this.cargoId,
    this.subjectId,
  });
  final ContextualLesson lesson;
  final String targetKey;
  final EntityId? cargoId, subjectId;
}

/// Live specialization of the existing tutorial controller. It owns neither
/// the HarborSession nor commands; it observes real Core receipts/selection.
final class ContextualTutorialController extends TutorialController {
  ContextualTutorialController({
    required super.app,
    required this.session,
    required this.selection,
  }) : super(topic: TutorialTopic.introduction) {
    _previous = session.state;
    _seen = session.lastResult;
    session.addListener(_observe);
    selection.addListener(_observe);
    _observe();
  }
  final HarborSession session;
  final HarborSelectionController selection;
  late GameState _previous;
  GameCommandResult? _seen;
  TutorialCue? cue;
  bool saveFailed = false, _saving = false, _closed = false;
  final _handled = <String>{};
  final _pending = <String, TutorialStatus>{};

  bool _pendingLesson(ContextualLesson lesson) {
    if (_handled.contains(lesson.id)) return false;
    final p = app.contextualTutorials[lesson.id];
    if (p?.status == TutorialStatus.inProgress) return true; // Explicit replay.
    if (p?.completedOnce == true || p?.status == TutorialStatus.skipped)
      return false;
    final experienced =
        app.playerProgression.sequence > 0 ||
        !app.playerProgression.journeyStatistics.completeHistory ||
        app.tutorials.forTopic(TutorialTopic.introduction).completedOnce;
    if (experienced &&
        [
          ContextualLesson.selection,
          ContextualLesson.shipping,
          ContextualLesson.outcome,
        ].contains(lesson))
      return false;
    final oldTopic = switch (lesson) {
      ContextualLesson.balance => TutorialTopic.cargoBalance,
      ContextualLesson.transfer => TutorialTopic.consequence,
      ContextualLesson.linked => TutorialTopic.linkedCargo,
      ContextualLesson.future => TutorialTopic.futureMove,
      _ => null,
    };
    return oldTopic == null || !app.tutorials.forTopic(oldTopic).completedOnce;
  }

  List<EntityId> get _cargo =>
      session.view.accessibleCargo.map((c) => c.cargoId).toList();
  HarborSelection _options(EntityId id) => HarborSelection(
    session.state.sessionId,
    session.state.version,
    id,
    session.state.transfer.locate(id)!.address,
    HarborSession.queries.selectCargo(
      session.state,
      id,
      areaId: session.interactionAreaId,
    ),
    session.interactionAreaId,
  );

  TutorialCue? _candidate(ContextualLesson lesson) {
    final state = session.state, view = session.view;
    final ids = _cargo;
    final chosen = selection.selection?.cargoId;
    if (chosen != null && ids.remove(chosen)) ids.insert(0, chosen);
    switch (lesson) {
      case ContextualLesson.selection:
        if (ids.isNotEmpty && chosen == null)
          return TutorialCue(
            lesson,
            'arena-${ids.first.value}',
            cargoId: ids.first,
          );
      case ContextualLesson.shipping:
        for (final id in ids) {
          final targets = _options(id).options.targets;
          if (targets.isEmpty) continue;
          final dock = state.transfer.fleet.pointForShip(targets.first.shipId);
          if (dock != null)
            return TutorialCue(
              lesson,
              chosen == id
                  ? 'dense-dock-${dock.id.value}'
                  : 'arena-${id.value}',
              cargoId: id,
              subjectId: targets.first.shipId,
            );
        }
      case ContextualLesson.layers:
        for (final blocked in view.blockedCargo) {
          final location = state.transfer.locate(blocked.source!.cargoId);
          if (location?.blockingCargoIds.length != 1) continue;
          for (final blocker in location?.blockingCargoIds ?? <EntityId>[]) {
            if (ids.contains(blocker))
              return TutorialCue(
                lesson,
                'arena-${blocker.value}',
                cargoId: blocker,
                subjectId: blocked.source!.cargoId,
              );
          }
        }
      case ContextualLesson.balance:
        for (final id in ids) {
          final group = state.configuration.linkedCargo?.groupFor(id);
          final linked = group == null
              ? null
              : HarborSession.queries.linkedGroup(
                  state,
                  group.id,
                  areaId: session.interactionAreaId,
                );
          final ships = <EntityId>{
            ..._options(id).options.targets.map((t) => t.shipId),
            if (linked?.canMove == true)
              ...linked!.distributions.expand((d) => d.assignments.values),
          };
          for (final shipId in ships) {
            final ship = state.transfer.fleet.shipById(shipId);
            if (ship?.balance == null) continue;
            return TutorialCue(
              lesson,
              chosen == id
                  ? 'dense-dock-${state.transfer.fleet.pointForShip(ship!.id)!.id.value}'
                  : 'arena-${id.value}',
              cargoId: id,
              subjectId: ship!.id,
            );
          }
        }
      case ContextualLesson.storage:
        for (final id in ids) {
          final options = _options(id).options;
          if (options.decision == CargoMoveDecision.storageConfirmation &&
              options.targets.isEmpty &&
              options.areaTargets.isEmpty) {
            return TutorialCue(
              lesson,
              chosen == id ? 'dense-storage' : 'arena-${id.value}',
              cargoId: id,
            );
          }
        }
      case ContextualLesson.transfer:
        for (final id in ids) {
          final targets = _options(id).options.areaTargets;
          if (targets.isNotEmpty)
            return TutorialCue(
              lesson,
              chosen == id
                  ? 'consequence-transfer-${targets.first.pointId.value}'
                  : 'arena-${id.value}',
              cargoId: id,
            );
        }
      case ContextualLesson.linked:
        for (final id in ids) {
          final group = state.configuration.linkedCargo?.groupFor(id);
          if (group == null) continue;
          final options = HarborSession.queries.linkedGroup(
            state,
            group.id,
            areaId: session.interactionAreaId,
          );
          if (options.canMove) {
            final dock = chosen == id
                ? view.loadingPoints
                      .where(
                        (d) =>
                            d.ship != null &&
                            selection.accepts(
                              CargoDestination.ship(d.ship!.id),
                            ),
                      )
                      .firstOrNull
                : null;
            return TutorialCue(
              lesson,
              dock == null
                  ? 'arena-${id.value}'
                  : 'dense-dock-${dock.id.value}',
              cargoId: id,
              subjectId: group.id,
            );
          }
        }
      case ContextualLesson.future:
        if (view.futureMove.canWait) return TutorialCue(lesson, 'future-wait');
      case ContextualLesson.undo:
        if (view.canUndo) return TutorialCue(lesson, 'gameplay-undo-control');
      case ContextualLesson.outcome:
        final replay =
            app.contextualTutorials[lesson.id]?.status ==
            TutorialStatus.inProgress;
        final nearGoal =
            view.outcome.initialCargoCount - view.outcome.completedGoalCount <=
            1;
        final nearLimit =
            view.movesRemaining != null && view.movesRemaining! <= 3;
        final nearTime =
            view.remainingMilliseconds != null &&
            view.remainingMilliseconds! <= 30000;
        if (state.movesUsed > 0 &&
            (replay || nearGoal || nearLimit || nearTime))
          return TutorialCue(lesson, 'compact-harbor-summary');
    }
    return null;
  }

  bool _succeeded(TutorialCue c, GameCommandResult result, GameState before) {
    final events = result.events;
    bool event(GameEventKind kind) => events.any((e) => e.kind == kind);
    bool mechanic(String id) => events.any(
      (e) => e.kind == GameEventKind.mechanicUsed && e.subjectId?.value == id,
    );
    bool moved() => events.any(
      (e) => e.kind == GameEventKind.cargoMoved && e.subjectId == c.cargoId,
    );
    final location = c.cargoId == null
        ? null
        : result.state.transfer.locate(c.cargoId!);
    return switch (c.lesson) {
      ContextualLesson.selection =>
        false, // Proven by the selection controller.
      ContextualLesson.shipping =>
        moved() &&
            [
              CargoLocationKind.activeShip,
              CargoLocationKind.departedShip,
            ].contains(location?.kind),
      ContextualLesson.layers =>
        before.transfer.locate(c.subjectId!)?.isAccessible == false &&
            result.state.transfer.locate(c.subjectId!)?.isAccessible == true &&
            event(GameEventKind.cargoOpened),
      ContextualLesson.balance => moved() && mechanic('cargoBalance'),
      ContextualLesson.storage =>
        moved() && location?.kind == CargoLocationKind.storage,
      ContextualLesson.transfer =>
        moved() &&
            (location?.kind == CargoLocationKind.transferPoint ||
                mechanic('consequence')),
      ContextualLesson.linked =>
        mechanic('linkedCargo') &&
            result.transfers.any((t) => t.groupId == c.subjectId),
      ContextualLesson.future =>
        session.lastCommand is WaitFutureMove &&
            before.futureMoves.pending.isNotEmpty &&
            result.state.turn > before.turn &&
            event(GameEventKind.turnAdvanced),
      ContextualLesson.undo => event(GameEventKind.undoCompleted),
      ContextualLesson.outcome =>
        event(GameEventKind.gameWon) || event(GameEventKind.gameLost),
    };
  }

  void _observe() {
    if (_disposed) return;
    if (!validOwner) {
      cue = null;
      _pending.clear();
      notifyListeners();
      return;
    }
    final state = session.state, result = session.lastResult;
    final active = cue;
    if (state.sessionId != _previous.sessionId) cue = null;
    if (result != null && !identical(result, _seen)) {
      _seen = result;
      if (result.isApplied &&
          identical(result.state, state) &&
          active != null &&
          _previous.sessionId == state.sessionId &&
          _succeeded(active, result, _previous)) {
        _finish(active.lesson.id, TutorialStatus.completed);
      }
    }
    _previous = state;
    if (cue?.lesson == ContextualLesson.selection &&
        selection.selection != null) {
      final s = selection.selection!;
      if (session.isCurrent(s) &&
          state.transfer.locate(s.cargoId)?.isAccessible == true) {
        _finish(cue!.lesson.id, TutorialStatus.completed);
      }
    }
    if (_closed ||
        saveFailed ||
        state.isTerminal ||
        state.status != GameSessionStatus.active) {
      cue = null;
    } else {
      try {
        final replay = app.contextualTutorials.entries
            .where((e) => e.value.status == TutorialStatus.inProgress)
            .map((e) => e.key)
            .toSet();
        final priority = [
          ContextualLesson.selection,
          ContextualLesson.shipping,
          ContextualLesson.outcome,
          ...ContextualLesson.values.where(
            (l) => ![
              ContextualLesson.selection,
              ContextualLesson.shipping,
              ContextualLesson.outcome,
            ].contains(l),
          ),
        ];
        final order = [
          ...priority.where((l) => replay.contains(l.id)),
          ...priority.where((l) => !replay.contains(l.id)),
        ];
        // Keep the current lesson until it is impossible or fulfilled.
        final current = cue?.lesson;
        cue = current != null && _pendingLesson(current)
            ? _candidate(current)
            : null;
        cue ??= order
            .where(_pendingLesson)
            .map(_candidate)
            .whereType<TutorialCue>()
            .firstOrNull;
      } catch (_) {
        saveFailed = true;
        cue = null;
      }
    }
    notifyListeners();
  }

  void _finish(String id, TutorialStatus status) {
    _handled.add(id);
    _pending[id] = status;
    cue = null;
    unawaited(_flush());
  }

  Future<void> _flush() async {
    if (_saving || _disposed || !validOwner) return;
    _saving = true;
    try {
      while (_pending.isNotEmpty && validOwner) {
        final entry = _pending.entries.first;
        await app.recordContextualTutorial(entry.key, entry.value);
        if (_pending[entry.key] == entry.value) _pending.remove(entry.key);
      }
      saveFailed = false;
    } catch (_) {
      if (validOwner) saveFailed = true;
    } finally {
      _saving = false;
      if (!_disposed) _observe();
    }
  }

  Future<void> retrySave() async {
    saveFailed = false;
    await _flush();
  }

  void skipContextual() {
    if (cue case final TutorialCue c)
      _finish(c.lesson.id, TutorialStatus.skipped);
    _observe();
  }

  void closeContextual() {
    skipContextual();
    _closed = true;
    saveFailed = false;
    cue = null;
    notifyListeners();
  }

  @override
  void _changed() => _observe();
  @override
  void dispose() {
    session.removeListener(_observe);
    selection.removeListener(_observe);
    super.dispose(); // The external HarborSession is never owned here.
  }
}
