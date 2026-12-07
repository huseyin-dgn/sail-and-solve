part of 'physical_level_generator.dart';

/// Versioned development preset. The catalog and arena are identical for all
/// stages; only wave population, packing and stack depth change. No search
/// frontier, clock-based cutoff, network, or mutable RNG state in the provider.
final class ProceduralPhysicalEndlessProvider
    implements PhysicalEndlessContentProvider {
  const ProceduralPhysicalEndlessProvider();

  @override
  String get id => 'development-physical-procedural-waves';
  @override
  int get version => 1;

  static const maximumCargo = 24;
  static const maximumCapacityUnits = maximumCargo * 4;
  static const maximumProofBytes = 8 * 1024 * 1024;
  static const maximumAttempts = 4;
  static const maximumSeed = 2147483646;
  static const maximumSequence = 2147483645;
  static const _counts = [6, 12, 18, 24];
  static const _layers = [2, 3, 4, 5];
  static const _wagons = [2, 3, 4, 5];
  static const _gaps = [4, 3, 1, 0];

  /// Stable identity and geometry throughout a run and across save/replay.
  static ArenaProfile get profile => ArenaProfile(
    size: GridSize(width: 160, height: 100),
    layerLimit: 5,
    difficultyKey: 'physical-endless-v1',
    allowFullyCoveredCargo: true,
  );

  static List<PhysicalGenerationShape> _shapes() => [
    _shape('small', 10, 10, 1, 1),
    _shape('long', 20, 10, 2, 2),
    _shape('heavy-long', 20, 10, 2, 4),
    _shape('large', 20, 20, 4, 4),
  ];

  static PhysicalGenerationShape _shape(
    String name,
    int length,
    int width,
    int units,
    int weight,
  ) => PhysicalGenerationShape(
    size: CargoSize(
      id: EntityId('physical-endless-v1/size-$name'),
      capacityUnits: units,
      weight: weight,
    ),
    length: length,
    width: width,
  );

  /// sequence -1 is reserved for initial content. A failed bounded generation
  /// publishes no wave. All later content uses the engine's numeric namespace.
  EndlessWave? waveFor({
    required int seed,
    required int sequence,
    required int stage,
  }) {
    if (seed < 0 ||
        seed > maximumSeed ||
        sequence < -1 ||
        sequence > maximumSequence ||
        stage < 0 ||
        stage >= _counts.length ||
        (sequence == -1 && stage != 0))
      return null;
    final ns = sequence == -1
        ? 'endless/$seed/initial/'
        : 'endless/$seed/$sequence/';
    // The largest intermediate is below 2^53, including JS builds. No use of
    // String.hashCode, Random, elapsed time or platform-dependent hashing.
    final mixed = (seed + (sequence + 1) * 48271 + stage * 104729) % 2147483647;
    final recipe = PhysicalGenerationRecipe(
      seed: mixed,
      cargoCount: _counts[stage],
      profile: profile,
      shapes: _shapes(),
      maxLayers: _layers[stage],
      colorCount: 3,
      wagonCount: _wagons[stage],
      maximumGap: _gaps[stage],
      maxAttempts: maximumAttempts,
      storageCapacity: 4,
      retrievals: 1,
    );
    for (var attempt = 0; attempt < maximumAttempts; attempt++) {
      try {
        // The last deterministic fallback separates horizontal stacks by a
        // complete maximum side width and uses maximum supported stack depth.
        // It cannot silently relax the real geometry or proof validation.
        final (batch, _, _) = _candidate(
          recipe,
          attempt,
          endlessNamespace: ns,
          endlessSafePacking: attempt == maximumAttempts - 1,
        );
        final proof = _directPhysicalEndlessProof(batch);
        if (proof == null) continue;
        return EndlessWave(
          configuration: batch,
          placements: const [],
          physicalCertificate: proof,
        );
      } on ArgumentError {
        // Invalid geometry / policy / bounded packing: try the next candidate.
      }
    }
    return null;
  }

  @override
  EndlessWave? provide(EndlessRequest request) {
    if (!request.cargoRequested || request.shipSlots < 3) return null;
    final wave = waveFor(
      seed: request.seed,
      sequence: request.sequence,
      stage: request.stage,
    );
    if (wave == null || request.sequence < 0) return null;
    return wave;
  }
}

/// Construct one direct-load witness by committing ordinary legal commands.
/// Each successful step removes one source cargo. With a fixed color-specific
/// capacity obligation, arbitrary accessible cargo of that color can fit its
/// own ship. If geometric access stalls, reject this candidate (not a proof of
/// unsolvability). Independent certificate verification is still mandatory.
SolutionCertificate? _directPhysicalEndlessProof(GameConfiguration batch) {
  final initial = physicalEndlessProofState(batch);
  var state = initial;
  final count = batch.initialTransfer.yard.remainingCargoCount;
  if (count < 1 ||
      count > ProceduralPhysicalEndlessProvider.maximumCargo ||
      state.status != GameSessionStatus.active)
    return null;
  final first = gameStateFingerprint(initial);
  var bytes = first.length * 4, moves = 0, turns = 0;
  final steps = <Map<String, Object?>>[];
  const engine = GameEngine();
  const queries = GameQueries();
  for (var i = 0; i < count; i++) {
    TransferCargo? command;
    // Iterate the canonical immutable wagon/cargo order, not a hash map.
    for (final cargo
        in state.transfer.yard.activeTrains
            .expand((t) => t.activeWagons)
            .expand((w) => w.cargo)) {
      final source = state.transfer.locate(cargo.id);
      if (source == null ||
          !source.isAccessible ||
          source.kind != CargoLocationKind.activeWagon)
        continue;
      final targets = queries.selectCargo(state, cargo.id).targets;
      if (targets.length != 1) continue;
      command = TransferCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: CargoTransferCommand(
          cargoId: cargo.id,
          source: source.address,
          destination: CargoDestination.ship(targets.single.shipId),
        ),
      );
      break;
    }
    if (command == null) return null;
    final result = engine.execute(state, command);
    if (!result.isApplied ||
        result.state.transfer.yard.remainingCargoCount != count - i - 1) {
      return null;
    }
    moves += result.movesConsumed;
    turns += result.turnsAdvanced;
    state = result.state;
    final after = gameStateFingerprint(state);
    bytes += after.length * 2 + 2048;
    if (bytes > ProceduralPhysicalEndlessProvider.maximumProofBytes)
      return null;
    steps.add({'command': encodeGameCommand(command), 'after': after});
  }
  if (state.status != GameSessionStatus.won) return null;
  final last = gameStateFingerprint(state);
  if (bytes + last.length * 2 >
      ProceduralPhysicalEndlessProvider.maximumProofBytes)
    return null;
  final proof = SolutionCertificate(
    levelId: batch.id,
    levelVersion: 1,
    initialFingerprint: first,
    finalFingerprint: last,
    steps: steps,
    budget: SolverBudget(
      maxVisited: count + 1,
      maxExpanded: count,
      maxDepth: count,
      maxBytes: ProceduralPhysicalEndlessProvider.maximumProofBytes,
      strategy: SolverStrategy.greedy,
    ),
    optimal: false,
    finiteHorizon: false,
    costs: {
      'moves': moves,
      'turns': turns,
      'storage': 0,
      'undo': 0,
      'assistance': 0,
      'transformationRights': 0,
      'waits': 0,
      'transfers': count,
      'peakStorage': 0,
      'departedShips':
          state.transfer.fleet.departedShips.length -
          initial.transfer.fleet.departedShips.length,
    },
  );
  return proof.verify(initial) ? proof : null;
}

/// Different provider identity keeps settled-wave saves separate from partial
/// renewal saves. Generation itself retains the D2 seed and catalog contract.
final class ProceduralPartialPhysicalEndlessProvider
    implements PartialPhysicalEndlessContentProvider {
  const ProceduralPartialPhysicalEndlessProvider();
  @override
  String get id => 'development-physical-partial-waves';
  @override
  int get version => 1;
  @override
  int get partialRefillThreshold => 3;
  @override
  EndlessWave? provide(EndlessRequest request) =>
      const ProceduralPhysicalEndlessProvider().provide(request);
}

/// Opt-in development configuration. Does not replace EndlessDevelopment or
/// wire any ranked/live/mobile content. Stage thresholds are tuning presets.
abstract final class PhysicalEndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    int journalLimit = 20000,
    int checkpointInterval = 128,
    bool partialRenewal = false,
  }) {
    const generator = ProceduralPhysicalEndlessProvider();
    final PhysicalEndlessContentProvider provider = partialRenewal
        ? const ProceduralPartialPhysicalEndlessProvider()
        : generator;
    final first = generator.waveFor(seed: seed, sequence: -1, stage: 0);
    if (first == null)
      throw ArgumentError('No certified initial physical wave');
    final batch = first.configuration;
    return GameConfiguration(
      id: batch.id,
      mode: GameMode.endless,
      arenaProfile: batch.arenaProfile,
      initialTransfer: batch.initialTransfer,
      matchingCatalog: batch.matching.catalog,
      groups: batch.groups,
      undoLimit: 3,
      endless: EndlessConfiguration(
        id: partialRenewal
            ? 'development-physical-partial-endless'
            : 'development-physical-endless',
        version: 1,
        seed: seed,
        provider: provider,
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: ProceduralPhysicalEndlessProvider.maximumCargo,
        activeCargoLimit: partialRenewal
            ? PhysicalRenewalPlanner.maximumRetainedPlacements
            : ProceduralPhysicalEndlessProvider.maximumCargo,
        arenaCapacityUnits: partialRenewal
            ? ProceduralPhysicalEndlessProvider.maximumCapacityUnits * 2
            : ProceduralPhysicalEndlessProvider.maximumCapacityUnits,
        queueMinimum: 0,
        queueLimit: 3,
        stages: [
          EndlessStage(id: 'starter', shipped: 0),
          EndlessStage(id: 'easy', shipped: 6),
          EndlessStage(id: 'medium', shipped: 30),
          EndlessStage(id: 'dense', shipped: 84),
        ],
        initialPlacements: const [],
        historyPolicy: EndlessHistoryPolicy.barrierOnRefillAndResume,
        maxJournalEntries: journalLimit,
        maxUndoHistory: 8,
        checkpointEvery: checkpointInterval,
        archivePolicy: EndlessArchivePolicy.settledPrefixWaves,
        initialPhysicalCertificate: first.physicalCertificate,
      ),
    );
  }
}
