part of 'game_engine.dart';

enum GenerationMechanic {
  ordinary,
  future,
  consequence,
  linked,
  balance,
  transformation,
  linkedFuture,
}

enum GenerationStatus {
  verified,
  invalidConfiguration,
  budgetExhausted,
  rejected,
  unsupported,
}

final class GenerationShape {
  GenerationShape({
    required this.size,
    required this.width,
    required this.length,
    required this.weight,
  }) {
    if (width <= 0 || length <= 0 || width > 64 || length > 64 || weight <= 0)
      throw ArgumentError('Unsupported physical shape');
  }
  final CargoSize size;
  final int width, length, weight;
}

final class GenerationConfiguration {
  GenerationConfiguration({
    required this.seed,
    required int cargoCount,
    int? maximumCargoCount,
    required this.profile,
    this.layers = 2,
    this.colors = 3,
    this.categories = 2,
    this.storageCapacity = 2,
    this.retrievals = 1,
    this.maxAttempts = 3,
    this.mechanic = GenerationMechanic.ordinary,
    this.tactical = false,
    this.storageTutorial = false,
    this.mode = GameMode.journey,
    this.moveLimit,
    this.timePolicy,
    this.assistance,
    this.identityNamespace,
    this.verticalPercent = 50,
    this.minimumFillRatio = 0,
    this.maximumFillRatio,
    this.maximumDirectBlockers,
    this.minimumGraphDepth = 0,
    this.minimumShipUnits = 1,
    this.maximumShipUnits,
    List<GenerationShape>? shapes,
    SolverBudget? solverBudget,
  }) : minimumCargoCount = cargoCount,
       maximumCargoCount = maximumCargoCount ?? cargoCount,
       shapes = List.unmodifiable(
         shapes ??
             [
               GenerationShape(
                 size: CargoSize(
                   id: EntityId('gen-small'),
                   capacityUnits: 1,
                   weight: 1,
                 ),
                 width: 36,
                 length: 30,
                 weight: 2,
               ),
               GenerationShape(
                 size: CargoSize(
                   id: EntityId('gen-long'),
                   capacityUnits: 2,
                   weight: 2,
                 ),
                 width: 48,
                 length: 30,
                 weight: 1,
               ),
             ],
       ),
       solverBudget =
           solverBudget ??
           SolverBudget(
             strategy: SolverStrategy.greedy,
             maxExpanded: 2000,
             maxVisited: 10000,
             maxDepth: (maximumCargoCount ?? cargoCount) * 4 + 10,
             maxBytes: 64 * 1024 * 1024,
           ) {
    if (seed < 0 ||
        (identityNamespace != null &&
            (identityNamespace!.isEmpty ||
                !identityNamespace!.endsWith('/'))) ||
        cargoCount <= 0 ||
        this.maximumCargoCount < cargoCount ||
        verticalPercent < 0 ||
        verticalPercent > 100 ||
        !minimumFillRatio.isFinite ||
        minimumFillRatio < 0 ||
        (maximumFillRatio != null &&
            (!maximumFillRatio!.isFinite ||
                maximumFillRatio! < minimumFillRatio)) ||
        (maximumDirectBlockers != null && maximumDirectBlockers! <= 0) ||
        minimumGraphDepth < 0 ||
        minimumGraphDepth >= layers ||
        minimumShipUnits <= 0 ||
        (maximumShipUnits != null && maximumShipUnits! < minimumShipUnits) ||
        this.shapes.isEmpty ||
        this.shapes.map((s) => s.size.id).toSet().length !=
            this.shapes.length ||
        layers <= 0 ||
        layers > profile.layerLimit ||
        colors < 1 ||
        colors > 3 ||
        categories < 1 ||
        categories > 2 ||
        storageCapacity < 0 ||
        retrievals < 0 ||
        maxAttempts <= 0 ||
        (moveLimit != null && moveLimit! <= 0) ||
        (storageTutorial &&
            (cargoCount != 4 ||
                this.maximumCargoCount != 4 ||
                layers != 4 ||
                colors < 2 ||
                storageCapacity < 1 ||
                mechanic != GenerationMechanic.ordinary)) ||
        (tactical &&
            (cargoCount != 3 ||
                this.maximumCargoCount != 3 ||
                this.shapes.first.size.capacityUnits != 1 ||
                colors < 2 ||
                mechanic != GenerationMechanic.ordinary)) ||
        ((mechanic == GenerationMechanic.linked ||
                mechanic == GenerationMechanic.linkedFuture) &&
            (cargoCount < 4 || layers != 2)))
      throw ArgumentError('Invalid generation configuration');
  }
  final int seed,
      minimumCargoCount,
      maximumCargoCount,
      layers,
      colors,
      categories,
      storageCapacity,
      retrievals,
      maxAttempts;
  int get cargoCount =>
      minimumCargoCount + seed % (maximumCargoCount - minimumCargoCount + 1);
  final List<GenerationShape> shapes;
  final int verticalPercent, minimumGraphDepth, minimumShipUnits;
  final int? maximumDirectBlockers, maximumShipUnits;
  final double minimumFillRatio;
  final double? maximumFillRatio;
  final ArenaProfile profile;
  final GenerationMechanic mechanic;
  final bool tactical;
  final bool storageTutorial;
  final GameMode mode;
  final String? identityNamespace;
  final int? moveLimit;
  final GameTimePolicy? timePolicy;
  final AssistancePolicy? assistance;
  final SolverBudget solverBudget;
}

final class GeneratedLevel {
  GeneratedLevel(
    this.configuration,
    Iterable<EndlessPlacement> placements,
    this.certificate,
    Map<String, Object?> difficulty,
    this.structuralFingerprint,
    this.seed,
    this.attempt,
  ) : placements = List.unmodifiable(placements),
      difficulty = Map.unmodifiable(difficulty);
  final GameConfiguration configuration;
  final List<EndlessPlacement> placements;
  final SolutionCertificate certificate;
  final Map<String, Object?> difficulty;
  final String structuralFingerprint;
  final int seed, attempt;
  Map<String, Object?> toJson() => {
    'schema': 1,
    'generator': 1,
    'contentVersion': 1,
    'seed': seed,
    'attempt': attempt,
    'state': canonicalGameState(
      GameState.initial(
        sessionId: EntityId('generated-$seed'),
        configuration: configuration,
      ),
    ),
    'geometry': placements.map((p) => p.toJson()).toList(),
    'difficulty': difficulty,
    'structure': structuralFingerprint,
    'certificate': certificate.toJson(),
  };
  JourneyLevel journeyLevel({
    required EntityId portId,
    required EntityId groupId,
    required int order,
    required String nameKey,
    required JourneyStarPolicy? stars,
  }) => JourneyLevel(
    id: configuration.id,
    version: 1,
    order: order,
    portId: portId,
    groupId: groupId,
    nameKey: nameKey,
    difficulty: Difficulty.medium,
    status: JourneyContentStatus.development,
    solutionVerified: true,
    stars: stars,
    unlockAfter: null,
    mechanics: {
      if (configuration.futureMove?.enabled == true) JourneyMechanic.futureMove,
      if (configuration.linkedCargo?.enabled == true)
        JourneyMechanic.linkedCargo,
      if (configuration.consequence?.enabled == true)
        JourneyMechanic.consequence,
      if (configuration.transformation?.enabled == true)
        JourneyMechanic.transformation,
      if (configuration.initialTransfer.hasCargoBalance)
        JourneyMechanic.balance,
    },
    buildConfiguration: () => configuration,
  );
}

final class GenerationResult {
  const GenerationResult(
    this.status, {
    this.level,
    this.attempts = 0,
    this.detail,
    this.microseconds = 0,
    this.solver,
  });
  final GenerationStatus status;
  final GeneratedLevel? level;
  final int attempts, microseconds;
  final String? detail;
  final SolverResult? solver;
}

/// Seeded constrained construction, followed by geometry, real startup, search
/// and independent replay. Failed candidates never become registered content.
final class ProceduralLevelGenerator {
  const ProceduralLevelGenerator();

  /// Rebuild a deterministic candidate without running search. Acceptance still
  /// requires an exact certificate and independent real-engine replay.
  GeneratedLevel materialize(
    GenerationConfiguration recipe,
    int attempt,
    SolutionCertificate certificate,
    Map<String, Object?> difficulty,
    String structure,
  ) {
    if (attempt < 0 || attempt >= recipe.maxAttempts) {
      throw ArgumentError('Invalid generation attempt');
    }
    final (configuration, placements) = _candidate(recipe, attempt);
    _validateGeometry(
      configuration.initialTransfer.yard,
      placements,
      recipe.profile,
    );
    final ready = GameState.initial(
      configuration: configuration,
      sessionId: EntityId('generated-${recipe.seed}'),
    );
    final started = const GameEngine()
        .execute(ready, StartGame(sessionId: ready.sessionId))
        .state;
    certificate = certificate.expandWitness(started);
    if (!certificate.verify(started))
      throw ArgumentError('Content proof mismatch');
    if (structure != _structure(recipe, configuration, placements)) {
      throw ArgumentError('Structural fingerprint mismatch');
    }
    return GeneratedLevel(
      configuration,
      placements,
      certificate,
      difficulty,
      structure,
      recipe.seed,
      attempt,
    );
  }

  GenerationResult generate(GenerationConfiguration c) {
    final watch = Stopwatch()..start();
    if (c.mode != GameMode.journey)
      return const GenerationResult(
        GenerationStatus.unsupported,
        detail: 'Use a finite Journey candidate and the guarded Endless provider adapter',
      );
    SolverResult? last;
    String? detail;
    for (var attempt = 0; attempt < c.maxAttempts; attempt++) {
      try {
        final (configuration, placements) = _candidate(c, attempt);
        final fill =
            placements.fold(0, (int n, p) => n + p.width * p.length) /
            c.profile.usableArea;
        if (fill < c.minimumFillRatio ||
            c.maximumFillRatio != null && fill > c.maximumFillRatio!) {
          throw ArgumentError('Arena density target unmet');
        }
        _validateGeometry(
          configuration.initialTransfer.yard,
          placements,
          c.profile,
        );
        final ready = GameState.initial(
          configuration: configuration,
          sessionId: EntityId('generated-${c.seed}'),
        );
        final state = const GameEngine()
            .execute(ready, StartGame(sessionId: ready.sessionId))
            .state;
        if (state.status != GameSessionStatus.active) {
          detail = 'Candidate is not playable at startup';
          continue;
        }
        // Large ordinary candidates have color-specific obligations already
        // constructed into at most three ships. Try a bounded forward witness
        // before allocating a search frontier; replay remains mandatory.
        last =
            c.cargoCount >= 30 &&
                c.mechanic == GenerationMechanic.ordinary &&
                !c.tactical &&
                c.maximumShipUnits == null
            ? _forwardWitness(state, c.solverBudget)
            : const PuzzleSolver().solve(state, budget: c.solverBudget);
        if (last.status != SolverStatus.solved) {
          detail = last.status.name;
          continue;
        }
        if (!last.certificate!.verify(state)) {
          detail = 'Replay failed';
          continue;
        }
        final yard = configuration.initialTransfer.yard;
        final depths = <EntityId, int>{};
        int depth(EntityId id) =>
            depths[id] ??= yard.blockingCargoIds(id).isEmpty
            ? 0
            : 1 +
                  yard
                      .blockingCargoIds(id)
                      .map(depth)
                      .reduce((a, b) => a > b ? a : b);
        final all = configuration.initialTransfer.allCargo.toList();
        var maxDepth = 0, maxBlockers = 0, accessible = 0;
        for (final cargo in all) {
          final d = depth(cargo.id), n = yard.blockingCargoIds(cargo.id).length;
          if (d > maxDepth) maxDepth = d;
          if (n > maxBlockers) maxBlockers = n;
          if (configuration.initialTransfer.locate(cargo.id)!.isAccessible)
            accessible++;
        }
        if (maxDepth < c.minimumGraphDepth)
          throw ArgumentError('Graph depth target unmet');
        // IDs and colors are intentionally omitted from the structural key.
        final structure = _structure(c, configuration, placements);
        final footprint = placements.fold(
          0,
          (int a, p) => a + p.width * p.length,
        );
        final branches = c.tactical
            ? const PuzzleSolver().analyzeFirstActions(
                state,
                budget: c.solverBudget,
              )
            : <SolverBranch>[];
        return GenerationResult(
          GenerationStatus.verified,
          attempts: attempt + 1,
          microseconds: watch.elapsedMicroseconds,
          solver: last,
          level: GeneratedLevel(
            configuration,
            placements,
            last.certificate!,
            {
              'cargo': all.length,
              'capacityUnits': all.fold<int>(
                0,
                (int a, x) => a + x.capacityUnits,
              ),
              'footprintAreaRatio': footprint / c.profile.usableArea,
              'initialAccessibleRatio': accessible / all.length,
              'graphDepth': maxDepth,
              'maxDirectBlockers': maxBlockers,
              'colors': all.map((x) => x.properties.colorId).toSet().length,
              'categories': all
                  .map((x) => x.properties.categoryId)
                  .toSet()
                  .length,
              'initialBranching': enumerateLegalActions(state).commands.length,
              'solutionCommands': last.certificate!.steps.length,
              'solutionMoves': last.certificate!.costs['moves'],
              'storageUsed': last.certificate!.costs['storage'],
              'criticalDecisions': !c.tactical
                  ? null
                  : {
                      'scope': 'initialActions',
                      'winning': branches
                          .where((b) => b.result.status == SolverStatus.solved)
                          .length,
                      'provenLosing': branches
                          .where((b) => b.provenLosing)
                          .length,
                      'unresolved': branches
                          .where(
                            (b) =>
                                b.result.status != SolverStatus.solved &&
                                !b.provenLosing,
                          )
                          .length,
                    },
              'verifiedWrongMoves': !c.tactical
                  ? null
                  : branches.where((b) => b.provenLosing).length,
              'mechanic': c.mechanic.name,
              'waits': last.certificate!.costs['waits'],
              'transfers': last.certificate!.costs['transfers'],
            },
            structure,
            c.seed,
            attempt,
          ),
        );
      } catch (e) {
        detail = e.toString();
      }
    }
    return GenerationResult(
      last?.status == SolverStatus.budgetExhausted
          ? GenerationStatus.budgetExhausted
          : GenerationStatus.rejected,
      attempts: c.maxAttempts,
      detail: detail,
      solver: last,
      microseconds: watch.elapsedMicroseconds,
    );
  }

  SolverResult _forwardWitness(GameState initial, SolverBudget budget) {
    var state = initial;
    final commands = <GameCommand>[];
    final results = <GameCommandResult>[];
    final steps = <Map<String, Object?>>[];
    final watch = Stopwatch()..start();
    var bytes = 0;
    while (!state.isTerminal &&
        commands.length + 1 < budget.maxVisited &&
        commands.length < budget.maxDepth &&
        commands.length < budget.maxExpanded &&
        bytes < budget.maxBytes &&
        (budget.maxMilliseconds == null ||
            watch.elapsedMilliseconds < budget.maxMilliseconds!)) {
      final action = enumerateLegalActions(state).commands
          .whereType<TransferCargo>()
          .where(
            (c) => c.transfer.destination.kind == CargoDestinationKind.ship,
          )
          .firstOrNull;
      if (action == null) break;
      final result = const GameEngine().execute(state, action);
      if (!result.isApplied) break;
      state = result.state;
      final fingerprint = gameStateFingerprint(state);
      bytes += fingerprint.length * 2;
      commands.add(action);
      results.add(result);
      steps.add({'command': _encodeCommand(action), 'after': fingerprint});
    }
    if (state.status != GameSessionStatus.won) {
      return SolverResult(
        SolverStatus.budgetExhausted,
        expanded: commands.length,
        bytes: bytes,
        detail: 'Forward witness incomplete',
      );
    }
    final proof = SolutionCertificate(
      levelId: initial.configuration.id,
      levelVersion: 1,
      initialFingerprint: gameStateFingerprint(initial),
      steps: steps,
      finalFingerprint: gameStateFingerprint(state),
      budget: budget,
      optimal: false,
      costs: _certificateCosts(initial, commands, results),
      finiteHorizon: false,
    );
    return SolverResult(
      SolverStatus.solved,
      certificate: proof,
      expanded: commands.length,
      visited: commands.length + 1,
      bytes: bytes,
    );
  }

  String _structure(
    GenerationConfiguration c,
    GameConfiguration configuration,
    List<EndlessPlacement> placements,
  ) {
    final all = configuration.initialTransfer.allCargo.toList();
    return jsonEncode({
      'arena': [c.profile.size.width, c.profile.size.height],
      'placements': [
        for (final p in placements)
          [p.column, p.row, p.layer, p.width, p.length, p.vertical],
      ],
      'edges': [
        for (final e in configuration.initialTransfer.yard.blockers)
          [
            all.indexWhere((x) => x.id == e.cargoId),
            all.indexWhere((x) => x.id == e.blockerId),
          ],
      ],
      'mechanic': c.mechanic.name,
      'shipCapacities': configuration.initialTransfer.fleet.knownShips
          .map((s) => s.totalCapacity)
          .toList(),
    });
  }

  (GameConfiguration, List<EndlessPlacement>) _candidate(
    GenerationConfiguration c,
    int attempt,
  ) {
    final salt = c.seed + attempt * 7919;
    final prefix =
        c.identityNamespace ??
        'generated/v1/${c.seed}/${c.profile.difficultyKey}/${c.cargoCount}/${c.layers}/${c.mechanic.name}/$attempt/';
    EntityId id(String s) => EntityId('$prefix$s');
    const colorNames = ['red', 'blue', 'gold'];
    final colors = colorNames.take(c.colors).map(EntityId.new).toList();
    final transformation = c.mechanic == GenerationMechanic.transformation;
    final linked =
        c.mechanic == GenerationMechanic.linked ||
        c.mechanic == GenerationMechanic.linkedFuture;
    final future =
        c.mechanic == GenerationMechanic.future ||
        c.mechanic == GenerationMechanic.linkedFuture;
    final sizes = c.shapes.map((s) => s.size).toList();
    final shapeWeight = c.shapes.fold(0, (int n, s) => n + s.weight);
    final stationCapacity = sizes
        .map((s) => s.capacityUnits)
        .reduce((a, b) => a > b ? a : b);
    final slots = <(int, int)>[];
    for (final r in c.profile.usableRegions) {
      for (var y = r.row + 16; y + 64 <= r.row + r.length; y += 86) {
        for (var x = r.column + 8; x + 64 <= r.column + r.width; x += 86) {
          slots.add((x, y));
        }
      }
    }
    if ((c.cargoCount + c.layers - 1) ~/ c.layers > slots.length)
      throw ArgumentError('Physical capacity exceeded');
    // Reversible seed-based ordering, translation and footprints create actual
    // geometry variation without a platform-dependent random implementation.
    if (salt.isOdd) {
      final reversed = slots.reversed.toList();
      slots
        ..clear()
        ..addAll(reversed);
    }
    final placements = <EndlessPlacement>[];
    final cargo = <CargoContainer>[];
    final accesses = <WagonCargoAccess>[];
    final blockers = <ArenaBlocker>[];
    for (var i = 0; i < c.cargoCount; i++) {
      final layer = i % c.layers, cell = i ~/ c.layers, pos = slots[cell];
      var ticket = (salt + i + shapeWeight - 1) % shapeWeight;
      var shape = c.shapes.last;
      for (final option in c.shapes) {
        if (ticket < option.weight) {
          shape = option;
          break;
        }
        ticket -= option.weight;
      }
      if (c.tactical || c.storageTutorial || linked && (i == 1 || i == 3))
        shape = c.shapes.first;
      final p = EndlessPlacement(
        cargoId: id('cargo-$i'),
        column: pos.$1 + layer * 3 + salt % 5,
        row: pos.$2 + layer * 6,
        layer: layer,
        width: shape.width,
        length: shape.length,
        vertical: (salt * 17 + i * 37) % 100 < c.verticalPercent,
      );
      placements.add(p);
      final color = c.storageTutorial
          ? EntityId(i == 3 ? 'blue' : 'red')
          : c.tactical
          ? EntityId(i == 2 ? 'blue' : 'red')
          : linked && (i == 1 || i == 3)
          ? colors.first
          : colors[(i + salt) % colors.length];
      cargo.add(
        CargoContainer(
          id: p.cargoId,
          sourceWagonId: id('wagon-${i % 2}'),
          size: shape.size,
          properties: CargoProperties(
            colorId: color,
            categoryId: EntityId(
              transformation
                  ? 'raw'
                  : linked && (i == 1 || i == 3)
                  ? 'tools'
                  : i % c.categories == 0
                  ? 'tools'
                  : 'food',
            ),
          ),
        ),
      );
      accesses.add(
        WagonCargoAccess(
          cargoId: p.cargoId,
          position: GridPosition(column: p.column, row: p.row),
          layer: layer,
        ),
      );
      for (var j = cell * c.layers; j < i; j++) {
        if (placements[j].overlaps(p) &&
            (c.maximumDirectBlockers == null ||
                i - j <= c.maximumDirectBlockers!))
          blockers.add(
            ArenaBlocker(cargoId: placements[j].cargoId, blockerId: p.cargoId),
          );
      }
    }
    final conditions = <MatchCondition>[
      for (final color in colors)
        MatchCondition(
          id: EntityId('gen-${color.value}'),
          expression: transformation
              ? CombinedMatch(
                  combination: MatchCombination.all,
                  children: [
                    ColorMatch(color),
                    CategoryMatch(EntityId('processed')),
                  ],
                )
              : ColorMatch(color),
        ),
      if (c.tactical)
        MatchCondition(
          id: EntityId('gen-any'),
          expression: CombinedMatch(
            combination: MatchCombination.any,
            children: [
              ColorMatch(EntityId('red')),
              ColorMatch(EntityId('blue')),
            ],
          ),
        ),
      if (transformation)
        for (final color in colors)
          MatchCondition(
            id: EntityId('gen-raw-${color.value}'),
            expression: CombinedMatch(
              combination: MatchCombination.all,
              children: [ColorMatch(color), CategoryMatch(EntityId('raw'))],
            ),
          ),
    ];
    final ships = <Ship>[];
    if (c.storageTutorial) {
      for (var i = 0; i < 4; i++) {
        ships.add(
          Ship(
            id: id('ship-$i'),
            capacity: ShipCapacity(totalUnits: 1, maxWeight: 3),
            acceptanceConditionIds: [EntityId(i == 3 ? 'gen-blue' : 'gen-red')],
          ),
        );
      }
    } else if (c.tactical) {
      for (var i = 0; i < 3; i++)
        ships.add(
          Ship(
            id: id('ship-$i'),
            capacity: ShipCapacity(totalUnits: 1, maxWeight: 3),
            acceptanceConditionIds: [EntityId(i == 0 ? 'gen-any' : 'gen-red')],
          ),
        );
    } else {
      for (final color in colors) {
        final units = cargo
            .where((x) => x.properties.colorId == color)
            .fold(
              0,
              (int a, x) =>
                  a +
                  (transformation
                      ? sizes.first.capacityUnits
                      : x.capacityUnits),
            );
        if (units == 0) continue;
        final bins = <int>[];
        if (c.maximumShipUnits == null) {
          bins.add(units);
        } else {
          var pending = 0;
          for (final item in cargo.where(
            (x) => x.properties.colorId == color,
          )) {
            final load = transformation
                ? sizes.first.capacityUnits
                : item.capacityUnits;
            if (load > c.maximumShipUnits!)
              throw ArgumentError('Cargo exceeds ship capacity range');
            if (pending + load > c.maximumShipUnits!) {
              bins.add(pending);
              pending = 0;
            }
            pending += load;
          }
          if (pending > 0) bins.add(pending);
        }
        if (bins.any((n) => n < c.minimumShipUnits))
          throw ArgumentError('Ship minimum cannot be met');
        for (var bin = 0; bin < bins.length; bin++) {
          ships.add(
            Ship(
              id: id('ship-${color.value}-$bin'),
              capacity: ShipCapacity(
                totalUnits: bins[bin],
                maxWeight: units * 3,
              ),
              acceptanceConditionIds: [EntityId('gen-${color.value}')],
              cargoBalance: c.mechanic == GenerationMechanic.balance
                  ? CargoBalanceConfiguration(
                      loadingOrder: [
                        CargoRegion.frontLeft,
                        CargoRegion.rearRight,
                        CargoRegion.frontRight,
                        CargoRegion.rearLeft,
                      ],
                      frontRearTolerance: 2,
                      leftRightTolerance: 2,
                    )
                  : null,
            ),
          );
        }
      }
    }
    final area = c.mechanic == GenerationMechanic.consequence;
    final store = id('storage'), train = id('train');
    final transfer = CargoTransferState(
      yard: TrainYard(
        trains: [
          Train.initial(
            id: train,
            wagons: [
              for (var w = 0; w < 2; w++)
                if (cargo.asMap().entries.any((e) => e.key % 2 == w))
                  Wagon(
                    id: id('wagon-$w'),
                    cargo: [for (var i = w; i < cargo.length; i += 2) cargo[i]],
                    access: [
                      for (var i = w; i < cargo.length; i += 2)
                        WagonCargoAccess(
                          cargoId: cargo[i].id,
                          position: accesses[i].position,
                          layer: accesses[i].layer,
                          blockedBy: blockers
                              .where(
                                (e) =>
                                    e.cargoId == cargo[i].id &&
                                    cargo.indexWhere(
                                              (x) => x.id == e.blockerId,
                                            ) %
                                            2 ==
                                        w,
                              )
                              .map((e) => e.blockerId),
                        ),
                    ],
                  ),
            ],
          ),
        ],
        blockers: blockers.where(
          (e) =>
              cargo.indexWhere((x) => x.id == e.cargoId) % 2 !=
              cargo.indexWhere((x) => x.id == e.blockerId) % 2,
        ),
      ),
      fleet: ShipFleet(
        loadingPoints: [
          for (var i = 0; i < 3; i++)
            LoadingPoint(
              id: id('dock-$i'),
              ship: i < ships.length ? ships[i] : null,
            ),
        ],
        queue: ShipQueue(ships: ships.skip(3)),
      ),
      storage: TemporaryStorage(id: store, capacity: c.storageCapacity),
      remainingRetrievals: c.retrievals,
      consequence: !area
          ? null
          : ConsequenceCargoState(
              configuration: ConsequenceConfiguration(
                enabled: true,
                storagePolicy: ConsequenceStoragePolicy.shared,
                areas: [
                  CargoArea(
                    id: id('a'),
                    trainIds: [train],
                    loadingPointIds: [],
                    storageId: store,
                    transferPointIds: [id('bridge')],
                  ),
                  CargoArea(
                    id: id('b'),
                    trainIds: [],
                    loadingPointIds: [
                      for (var i = 0; i < 3; i++) id('dock-$i'),
                    ],
                    storageId: store,
                    transferPointIds: [id('bridge')],
                  ),
                ],
                transferPoints: [
                  AreaTransferPoint(
                    id: id('bridge'),
                    fromAreaId: id('a'),
                    toAreaId: id('b'),
                    direction: AreaTransferDirection.forward,
                    policy: AreaTransferPolicy.unlimitedHolding,
                    cost: const ConsequenceActionCost(
                      consumeMove: true,
                      advanceTurn: true,
                    ),
                    releaseCost: const ConsequenceActionCost(
                      consumeMove: true,
                      advanceTurn: true,
                    ),
                    releaseOrder: TransferReleaseOrder.any,
                    releaseTargets: TransferReleaseTargets.shipOrStorage,
                  ),
                ],
              ),
            ),
    );
    final recipes = <TransformationRecipe>[
      if (transformation)
        for (final color in colors)
          TransformationRecipe(
            id: id('convert-${color.value}'),
            version: 1,
            kind: TransformationKind.convert,
            inputConditionIds: [EntityId('gen-raw-${color.value}')],
            outputs: [
              TransformationOutputSpec(
                size: sizes.first,
                properties: CargoProperties(
                  colorId: color,
                  categoryId: EntityId('processed'),
                ),
              ),
            ],
            rightCost: 1,
            requiredCapacity: stationCapacity,
            sources: [TransformationSource.activeWagon],
            outputPolicy: TransformationOutputPolicy.stationBay,
            outputTransport: TransformationOutputTransport.immediate,
            groupPolicy: TransformationGroupPolicy.independentOnly,
            consumeMove: true,
            advanceTurn: true,
            visibility: MatchVisibility.visible,
          ),
    ];
    return (
      GameConfiguration(
        id: id('level'),
        mode: c.mode,
        initialTransfer: transfer,
        arenaProfile: c.profile,
        groups: (_) => CargoGroupStatus.independent,
        matchingCatalog: MatchingCatalog(
          colorIds: colors,
          categoryIds: ['tools', 'food', 'raw', 'processed'].map(EntityId.new),
          sizeIds: sizes.map((s) => s.id),
          conditions: conditions,
        ),
        moveLimit: c.moveLimit,
        timePolicy: c.timePolicy,
        assistance: c.assistance,
        linkedCargo: !linked
            ? null
            : LinkedCargoConfiguration(
                enabled: true,
                cost: const LinkedCargoCost(
                  consumeMove: true,
                  advanceTurn: true,
                ),
                groups: [
                  LinkedCargoGroup(
                    id: id('group'),
                    memberIds: [id('cargo-1'), id('cargo-3')],
                    initialWagonId: id('wagon-1'),
                    rules: LinkedCargoRules(
                      colorId: colors.first,
                      categoryId: EntityId('tools'),
                    ),
                    delayTurns: future ? 1 : null,
                  ),
                ],
              ),
        futureMove: !future
            ? null
            : FutureMoveConfiguration(
                enabled: true,
                delays: linked ? {} : {cargo.last.id: 1},
                maxPending: 3,
                cancellationLimit: 0,
              ),
        transformation: !transformation
            ? null
            : TransformationConfiguration(
                enabled: true,
                recipes: recipes,
                stations: [
                  TransformationStation(
                    id: id('station'),
                    enabled: true,
                    capacityUnits: 2,
                    outputCapacityUnits: c.cargoCount * 2,
                    rights: c.cargoCount,
                    areaIds: [],
                    recipeIds: recipes.map((r) => r.id),
                  ),
                ],
                candidateBudget: 5000,
                undoPolicy: TransformationUndoPolicy.preserveSpentRights,
              ),
      ),
      placements,
    );
  }
}

/// Generated waves are admitted only after validation in the actual fleet,
/// depot and arena context. Authored queue-only/occupied-arena fallback is
/// explicit. No proof of an infinite future is implied by this finite probe.
final class VerifiedGeneratedEndlessProvider
    implements EndlessArchiveCompatibleProvider {
  const VerifiedGeneratedEndlessProvider({
    required this.fallback,
    this.cargoCount = 6,
    this.profileKey,
    this.layers = 2,
    this.colors = 3,
    this.categories = 2,
    this.verticalPercent = 50,
    this.mechanic = GenerationMechanic.ordinary,
    this.maximumShipUnits,
  });
  final EndlessArchiveCompatibleProvider fallback;
  final int cargoCount;
  final String? profileKey;
  final int layers, colors, categories, verticalPercent;
  final GenerationMechanic mechanic;
  final int? maximumShipUnits;
  @override
  String get id =>
      'verified-generator-v1/${fallback.id}/$cargoCount${profileKey == null ? '' : '/$profileKey'}';
  @override
  int get version => 1;
  @override
  EndlessWave? provide(EndlessRequest request) {
    final s = request.state;
    final occupied = s.transfer.allCargo.any(
      (c) => s.transfer.locate(c.id)!.kind != CargoLocationKind.departedShip,
    );
    if (!request.cargoRequested ||
        occupied ||
        s.futureMoves.pending.isNotEmpty ||
        s.configuration.transformation?.enabled == true)
      return fallback.provide(request);
    final profile = s.configuration.arenaProfile;
    if (profile == null || request.shipSlots < 3 || cargoCount <= 0)
      return fallback.provide(request);
    if (layers < 1 ||
        layers > profile.layerLimit ||
        colors < 1 ||
        colors > 3 ||
        categories < 1 ||
        categories > 2 ||
        verticalPercent < 0 ||
        verticalPercent > 100 ||
        maximumShipUnits != null && maximumShipUnits! < 1 ||
        ((mechanic == GenerationMechanic.linked ||
                mechanic == GenerationMechanic.linkedFuture) &&
            (layers != 2 || cargoCount < 4)))
      return fallback.provide(request);
    final generated = const ProceduralLevelGenerator().generate(
      GenerationConfiguration(
        seed: request.seed + request.sequence * 1009,
        cargoCount: cargoCount,
        profile: profile,
        identityNamespace: request.namespace,
        layers: layers,
        colors: colors,
        categories: categories,
        verticalPercent: verticalPercent,
        mechanic: mechanic,
        maximumShipUnits: maximumShipUnits,
        maxAttempts: 1,
      ),
    );
    final level = generated.level;
    if (level == null) return fallback.provide(request);
    final wave = EndlessWave(
      configuration: level.configuration,
      placements: level.placements,
    );
    final policy = _probePolicy(
      s.configuration.endless!,
      _ProbeWaveProvider(wave, request.sequence),
    );
    final probe = _runtimeCopy(
      s,
      configuration: GameConfiguration._provider(s.configuration, policy),
    );
    final (merged, events) = _refillEndless(probe);
    if (!events.any((e) => e.kind == GameEventKind.endlessRefilled) ||
        merged.runtime.endlessIssue != null) {
      return fallback.provide(request);
    }
    final proof = const PuzzleSolver().solve(
      merged,
      horizonShipped: cargoCount,
      budget: SolverBudget(
        strategy: SolverStrategy.greedy,
        maxVisited: 1000,
        maxExpanded: 500,
        maxDepth: cargoCount * 4 + 10,
        maxBytes: 32000000,
      ),
    );
    if (proof.status != SolverStatus.solved ||
        !proof.certificate!.verify(merged, horizonShipped: cargoCount)) {
      return fallback.provide(request);
    }
    return wave;
  }
}

final class _ProbeWaveProvider implements EndlessContentProvider {
  const _ProbeWaveProvider(this.wave, this.sequence);
  final EndlessWave wave;
  final int sequence;
  @override
  String get id => 'finite-wave-probe';
  @override
  int get version => 1;
  @override
  EndlessWave? provide(EndlessRequest request) =>
      request.sequence == sequence ? wave : null;
}

EndlessConfiguration _probePolicy(
  EndlessConfiguration p,
  EndlessContentProvider provider,
) => EndlessConfiguration(
  id: p.id,
  version: p.version,
  seed: p.seed,
  provider: provider,
  measure: p.measure,
  refillThreshold: p.refillThreshold,
  refillAmount: p.refillAmount,
  activeCargoLimit: p.activeCargoLimit,
  arenaCapacityUnits: p.arenaCapacityUnits,
  queueMinimum: p.queueMinimum,
  queueLimit: p.queueLimit,
  stages: p.stages,
  initialPlacements: p.initialPlacements,
  historyPolicy: p.historyPolicy,
  maxJournalEntries: p.maxJournalEntries,
  maxUndoHistory: p.maxUndoHistory,
  checkpointEvery: p.checkpointEvery,
  allowNewBlockersOnExistingCargo: p.allowNewBlockersOnExistingCargo,
);
