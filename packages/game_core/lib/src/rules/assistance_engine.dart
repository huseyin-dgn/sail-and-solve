part of 'game_engine.dart';

enum AssistanceKind {
  hint,
  undo,
  storageCapacity,
  retrieval,
  checkpoint,
  moves,
  time,
}

enum AssistanceRewindPolicy { preserveSpentAndBarrierOnGrant }

final class AssistanceGrant {
  AssistanceGrant({
    required this.uses,
    required this.amount,
    required this.maximum,
  }) {
    if (uses < 0 || amount < 0 || maximum < 0)
      throw ArgumentError('Invalid assistance grant');
  }
  final int uses, amount, maximum;
}

final class AssistancePolicy {
  AssistancePolicy({
    required Map<AssistanceKind, AssistanceGrant> grants,
    required Iterable<GameMode> modes,
    required this.rewindPolicy,
    this.includeUndo = false,
    this.includeCheckpoint = false,
    this.paidHintLimit = 0,
  }) : grants = Map.unmodifiable(grants),
       modes = Set.unmodifiable(modes) {
    if (paidHintLimit < 0 ||
        paidHintLimit > 100 ||
        this.modes.isEmpty ||
        grants.keys.any(
          (k) => k == AssistanceKind.undo || k == AssistanceKind.checkpoint,
        ) ||
        grants.entries.any(
          (e) => e.key != AssistanceKind.hint && e.value.amount <= 0,
        )) {
      throw ArgumentError('Existing rights cannot have parallel ledgers');
    }
  }
  final Map<AssistanceKind, AssistanceGrant> grants;
  final Set<GameMode> modes;
  final AssistanceRewindPolicy rewindPolicy;
  final bool includeUndo, includeCheckpoint;
  final int paidHintLimit;
}

final class AssistanceView {
  const AssistanceView(
    this.kind,
    this.total,
    this.used,
    this.remaining,
    this.available,
  );
  final AssistanceKind kind;
  final int total, used, remaining;
  final bool available;
}

enum GameHintKind {
  transfer,
  linkedGroup,
  wait,
  cancel,
  transformation,
  undo,
  checkpoint,
}

final class GameHint {
  GameHint({
    required this.sessionId,
    required this.version,
    required this.kind,
    this.cargoId,
    this.destination,
    this.groupId,
    this.stationId,
    this.recipeId,
    this.hasSolutionProof = false,
    Map<EntityId, EntityId> assignments = const {},
  }) : assignments = Map.unmodifiable(assignments);
  final EntityId sessionId;
  final int version;
  final GameHintKind kind;
  final EntityId? cargoId, groupId, stationId, recipeId;
  final CargoDestination? destination;
  final Map<EntityId, EntityId> assignments;
  final bool hasSolutionProof;
  bool isCurrent(GameState s) =>
      s.sessionId == sessionId &&
      s.version == version &&
      s.status == GameSessionStatus.active;
}

/// Aggregate extension state. Rights are never copied from rewind snapshots.
final class SessionRuntime {
  const SessionRuntime({
    this.used = const {},
    this.mechanics = const {},
    this.settledMechanics = const {},
    this.paidHints = 0,
    this.extraMoves = 0,
    this.extraMilliseconds = 0,
    this.undoUsed = 0,
    this.checkpointsUsed = 0,
    this.sequence = 0,
    this.stage = 0,
    this.waveRoots = const [],
    this.placements = const [],
    this.endlessIssue,
    this.ended = false,
    this.hint,
    this.archive = const EndlessArchiveTotals(),
  });
  final Map<AssistanceKind, int> used;
  final Map<String, int> mechanics;
  final Map<String, int> settledMechanics;
  final int paidHints;
  final int extraMoves,
      extraMilliseconds,
      undoUsed,
      checkpointsUsed,
      sequence,
      stage;
  final List<Set<EntityId>> waveRoots;
  final List<EndlessPlacement> placements;
  final EndlessContentIssue? endlessIssue;
  final bool ended;
  final GameHint? hint;
  final EndlessArchiveTotals archive;
  int get helperUses => used.values.fold(0, (a, b) => a + b);
  SessionRuntime copy({
    Map<AssistanceKind, int>? used,
    Map<String, int>? mechanics,
    Map<String, int>? settledMechanics,
    int? paidHints,
    int? extraMoves,
    int? extraMilliseconds,
    int? undoUsed,
    int? checkpointsUsed,
    int? sequence,
    int? stage,
    List<Set<EntityId>>? waveRoots,
    List<EndlessPlacement>? placements,
    Object? endlessIssue = _unspecified,
    bool? ended,
    Object? hint = _unspecified,
    EndlessArchiveTotals? archive,
  }) => SessionRuntime(
    used: Map.unmodifiable(used ?? this.used),
    mechanics: Map.unmodifiable(mechanics ?? this.mechanics),
    settledMechanics: Map.unmodifiable(
      settledMechanics ?? this.settledMechanics,
    ),
    paidHints: paidHints ?? this.paidHints,
    extraMoves: extraMoves ?? this.extraMoves,
    extraMilliseconds: extraMilliseconds ?? this.extraMilliseconds,
    undoUsed: undoUsed ?? this.undoUsed,
    checkpointsUsed: checkpointsUsed ?? this.checkpointsUsed,
    sequence: sequence ?? this.sequence,
    stage: stage ?? this.stage,
    waveRoots: List.unmodifiable(
      (waveRoots ?? this.waveRoots).map((r) => Set<EntityId>.unmodifiable(r)),
    ),
    placements: List.unmodifiable(placements ?? this.placements),
    endlessIssue: identical(endlessIssue, _unspecified)
        ? this.endlessIssue
        : endlessIssue as EndlessContentIssue?,
    ended: ended ?? this.ended,
    hint: identical(hint, _unspecified) ? this.hint : hint as GameHint?,
    archive: archive ?? this.archive,
  );
}

const _unspecified = Object();

GameState _runtimeCopy(
  GameState s, {
  SessionRuntime? runtime,
  GameConfiguration? configuration,
  CargoTransferState? transfer,
  FutureMoveState? futureMoves,
  int? version,
  int? undoRemaining,
  GameSessionStatus? status,
  GameOutcome? outcome,
  bool barrier = false,
  EntityId? sessionId,
}) => GameState._(
  runtime: runtime ?? s.runtime,
  outcome: outcome,
  configuration: configuration ?? s.configuration,
  activeElapsedMilliseconds: s.activeElapsedMilliseconds,
  sessionId: sessionId ?? s.sessionId,
  transfer: transfer ?? s.transfer,
  futureMoves: futureMoves ?? s.futureMoves,
  status: status ?? s.status,
  version: version ?? s.version,
  turn: s.turn,
  movesUsed: s.movesUsed,
  undoRemaining: undoRemaining ?? s.undoRemaining,
  history: barrier ? null : s.history,
  undoBarrierVersion: barrier ? version ?? s.version : s.undoBarrierVersion,
  checkpoint: barrier ? null : s.checkpoint,
  checkpointRestoresUsed: s.checkpointRestoresUsed,
  lineage: sessionId == null ? s._lineage : Object(),
  requiresTransferVersion: barrier || s._requiresTransferVersion,
);

final class UseAssistance extends GameCommand {
  const UseAssistance({
    required super.sessionId,
    required int super.expectedVersion,
    required this.kind,
    this.ownerId,
    this.areaId,
    this.solutionProof,
    this.purchased = false,
  });
  final AssistanceKind kind;
  final bool purchased;
  final EntityId? ownerId, areaId;
  final Map<String, Object?>? solutionProof;
}

final class AssistanceQueries {
  const AssistanceQueries();
  List<AssistanceView> snapshot(GameState s, {EntityId? areaId}) {
    final policy = s.configuration.assistance;
    if (policy == null || !policy.modes.contains(s.mode)) return const [];
    return List.unmodifiable([
      for (final e in policy.grants.entries)
        AssistanceView(
          e.key,
          e.value.uses,
          (s.runtime.used[e.key] ?? 0) -
              (e.key == AssistanceKind.hint ? s.runtime.paidHints : 0),
          e.value.uses -
              (s.runtime.used[e.key] ?? 0) +
              (e.key == AssistanceKind.hint ? s.runtime.paidHints : 0),
          available(s, e.key, areaId: areaId),
        ),
      if (policy.includeUndo)
        AssistanceView(
          AssistanceKind.undo,
          s.configuration.undoLimit,
          s.runtime.undoUsed,
          s.undoRemaining,
          const GameEngine().undoIssue(s) == null,
        ),
      if (policy.includeCheckpoint)
        AssistanceView(
          AssistanceKind.checkpoint,
          s.configuration.checkpointPolicy?.restoreLimit ?? 0,
          s.checkpointRestoresUsed,
          (s.configuration.checkpointPolicy?.restoreLimit ?? 0) -
              s.checkpointRestoresUsed,
          s.checkpoint != null &&
              const GameEngine().checkpointRecoveryIssue(s, s.checkpoint!) ==
                  null,
        ),
    ]);
  }

  bool available(
    GameState s,
    AssistanceKind kind, {
    EntityId? ownerId,
    EntityId? areaId,
    bool purchased = false,
  }) {
    if (s.status != GameSessionStatus.active || s.runtime.ended) return false;
    final p = s.configuration.assistance;
    if (p == null || !p.modes.contains(s.mode)) return false;
    if (purchased) {
      return kind == AssistanceKind.hint &&
          p.grants.containsKey(kind) &&
          s.runtime.paidHints < p.paidHintLimit &&
          hint(s, areaId: areaId) != null;
    }
    if (kind == AssistanceKind.undo)
      return p.includeUndo && const GameEngine().undoIssue(s) == null;
    if (kind == AssistanceKind.checkpoint)
      return p.includeCheckpoint &&
          s.checkpoint != null &&
          const GameEngine().checkpointRecoveryIssue(s, s.checkpoint!) == null;
    final grant = p.grants[kind];
    if (grant == null ||
        (s.runtime.used[kind] ?? 0) -
                (kind == AssistanceKind.hint ? s.runtime.paidHints : 0) >=
            grant.uses)
      return false;
    switch (kind) {
      case AssistanceKind.hint:
        return hint(s, areaId: areaId) != null;
      case AssistanceKind.moves:
        return s.configuration.moveLimit != null &&
            s.runtime.extraMoves + grant.amount <= grant.maximum;
      case AssistanceKind.time:
        return s.configuration.timePolicy?.limitMilliseconds != null &&
            s.runtime.extraMilliseconds + grant.amount <= grant.maximum;
      case AssistanceKind.retrieval:
        return s.transfer.remainingRetrievals + grant.amount <= grant.maximum;
      case AssistanceKind.storageCapacity:
        final area = s.configuration.consequence?.area(
          areaId ?? EntityId('none'),
        );
        if (s.configuration.consequence?.enabled == true && area == null)
          return false;
        final store = s.transfer.storageById(
          ownerId ?? area?.storageId ?? s.transfer.storage.id,
        );
        return store != null &&
            (area == null || area.storageId == store.id) &&
            store.capacity + grant.amount <= grant.maximum;
      case AssistanceKind.undo || AssistanceKind.checkpoint:
        return false;
    }
  }

  GameHint? hint(GameState s, {EntityId? areaId, int? forVersion}) {
    if (s.status != GameSessionStatus.active || s.runtime.ended) return null;
    GameHint suggestion(
      GameHintKind kind, {
      EntityId? cargo,
      CargoDestination? target,
      LinkedCargoOptions? group,
      TransformationChoice? recipe,
    }) => GameHint(
      sessionId: s.sessionId,
      version: forVersion ?? s.version,
      kind: kind,
      cargoId: cargo,
      destination: target,
      groupId: group?.group?.id,
      assignments: group?.distributions.first.assignments ?? const {},
      stationId: recipe?.stationId,
      recipeId: recipe?.recipeId,
    );
    // Authored cargo order, point order and Core distribution order are stable.
    for (final cargo in s.transfer.allCargo) {
      final source = s.transfer.locate(cargo.id)!;
      if (!source.isAccessible ||
          !source.isActive ||
          s.futureMoves.isLocked(cargo.id))
        continue;
      final group = s.configuration.linkedCargo?.groupFor(cargo.id);
      if (group != null) {
        final options = const GameQueries().linkedGroup(
          s,
          group.id,
          areaId: areaId,
        );
        if (options.canMove)
          return suggestion(
            GameHintKind.linkedGroup,
            cargo: cargo.id,
            group: options,
          );
        continue;
      }
      final selected = const GameQueries().selectCargo(
        s,
        cargo.id,
        areaId: areaId,
      );
      if (!s.moveLimitReached && selected.targets.isNotEmpty) {
        final safe = selected.targets.where((target) {
          final ship = s.transfer.fleet.shipById(target.shipId)!;
          return ship.acceptanceConditionIds.every(
            (id) =>
                s.configuration.matching.catalog.conditions[id]?.visibility ==
                MatchVisibility.visible,
          );
        }).firstOrNull;
        if (safe != null)
          return suggestion(
            GameHintKind.transfer,
            cargo: cargo.id,
            target: CargoDestination.ship(safe.shipId),
          );
      }
      if (!s.moveLimitReached && selected.areaTargets.isNotEmpty)
        return suggestion(
          GameHintKind.transfer,
          cargo: cargo.id,
          target: selected.areaTargets.first.destination,
        );
      if (!s.moveLimitReached &&
          (selected.decision == CargoMoveDecision.storageConfirmation ||
              selected.decision == CargoMoveDecision.retrieval)) {
        final store =
            s.configuration.consequence
                ?.area(areaId ?? EntityId('none'))
                ?.storageId ??
            s.transfer.storage.id;
        return suggestion(
          GameHintKind.transfer,
          cargo: cargo.id,
          target: CargoDestination.storage(store),
        );
      }
    }
    if (!s.moveLimitReached && s.futureMoves.pending.isNotEmpty)
      return suggestion(GameHintKind.wait);
    final recipes = const GameEngine().transformationOptions(s, areaId: areaId);
    final visible = recipes.choices
        .where(
          (c) =>
              s.configuration.transformation!
                  .recipeById(c.recipeId)!
                  .visibility ==
              MatchVisibility.visible,
        )
        .firstOrNull;
    if (visible != null)
      return suggestion(GameHintKind.transformation, recipe: visible);
    if (const GameEngine().undoIssue(s) == null)
      return suggestion(GameHintKind.undo);
    if (s.checkpoint != null &&
        const GameEngine().checkpointRecoveryIssue(s, s.checkpoint!) == null)
      return suggestion(GameHintKind.checkpoint);
    return null;
  }

  bool hasRecovery(GameState s) {
    final policy = s.configuration.assistance;
    if (policy == null) return false;
    final areas = s.configuration.consequence?.enabled == true
        ? s.configuration.consequence!.areas.map((a) => a.id).toList()
        : <EntityId?>[null];
    for (final kind in policy.grants.keys) {
      if (kind == AssistanceKind.hint ||
          kind == AssistanceKind.time ||
          (kind == AssistanceKind.moves && !s.moveLimitReached))
        continue;
      for (final area in areas) {
        if (!available(s, kind, areaId: area)) continue;
        final proposal = _assistanceCandidate(
          s,
          UseAssistance(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            kind: kind,
            areaId: area,
          ),
        );
        if (const GameOutcomeEvaluator().legalMoves(proposal).hasLegalMove)
          return true;
      }
    }
    return false;
  }
}

extension AssistanceEngine on GameEngine {
  GameCommandResult _assist(GameState state, UseAssistance command) {
    final proven = command.solutionProof == null
        ? null
        : _verifiedHint(state, command.solutionProof!);
    if (command.solutionProof != null &&
        (command.kind != AssistanceKind.hint || proven == null)) {
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.assistanceUnavailable,
      );
    }
    if (!const AssistanceQueries().available(
      state,
      command.kind,
      ownerId: command.ownerId,
      areaId: command.areaId,
      purchased: command.purchased,
    )) {
      return GameCommandResult._(
        state,
        GameCommandStatus.rejected,
        issue: GameCommandIssue.assistanceUnavailable,
      );
    }
    if (command.kind == AssistanceKind.undo)
      return _restoreCommand(
        state,
        UndoCommand(sessionId: state.sessionId, expectedVersion: state.version),
      );
    if (command.kind == AssistanceKind.checkpoint)
      return _restoreCommand(
        state,
        RestoreCheckpoint(
          sessionId: state.sessionId,
          expectedVersion: state.version,
          checkpoint: state.checkpoint!,
        ),
      );
    var candidate = _assistanceCandidate(state, command);
    if (proven != null)
      candidate = _runtimeCopy(
        candidate,
        runtime: candidate.runtime.copy(hint: proven),
      );
    return _complete(
      candidate,
      events: [
        GameEvent(GameEventKind.assistanceUsed, value: command.kind.index),
      ],
    );
  }
}

GameState _recordUsage(GameState s, List<GameEvent> events) {
  if (events.isEmpty) return s;
  final hint = events.any(
    (e) =>
        e.kind == GameEventKind.assistanceUsed &&
        e.value == AssistanceKind.hint.index,
  );
  return _runtimeCopy(
    s,
    runtime: s.runtime.copy(
      hint: hint ? s.runtime.hint : null,
      mechanics: _mechanicUsage(s.runtime.mechanics, events),
      settledMechanics: _settledMechanicUsage(
        s,
        s.runtime.settledMechanics,
        events,
      ),
      undoUsed:
          s.runtime.undoUsed +
          events.where((e) => e.kind == GameEventKind.undoCompleted).length,
      checkpointsUsed:
          s.runtime.checkpointsUsed +
          events
              .where((e) => e.kind == GameEventKind.checkpointRestored)
              .length,
    ),
  );
}

GameState _assistanceCandidate(GameState state, UseAssistance command) {
  final grant = state.configuration.assistance!.grants[command.kind]!;
  var runtime = state.runtime.copy(
    paidHints: state.runtime.paidHints + (command.purchased ? 1 : 0),
    used: {
      ...state.runtime.used,
      command.kind: (state.runtime.used[command.kind] ?? 0) + 1,
    },
    hint: null,
  );
  var transfer = state.transfer;
  switch (command.kind) {
    case AssistanceKind.hint:
      runtime = runtime.copy(
        hint: const AssistanceQueries().hint(
          state,
          areaId: command.areaId,
          forVersion: state.version + 1,
        ),
      );
    case AssistanceKind.moves:
      runtime = runtime.copy(extraMoves: runtime.extraMoves + grant.amount);
    case AssistanceKind.time:
      runtime = runtime.copy(
        extraMilliseconds: runtime.extraMilliseconds + grant.amount,
      );
    case AssistanceKind.storageCapacity || AssistanceKind.retrieval:
      final old = state.transfer;
      final storeId =
          command.ownerId ??
          state.configuration.consequence
              ?.area(command.areaId ?? EntityId('none'))
              ?.storageId ??
          old.storage.id;
      TemporaryStorage expand(TemporaryStorage st) =>
          st.id == storeId && command.kind == AssistanceKind.storageCapacity
          ? TemporaryStorage(
              id: st.id,
              capacity: st.capacity + grant.amount,
              cargo: st.cargo,
            )
          : st;
      transfer = CargoTransferState(
        yard: old.yard,
        fleet: old.fleet,
        storage: expand(old.storage),
        remainingRetrievals:
            old.remainingRetrievals +
            (command.kind == AssistanceKind.retrieval ? grant.amount : 0),
        transformation: old.transformation,
        consequence: old.consequence?.withContents(
          additionalStorages: old.consequence!.additionalStorages.map(expand),
        ),
      );
    case AssistanceKind.undo || AssistanceKind.checkpoint:
      break;
  }

  return _runtimeCopy(
    state,
    runtime: runtime,
    transfer: transfer,
    version: state.version + 1,
    barrier: command.kind != AssistanceKind.hint,
  );
}

Map<String, int> _mechanicUsage(
  Map<String, int> before,
  List<GameEvent> events,
) {
  final next = {...before};
  for (final e in events) {
    final name = e.kind == GameEventKind.futureMoveScheduled
        ? 'futureMove'
        : e.kind == GameEventKind.cargoTransformed
        ? 'cargoTransformation'
        : e.kind == GameEventKind.mechanicUsed
        ? e.subjectId?.value
        : null;
    if (name != null)
      next[name] =
          (next[name] ?? 0) +
          (e.kind == GameEventKind.mechanicUsed ? e.value ?? 1 : 1);
  }
  return Map.unmodifiable(next);
}

/// Extension point for GC-18; the current hint policy never invokes a solver.
abstract interface class ProvenSolutionSource {
  GameCommand? verifiedNextCommand(GameState state);
}

// Rewindable successful facts, separate from lifetime assistance/usage ledgers.
Map<String, int> _settledMechanicUsage(
  GameState state,
  Map<String, int> old,
  List<GameEvent> events,
) {
  final next = {...old};
  for (final e in events) {
    final key = e.kind == GameEventKind.futureMoveCompleted
        ? 'futureMove'
        : e.kind == GameEventKind.cargoTransformed
        ? 'cargoTransformation'
        : e.kind == GameEventKind.mechanicUsed
        ? e.subjectId?.value
        : null;
    if (e.kind == GameEventKind.cargoMoved &&
        e.subjectId != null &&
        state.transfer.locate(e.subjectId!)?.kind ==
            CargoLocationKind.storage) {
      next['storageUses'] = (next['storageUses'] ?? 0) + 1;
    }
    if (e.kind == GameEventKind.shipDeparted &&
        e.subjectId != null &&
        state.transfer.fleet.shipById(e.subjectId!)?.balance != null) {
      next['balancedShips'] = (next['balancedShips'] ?? 0) + 1;
    }
    if (key != null)
      next[key] =
          (next[key] ?? 0) +
          (e.kind == GameEventKind.mechanicUsed ? e.value ?? 1 : 1);
  }
  return Map.unmodifiable(next);
}
