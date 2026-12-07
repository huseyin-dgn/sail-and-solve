part of 'game_engine.dart';

enum EndlessRefillMeasure {
  cargoCount,
  capacityUnits,
  activeWagons,
  clearedWave,
}

enum EndlessHistoryPolicy { barrierOnRefillAndResume }

enum EndlessArchivePolicy { retainDetails, settledPrefixWaves }

/// Opt-in promise: future content uses cumulative statistics, never archived
/// manifest details, and every new physical identity uses request.namespace.
abstract interface class EndlessArchiveCompatibleProvider
    implements EndlessContentProvider {}

/// Opt-in to certified, settled-wave physical renewal. Not a legacy provider.
abstract interface class PhysicalEndlessContentProvider
    implements EndlessArchiveCompatibleProvider {}

/// Separate versioned provider contract: at most two retained physical waves.
abstract interface class PartialPhysicalEndlessContentProvider
    implements PhysicalEndlessContentProvider {
  int get partialRefillThreshold;
}

enum EndlessContentIssue { unavailable, invalidContent, providerFailed }

final class EndlessStage {
  EndlessStage({
    required this.id,
    required this.shipped,
    this.completedGoals = 0,
    this.departedShips = 0,
    this.completedWaves = 0,
    this.activeMilliseconds = 0,
  }) {
    if (id.isEmpty ||
        [
          shipped,
          completedGoals,
          departedShips,
          completedWaves,
          activeMilliseconds,
        ].any((n) => n < 0))
      throw ArgumentError('Invalid Endless stage');
  }
  final String id;
  final int shipped,
      completedGoals,
      departedShips,
      completedWaves,
      activeMilliseconds;
  bool reached(GameState s) =>
      _totalShipped(s) >= shipped &&
      _totalCompleted(s) >= completedGoals &&
      _totalShips(s) >= departedShips &&
      _totalWaves(s) >= completedWaves &&
      s.activeElapsedMilliseconds >= activeMilliseconds;
}

/// Deliberately a template-provider boundary, not a solver or generator.
abstract interface class EndlessContentProvider {
  String get id;
  int get version;
  EndlessWave? provide(EndlessRequest request);
}

final class EndlessRequest {
  const EndlessRequest(
    this.state,
    this.seed,
    this.sequence,
    this.stage,
    this.cargoRequested,
    this.shipSlots,
  );
  final GameState state;
  final int seed, sequence, stage, shipSlots;
  final bool cargoRequested;
  String get namespace => 'endless/$seed/$sequence/';
}

/// World geometry, serializable without Flutter or any device coordinates.
final class EndlessPlacement {
  const EndlessPlacement({
    required this.cargoId,
    required this.column,
    required this.row,
    required this.layer,
    required this.width,
    required this.length,
    this.vertical = false,
    this.height = 8,
  });
  final EntityId cargoId;
  final int column, row, layer, width, length, height;
  final bool vertical;
  double get x => column.toDouble();
  double get y => row - layer * 6.0;
  double get projectedWidth => (vertical ? length : width).toDouble();
  double get projectedHeight => (vertical ? width : length) + height.toDouble();
  bool overlaps(EndlessPlacement b) =>
      x < b.x + b.projectedWidth &&
      b.x < x + projectedWidth &&
      y < b.y + b.projectedHeight &&
      b.y < y + projectedHeight;
  Map<String, Object?> toJson() => {
    'cargo': cargoId.value,
    'column': column,
    'row': row,
    'layer': layer,
    'width': width,
    'length': length,
    'vertical': vertical,
    'height': height,
  };
}

final class EndlessWave {
  EndlessWave({
    required this.configuration,
    required Iterable<EndlessPlacement> placements,
    this.consequence,
    this.physicalCertificate,
    Iterable<ArenaBlocker> blockers = const [],
  }) : placements = List.unmodifiable(placements),
       blockers = List.unmodifiable(blockers);
  final GameConfiguration configuration;
  final List<EndlessPlacement> placements;
  final ConsequenceConfiguration? consequence;
  final List<ArenaBlocker> blockers;
  final SolutionCertificate? physicalCertificate;
}

final class EndlessConfiguration {
  EndlessConfiguration({
    required this.id,
    required this.version,
    required this.seed,
    required this.provider,
    required this.measure,
    required this.refillThreshold,
    required this.refillAmount,
    required this.activeCargoLimit,
    required this.arenaCapacityUnits,
    required this.queueMinimum,
    required this.queueLimit,
    required Iterable<EndlessStage> stages,
    required Iterable<EndlessPlacement> initialPlacements,
    required this.historyPolicy,
    required this.maxJournalEntries,
    required this.maxUndoHistory,
    this.checkpointEvery,
    this.initialPhysicalCertificate,
    this.archivePolicy = EndlessArchivePolicy.retainDetails,
    this.allowNewBlockersOnExistingCargo = false,
  }) : stages = List.unmodifiable(stages),
       initialPlacements = List.unmodifiable(initialPlacements) {
    if (id.isEmpty ||
        version <= 0 ||
        seed < 0 ||
        provider.id.isEmpty ||
        provider.version <= 0 ||
        refillThreshold < 0 ||
        refillAmount <= 0 ||
        activeCargoLimit <= 0 ||
        arenaCapacityUnits <= 0 ||
        queueMinimum < 0 ||
        queueLimit < queueMinimum ||
        queueLimit <= 0 ||
        maxJournalEntries <= 0 ||
        maxUndoHistory <= 0 ||
        (archivePolicy == EndlessArchivePolicy.settledPrefixWaves &&
            provider is! EndlessArchiveCompatibleProvider) ||
        (checkpointEvery != null &&
            (checkpointEvery! <= 0 || checkpointEvery! >= maxJournalEntries)) ||
        this.stages.isEmpty ||
        this.stages.map((s) => s.id).toSet().length != this.stages.length) {
      throw ArgumentError('Invalid Endless policy');
    }
    if (refillAmount > activeCargoLimit ||
        (measure == EndlessRefillMeasure.cargoCount &&
            refillThreshold > activeCargoLimit) ||
        (measure == EndlessRefillMeasure.capacityUnits &&
            refillThreshold > arenaCapacityUnits) ||
        (measure == EndlessRefillMeasure.clearedWave && refillThreshold != 0)) {
      throw ArgumentError('Contradictory Endless renewal limits');
    }
    for (var i = 1; i < this.stages.length; i++) {
      final a = this.stages[i - 1], b = this.stages[i];
      if (b.shipped < a.shipped ||
          b.completedGoals < a.completedGoals ||
          b.departedShips < a.departedShips ||
          b.completedWaves < a.completedWaves ||
          b.activeMilliseconds < a.activeMilliseconds)
        throw ArgumentError('Stages must be monotonic');
    }
  }
  final String id;
  final int version,
      seed,
      refillThreshold,
      refillAmount,
      activeCargoLimit,
      arenaCapacityUnits,
      queueMinimum,
      queueLimit,
      maxJournalEntries;
  final int maxUndoHistory;
  final int? checkpointEvery;
  final SolutionCertificate? initialPhysicalCertificate;
  final EndlessArchivePolicy archivePolicy;
  final EndlessContentProvider provider;
  final EndlessRefillMeasure measure;
  final EndlessHistoryPolicy historyPolicy;
  final bool allowNewBlockersOnExistingCargo;
  final List<EndlessStage> stages;
  final List<EndlessPlacement> initialPlacements;
  void validate(GameConfiguration c) {
    if (provider is PhysicalEndlessContentProvider ||
        c.initialTransfer.yard.physicalIndex != null ||
        initialPhysicalCertificate != null) {
      _validatePhysicalEndlessInitial(c, this);
    }
    if (archivePolicy == EndlessArchivePolicy.settledPrefixWaves &&
        c.initialTransfer.allCargo.any(
          (cargo) => RegExp('^endless/$seed/[0-9]+/').hasMatch(cargo.id.value),
        )) {
      throw ArgumentError(
        'Initial cargo cannot occupy a future provider namespace',
      );
    }
    if (c.arenaProfile == null ||
        c.initialTransfer.yard.remainingCargoCount > activeCargoLimit ||
        c.initialTransfer.yard.remainingCapacityUnits > arenaCapacityUnits ||
        c.initialTransfer.fleet.queue.ships.length > queueLimit)
      throw ArgumentError('Initial Endless capacity');
    _validateGeometry(
      c.initialTransfer.yard,
      initialPlacements,
      c.arenaProfile!,
    );
  }

  bool wantsCargo(GameState s) {
    final yard = s.transfer.yard;
    return switch (measure) {
      EndlessRefillMeasure.cargoCount =>
        yard.activeCargoCount <= refillThreshold,
      EndlessRefillMeasure.capacityUnits =>
        yard.activeTrains
                .expand((t) => t.activeWagons)
                .fold<int>(0, (n, w) => n + w.remainingCapacityUnits) <=
            refillThreshold,
      EndlessRefillMeasure.activeWagons =>
        yard.activeTrains
                .expand((t) => t.activeWagons)
                .where((w) => !w.isEmpty)
                .length <=
            refillThreshold,
      EndlessRefillMeasure.clearedWave => _completedIds(
        s,
      ).containsAll(s.configuration.initialCargoIds),
    };
  }

  int stageFor(GameState s) {
    var index = s.runtime.stage;
    for (var i = index + 1; i < stages.length; i++) {
      if (!stages[i].reached(s)) break;
      index = i;
    }
    return index;
  }
}

final class RetryEndlessContent extends GameCommand {
  const RetryEndlessContent({
    required super.sessionId,
    required int super.expectedVersion,
  });
}

final class EndEndlessRun extends GameCommand {
  const EndEndlessRun({
    required super.sessionId,
    required int super.expectedVersion,
  });
}

Set<EntityId> _shippedIds(GameState s) => s.transfer.fleet.departedShips
    .expand((ship) => ship.loadedCargo)
    .map((c) => c.id)
    .toSet();
Set<EntityId> _completedIds(GameState s) =>
    s.transfer.transformation?.lineage.completedRoots(_shippedIds(s)) ??
    _shippedIds(s);

/// O(V+E) physical checks before an atomic content commit. No UI hit-test rules.
void _validateGeometry(
  TrainYard yard,
  Iterable<EndlessPlacement> placements,
  ArenaProfile profile,
) {
  if (yard.physicalIndex != null) {
    if (placements.isNotEmpty ||
        !_samePhysicalProfile(yard.physicalIndex!.geometry.profile, profile)) {
      throw ArgumentError('Physical Endless uses exact geometry only');
    }
    return;
  }
  final map = <EntityId, EndlessPlacement>{};
  final cargo = yard.trains
      .expand((t) => t.wagons)
      .expand((w) => w.cargo)
      .toList();
  for (final p in placements) {
    final source = yard.sourceOf(p.cargoId);
    if (map.containsKey(p.cargoId) ||
        source?.cargo == null ||
        p.width <= 0 ||
        p.length <= 0 ||
        p.height <= 0 ||
        p.layer < 0 ||
        p.layer >= profile.layerLimit ||
        !profile.contains(p.x, p.y, p.projectedWidth, p.projectedHeight) ||
        source!.wagon.accessFor(p.cargoId)!.layer != p.layer ||
        source.wagon.accessFor(p.cargoId)!.position !=
            GridPosition(column: p.column, row: p.row)) {
      throw ArgumentError('Invalid Endless placement');
    }
    map[p.cargoId] = p;
  }
  if (map.length != cargo.length)
    throw ArgumentError('Missing Endless placement');
  final list = map.values.toList();
  bool ancestor(EntityId a, EntityId b) {
    final pending = [...yard.blockingCargoIds(a)], seen = <EntityId>{};
    while (pending.isNotEmpty) {
      final id = pending.removeLast();
      if (id == b) return true;
      if (seen.add(id)) pending.addAll(yard.blockingCargoIds(id));
    }
    return false;
  }

  for (var i = 0; i < list.length; i++) {
    final a = list[i];
    for (final id in yard.blockingCargoIds(a.cargoId)) {
      final b = map[id]!;
      if (b.layer <= a.layer || !a.overlaps(b))
        throw ArgumentError('Nonphysical blocker');
    }
    for (var j = i + 1; j < list.length; j++) {
      final b = list[j];
      if (a.overlaps(b) &&
          !ancestor(a.cargoId, b.cargoId) &&
          !ancestor(b.cargoId, a.cargoId)) {
        throw ArgumentError('Unrelated cargo overlap');
      }
    }
  }
}

(GameState, List<GameEvent>) _refillEndless(
  GameState s, {
  bool attemptPartial = false,
}) {
  final policy = s.configuration.endless!;
  if (s.runtime.ended || s.runtime.endlessIssue != null) return (s, const []);
  final stage = policy.stageFor(s);
  var runtime = s.runtime.copy(stage: stage);
  if (runtime.waveRoots.isEmpty && s.configuration.initialCargoIds.isNotEmpty)
    runtime = runtime.copy(waveRoots: [s.configuration.initialCargoIds]);
  s = _runtimeCopy(s, runtime: runtime);
  if (s.transfer.yard.physicalIndex != null) {
    final provider = policy.provider;
    if (attemptPartial &&
        provider is PhysicalAdvancedEndlessProvider &&
        provider.liveRenewal &&
        !_physicalSettled(s)) {
      return _refillAdvancedLive(s, policy);
    }
    if (attemptPartial &&
        policy.provider is PartialPhysicalEndlessContentProvider &&
        !_physicalSettled(s)) {
      return _refillPartialPhysicalEndless(s, policy);
    }
    return _refillPhysicalEndless(s, policy);
  }
  final cargoRequested =
      policy.wantsCargo(s) &&
      s.transfer.yard.activeCargoCount < policy.activeCargoLimit;
  final slots = policy.queueLimit - s.transfer.fleet.queue.ships.length;
  if (!cargoRequested &&
      s.transfer.fleet.queue.ships.length >= policy.queueMinimum &&
      s.transfer.fleet.loadingPoints.every((p) => p.ship != null))
    return (s, const []);
  try {
    final wave = policy.provider.provide(
      EndlessRequest(
        s,
        policy.seed,
        runtime.sequence,
        stage,
        cargoRequested,
        slots,
      ),
    );
    if (wave == null)
      return (
        _runtimeCopy(
          s,
          runtime: runtime.copy(endlessIssue: EndlessContentIssue.unavailable),
        ),
        [const GameEvent(GameEventKind.endlessContentFailed)],
      );
    final c = wave.configuration, old = s.transfer, added = c.initialTransfer;
    if (added.yard.physicalIndex != null || wave.physicalCertificate != null) {
      throw ArgumentError('Cannot mix physical and legacy Endless waves');
    }
    if (policy.archivePolicy == EndlessArchivePolicy.settledPrefixWaves) {
      final namespace = 'endless/${policy.seed}/${runtime.sequence}/';
      final ids = <EntityId>[
        ...added.yard.trains.map((t) => t.id),
        ...added.yard.trains.expand((t) => t.wagons).map((w) => w.id),
        ...added.allCargo.map((c) => c.id),
        ...added.fleet.knownShips.map((s) => s.id),
      ];
      if (ids.any((id) => !id.value.startsWith(namespace)))
        throw ArgumentError('Archive provider identity namespace');
    }
    _validateWavePolicies(s.configuration, c, wave.consequence);
    final newCargo = added.yard.trains
        .expand((t) => t.wagons)
        .expand((w) => w.cargo)
        .toList();
    if ((!cargoRequested && newCargo.isNotEmpty) ||
        newCargo.length > policy.refillAmount ||
        added.storages.any((st) => !st.isEmpty) ||
        added.fleet.knownShips.any((sh) => sh.loadedCargo.isNotEmpty) ||
        newCargo.any(
          (item) =>
              s.configuration.initialCargoIds.contains(item.id) ||
              old.transformation?.lineage.cargoById.containsKey(item.id) ==
                  true ||
              old.locate(item.id) != null,
        ) ||
        (newCargo.isEmpty && added.fleet.knownShips.isEmpty))
      throw ArgumentError('Invalid Endless batch');
    final trains = [...old.yard.trains];
    for (final train in added.yard.trains) {
      final i = trains.indexWhere((t) => t.id == train.id);
      if (i < 0) {
        trains.add(train);
      } else {
        final prior = trains[i];
        if (prior.flowPolicy.activeWagonLimit !=
            train.flowPolicy.activeWagonLimit)
          throw ArgumentError('Train policy changed');
        trains[i] = Train(
          id: prior.id,
          flowPolicy: prior.flowPolicy,
          wagons: [...prior.wagons, ...train.wagons],
        );
      }
    }
    final yard = TrainYard(
      trains: trains,
      blockers: [
        ...old.yard.blockers,
        ...added.yard.blockers,
        ...wave.blockers,
      ],
    );
    if (!policy.allowNewBlockersOnExistingCargo &&
        [
          ...added.yard.blockers,
          ...wave.blockers,
        ].any((e) => old.yard.sourceOf(e.cargoId)?.cargo != null)) {
      throw ArgumentError('New blocker on existing cargo');
    }
    if (yard.remainingCargoCount > policy.activeCargoLimit ||
        yard.remainingCapacityUnits > policy.arenaCapacityUnits) {
      throw ArgumentError('Endless arena capacity exceeded');
    }
    final placements = [
      ...(runtime.placements.isEmpty && runtime.archive.isEmpty
          ? policy.initialPlacements
          : runtime.placements),
      ...wave.placements,
    ].where((p) => yard.sourceOf(p.cargoId)?.cargo != null).toList();
    final profile = newCargo.isEmpty
        ? s.configuration.arenaProfile!
        : c.arenaProfile ?? s.configuration.arenaProfile!;
    if (old.yard.activeCargoCount > 0 &&
        (profile.size != s.configuration.arenaProfile!.size)) {
      throw ArgumentError('Arena resize requires an empty physical boundary');
    }
    _validateGeometry(yard, placements, profile);
    final ships = added.fleet.knownShips;
    if (ships.length > slots)
      throw ArgumentError('Endless queue capacity exceeded');
    final enqueued = const ShipFlow().enqueue(old.fleet, ships);
    if (!enqueued.isSuccess) throw ArgumentError('Invalid Endless ships');
    final arrivals = const ShipFlow().fillVacancies(enqueued.fleet);
    final transformation = old.transformation == null
        ? (added.transformation == null
              ? null
              : TransformationState(
                  lineage: CargoLineage.initial([...old.allCargo, ...newCargo]),
                  remainingRights: added.transformation!.remainingRights,
                ))
        : TransformationState(
            lineage: old.transformation!.lineage.addingRoots(newCargo),
            remainingRights: {
              ...?added.transformation?.remainingRights,
              ...old.transformation!.remainingRights,
            },
            outputs: old.transformation!.outputs,
          );
    if (wave.blockers.any((e) => s.futureMoves.isLocked(e.cargoId))) {
      throw ArgumentError('Cannot block a reserved source');
    }
    final mergedAreas = _mergeAreas(old.consequence, added.consequence);
    final consequence = wave.consequence == null
        ? mergedAreas
        : ConsequenceCargoState(
            configuration: wave.consequence!,
            additionalStorages: mergedAreas?.additionalStorages ?? const [],
            cargo: mergedAreas?.cargo ?? const [],
          );
    final transfer = CargoTransferState(
      yard: yard,
      fleet: arrivals.fleet,
      storage: old.storage,
      remainingRetrievals: old.remainingRetrievals,
      consequence: consequence,
      transformation: transformation,
    );
    final config = GameConfiguration._flow(
      s.configuration,
      transfer,
      c,
      profile,
    );
    final next = _runtimeCopy(
      s,
      futureMoves:
          s.configuration.futureMove?.enabled != true &&
              c.futureMove?.enabled == true
          ? FutureMoveState(
              operations: s.futureMoves.operations,
              nextSequence: s.futureMoves.nextSequence,
              cancellationsRemaining: c.futureMove!.cancellationLimit,
            )
          : s.futureMoves,
      configuration: config,
      transfer: transfer,
      runtime: runtime.copy(
        sequence: runtime.sequence + 1,
        hint: null,
        placements: placements,
        waveRoots: [
          ...runtime.waveRoots,
          if (newCargo.isNotEmpty) newCargo.map((c) => c.id).toSet(),
        ],
      ),
      version: s.version + 1,
      barrier: true,
    );
    return (
      next,
      [
        GameEvent(GameEventKind.endlessRefilled, value: newCargo.length),
        for (final a in arrivals.arrivals)
          GameEvent(
            GameEventKind.shipArrived,
            subjectId: a.ship.id,
            ownerId: a.pointId,
          ),
      ],
    );
  } on ArgumentError {
    return (
      _runtimeCopy(
        s,
        runtime: runtime.copy(endlessIssue: EndlessContentIssue.invalidContent),
      ),
      [const GameEvent(GameEventKind.endlessContentFailed)],
    );
  } catch (_) {
    return (
      _runtimeCopy(
        s,
        runtime: runtime.copy(endlessIssue: EndlessContentIssue.providerFailed),
      ),
      [const GameEvent(GameEventKind.endlessContentFailed)],
    );
  }
}

MatchingCatalog _mergeCatalog(MatchingCatalog a, MatchingCatalog b) =>
    MatchingCatalog(
      colorIds: {...a.colorIds, ...b.colorIds},
      categoryIds: {...a.categoryIds, ...b.categoryIds},
      featureIds: {...a.featureIds, ...b.featureIds},
      sizeIds: {...a.sizeIds, ...b.sizeIds},
      conceptIds: {...a.conceptIds, ...b.conceptIds},
      relations: {...a.relations, ...b.relations},
      conditions: {...b.conditions, ...a.conditions}.values,
    );
FutureMoveConfiguration? _mergeFuture(
  FutureMoveConfiguration? a,
  FutureMoveConfiguration? b,
) => a == null || !a.enabled
    ? b
    : b == null
    ? a
    : FutureMoveConfiguration(
        enabled: a.enabled,
        delays: {...a.delays, ...b.delays},
        maxPending: a.maxPending,
        cancellationLimit: a.cancellationLimit,
        cancellationConsumesMove: a.cancellationConsumesMove,
        balanceReservationOrder: a.balanceReservationOrder,
      );
LinkedCargoConfiguration? _mergeLinked(
  LinkedCargoConfiguration? a,
  LinkedCargoConfiguration? b,
) => a == null || !a.enabled
    ? b
    : b == null
    ? a
    : LinkedCargoConfiguration(
        enabled: a.enabled,
        cost: a.cost,
        groups: {
          ...{for (final g in b.groups) g.id: g},
          ...{for (final g in a.groups) g.id: g},
        }.values,
      );
TransformationConfiguration? _mergeTransformation(
  TransformationConfiguration? a,
  TransformationConfiguration? b,
) => a == null || !a.enabled
    ? b
    : b == null
    ? a
    : TransformationConfiguration(
        enabled: a.enabled,
        candidateBudget: a.candidateBudget,
        undoPolicy: a.undoPolicy,
        recipes: {
          ...{for (final r in b.recipes) r.id: r},
          ...{for (final r in a.recipes) r.id: r},
        }.values,
        stations: {
          ...{for (final r in b.stations) r.id: r},
          ...{for (final r in a.stations) r.id: r},
        }.values,
      );
ConsequenceCargoState? _mergeAreas(
  ConsequenceCargoState? a,
  ConsequenceCargoState? b,
) {
  if (a == null) return b;
  if (b == null) return a;
  final old = a.configuration;
  final areas = {
    ...{for (final x in b.configuration.areas) x.id: x},
    ...{for (final x in old.areas) x.id: x},
  };
  return ConsequenceCargoState(
    configuration: ConsequenceConfiguration(
      enabled: old.enabled,
      storagePolicy: old.storagePolicy,
      areas: areas.values.map(
        (area) => CargoArea(
          id: area.id,
          trainIds: {
            ...area.trainIds,
            ...?b.configuration.area(area.id)?.trainIds,
          },
          loadingPointIds: area.loadingPointIds,
          storageId: area.storageId,
          transferPointIds: area.transferPointIds,
        ),
      ),
      transferPoints: old.transferPoints,
    ),
    additionalStorages: a.additionalStorages,
    cargo: a.cargo,
  );
}

/// Derived facts, never a second score or reward ledger.
final class EndlessStatistics {
  EndlessStatistics(GameState s)
    : physicalShipped = _totalShipped(s),
      completedGoals = _totalCompleted(s),
      departedShips = _totalShips(s),
      completedWaves = _totalWaves(s),
      movesUsed = s.movesUsed,
      activeMilliseconds = s.activeElapsedMilliseconds,
      stage = s.runtime.stage,
      assistanceUsed = s.runtime.helperUses,
      undoUsed = s.runtime.undoUsed,
      mechanicsUsed = s.runtime.mechanics;
  final int physicalShipped,
      completedGoals,
      departedShips,
      completedWaves,
      movesUsed,
      activeMilliseconds,
      stage,
      assistanceUsed,
      undoUsed;
  final Map<String, int> mechanicsUsed;
}

Object _expressionData(MatchExpression e) => switch (e) {
  ColorMatch() => ['color', e.colorId.value],
  CategoryMatch() => ['category', e.categoryId.value],
  FeatureMatch() => ['feature', e.featureId.value],
  SizeMatch() => ['size', e.sizeId.value],
  ConceptMatch() => ['concept', e.conceptId.value],
  WeightMatch() => ['weight', e.minimum, e.maximum],
  CapacityUnitsMatch() => ['units', e.minimum, e.maximum],
  CombinedMatch() => [e.combination.name, ...e.children.map(_expressionData)],
};
Object _conditionData(MatchCondition c) => [
  c.visibility.name,
  c.hintId?.value,
  _expressionData(c.expression),
];
Object _recipeData(TransformationRecipe r) => [
  r.version,
  r.kind.name,
  r.inputConditionIds.map((id) => id.value).toList(),
  r.rightCost,
  r.requiredCapacity,
  r.outputs
      .map(
        (o) => [
          o.size.id.value,
          o.size.capacityUnits,
          o.size.weight,
          o.properties.colorId?.value,
          o.properties.categoryId?.value,
          o.properties.wordId?.value,
          o.properties.featureIds.map((id) => id.value).toList(),
        ],
      )
      .toList(),
  r.sources.map((s) => s.name).toList(),
  r.groupPolicy.name,
  r.outputPolicy.name,
  r.outputTransport.name,
  r.consumeMove,
  r.advanceTurn,
  r.visibility.name,
];
void _validateWavePolicies(
  GameConfiguration old,
  GameConfiguration added,
  ConsequenceConfiguration? areas,
) {
  final a = old.matching.catalog, b = added.matching.catalog;
  for (final e in b.conditions.entries) {
    final prior = a.conditions[e.key];
    if (prior != null &&
        jsonEncode(_conditionData(prior)) !=
            jsonEncode(_conditionData(e.value))) {
      throw ArgumentError(
        'A wave cannot redefine an existing acceptance condition',
      );
    }
  }
  if (b.relations.any(
    (r) =>
        a.conceptIds.contains(r.cargoConceptId) &&
        a.conceptIds.contains(r.targetConceptId) &&
        !a.relations.contains(r),
  )) {
    throw ArgumentError('Cannot change existing semantic membership');
  }
  for (final group in added.linkedCargo?.groups ?? <LinkedCargoGroup>[]) {
    if (old.linkedCargo?.group(group.id) != null)
      throw ArgumentError('Duplicate linked group identity');
  }
  for (final recipe
      in added.transformation?.recipes ?? <TransformationRecipe>[]) {
    final prior = old.transformation?.recipeById(recipe.id);
    if (prior != null &&
        jsonEncode(_recipeData(prior)) != jsonEncode(_recipeData(recipe))) {
      throw ArgumentError('Cannot redefine an existing transformation recipe');
    }
  }
  if (areas != null && old.consequence != null) {
    final prior = old.consequence!;
    bool equal(Set<EntityId> x, Set<EntityId> y) =>
        x.length == y.length && x.containsAll(y);
    if (prior.enabled != areas.enabled ||
        prior.storagePolicy != areas.storagePolicy) {
      throw ArgumentError('Cannot change active area policies');
    }
    for (final area in prior.areas) {
      final next = areas.area(area.id);
      if (next == null ||
          next.storageId != area.storageId ||
          !next.trainIds.containsAll(area.trainIds) ||
          !equal(next.loadingPointIds, area.loadingPointIds) ||
          !equal(next.transferPointIds, area.transferPointIds)) {
        throw ArgumentError('Cannot remap existing area ownership or access');
      }
    }
    for (final point in prior.transferPoints) {
      final next = areas.point(point.id);
      if (next == null ||
          next.fromAreaId != point.fromAreaId ||
          next.toAreaId != point.toAreaId ||
          next.direction != point.direction ||
          next.policy != point.policy ||
          jsonEncode(_costData(next.cost)) !=
              jsonEncode(_costData(point.cost)) ||
          jsonEncode(_costData(next.releaseCost)) !=
              jsonEncode(_costData(point.releaseCost)) ||
          next.releaseOrder != point.releaseOrder ||
          next.releaseTargets != point.releaseTargets ||
          next.directTarget != point.directTarget) {
        throw ArgumentError('Cannot redefine an active transfer point');
      }
    }
  }
}

Object? _costData(ConsequenceActionCost? c) =>
    c == null ? null : [c.consumeMove, c.advanceTurn];
