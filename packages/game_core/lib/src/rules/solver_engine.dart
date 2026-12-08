part of 'game_engine.dart';

enum SolverStatus {
  solved,
  unsolvable,
  unknown,
  budgetExhausted,
  cancelled,
  invalidLevel,
  unsupportedMechanic,
  internalError,
}

enum SolverObjective { commands, consumedMoves, assistance }

enum SolverStrategy { uniformCost, greedy }

final class SolverBudget {
  SolverBudget({
    this.maxVisited = 10000,
    this.maxExpanded = 5000,
    this.maxDepth = 100,
    this.maxBytes = 32 * 1024 * 1024,
    this.maxMilliseconds,
    this.objective = SolverObjective.commands,
    this.strategy = SolverStrategy.uniformCost,
  }) {
    if (maxVisited <= 0 ||
        maxExpanded <= 0 ||
        maxDepth < 0 ||
        maxBytes <= 0 ||
        (maxMilliseconds != null && maxMilliseconds! <= 0)) {
      throw ArgumentError('Invalid search budget');
    }
  }
  final int maxVisited, maxExpanded, maxDepth, maxBytes;
  final int? maxMilliseconds;
  final SolverObjective objective;
  final SolverStrategy strategy;
  Map<String, Object?> toJson() => {
    'visited': maxVisited,
    'expanded': maxExpanded,
    'depth': maxDepth,
    'bytes': maxBytes,
    'milliseconds': maxMilliseconds,
    'objective': objective.name,
    'strategy': strategy.name,
  };
}

/// Exact strings, not collision-prone hashes. Includes rewind ancestors and
/// policy values. Callback implementations are trusted versioned level content.
String gameStateFingerprint(GameState s) =>
    jsonEncode(_ordered(_searchData(s)));
Object? _ordered(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final k in keys) k: _ordered(value[k])};
  }
  if (value is List) return value.map(_ordered).toList();
  return value;
}

Map<String, Object?> _searchData(GameState s, {bool ancestry = true}) => {
  ...canonicalGameState(s),
  if (s.runtime.settledMechanics.isNotEmpty &&
      (s.configuration.journeyGoal != null ||
          s.configuration.outcomeContinuation != null))
    'settledMechanics': s.runtime.settledMechanics,
  'domainPolicy': _checkpointPolicy(s.configuration),
  'timePolicy': s.configuration.timePolicy == null
      ? null
      : [
          s.configuration.timePolicy!.animationTime.name,
          s.configuration.timePolicy!.backgroundTime.name,
          s.configuration.timePolicy!.deadlineRule.name,
          s.configuration.timePolicy!.expiryRule.name,
          s.configuration.timePolicy!.rewind.name,
        ],
  if ((s.configuration.assistance?.paidHintLimit ?? 0) > 0)
    'paidHintLimit': s.configuration.assistance!.paidHintLimit,
  'assistanceModes': s.configuration.assistance?.modes
      .map((m) => m.name)
      .toList(),
  'assistanceRewinds': [
    s.configuration.assistance?.includeUndo,
    s.configuration.assistance?.includeCheckpoint,
  ],
  'endlessPolicy': s.configuration.endless == null
      ? null
      : {
          'provider': s.configuration.endless!.provider.id,
          'providerVersion': s.configuration.endless!.provider.version,
          'seed': s.configuration.endless!.seed,
          'measure': s.configuration.endless!.measure.name,
          'threshold': s.configuration.endless!.refillThreshold,
          'amount': s.configuration.endless!.refillAmount,
          'active': s.configuration.endless!.activeCargoLimit,
          'capacity': s.configuration.endless!.arenaCapacityUnits,
          'queue': [
            s.configuration.endless!.queueMinimum,
            s.configuration.endless!.queueLimit,
          ],
          'archive': s.configuration.endless!.archivePolicy.name,
          'stages': [
            for (final st in s.configuration.endless!.stages)
              [
                st.id,
                st.shipped,
                st.completedGoals,
                st.departedShips,
                st.completedWaves,
                st.activeMilliseconds,
              ],
          ],
        },
  'initialIds': s.configuration.initialCargoIds.map((e) => e.value).toList(),
  'limits': [
    s.configuration.moveLimit,
    s.configuration.undoLimit,
    s.configuration.checkpointPolicy?.restoreLimit,
    s.configuration.timePolicy?.limitMilliseconds,
  ],
  'assistancePolicy': {
    for (final e
        in s.configuration.assistance?.grants.entries ??
            <MapEntry<AssistanceKind, AssistanceGrant>>[])
      e.key.name: [e.value.uses, e.value.amount, e.value.maximum],
  },
  'futurePolicy': {
    for (final e
        in s.configuration.futureMove?.delays.entries ??
            <MapEntry<EntityId, int>>[])
      e.key.value: e.value,
  },
  'outcome': s.outcome == null
      ? null
      : [s.outcome!.kind.name, s.outcome!.reason.name],
  if (ancestry && _searchNeedsHistory(s))
    'ancestors': [
      for (var h = s.history; h != null; h = h.before.history)
        {
          'state': _searchData(h.before, ancestry: false),
          'command': _encodeCommand(h.command),
          'cost': [h.moveCost, h.turnCost],
        },
    ],
  if (ancestry && _searchNeedsHistory(s) && s.checkpoint != null)
    'checkpointState': _searchData(s.checkpoint!.snapshot),
};
bool _searchNeedsHistory(GameState s) =>
    s.undoRemaining > 0 ||
    s.configuration.checkpointPolicy != null ||
    s.configuration.journeyGoal != null ||
    s.configuration.outcomeContinuation != null;

final class LegalActionSet {
  LegalActionSet(Iterable<GameCommand> commands, {required this.complete})
    : commands = List.unmodifiable(commands);
  final List<GameCommand> commands;
  final bool complete;
}

/// Central enumeration delegates legality to the same queries and commit path.
/// No route is enabled specially for search. Pause/clock ticks are not puzzle
/// actions; time is frozen during offline search, Future wait advances turns.
LegalActionSet enumerateLegalActions(
  GameState s, {
  bool assistance = true,
  bool rewinds = true,
}) {
  final (candidates, complete) = _actionCandidates(
    s,
    assistance: assistance,
    rewinds: rewinds,
    checkCompleteness: true,
  );
  const engine = GameEngine();
  final unique = <String, GameCommand>{};
  for (final c in candidates) {
    if (engine.execute(s, c).isApplied) {
      unique[jsonEncode(_ordered(_encodeCommand(c)))] = c;
    }
  }
  return LegalActionSet(unique.values, complete: complete);
}

/// Raw query-derived candidates are NOT legal actions until executed. The
/// advanced constructive witness only needs a winning route, not an exhaustive
/// legal-action list or a completeness claim. Keep the public solver exhaustive.
(List<GameCommand>, bool) _actionCandidates(
  GameState s, {
  required bool assistance,
  required bool rewinds,
  required bool checkCompleteness,
}) {
  if (s.status != GameSessionStatus.active || s.runtime.ended) {
    return (<GameCommand>[], s.isTerminal || s.runtime.ended);
  }
  const engine = GameEngine(), queries = GameQueries();
  final candidates = <GameCommand>[];
  var complete = checkCompleteness && !queries.legalMoves(s).isIncomplete;
  final areas = s.configuration.consequence?.enabled == true
      ? s.configuration.consequence!.areas.map((a) => a.id).toList()
      : <EntityId?>[null];
  for (final area in areas) {
    for (final cargo in s.transfer.allCargo) {
      final source = s.transfer.locate(cargo.id)!;
      if (s.configuration.linkedCargo?.groupFor(cargo.id) != null) continue;
      final option = queries.selectCargo(s, cargo.id, areaId: area);
      void transfer(CargoDestination target, [CargoRegion? region]) =>
          candidates.add(
            TransferCargo(
              sessionId: s.sessionId,
              expectedVersion: s.version,
              transfer: CargoTransferCommand(
                cargoId: cargo.id,
                source: source.address,
                destination: target,
                confirmStorage: true,
                areaId: area,
                balanceRegion: region,
              ),
            ),
          );
      void shipTransfer(CargoDestination destination, EntityId? shipId) {
        if (shipId != null &&
            s.transfer.fleet
                    .shipById(shipId)
                    ?.balance
                    ?.configuration
                    .manualPlacement ==
                true) {
          for (final region in CargoRegion.values) {
            transfer(destination, region);
          }
        } else {
          transfer(destination);
        }
      }

      for (final target in option.targets) {
        shipTransfer(CargoDestination.ship(target.shipId), target.shipId);
      }
      for (final target in option.areaTargets) {
        shipTransfer(target.destination, target.destination.directShipId);
      }
      if (option.decision == CargoMoveDecision.storageConfirmation ||
          option.decision == CargoMoveDecision.retrieval) {
        final storage = area == null
            ? s.transfer.storage.id
            : s.configuration.consequence!.area(area)!.storageId;
        transfer(CargoDestination.storage(storage));
      }
    }
    for (final group
        in s.configuration.linkedCargo?.groups ?? <LinkedCargoGroup>[]) {
      final option = queries.linkedGroup(s, group.id, areaId: area);
      for (final distribution in option.distributions) {
        final manual = distribution.assignments.entries
            .where(
              (e) =>
                  s.transfer.fleet
                      .shipById(e.value)
                      ?.balance
                      ?.configuration
                      .manualPlacement ==
                  true,
            )
            .map((e) => e.key)
            .toList();
        void addChoices(int index, Map<EntityId, CargoRegion> regions) {
          if (index < manual.length) {
            for (final region in CargoRegion.values) {
              addChoices(index + 1, {...regions, manual[index]: region});
            }
            return;
          }
          candidates.add(
            TransferCargoGroup(
              sessionId: s.sessionId,
              expectedVersion: s.version,
              transfer: LinkedCargoTransferCommand(
                groupId: group.id,
                sources: option.sources,
                assignments: distribution.assignments,
                areaId: area,
                balanceRegions: regions,
              ),
            ),
          );
        }

        addChoices(0, const {});
      }
    }
    final transformations = engine.transformationOptions(s, areaId: area);
    complete = complete && !transformations.isIncomplete;
    for (final c in transformations.choices) {
      candidates.add(
        TransformCargo(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          stationId: c.stationId,
          recipeId: c.recipeId,
          sources: c.sources,
          areaId: c.areaId,
        ),
      );
    }
    if (assistance) {
      for (final kind
          in s.configuration.assistance?.grants.keys ?? <AssistanceKind>[]) {
        // A hint does not change reachability and consumes a scarce right.
        if (kind == AssistanceKind.hint) continue;
        final owners = kind == AssistanceKind.storageCapacity
            ? s.transfer.storages.map((e) => e.id).toList()
            : <EntityId?>[null];
        for (final owner in owners) {
          candidates.add(
            UseAssistance(
              sessionId: s.sessionId,
              expectedVersion: s.version,
              kind: kind,
              ownerId: owner,
              areaId: area,
            ),
          );
        }
      }
    }
  }
  if (s.futureMoves.pending.isNotEmpty) {
    candidates.add(
      WaitFutureMove(sessionId: s.sessionId, expectedVersion: s.version),
    );
    candidates.add(
      WaitFutureMove(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        untilNext: true,
      ),
    );
    for (final op in s.futureMoves.pending) {
      candidates.add(
        CancelFutureMove(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          operationId: op.id,
        ),
      );
    }
  }
  if (rewinds) {
    if (engine.undoIssue(s) == null)
      candidates.add(
        UndoCommand(sessionId: s.sessionId, expectedVersion: s.version),
      );
    if (engine.checkpointCreationIssue(s) == null)
      candidates.add(
        CreateCheckpoint(sessionId: s.sessionId, expectedVersion: s.version),
      );
    if (s.checkpoint != null &&
        engine.checkpointRestoreIssue(s, s.checkpoint!) == null) {
      candidates.add(
        RestoreCheckpoint(
          sessionId: s.sessionId,
          expectedVersion: s.version,
          checkpoint: s.checkpoint!,
        ),
      );
    }
  }
  return (candidates, complete);
}

final class SolutionCertificate {
  factory SolutionCertificate.fromJson(Map<String, Object?> value) {
    if (value['schema'] != 1 ||
        value['solver'] != 1 ||
        value['contentFingerprint'] != value['initial']) {
      throw ArgumentError('Unsupported certificate');
    }
    final b = value['budget'] as Map;
    return SolutionCertificate(
      levelId: EntityId(value['level'] as String),
      levelVersion: value['levelVersion'] as int,
      initialFingerprint: value['initial'] as String,
      finalFingerprint: value['final'] as String,
      steps: (value['steps'] as List)
          .map((s) => Map<String, Object?>.from(s as Map))
          .toList(),
      budget: SolverBudget(
        maxVisited: b['visited'] as int,
        maxExpanded: b['expanded'] as int,
        maxDepth: b['depth'] as int,
        maxBytes: b['bytes'] as int,
        maxMilliseconds: b['milliseconds'] as int?,
        objective: SolverObjective.values.byName(b['objective'] as String),
        strategy: SolverStrategy.values.byName(b['strategy'] as String),
      ),
      optimal: value['optimal'] as bool,
      costs: Map<String, int>.from(value['costs'] as Map),
      finiteHorizon: value['finiteHorizon'] as bool,
    );
  }
  SolutionCertificate({
    required this.levelId,
    required this.levelVersion,
    required this.initialFingerprint,
    required List<Map<String, Object?>> steps,
    required this.finalFingerprint,
    required this.budget,
    required this.optimal,
    required Map<String, int> costs,
    required this.finiteHorizon,
  }) : steps = List.unmodifiable(
         steps.map((s) => Map<String, Object?>.unmodifiable(s)),
       ),
       costs = Map.unmodifiable(costs);
  final EntityId levelId;
  final int levelVersion;
  final String initialFingerprint, finalFingerprint;
  final List<Map<String, Object?>> steps;
  final SolverBudget budget;
  final bool optimal, finiteHorizon;
  final Map<String, int> costs;

  /// Compact packs may omit intermediate fingerprints. Recompute those using
  /// real commands, retaining the exact initial/final fingerprints and costs.
  SolutionCertificate expandWitness(GameState initial) {
    var s = initial;
    final expanded = <Map<String, Object?>>[];
    for (final step in steps) {
      final r = const GameEngine().execute(
        s,
        _decodeCommand(Map<String, Object?>.from(step['command'] as Map), s),
      );
      if (!r.isApplied) throw ArgumentError('Invalid witness command');
      s = r.state;
      final after = gameStateFingerprint(s);
      if (step['after'] != null && step['after'] != after) {
        throw ArgumentError('Witness fingerprint mismatch');
      }
      expanded.add({'command': step['command'], 'after': after});
    }
    return SolutionCertificate(
      levelId: levelId,
      levelVersion: levelVersion,
      initialFingerprint: initialFingerprint,
      steps: expanded,
      finalFingerprint: finalFingerprint,
      budget: budget,
      optimal: optimal,
      costs: costs,
      finiteHorizon: finiteHorizon,
    );
  }

  Map<String, Object?> toJson() => {
    'schema': 1,
    'solver': 1,
    'level': levelId.value,
    'levelVersion': levelVersion,
    'contentFingerprint': initialFingerprint,
    'initial': initialFingerprint,
    'steps': steps,
    'final': finalFingerprint,
    'budget': budget.toJson(),
    'optimal': optimal,
    'costs': costs,
    'finiteHorizon': finiteHorizon,
  };
  bool verify(GameState initial, {int? horizonShipped}) =>
      verifySolutionCertificate(
        toJson(),
        initial,
        levelVersion: levelVersion,
        horizonShipped: horizonShipped,
      );
}

/// Independent replay. Never trusts a saved `optimal` flag or terminal metadata.
bool verifySolutionCertificate(
  Object? value,
  GameState initial, {
  int levelVersion = 1,
  int? horizonShipped,
}) =>
    _verifiedCertificateTerminal(
      value,
      initial,
      levelVersion: levelVersion,
      horizonShipped: horizonShipped,
    ) !=
    null;

// A single independent replay can also enforce a domain action whitelist and
// return the verified terminal state to the caller. No second execution pass.
GameState? _verifiedCertificateTerminal(
  Object? value,
  GameState initial, {
  int levelVersion = 1,
  int? horizonShipped,
  bool Function(GameCommand)? allowed,
}) {
  try {
    if (value is! Map ||
        value['schema'] != 1 ||
        value['solver'] != 1 ||
        value['level'] != initial.configuration.id.value ||
        value['levelVersion'] != levelVersion ||
        value['initial'] != gameStateFingerprint(initial) ||
        value['contentFingerprint'] != value['initial'])
      return null;
    if (value['finiteHorizon'] == true &&
        (horizonShipped == null || horizonShipped <= 0))
      return null;
    var s = initial;
    final results = <GameCommandResult>[];
    final commands = <GameCommand>[];
    for (final step in value['steps'] as List) {
      final command = _decodeCommand(
        Map<String, Object?>.from(step['command'] as Map),
        s,
      );
      if (allowed != null && !allowed(command)) return null;
      final result = const GameEngine().execute(s, command);
      if (!result.isApplied ||
          gameStateFingerprint(result.state) != step['after'])
        return null;
      s = result.state;
      commands.add(command);
      results.add(result);
    }
    if (jsonEncode(_ordered(value['costs'])) !=
        jsonEncode(_ordered(_certificateCosts(initial, commands, results))))
      return null;
    final valid =
        value['final'] == gameStateFingerprint(s) &&
        (value['finiteHorizon'] == true
            ? _shippedIds(s).length - _shippedIds(initial).length >=
                  horizonShipped!
            : s.status == GameSessionStatus.won);
    return valid ? s : null;
  } catch (_) {
    return null;
  }
}

Map<String, int> _certificateCosts(
  GameState initial,
  List<GameCommand> commands,
  List<GameCommandResult> results,
) {
  var moves = 0,
      turns = 0,
      stores = 0,
      peak = 0,
      transfers = 0,
      waits = 0,
      helps = 0,
      undos = 0,
      transformations = 0;
  for (var i = 0; i < commands.length; i++) {
    final c = commands[i], r = results[i];
    moves += r.movesConsumed;
    turns += r.turnsAdvanced;
    if (c is TransferCargo) {
      transfers++;
      if (c.transfer.destination.kind == CargoDestinationKind.storage) stores++;
    }
    if (c is TransferCargoGroup) transfers++;
    if (c is WaitFutureMove) waits++;
    if (c is UseAssistance) helps++;
    if (c is UndoCommand) undos++;
    if (c is TransformCargo)
      transformations += r.transformation?.record.rightCost ?? 0;
    final occupancy = r.state.transfer.storages.fold(
      0,
      (int a, t) => a + t.cargo.length,
    );
    if (occupancy > peak) peak = occupancy;
  }
  return {
    'moves': moves,
    'turns': turns,
    'storage': stores,
    'undo': undos,
    'assistance': helps,
    'transformationRights': transformations,
    'waits': waits,
    'transfers': transfers,
    'peakStorage': peak,
    'departedShips': results.isEmpty
        ? 0
        : results.last.state.transfer.fleet.departedShips.length -
              initial.transfer.fleet.departedShips.length,
  };
}

final class SolverResult {
  const SolverResult(
    this.status, {
    this.certificate,
    this.visited = 0,
    this.expanded = 0,
    this.bytes = 0,
    this.microseconds = 0,
    this.detail,
  });
  final SolverStatus status;
  final SolutionCertificate? certificate;
  final int visited, expanded, bytes, microseconds;
  final String? detail;
  Map<String, Object?> toJson() => {
    'status': status.name,
    'visited': visited,
    'expanded': expanded,
    'bytes': bytes,
    'microseconds': microseconds,
    'detail': detail,
    'certificate': certificate?.toJson(),
  };
}

final class SolverBranch {
  const SolverBranch(this.command, this.result);
  final GameCommand command;
  final SolverResult result;
  bool get provenLosing => result.status == SolverStatus.unsolvable;
  Map<String, Object?> toJson() => {
    'command': encodeGameCommand(command),
    'provenLosing': provenLosing,
    'result': result.toJson(),
  };
}

final class _SearchNode {
  _SearchNode(
    this.state,
    this.parent,
    this.command,
    this.depth,
    this.cost,
    this.serial,
  );
  final GameState state;
  final _SearchNode? parent;
  final GameCommand? command;
  final int depth, cost, serial;
}

/// Deterministic uniform-cost search. Exact search if the frontier is exhausted;
/// depth/time/memory/state bounds always report exhaustion rather than loss.
final class PuzzleSolver {
  const PuzzleSolver();
  List<SolverBranch> analyzeFirstActions(
    GameState state, {
    SolverBudget? budget,
    bool Function()? cancelled,
  }) => List.unmodifiable([
    for (final command in enumerateLegalActions(state).commands)
      SolverBranch(
        command,
        solve(
          const GameEngine().execute(state, command).state,
          budget: budget,
          cancelled: cancelled,
        ),
      ),
  ]);
  SolverResult solve(
    GameState initial, {
    SolverBudget? budget,
    int levelVersion = 1,
    bool Function()? cancelled,
    int? horizonShipped,
  }) {
    final b = budget ?? SolverBudget();
    final watch = Stopwatch()..start();
    var expanded = 0, bytes = 0, serial = 0;
    final best = <String, int>{};
    SolverResult result(
      SolverStatus status, {
      SolutionCertificate? proof,
      String? detail,
    }) => SolverResult(
      status,
      certificate: proof,
      visited: best.length,
      expanded: expanded,
      bytes: bytes,
      microseconds: watch.elapsedMicroseconds,
      detail: detail,
    );
    try {
      if (initial.status == GameSessionStatus.ready ||
          initial.status == GameSessionStatus.paused ||
          levelVersion <= 0) {
        return result(
          SolverStatus.invalidLevel,
          detail: 'Supply a started, active or terminal state',
        );
      }
      if (initial.configuration.endless != null &&
          (horizonShipped == null || horizonShipped <= 0)) {
        return result(
          SolverStatus.unsupportedMechanic,
          detail: 'Endless requires an explicit finite shipped-cargo horizon',
        );
      }
      final frontier = <_SearchNode>[
        _SearchNode(initial, null, null, 0, 0, serial++),
      ];
      final first = gameStateFingerprint(initial);
      best[first] = 0;
      bytes = first.length * 2;
      var incomplete = false, depthLimited = false;
      while (frontier.isNotEmpty) {
        if (cancelled?.call() == true) return result(SolverStatus.cancelled);
        if (b.maxMilliseconds != null &&
                watch.elapsedMilliseconds >= b.maxMilliseconds! ||
            best.length > b.maxVisited ||
            bytes > b.maxBytes)
          return result(SolverStatus.budgetExhausted);
        // Heap-sized bounded frontier: deterministic cost, then command depth,
        // then insertion order. No heuristic pruning is used for exact claims.
        frontier.sort((a, c) {
          if (b.strategy == SolverStrategy.greedy) {
            int progress(_SearchNode n) =>
                _shippedIds(n.state).length * 4 +
                n.state.transfer.fleet.loadingPoints.fold(
                      0,
                      (int k, p) => k + (p.ship?.loadedCargo.length ?? 0),
                    ) *
                    2 +
                n.state.futureMoves.pending.length;
            final d = progress(a).compareTo(progress(c));
            if (d != 0) return d;
          }
          var d = c.cost.compareTo(a.cost);
          if (d == 0) d = c.depth.compareTo(a.depth);
          return d == 0 ? c.serial.compareTo(a.serial) : d;
        });
        final n = frontier.removeLast();
        final s = n.state;
        final goal = horizonShipped == null
            ? s.status == GameSessionStatus.won
            : _shippedIds(s).length - _shippedIds(initial).length >=
                  horizonShipped;
        if (goal) {
          final path = <_SearchNode>[];
          for (var p = n; p.parent != null; p = p.parent!) {
            path.add(p);
          }
          final steps = <Map<String, Object?>>[];
          var moves = 0,
              turns = 0,
              stores = 0,
              peak = 0,
              transfers = 0,
              waits = 0,
              helps = 0,
              undos = 0,
              transforms = 0;
          for (final p in path.reversed) {
            final c = p.command!;
            final r = const GameEngine().execute(p.parent!.state, c);
            moves += r.movesConsumed;
            turns += r.turnsAdvanced;
            if (c is TransferCargo) {
              transfers++;
              if (c.transfer.destination.kind == CargoDestinationKind.storage)
                stores++;
            }
            if (c is TransferCargoGroup) transfers++;
            if (c is WaitFutureMove) waits++;
            if (c is UseAssistance) helps++;
            if (c is UndoCommand) undos++;
            if (c is TransformCargo)
              transforms += r.transformation?.record.rightCost ?? 0;
            final occupancy = p.state.transfer.storages.fold(
              0,
              (int a, t) => a + t.cargo.length,
            );
            if (occupancy > peak) peak = occupancy;
            steps.add({
              'command': _encodeCommand(c),
              'after': gameStateFingerprint(p.state),
            });
          }
          final proof = SolutionCertificate(
            levelId: initial.configuration.id,
            levelVersion: levelVersion,
            initialFingerprint: first,
            steps: steps,
            finalFingerprint: gameStateFingerprint(s),
            budget: b,
            optimal:
                !incomplete &&
                b.strategy == SolverStrategy.uniformCost &&
                (!depthLimited || b.objective == SolverObjective.commands),
            finiteHorizon: horizonShipped != null,
            costs: {
              'moves': moves,
              'turns': turns,
              'storage': stores,
              'undo': undos,
              'assistance': helps,
              'transformationRights': transforms,
              'waits': waits,
              'transfers': transfers,
              'peakStorage': peak,
              'departedShips':
                  s.transfer.fleet.departedShips.length -
                  initial.transfer.fleet.departedShips.length,
            },
          );
          if (!proof.verify(initial, horizonShipped: horizonShipped))
            return result(
              SolverStatus.internalError,
              detail: 'Independent replay failed',
            );
          return result(SolverStatus.solved, proof: proof);
        }
        if (s.isTerminal || s.runtime.ended) continue;
        if (n.depth >= b.maxDepth) {
          depthLimited = true;
          continue;
        }
        if (expanded >= b.maxExpanded)
          return result(SolverStatus.budgetExhausted);
        expanded++;
        final actions = enumerateLegalActions(s);
        incomplete = incomplete || !actions.complete;
        for (final c in actions.commands) {
          final r = const GameEngine().execute(s, c);
          if (!r.isApplied)
            return result(
              SolverStatus.internalError,
              detail: 'Enumeration/commit mismatch',
            );
          final key = gameStateFingerprint(r.state);
          final increment = switch (b.objective) {
            SolverObjective.commands => 1,
            SolverObjective.consumedMoves => r.movesConsumed,
            SolverObjective.assistance => c is UseAssistance ? 1 : 0,
          };
          final cost = n.cost + increment;
          if (best[key] != null && best[key]! <= cost) continue;
          if (best.length >= b.maxVisited ||
              bytes + key.length * 2 > b.maxBytes)
            return result(SolverStatus.budgetExhausted);
          best[key] = cost;
          bytes += key.length * 2;
          frontier.add(_SearchNode(r.state, n, c, n.depth + 1, cost, serial++));
        }
      }
      if (depthLimited)
        return result(
          SolverStatus.budgetExhausted,
          detail: 'Depth horizon reached',
        );
      return result(
        incomplete ? SolverStatus.unknown : SolverStatus.unsolvable,
      );
    } catch (e) {
      return result(SolverStatus.internalError, detail: e.toString());
    }
  }
}

/// Cache only independently replayed finite proofs. This never performs search
/// on a widget rebuild and never moves cargo or consumes a hint right.
final class CertifiedSolutionSource implements ProvenSolutionSource {
  CertifiedSolutionSource(this.certificate);
  final SolutionCertificate certificate;
  @override
  GameCommand? verifiedNextCommand(GameState state) {
    if (state.configuration.endless != null ||
        state.status != GameSessionStatus.active ||
        gameStateFingerprint(state) != certificate.initialFingerprint ||
        !certificate.verify(state) ||
        certificate.steps.isEmpty)
      return null;
    final command = _decodeCommand(
      Map<String, Object?>.from(certificate.steps.first['command'] as Map),
      state,
    );
    // Hidden rules/recipes are not turned into player-facing solution hints.
    if (command is TransferCargo &&
        command.transfer.destination.kind == CargoDestinationKind.ship) {
      final ship = state.transfer.fleet.shipById(
        command.transfer.destination.ownerId!,
      );
      if (ship == null ||
          ship.acceptanceConditionIds.any(
            (id) =>
                state
                    .configuration
                    .matching
                    .catalog
                    .conditions[id]
                    ?.visibility !=
                MatchVisibility.visible,
          ))
        return null;
    }
    if (command is TransformCargo &&
        state.configuration.transformation!
                .recipeById(command.recipeId)!
                .visibility !=
            MatchVisibility.visible)
      return null;
    if (command is TransferCargoGroup) {
      for (final shipId in command.transfer.assignments.values) {
        if (state.transfer.fleet
            .shipById(shipId)!
            .acceptanceConditionIds
            .any(
              (id) =>
                  state
                      .configuration
                      .matching
                      .catalog
                      .conditions[id]
                      ?.visibility !=
                  MatchVisibility.visible,
            ))
          return null;
      }
    }
    return command;
  }
}

GameHint? _verifiedHint(GameState state, Map<String, Object?> proof) {
  if (!verifySolutionCertificate(proof, state) ||
      (proof['steps'] as List).isEmpty)
    return null;
  final first = (proof['steps'] as List).first as Map;
  final command = _decodeCommand(
    Map<String, Object?>.from(first['command'] as Map),
    state,
  );
  GameHint hint(
    GameHintKind kind, {
    EntityId? cargo,
    CargoDestination? destination,
    EntityId? group,
    Map<EntityId, EntityId> assignments = const {},
    EntityId? station,
    EntityId? recipe,
  }) => GameHint(
    sessionId: state.sessionId,
    version: state.version + 1,
    kind: kind,
    cargoId: cargo,
    destination: destination,
    groupId: group,
    assignments: assignments,
    stationId: station,
    recipeId: recipe,
    hasSolutionProof: true,
  );
  bool safeShip(EntityId id) => state.transfer.fleet
      .shipById(id)!
      .acceptanceConditionIds
      .every(
        (id) =>
            state.configuration.matching.catalog.conditions[id]?.visibility ==
            MatchVisibility.visible,
      );
  if (command is TransferCargo) {
    if (command.transfer.destination.kind == CargoDestinationKind.ship &&
        !safeShip(command.transfer.destination.ownerId!))
      return null;
    if (command.transfer.destination.directShipId != null &&
        !safeShip(command.transfer.destination.directShipId!))
      return null;
    return hint(
      GameHintKind.transfer,
      cargo: command.transfer.cargoId,
      destination: command.transfer.destination,
    );
  }
  if (command is TransferCargoGroup) {
    if (!command.transfer.assignments.values.every(safeShip)) return null;
    return hint(
      GameHintKind.linkedGroup,
      cargo: command.transfer.sources.keys.first,
      group: command.transfer.groupId,
      assignments: command.transfer.assignments,
    );
  }
  if (command is TransformCargo) {
    if (state.configuration.transformation!
            .recipeById(command.recipeId)!
            .visibility !=
        MatchVisibility.visible)
      return null;
    return hint(
      GameHintKind.transformation,
      station: command.stationId,
      recipe: command.recipeId,
    );
  }
  if (command is WaitFutureMove) return hint(GameHintKind.wait);
  if (command is CancelFutureMove) return hint(GameHintKind.cancel);
  if (command is UndoCommand) return hint(GameHintKind.undo);
  if (command is RestoreCheckpoint) return hint(GameHintKind.checkpoint);
  return null;
}
