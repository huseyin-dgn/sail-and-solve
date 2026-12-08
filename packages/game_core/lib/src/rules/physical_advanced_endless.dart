part of 'game_engine.dart';

/// GP-02.04D4D/E: opt-in settled waves, with real area ownership and lineage.
/// The provider is deliberately final: checkpoint validation can reconstruct
/// its authored roots, policies and geometry without trusting save metadata.
final class PhysicalAdvancedEndlessProvider
    implements PhysicalEndlessContentProvider {
  const PhysicalAdvancedEndlessProvider({
    this.areas = true,
    this.transformations = true,
    this.holding = true,
    this.separateStorage = false,
    this.bidirectional = false,
    this.combined = false,
    this.manualBalance = false,
    this.liveRenewal = false,
    this.earlyRenewal = false,
    this.mysteryCargo = false,
    this.rollingRenewal = false,
    this.proceduralWaves = false,
    this.variedWaves = false,
    this.denseWaves = false,
  });
  final bool areas, transformations, holding, separateStorage, bidirectional;
  final bool combined, manualBalance, liveRenewal, earlyRenewal, mysteryCargo;
  final bool rollingRenewal, proceduralWaves, variedWaves, denseWaves;
  int get partialRefillThreshold => earlyRenewal ? 5 : 3;
  int get _count => combined ? 8 : 5;
  int get _capacity => combined ? 9 : 6;
  int get _maximumWaveCount => denseWaves
      ? 29
      : proceduralWaves
      ? 19
      : _count;
  int get _maximumWaveCapacity => denseWaves
      ? 35
      : proceduralWaves
      ? 20
      : _capacity;
  int get _retainedLimit => _maximumWaveCount * (liveRenewal ? 2 : 1);
  int get _retainedCapacity => _maximumWaveCapacity * (liveRenewal ? 2 : 1);
  int get _proofLimit =>
      proceduralWaves ? PhysicalAdvancedProceduralGenerator.maximumSteps : 16;

  // Stage follows the authored ordinal, never mutable RNG or saved metadata.
  // The original profile has a constant tail. The varied profile cycles
  // through every four-bit packing mask in 16 waves, with eight set bits
  // per bit position per cycle. Archive verification stays constant-space/time.
  int _stageForOrdinal(int ordinal) => ordinal < 3 ? ordinal : 3;
  int _waveCount(int seed, int ordinal) =>
      !proceduralWaves ? _count : _recipe(seed, ordinal - 1).cargoCount;
  int _archivedCargoCount(int seed, int waves) {
    if (!proceduralWaves) return waves * _count;
    if (waves <= 0) return 0;
    var total = 0;
    for (var i = 0; i < waves && i < 3; i++) {
      total += _waveCount(seed, i);
    }
    if (waves > 3) {
      final tail = waves - 3;
      if (!variedWaves) {
        total += tail * _waveCount(seed, 3);
      } else {
        // Dense wave: 8 base + 3 red + 4 blue layers; 32 extra
        // split pieces over the 16 distinct masks (four bits, eight zeros each).
        total += (tail ~/ 16) * (16 * (denseWaves ? 25 : 15) + 32);
        for (var i = 0; i < tail % 16; i++) {
          total += _waveCount(seed, 3 + i);
        }
      }
    }
    return total;
  }

  PhysicalAdvancedGenerationRecipe _recipe(int seed, int sequence) =>
      PhysicalAdvancedGenerationRecipe(
        seed: seed,
        packingSeed: variedWaves
            ? (seed % 16 + (sequence + 1) % 16) % 16
            : null,
        stage: _stageForOrdinal(sequence + 1),
        layoutVariant: denseWaves ? 1 + (sequence + 1) % 2 : 0,
        // Alternate simultaneous and sequential physical wagon arrivals.
        wagonFlow: denseWaves ? 1 + (sequence + 1) % 2 : 0,
        family: mysteryCargo
            ? PhysicalAdvancedGenerationFamily.allSix
            : PhysicalAdvancedGenerationFamily.allFive,
        manualBalance: manualBalance,
        holding: holding,
        separateStorage: separateStorage,
        bidirectional: bidirectional,
      );

  List<EndlessStage> _stages() => proceduralWaves
      ? [
          for (var i = 0; i < 4; i++)
            EndlessStage(
              id: 'advanced-dynamic-$i',
              shipped: 0,
              completedWaves: i,
            ),
        ]
      : [EndlessStage(id: 'advanced', shipped: 0)];

  bool _stageMatches(GameState s) =>
      s.runtime.stage ==
      (proceduralWaves ? _stageForOrdinal(_totalWaves(s)) : 0);

  bool get _valid =>
      (areas || transformations) &&
      (areas || (!separateStorage && !bidirectional)) &&
      (!combined || (areas && transformations)) &&
      (!manualBalance || combined) &&
      (!liveRenewal || combined) &&
      (!earlyRenewal || liveRenewal) &&
      (!mysteryCargo || combined) &&
      (!rollingRenewal || (liveRenewal && earlyRenewal)) &&
      (!proceduralWaves || (combined && (!liveRenewal || rollingRenewal))) &&
      (!variedWaves || proceduralWaves) &&
      (!denseWaves || (variedWaves && combined));
  @override
  String get id =>
      'development-physical-advanced-${areas ? (holding ? "holding" : "direct") : "single"}-${separateStorage ? "separate" : "shared"}-${bidirectional ? "both" : "forward"}-${transformations ? "transform" : "ordinary"}${combined ? "-all-five" : ""}${manualBalance ? "-manual-balance" : ""}${liveRenewal ? "-live-v1" : ""}${earlyRenewal ? "-early-v1" : ""}${mysteryCargo ? "-mystery-v1" : ""}${rollingRenewal ? "-rolling-v1" : ""}${proceduralWaves ? "-procedural-v1" : ""}${variedWaves ? "-varied-v1" : ""}${denseWaves ? "-dense-v1" : ""}';
  @override
  int get version => 1;

  static EntityId _stable(String name) =>
      EntityId('physical-advanced-v1/$name');
  static const _maxSeed = 2147483646;
  static const _maxSequence = 2147483645;

  // Cache only authored immutable configurations, never saved state or proof
  // verdicts. The same batch is reconstructed repeatedly during live checks.
  static final _batchCache = Expando<Map<(int, int), GameConfiguration>>();
  GameConfiguration? _batch(int seed, int sequence) {
    final cache = _batchCache[this] ??= <(int, int), GameConfiguration>{};
    final key = (seed, sequence);
    final hit = cache.remove(key);
    if (hit != null) {
      cache[key] = hit;
      return hit;
    }
    final batch = _buildBatch(seed, sequence);
    if (batch != null) {
      if (cache.length >= 3) cache.remove(cache.keys.first);
      cache[key] = batch;
    }
    return batch;
  }

  GameConfiguration? _buildBatch(int seed, int sequence) {
    final base = _baseBatch(seed, sequence);
    if (base == null || !proceduralWaves) return base;
    try {
      // Lane-compatible unrotated packing is canonical for Endless. Checkpoint
      // hydration reconstructs it without running a solver or trusting a save.
      return const PhysicalAdvancedProceduralGenerator()._candidate(
        base,
        _recipe(seed, sequence),
        1,
        endlessSequence: sequence,
      );
    } on ArgumentError {
      return null;
    }
  }

  GameConfiguration? _baseBatch(int seed, int sequence) {
    if (!_valid ||
        seed < 0 ||
        seed > _maxSeed ||
        sequence < -1 ||
        sequence > _maxSequence)
      return null;
    final ns = sequence == -1
        ? 'endless/$seed/initial/'
        : 'endless/$seed/$sequence/';
    EntityId id(String name) => EntityId('$ns$name');
    final small = CargoSize(id: _stable('small'), capacityUnits: 1, weight: 1);
    final long = CargoSize(id: _stable('long'), capacityUnits: 2, weight: 2);
    final heavy = CargoSize(
      id: _stable('heavy-small'),
      capacityUnits: 1,
      weight: 2,
    );
    final category = _stable('cargo');
    CargoProperties properties(String color) =>
        CargoProperties(colorId: _stable(color), categoryId: category);
    final colors = ['red', 'blue', 'gold', 'raw-red', 'raw-blue', 'raw-gold'];
    final matching = MatchingCatalog(
      colorIds: colors.map(_stable),
      categoryIds: [category],
      sizeIds: [small.id, long.id, if (combined) heavy.id],
      conditions: [
        for (final color in colors)
          MatchCondition(
            id: _stable('rule-$color'),
            expression: ColorMatch(_stable(color)),
          ),
      ],
    );
    final profile = ArenaProfile(
      size: GridSize(width: 160, height: 80),
      layerLimit: 2,
      difficultyKey: 'physical-advanced-v1',
      allowFullyCoveredCargo: true,
      usableRegions: const [
        ArenaRegion(column: 0, row: 0, width: 70, length: 80),
        ArenaRegion(column: 90, row: 0, width: 70, length: 80),
      ],
    );
    final jitter = (seed + (sequence + 1) * 48271) % 5;
    // Two authored lanes alternate by ordinal. They never translate a live
    // footprint and can be reconstructed exactly after prefix compaction.
    final rowOffset = denseWaves
        ? ((sequence + 1) % 2) * 20
        : rollingRenewal
        ? ((sequence + 1) % 2) * 10
        : jitter;
    final placements = <PhysicalCargoPlacement>[];
    final wagons = <Wagon>[];
    // Red roots share a wagon, but a blue top cargo blocks the first root.
    // In area mode this blue cargo must cross A -> B before the merge.
    final rows = <List<(String, String, CargoSize, int, int)>>[
      [
        ('red-a', transformations ? 'raw-red' : 'red', small, 10, 0),
        ('red-b', transformations ? 'raw-red' : 'red', small, 35, 0),
        ('cross-blue', 'blue', small, 10, 1),
      ],
      [
        ('blue', transformations ? 'raw-blue' : 'blue', long, 100, 0),
        ('gold', transformations ? 'raw-gold' : 'gold', small, 140, 0),
        if (combined) ...[
          ('linked-0', 'gold', heavy, 100, 0),
          ('linked-1', 'gold', heavy, 120, 0),
          ('linked-2', 'gold', small, 140, 0),
        ],
      ],
    ];
    for (var i = 0; i < rows.length; i++) {
      final wagon = id('wagon-$i');
      final items = <CargoContainer>[];
      final access = <WagonCargoAccess>[];
      for (final (name, color, size, x, layer) in rows[i]) {
        final cargo = id(name);
        items.add(
          CargoContainer(
            id: cargo,
            size: size,
            properties: properties(color),
            sourceWagonId: wagon,
          ),
        );
        access.add(WagonCargoAccess(cargoId: cargo, layer: layer));
        placements.add(
          PhysicalCargoPlacement(
            cargoId: cargo,
            layer: layer,
            // The raw red root is covered by a real cross-area blue cargo.
            // Do not mask linked members: their public group color is known.
            isMystery: mysteryCargo && name == 'red-a',
            footprint: PhysicalFootprint(
              origin: PhysicalPoint(
                x + jitter,
                (name.startsWith('linked-') ? 40 : (denseWaves ? 0 : 10)) +
                    rowOffset,
              ),
              longAxis: PhysicalPoint(size.capacityUnits * 10, 0),
              sideAxis: const PhysicalPoint(0, 10),
            ),
          ),
        );
      }
      wagons.add(Wagon(id: wagon, cargo: items, access: access));
    }
    final yard = TrainYard(
      trains: [
        for (var i = 0; i < wagons.length; i++)
          Train.initial(id: id('train-$i'), wagons: [wagons[i]]),
      ],
      physicalIndex: PhysicalObstructionIndex(
        PhysicalArenaGeometry(profile: profile, placements: placements),
      ),
    );
    final fleet = ShipFleet(
      loadingPoints: [
        for (final (i, color, units) in [
          (0, 'red', 2),
          (1, 'blue', 3),
          (2, 'gold', combined ? 4 : 1),
        ])
          LoadingPoint(
            id: _stable('dock-$i'),
            ship: Ship(
              id: id('ship-$color'),
              capacity: ShipCapacity(
                totalUnits: units,
                maxWeight: combined && color == 'gold' ? 6 : units,
              ),
              acceptanceConditionIds: [_stable('rule-$color')],
              cargoBalance: combined && color == 'gold'
                  ? _combinedBalancePolicy(manual: manualBalance)
                  : null,
            ),
          ),
      ],
    );
    final storage = TemporaryStorage(id: _stable('storage-a'), capacity: 4);
    final extra = TemporaryStorage(id: _stable('storage-b'), capacity: 4);
    final a = _stable('area-a'),
        b = _stable('area-b'),
        bridge = _stable('bridge');
    const cost = ConsequenceActionCost(consumeMove: true, advanceTurn: true);
    final consequence = !areas
        ? null
        : ConsequenceCargoState(
            configuration: ConsequenceConfiguration(
              enabled: true,
              storagePolicy: separateStorage
                  ? ConsequenceStoragePolicy.separate
                  : ConsequenceStoragePolicy.shared,
              areas: [
                CargoArea(
                  id: a,
                  trainIds: [id('train-0')],
                  loadingPointIds: [_stable('dock-0')],
                  storageId: storage.id,
                  transferPointIds: [bridge],
                ),
                CargoArea(
                  id: b,
                  trainIds: [id('train-1')],
                  loadingPointIds: [_stable('dock-1'), _stable('dock-2')],
                  storageId: separateStorage ? extra.id : storage.id,
                  transferPointIds: [bridge],
                ),
              ],
              transferPoints: [
                AreaTransferPoint(
                  id: bridge,
                  fromAreaId: a,
                  toAreaId: b,
                  direction: bidirectional
                      ? AreaTransferDirection.bidirectional
                      : AreaTransferDirection.forward,
                  policy: holding
                      ? AreaTransferPolicy.unlimitedHolding
                      : AreaTransferPolicy.direct,
                  cost: cost,
                  releaseCost: holding ? cost : null,
                  releaseOrder: holding ? TransferReleaseOrder.fifo : null,
                  releaseTargets: holding
                      ? TransferReleaseTargets.shipOrStorage
                      : null,
                  directTarget: holding
                      ? null
                      : DirectTransferTarget.selectedShip,
                ),
              ],
            ),
            additionalStorages: separateStorage ? [extra] : const [],
          );
    TransformationRecipe recipe(
      String name,
      TransformationKind kind,
      String raw,
      int inputCount,
      int units,
      List<TransformationOutputSpec> outputs,
    ) => TransformationRecipe(
      id: _stable(name),
      version: 1,
      kind: kind,
      inputConditionIds: List.filled(inputCount, _stable('rule-$raw')),
      outputs: outputs,
      rightCost: 1,
      requiredCapacity: units,
      sources: const [TransformationSource.activeWagon],
      outputPolicy: TransformationOutputPolicy.stationBay,
      outputTransport: TransformationOutputTransport.immediate,
      groupPolicy: TransformationGroupPolicy.independentOnly,
      consumeMove: true,
      advanceTurn: true,
      visibility: MatchVisibility.visible,
    );
    final recipes = [
      recipe('merge', TransformationKind.merge, 'raw-red', 2, 2, [
        TransformationOutputSpec(size: long, properties: properties('red')),
      ]),
      recipe(
        'split',
        TransformationKind.split,
        'raw-blue',
        1,
        2,
        List.generate(
          2,
          (_) => TransformationOutputSpec(
            size: small,
            properties: properties('blue'),
          ),
        ),
      ),
      recipe('convert', TransformationKind.convert, 'raw-gold', 1, 1, [
        TransformationOutputSpec(size: small, properties: properties('gold')),
      ]),
    ];
    return GameConfiguration(
      id: id(
        rollingRenewal
            ? 'level-all-five-rolling-${manualBalance ? "manual" : "cycle"}-${mysteryCargo ? "mystery" : "visible"}'
            : mysteryCargo
            ? 'level-all-five-mystery-${manualBalance ? "manual" : "cycle"}-${earlyRenewal
                  ? "early"
                  : liveRenewal
                  ? "live"
                  : "settled"}'
            : earlyRenewal
            ? (manualBalance
                  ? 'level-all-five-manual-live-early'
                  : 'level-all-five-live-early')
            : liveRenewal
            ? (manualBalance
                  ? 'level-all-five-manual-live'
                  : 'level-all-five-live')
            : manualBalance
            ? 'level-all-five-manual-balance'
            : combined
            ? 'level-all-five'
            : 'level',
      ),
      mode: GameMode.journey,
      advancedMysteryPermit: mysteryCargo ? _advancedMysteryPermit : null,
      arenaProfile: profile,
      initialTransfer: CargoTransferState(
        yard: yard,
        fleet: fleet,
        storage: storage,
        remainingRetrievals: 0,
        consequence: consequence,
      ),
      matchingCatalog: matching,
      groups: (_) => CargoGroupStatus.independent,
      futureMove: combined
          ? FutureMoveConfiguration(
              enabled: true,
              delays: {for (var i = 0; i < 3; i++) id('linked-$i'): 2},
              maxPending: 1,
              cancellationLimit: 0,
              cancellationConsumesMove: true,
              balanceReservationOrder:
                  CargoBalanceReservationOrder.issueSequence,
            )
          : null,
      linkedCargo: combined
          ? LinkedCargoConfiguration(
              enabled: true,
              cost: const LinkedCargoCost(consumeMove: true, advanceTurn: true),
              groups: [
                LinkedCargoGroup(
                  id: id('linked-group'),
                  memberIds: [for (var i = 0; i < 3; i++) id('linked-$i')],
                  initialWagonId: id('wagon-1'),
                  rules: LinkedCargoRules(
                    colorId: _stable('gold'),
                    categoryId: category,
                  ),
                ),
              ],
            )
          : null,
      transformation: !transformations
          ? null
          : TransformationConfiguration(
              enabled: true,
              recipes: recipes,
              stations: [
                TransformationStation(
                  id: _stable('station'),
                  enabled: true,
                  capacityUnits: 2,
                  outputCapacityUnits: 6,
                  rights: 3,
                  recipeIds: recipes.map((r) => r.id),
                  areaIds: areas ? [a, b] : const [],
                ),
              ],
              candidateBudget: 512,
              undoPolicy: TransformationUndoPolicy.preserveSpentRights,
            ),
    );
  }

  EndlessWave? waveFor({required int seed, required int sequence}) {
    final batch = _batch(seed, sequence);
    if (batch == null) return null;
    final proof = proceduralWaves
        ? _advancedPhysicalWitnessFrom(
            _advancedPhysicalProofState(batch),
            limit: _proofLimit,
          )
        : _advancedPhysicalWitness(batch);
    if (proof == null) return null;
    return EndlessWave(
      configuration: batch,
      placements: const [],
      physicalCertificate: proof,
    );
  }

  @override
  EndlessWave? provide(EndlessRequest request) =>
      request.cargoRequested &&
          request.shipSlots >= 3 &&
          (proceduralWaves
              ? request.stage >= 0 && request.stage <= 3
              : request.stage == 0) &&
          request.sequence >= 0
      ? waveFor(seed: request.seed, sequence: request.sequence)
      : null;
}

// Non-const identity capability. A caller cannot authorize a policy by naming
// an ID, copying a boolean from JSON, or constructing another Object.
final Object _advancedMysteryPermit = Object();

/// Fresh finite proof only; materialized transformed states must never be
/// passed through the public constructor, which initializes a new lineage.
GameConfiguration _advancedPhysicalFinite(
  GameConfiguration c, {
  EndlessConfiguration? endless,
}) {
  if (c.checkpointPolicy != null ||
      c.departureConditions != null ||
      c.journeyGoal != null ||
      c.outcomeContinuation != null) {
    throw ArgumentError('Unsupported advanced proof combination');
  }
  final t = c.initialTransfer;
  final lineage = t.transformation?.lineage;
  if (lineage != null &&
      (lineage.records.isNotEmpty ||
          lineage.archivedRecords != 0 ||
          lineage.consumedIds.isNotEmpty ||
          t.transformation!.outputs.isNotEmpty)) {
    throw ArgumentError('Advanced proof requires fresh roots');
  }
  return GameConfiguration(
    id: c.id,
    mode: endless == null ? GameMode.journey : GameMode.endless,
    initialTransfer: CargoTransferState(
      yard: t.yard,
      fleet: t.fleet,
      storage: t.storage,
      remainingRetrievals: t.remainingRetrievals,
      consequence: t.consequence,
    ),
    arenaProfile: c.arenaProfile,
    matchingCatalog: c.matching.catalog,
    groups: c.groups,
    transformation: c.transformation,
    futureMove: c.futureMove,
    linkedCargo: c.linkedCargo,
    endless: endless,
    advancedMysteryPermit: t.yard.physicalIndex?.geometry.hasMystery == true
        ? _advancedMysteryPermit
        : null,
  );
}

GameState _advancedPhysicalProofState(GameConfiguration batch) {
  final c = _advancedPhysicalFinite(batch);
  final ready = GameState.initial(
    sessionId: EntityId('physical-advanced-proof-v1'),
    configuration: c,
  );
  return const GameEngine()
      .execute(ready, StartGame(sessionId: ready.sessionId))
      .state;
}

bool _advancedAction(GameCommand cmd) {
  if (cmd is TransformCargo || cmd is TransferCargoGroup) return true;
  if (cmd is WaitFutureMove) return cmd.untilNext;
  if (cmd is! TransferCargo) return false;
  final source = cmd.transfer.source.kind,
      target = cmd.transfer.destination.kind;
  return (source == CargoLocationKind.activeWagon &&
          target == CargoDestinationKind.areaTransfer &&
          cmd.transfer.cargoId.value.endsWith('/cross-blue')) ||
      ([
            CargoLocationKind.activeWagon,
            CargoLocationKind.transferPoint,
            CargoLocationKind.stationOutput,
          ].contains(source) &&
          target == CargoDestinationKind.ship);
}

/// Score only explicit manual choices. The old automatic witness keeps its
/// exact ordering. Forecasts include pending reservations, not guessed loads.
num _advancedManualPenalty(GameState state, GameCommand command) {
  const queries = GameQueries();
  Map<EntityId, GameBalanceView> preview;
  if (command is TransferCargo && command.transfer.balanceRegion != null) {
    final t = command.transfer;
    final direct = t.destination.kind == CargoDestinationKind.areaTransfer;
    final ship = direct ? t.destination.directShipId : t.destination.ownerId;
    if (ship == null) return double.infinity;
    preview = queries.previewBalance(
      state,
      {t.cargoId: ship},
      areaId: t.areaId,
      balanceRegions: {t.cargoId: t.balanceRegion!},
      directDestination: direct ? t.destination : null,
    );
  } else if (command is TransferCargoGroup &&
      command.transfer.balanceRegions.isNotEmpty) {
    final t = command.transfer;
    preview = queries.previewBalance(
      state,
      t.assignments,
      areaId: t.areaId,
      groupId: t.groupId,
      balanceRegions: t.balanceRegions,
    );
  } else {
    return 0;
  }
  if (preview.isEmpty) return double.infinity;
  return preview.values.fold<num>(
    0,
    (score, balance) =>
        score +
        (balance.left - balance.right).abs() +
        (balance.front - balance.rear).abs(),
  );
}

/// Deterministic finite witness using legal engine actions. Prioritize recipes
/// and output shipment, then ordinary direct shipment, then area transfers.
/// This is a bounded constructive witness, not a claim of exhaustive search.
SolutionCertificate? _advancedPhysicalWitness(GameConfiguration c) =>
    _advancedPhysicalWitnessFrom(_advancedPhysicalProofState(c));

SolutionCertificate? _advancedPhysicalWitnessFrom(
  GameState initial, {
  int limit = 16,
  bool isolateWaves = false,
  Set<EntityId> retainedRoots = const {},
}) {
  var s = initial;
  final commands = <GameCommand>[], results = <GameCommandResult>[];
  final steps = <Map<String, Object?>>[];
  const engine = GameEngine();
  final first = gameStateFingerprint(initial);
  var bytes = first.length * 4;
  int basePriority(GameCommand cmd) => cmd is WaitFutureMove
      ? -1
      : cmd is TransformCargo
      ? 0
      : cmd is TransferCargo &&
            cmd.transfer.source.kind == CargoLocationKind.stationOutput
      ? 1
      : cmd is TransferCargo &&
            cmd.transfer.destination.kind == CargoDestinationKind.ship
      ? 2
      : 3;
  int priority(GameCommand cmd) {
    final base = basePriority(cmd);
    if (retainedRoots.isEmpty || cmd is WaitFutureMove) return base;
    final Iterable<EntityId> cargoIds;
    if (cmd is TransferCargo) {
      cargoIds = [cmd.transfer.cargoId];
    } else if (cmd is TransferCargoGroup) {
      cargoIds = cmd.transfer.sources.keys;
    } else if (cmd is TransformCargo) {
      cargoIds = cmd.sources.keys;
    } else {
      return base;
    }
    final lineage = s.transfer.transformation?.lineage;
    final retained = cargoIds.every(
      (id) => (lineage?.rootsById[id] ?? {id}).every(retainedRoots.contains),
    );
    // Proof ordering only: avoid spending an older ship's remaining capacity
    // on fresh roots before an older group can reserve its whole manifest.
    return base + (retained ? 0 : 10);
  }

  while (s.status == GameSessionStatus.active && commands.length < limit) {
    final (raw, _) = _actionCandidates(
      s,
      assistance: false,
      rewinds: false,
      checkCompleteness: false,
    );
    final tiers = <int, List<GameCommand>>{};
    for (final command in raw.where(_advancedAction)) {
      // Preserve the authored namespace restriction before executing anything.
      if (isolateWaves &&
          command is TransformCargo &&
          command.sources.keys
                  .map((id) => id.value.split('/').take(3).join('/'))
                  .toSet()
                  .length !=
              1) {
        continue;
      }
      tiers.putIfAbsent(priority(command), () => []).add(command);
    }
    GameCommand? selected;
    GameCommandResult? selectedResult;
    // Priority dominates penalty, and the penalty is nonnegative. Within a
    // tier, only a strictly better candidate can replace the current winner.
    // A zero-penalty applied action is therefore final for that tier. Do not
    // execute lower-priority, losing, or duplicate alternatives speculatively.
    for (final tier in tiers.keys.toList()..sort()) {
      num penalty = double.infinity;
      for (final candidate in tiers[tier]!) {
        final nextPenalty = _advancedManualPenalty(s, candidate);
        if (selectedResult != null && nextPenalty >= penalty) continue;
        final attempt = engine.execute(s, candidate);
        if (!attempt.isApplied) continue;
        selected = candidate;
        selectedResult = attempt;
        penalty = nextPenalty;
        if (penalty == 0) break;
      }
      if (selectedResult != null) {
        if (!penalty.isFinite) return null;
        break;
      }
    }
    if (selected == null || selectedResult == null) return null;
    final cmd = selected, result = selectedResult;
    if (result.events.any((e) => e.kind == GameEventKind.futureMoveFailed))
      return null;
    s = result.state;
    final after = gameStateFingerprint(s);
    bytes += after.length * 2 + 2048;
    if (bytes > PhysicalRenewalPlanner.maximumProofBytes) return null;
    commands.add(cmd);
    results.add(result);
    steps.add({'command': encodeGameCommand(cmd), 'after': after});
  }
  if (s.status != GameSessionStatus.won) return null;
  final last = gameStateFingerprint(s);
  if (bytes + last.length * 2 > PhysicalRenewalPlanner.maximumProofBytes)
    return null;
  final proof = SolutionCertificate(
    levelId: initial.configuration.id,
    levelVersion: 1,
    initialFingerprint: first,
    finalFingerprint: last,
    steps: steps,
    budget: SolverBudget(
      maxVisited: limit + 1,
      maxExpanded: limit,
      maxDepth: limit,
      maxBytes: PhysicalRenewalPlanner.maximumProofBytes,
      strategy: SolverStrategy.greedy,
    ),
    optimal: false,
    costs: _certificateCosts(initial, commands, results),
    finiteHorizon: false,
  );
  return proof.verify(initial) ? proof : null;
}

/// Separate save identity, one retained wave, explicit per-wave station rights.
/// Future/Linked/Balance profiles remain unchanged; no unverified combinations.
abstract final class PhysicalAdvancedEndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    int journalLimit = 20000,
    int checkpointInterval = 128,
    bool areas = true,
    bool transformations = true,
    bool holding = true,
    bool separateStorage = false,
    bool bidirectional = false,
    bool combined = false,
    bool manualBalance = false,
    bool liveRenewal = false,
    bool earlyRenewal = false,
    bool mysteryCargo = false,
    bool rollingRenewal = false,
    bool proceduralWaves = false,
    bool variedWaves = false,
    bool denseWaves = false,
  }) {
    final provider = PhysicalAdvancedEndlessProvider(
      areas: areas,
      transformations: transformations,
      holding: holding,
      separateStorage: separateStorage,
      bidirectional: bidirectional,
      combined: combined,
      manualBalance: manualBalance,
      liveRenewal: liveRenewal,
      earlyRenewal: earlyRenewal,
      mysteryCargo: mysteryCargo,
      rollingRenewal: rollingRenewal,
      proceduralWaves: proceduralWaves,
      variedWaves: variedWaves,
      denseWaves: denseWaves,
    );
    final first = provider.waveFor(seed: seed, sequence: -1);
    if (first == null) throw ArgumentError('No certified advanced wave');
    return _advancedPhysicalFinite(
      first.configuration,
      endless: EndlessConfiguration(
        id: '${provider.id}-endless',
        version: 1,
        seed: seed,
        provider: provider,
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: provider._maximumWaveCount,
        activeCargoLimit: provider._retainedLimit,
        arenaCapacityUnits: provider._retainedCapacity,
        queueMinimum: 0,
        queueLimit: 3,
        stages: provider._stages(),
        initialPlacements: const [],
        historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
        maxJournalEntries: journalLimit,
        maxUndoHistory: 1,
        checkpointEvery: checkpointInterval,
        archivePolicy: EndlessArchivePolicy.settledPrefixWaves,
        initialPhysicalCertificate: first.physicalCertificate,
      ),
    );
  }
}

bool _advancedSame(Object? a, Object? b) =>
    jsonEncode(_ordered(a)) == jsonEncode(_ordered(b));

void _validateAdvancedPhysicalBatch(
  GameConfiguration c,
  EndlessConfiguration p,
  SolutionCertificate? proof,
  int sequence,
) {
  final provider = p.provider as PhysicalAdvancedEndlessProvider;
  final expected = provider._batch(p.seed, sequence);
  if (expected == null ||
      c.assistance != null ||
      c.checkpointPolicy != null ||
      c.departureConditions != null ||
      c.journeyGoal != null ||
      c.outcomeContinuation != null ||
      c.undoLimit != 0 ||
      c.moveLimit != null ||
      c.timePolicy != null ||
      p.queueLimit != 3 ||
      p.refillAmount != provider._maximumWaveCount ||
      p.activeCargoLimit != provider._retainedLimit ||
      p.arenaCapacityUnits != provider._retainedCapacity ||
      p.stages.length != (provider.proceduralWaves ? 4 : 1) ||
      proof == null ||
      proof.levelVersion != 1 ||
      proof.finiteHorizon ||
      proof.steps.length > provider._proofLimit ||
      (provider.proceduralWaves &&
          (c.initialCargoIds.length !=
                  provider._waveCount(p.seed, sequence + 1) ||
              c.initialTransfer.yard.remainingCapacityUnits >
                  provider._maximumWaveCapacity ||
              p.stages.asMap().entries.any(
                (e) =>
                    e.value.id != 'advanced-dynamic-${e.key}' ||
                    e.value.completedWaves != e.key ||
                    e.value.shipped != 0 ||
                    e.value.completedGoals != 0 ||
                    e.value.departedShips != 0 ||
                    e.value.activeMilliseconds != 0,
              ))) ||
      c.initialTransfer.yard.physicalIndex == null ||
      !_advancedSame(_checkpointPolicy(c), _checkpointPolicy(expected)) ||
      !_advancedSame(
        _advancedRights(c.initialTransfer),
        _advancedRights(expected.initialTransfer),
      )) {
    throw ArgumentError('Invalid certified advanced physical batch');
  }
  final initial = _advancedPhysicalProofState(c);
  if (!_advancedSame(
    canonicalGameState(initial),
    canonicalGameState(_advancedPhysicalProofState(expected)),
  )) {
    throw ArgumentError('Invalid certified advanced physical batch');
  }
  final terminal = _verifiedCertificateTerminal(
    proof.toJson(),
    initial,
    levelVersion: proof.levelVersion,
    allowed: _advancedAction,
  );
  if (terminal == null) {
    throw ArgumentError('Invalid certified advanced physical witness');
  }
  if (provider.transformations &&
      terminal.transfer.transformation!.lineage.records.length != 3) {
    throw ArgumentError('Missing transformation witness');
  }
}

/// Archive must already have removed every old root and descendant. Retain
/// global docks/storage and lineage sequence. Fresh station allowance is the
/// explicitly authored per-wave economy of this separate development preset.
CargoTransferState _advancedPhysicalRefill(
  CargoTransferState old,
  CargoTransferState added,
  ShipFleet fleet,
) {
  final prior = old.transformation, fresh = added.transformation;
  if (old.storages.any((s) => !s.isEmpty) ||
      old.consequence?.cargo.isNotEmpty == true ||
      prior?.outputs.isNotEmpty == true ||
      prior?.lineage.liveIds.isNotEmpty == true ||
      prior?.lineage.initialIds.isNotEmpty == true ||
      prior?.lineage.records.isNotEmpty == true ||
      (prior == null) != (fresh == null))
    throw ArgumentError('Advanced archive not settled');
  return CargoTransferState(
    yard: added.yard,
    fleet: fleet,
    storage: old.storage,
    remainingRetrievals: old.remainingRetrievals,
    consequence: added.consequence == null
        ? null
        : ConsequenceCargoState(
            configuration: added.consequence!.configuration,
            additionalStorages: old.consequence!.additionalStorages,
          ),
    transformation: fresh == null
        ? null
        : TransformationState(
            lineage: prior!.lineage.addingRoots(added.allCargo),
            remainingRights: fresh.remainingRights,
          ),
  );
}

Map<String, int>? _advancedRights(CargoTransferState t) =>
    t.transformation == null
    ? null
    : {
        for (final e in t.transformation!.remainingRights.entries)
          e.key.value: e.value,
      };

bool _advancedSameCargo(CargoContainer a, CargoContainer b) =>
    a.id == b.id &&
    a.size == b.size &&
    a.properties == b.properties &&
    a.sourceWagonId == b.sourceWagonId;

/// Local integrity: reconstruct authored wave rather than accepting a mutated
/// area mapping, recipe, root inventory, geometry or dock policy from a save.
void _validateAdvancedPhysicalCheckpoint(
  GameState s,
  GameConfiguration trusted,
) {
  final p = trusted.endless!,
      provider = p.provider as PhysicalAdvancedEndlessProvider;
  final c = s.configuration,
      t = s.transfer,
      r = s.runtime,
      ids = c.initialCargoIds;
  final empty = ids.isEmpty;
  Never invalid() => throw const EndlessSnapshotException(
    'checkpointAdvancedPhysicalInvariant',
  );
  final expected = provider._batch(p.seed, r.sequence - 1);
  if (expected == null ||
      r.sequence < 0 ||
      !provider._stageMatches(s) ||
      r.placements.isNotEmpty ||
      r.archive.waves != r.sequence + (empty ? 1 : 0) ||
      r.archive.goals !=
          provider._archivedCargoCount(p.seed, r.archive.waves) ||
      r.archive.shipped != r.archive.goals ||
      r.archive.ships != r.archive.waves * 3 ||
      r.waveRoots.length != (empty ? 0 : 1) ||
      (!empty &&
          !_advancedSame(
            r.waveRoots.single.map((id) => id.value).toList()..sort(),
            ids.map((id) => id.value).toList()..sort(),
          )) ||
      c.arenaProfile == null ||
      !_samePhysicalProfile(c.arenaProfile!, expected.arenaProfile!) ||
      !_samePhysicalProfile(
        c.arenaProfile!,
        t.yard.physicalIndex!.geometry.profile,
      ) ||
      !_samePhysicalCatalog(c, expected) ||
      !_combinedCheckpointMatches(s, expected, provider, empty) ||
      t.remainingRetrievals != 0 ||
      !t.fleet.queue.isEmpty)
    invalid();
  final authored = expected.initialTransfer;
  final policy = _checkpointPolicy(c), wanted = _checkpointPolicy(expected);
  if (empty && wanted['consequence'] != null) {
    for (final area in (wanted['consequence'] as Map)['areas'] as List) {
      area['trains'] = <String>[];
    }
  }
  if (!_advancedSame(policy['consequence'], wanted['consequence']) ||
      !_advancedSame(policy['transformation'], wanted['transformation']) ||
      !_advancedSame(
        t.storages.map((x) => [x.id.value, x.capacity]).toList(),
        authored.storages.map((x) => [x.id.value, x.capacity]).toList(),
      ) ||
      !_advancedSame(
        t.fleet.loadingPoints.map((x) => x.id.value).toList(),
        authored.fleet.loadingPoints.map((x) => x.id.value).toList(),
      ))
    invalid();
  final original = {for (final cargo in authored.allCargo) cargo.id: cargo};
  if (empty) {
    if (t.cargoIds.isNotEmpty ||
        t.fleet.knownShips.isNotEmpty ||
        t.yard.trains.isNotEmpty ||
        t.yard.physicalIndex!.geometry.placements.isNotEmpty)
      invalid();
  } else {
    if (ids.length != original.length ||
        !ids.containsAll(original.keys) ||
        !_advancedSame(
          t.yard.physicalLayoutData,
          authored.yard.physicalLayoutData,
        ) ||
        t.fleet.knownShips.length != 3 ||
        t.yard.trains.length != authored.yard.trains.length)
      invalid();
    for (final train in t.yard.trains) {
      final prior = authored.yard.trains
          .where((x) => x.id == train.id)
          .firstOrNull;
      if (prior == null ||
          train.wagons.length != prior.wagons.length ||
          train.flowPolicy.activeWagonLimit !=
              prior.flowPolicy.activeWagonLimit)
        invalid();
      for (final wagon in train.wagons) {
        final w = prior.wagons.where((x) => x.id == wagon.id).firstOrNull;
        if (w == null) invalid();
        final roots = {
          ...wagon.cargo.map((x) => x.id),
          ...wagon.removedCargoIds,
        };
        if (roots.length != w.cargo.length ||
            !roots.containsAll(w.cargo.map((x) => x.id)))
          invalid();
      }
    }
    for (final ship in t.fleet.knownShips) {
      final prior = authored.fleet.shipById(ship.id);
      if (prior == null ||
          ship.capacity.totalUnits != prior.capacity.totalUnits ||
          ship.capacity.targetUnits != prior.capacity.targetUnits ||
          ship.capacity.maxWeight != prior.capacity.maxWeight ||
          ship.acceptanceCombination != prior.acceptanceCombination ||
          ship.departureConditionIds.isNotEmpty ||
          !_combinedShipMatches(ship, prior, t.fleet.statusOf(ship.id)) ||
          !_advancedSame(
            ship.acceptanceConditionIds.map((x) => x.value).toList(),
            prior.acceptanceConditionIds.map((x) => x.value).toList(),
          ) ||
          (t.fleet.statusOf(ship.id) == ShipLifecycle.departed &&
              !ship.capacityTargetReached) ||
          (t.fleet.statusOf(ship.id) == ShipLifecycle.active &&
              t.fleet.pointForShip(ship.id)?.id !=
                  authored.fleet.pointForShip(ship.id)?.id))
        invalid();
    }
  }
  final tf = t.transformation;
  if (!provider.transformations) {
    if (tf != null ||
        t.cargoIds.length != ids.length ||
        !ids.containsAll(t.cargoIds))
      invalid();
    for (final cargo in t.allCargo) {
      if (!_advancedSameCargo(cargo, original[cargo.id]!)) invalid();
    }
    return;
  }
  if (tf == null ||
      tf.lineage.initialIds.length != ids.length ||
      !ids.containsAll(tf.lineage.initialIds) ||
      tf.lineage.records.length > 3 ||
      tf.lineage.archivedRecords != r.archive.waves * 3 ||
      tf.remainingRights.length != 1 ||
      (!empty &&
          tf.remainingRights[PhysicalAdvancedEndlessProvider._stable(
                'station',
              )] !=
              3 - tf.lineage.records.length) ||
      (empty &&
          tf.remainingRights[PhysicalAdvancedEndlessProvider._stable(
                'station',
              )] !=
              0))
    invalid();
  final lineage = tf.lineage;
  for (final id in ids) {
    final cargo = lineage.cargoById[id];
    if (cargo == null || !_advancedSameCargo(cargo, original[id]!)) invalid();
  }
  final usedRecipes = <EntityId>{};
  for (final record in lineage.records) {
    final recipe = expected.transformation!.recipeById(record.recipeId);
    final station = expected.transformation!.stations.single;
    if (recipe == null ||
        !usedRecipes.add(recipe.id) ||
        record.recipeVersion != 1 ||
        record.stationId != station.id ||
        record.rightCost != 1 ||
        record.retiredGroupIds.isNotEmpty ||
        record.stateVersion > s.version ||
        record.id.value != 'ct/${record.stateVersion}/${record.sequence}' ||
        record.inputIds.length != recipe.inputConditionIds.length ||
        record.outputs.length != recipe.outputs.length)
      invalid();
    for (var i = 0; i < record.inputIds.length; i++) {
      final input = original[record.inputIds[i]];
      final source = input == null ? null : authored.yard.sourceOf(input.id);
      if (input == null ||
          source == null ||
          record.sourceAddresses[i] !=
              CargoAddress(CargoLocationKind.activeWagon, source.wagon.id) ||
          expected.matching
                  .evaluateCondition(recipe.inputConditionIds[i], input)
                  .status !=
              CargoMatchStatus.matched ||
          record.areaId !=
              authored.consequence?.configuration
                  .areaForTrain(source.train.id)
                  ?.id)
        invalid();
    }
    for (var i = 0; i < record.outputs.length; i++) {
      final out = record.outputs[i], spec = recipe.outputs[i];
      if (out.id.value != '${record.id.value}/$i' ||
          out.size != spec.size ||
          out.properties != spec.properties ||
          out.sourceWagonId != null)
        invalid();
    }
  }
  for (final output in tf.outputs) {
    final record = lineage.records
        .where((r) => r.outputs.any((x) => x.id == output.cargo.id))
        .firstOrNull;
    if (record == null ||
        output.stationId != record.stationId ||
        output.areaId != record.areaId)
      invalid();
  }
  if (tf.outputs.fold<int>(0, (n, x) => n + x.cargo.capacityUnits) > 6)
    invalid();
}

CargoBalanceConfiguration _combinedBalancePolicy({bool manual = false}) =>
    CargoBalanceConfiguration(
      loadingOrder: CargoRegion.values,
      frontRearTolerance: 0,
      leftRightTolerance: 0,
      vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
      manualPlacement: manual,
    );

bool _combinedShipMatches(Ship ship, Ship expected, ShipLifecycle? lifecycle) {
  final actual = ship.balance, wanted = expected.balance;
  if (actual == null || wanted == null) return actual == null && wanted == null;
  final a = actual.configuration, b = wanted.configuration;
  return a.frontRearTolerance == b.frontRearTolerance &&
      a.leftRightTolerance == b.leftRightTolerance &&
      a.vacancyPolicy == b.vacancyPolicy &&
      a.manualPlacement == b.manualPlacement &&
      _advancedSame(
        a.loadingOrder.map((x) => x.name).toList(),
        b.loadingOrder.map((x) => x.name).toList(),
      ) &&
      actual.nextSequence <= 4 &&
      (lifecycle != ShipLifecycle.departed || actual.isBalanced);
}

/// Validate authored policy, group membership, live owners and reservations
/// even when a materialized checkpoint no longer has the original wagon cargo.
/// A completed wave archives the group receipt but not the operation sequence.
bool _combinedCheckpointMatches(
  GameState s,
  GameConfiguration expected,
  PhysicalAdvancedEndlessProvider provider,
  bool empty,
) {
  final c = s.configuration, t = s.transfer, ledger = s.futureMoves;
  if (!provider.combined) {
    return c.futureMove == null &&
        c.linkedCargo == null &&
        ledger.operations.isEmpty &&
        !t.hasCargoBalance;
  }
  final current = _checkpointPolicy(c), authored = _checkpointPolicy(expected);
  if (empty) (authored['future'] as Map)['delays'] = <String, int>{};
  if (!_advancedSame(current['future'], authored['future']) ||
      !_advancedSame(current['linked'], authored['linked']) ||
      ledger.cancellationsRemaining != 0 ||
      ledger.operations.length > 1 ||
      ledger.nextSequence !=
          s.runtime.archive.waves + ledger.operations.length ||
      c.linkedCargo!.groups.length != (empty ? 0 : 1))
    return false;
  if (empty) return ledger.operations.isEmpty && !t.hasCargoBalance;
  final g = c.linkedCargo!.groups.single,
      want = expected.linkedCargo!.groups.single;
  if (g.id != want.id ||
      g.initialWagonId != want.initialWagonId ||
      g.rules.colorId != want.rules.colorId ||
      g.rules.categoryId != want.rules.categoryId ||
      g.delayTurns != want.delayTurns ||
      !_advancedSame(
        g.memberIds.map((x) => x.value).toList(),
        want.memberIds.map((x) => x.value).toList(),
      ))
    return false;
  final ship = expected.initialTransfer.fleet.knownShips.singleWhere(
    (sh) => sh.balance != null,
  );
  final point = expected.initialTransfer.fleet.pointForShip(ship.id)!.id;
  final liveShip = t.fleet.shipById(ship.id);
  if (liveShip == null || liveShip.balance == null) return false;
  final locations = g.memberIds.map(t.locate).toList();
  final inYard = locations.every(
    (loc) =>
        loc != null &&
        loc.kind == CargoLocationKind.activeWagon &&
        loc.address.ownerId == g.initialWagonId,
  );
  final onShip = locations.every(
    (loc) =>
        loc != null &&
        (loc.kind == CargoLocationKind.activeShip ||
            loc.kind == CargoLocationKind.departedShip) &&
        loc.address.ownerId == ship.id,
  );
  if (ledger.operations.isEmpty) return inYard;
  final op = ledger.operations.single;
  if (op.groupId != g.id ||
      op.sequence != s.runtime.archive.waves ||
      op.id.value != 'future-${op.sequence}' ||
      op.issuedTurn > s.turn ||
      op.completionTurn - op.issuedTurn != 2 ||
      op.areaId != PhysicalAdvancedEndlessProvider._stable('area-b') ||
      !_advancedSame(
        op.members.map((m) => m.cargoId.value).toList(),
        g.memberIds.map((id) => id.value).toList(),
      ) ||
      (op.status == PendingTransferStatus.pending
          ? !inYard
          : op.status != PendingTransferStatus.completed ||
                !onShip ||
                op.completionTurn > s.turn))
    return false;
  final first = op.members.first.balanceReservation?.sequence;
  if (first == null || first < 0 || first > 1) return false;
  for (var i = 0; i < op.members.length; i++) {
    final m = op.members[i];
    final original = expected.initialTransfer.locate(m.cargoId)!.cargo;
    final reservation = m.balanceReservation;
    if (m.source !=
            CargoAddress(CargoLocationKind.activeWagon, g.initialWagonId) ||
        m.areaId != op.areaId ||
        m.shipId != ship.id ||
        m.pointId != point ||
        m.reservedCapacity != original.capacityUnits ||
        m.reservedWeight != original.weight ||
        reservation == null ||
        reservation.sequence != first + i ||
        (!provider.manualBalance &&
            reservation.region !=
                _combinedBalancePolicy().loadingOrder[(first + i) % 4]) ||
        (op.status == PendingTransferStatus.completed &&
            (liveShip.balance!.loadingSequences[m.cargoId] !=
                    reservation.sequence ||
                liveShip.balance!.assignments[m.cargoId] !=
                    reservation.region)))
      return false;
  }
  return true;
}

/// Explicit core content entry points. Neither replaces existing production
/// content. The Journey wave carries the same independently replayed proof.
abstract final class PhysicalAllMechanicsDevelopment {
  static EndlessWave journey({
    int seed = 17,
    bool holding = true,
    bool manualBalance = false,
    bool mysteryCargo = false,
  }) {
    final wave = PhysicalAdvancedEndlessProvider(
      combined: true,
      holding: holding,
      manualBalance: manualBalance,
      mysteryCargo: mysteryCargo,
    ).waveFor(seed: seed, sequence: -1);
    if (wave == null) throw ArgumentError('No certified all-mechanics Journey');
    return wave;
  }

  static GameConfiguration endless({
    int seed = 17,
    bool holding = true,
    bool manualBalance = false,
    bool liveRenewal = false,
    bool earlyRenewal = false,
    bool mysteryCargo = false,
    bool rollingRenewal = false,
    int checkpointInterval = 128,
    int journalLimit = 20000,
  }) => PhysicalAdvancedEndlessDevelopment.configuration(
    seed: seed,
    combined: true,
    holding: holding,
    manualBalance: manualBalance,
    liveRenewal: liveRenewal,
    earlyRenewal: earlyRenewal,
    mysteryCargo: mysteryCargo,
    rollingRenewal: rollingRenewal,
    checkpointInterval: checkpointInterval,
    journalLimit: journalLimit,
  );
}
