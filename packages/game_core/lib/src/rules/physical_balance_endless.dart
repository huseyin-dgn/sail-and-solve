part of 'game_engine.dart';

/// Opt-in balance rules for a physical Endless run. Provider identities must
/// be versioned independently of the ordinary settled/partial providers.
abstract interface class BalancedPhysicalEndlessContentProvider
    implements PartialPhysicalEndlessContentProvider {
  CargoBalanceConfiguration get balancePolicy;
}

/// Never allow a wave or a local checkpoint to add/remove Balance implicitly.
/// All ships of this opt-in provider use the same trusted policy. New batches
/// must start with pristine allocation sequences. Departed ships must satisfy
/// the actual balance calculation, not a saved flag.
bool _physicalBalancePolicyMatches(
  CargoTransferState transfer,
  EndlessConfiguration policy, {
  bool fresh = false,
}) {
  final provider = policy.provider;
  if (provider is! BalancedPhysicalEndlessContentProvider) {
    return !transfer.hasCargoBalance;
  }
  final expected = provider.balancePolicy;
  if (expected.vacancyPolicy == null) return false;
  for (final ship in transfer.fleet.knownShips) {
    final balance = ship.balance;
    if (balance == null) return false;
    final actual = balance.configuration;
    if (actual.frontRearTolerance != expected.frontRearTolerance ||
        actual.leftRightTolerance != expected.leftRightTolerance ||
        actual.vacancyPolicy != expected.vacancyPolicy ||
        actual.manualPlacement != expected.manualPlacement ||
        actual.loadingOrder.length != expected.loadingOrder.length ||
        (fresh && balance.nextSequence != 0) ||
        (transfer.fleet.statusOf(ship.id) == ShipLifecycle.departed &&
            !balance.isBalanced)) {
      return false;
    }
    for (var i = 0; i < expected.loadingOrder.length; i++) {
      if (actual.loadingOrder[i] != expected.loadingOrder[i]) return false;
    }
  }
  return true;
}

/// Deterministic development content for the real four-region Balance rule.
/// Each color has 2 or 4 independent two-layer stacks. A canonical top-down
/// route loads weights 1,2,2,1 per cycle; other orders can fail exact balance.
/// This is a small teaching preset, not the final mixed-mechanic generator.
final class ProceduralBalancedPhysicalEndlessProvider
    implements BalancedPhysicalEndlessContentProvider {
  const ProceduralBalancedPhysicalEndlessProvider();

  @override
  String get id => 'development-physical-balance-waves';
  @override
  int get version => 1;
  @override
  int get partialRefillThreshold => 3;
  @override
  CargoBalanceConfiguration get balancePolicy => CargoBalanceConfiguration(
    loadingOrder: CargoRegion.values,
    frontRearTolerance: 0,
    leftRightTolerance: 0,
    vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
  );

  static ArenaProfile get profile => ArenaProfile(
    size: GridSize(width: 160, height: 100),
    layerLimit: 2,
    difficultyKey: 'physical-endless-balance-v1',
    allowFullyCoveredCargo: true,
  );

  static const maximumCargo = 24;
  static const maximumSeed = 2147483646;
  static const maximumSequence = 2147483645;

  /// No search frontier and no platform-dependent randomness. Admission of a
  /// standalone batch and a translated merged batch both require real replay.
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
        stage > 1 ||
        (sequence == -1 && stage != 0)) {
      return null;
    }
    final ns = sequence == -1
        ? 'endless/$seed/initial/'
        : 'endless/$seed/$sequence/';
    EntityId id(String name) => EntityId('$ns$name');
    EntityId stable(String name) => EntityId('physical-balance-v1/$name');
    final colors = ['red', 'blue', 'gold'].map(EntityId.new).toList();
    final sizes = [
      CargoSize(id: stable('light'), capacityUnits: 1, weight: 1),
      CargoSize(id: stable('heavy'), capacityUnits: 1, weight: 2),
    ];
    final stacks = stage == 0 ? 2 : 4;
    final perColor = stacks * 2;
    // The arithmetic stays below 2^53 on both native and JS runtimes.
    final mixed = seed + (sequence + 1) * 48271 + stage * 104729;
    final dx = mixed % 7, dy = (mixed ~/ 7) % 7;
    final arena = profile;
    final placements = <PhysicalCargoPlacement>[];
    final wagons = <Wagon>[];
    for (var color = 0; color < colors.length; color++) {
      final wagonId = id('wagon-$color');
      final cargo = <CargoContainer>[];
      final access = <WagonCargoAccess>[];
      for (var stack = 0; stack < stacks; stack++) {
        for (var layer = 0; layer < 2; layer++) {
          final cargoId = id('cargo-$color-$stack-$layer');
          final heavy =
              (stack.isEven && layer == 0) || (stack.isOdd && layer == 1);
          cargo.add(
            CargoContainer(
              id: cargoId,
              size: sizes[heavy ? 1 : 0],
              properties: CargoProperties(colorId: colors[color]),
              sourceWagonId: wagonId,
            ),
          );
          access.add(WagonCargoAccess(cargoId: cargoId, layer: layer));
          placements.add(
            PhysicalCargoPlacement(
              cargoId: cargoId,
              layer: layer,
              footprint: PhysicalFootprint(
                origin: PhysicalPoint(8 + stack * 24 + dx, 5 + color * 30 + dy),
                longAxis: const PhysicalPoint(10, 0),
                sideAxis: const PhysicalPoint(0, 10),
              ),
            ),
          );
        }
      }
      wagons.add(Wagon(id: wagonId, cargo: cargo, access: access));
    }
    final yard = TrainYard(
      trains: [Train.initial(id: id('train'), wagons: wagons)],
      physicalIndex: PhysicalObstructionIndex(
        PhysicalArenaGeometry(profile: arena, placements: placements),
      ),
    );
    final ships = [
      for (final color in colors)
        Ship(
          id: id('ship-${color.value}'),
          capacity: ShipCapacity(totalUnits: perColor, maxWeight: stacks * 3),
          acceptanceConditionIds: [stable('rule-${color.value}')],
          cargoBalance: balancePolicy,
        ),
    ];
    final batch = GameConfiguration(
      id: id('level'),
      mode: GameMode.journey,
      arenaProfile: arena,
      initialTransfer: CargoTransferState(
        yard: yard,
        fleet: ShipFleet(
          loadingPoints: [
            for (var i = 0; i < ships.length; i++)
              LoadingPoint(id: id('dock-$i'), ship: ships[i]),
          ],
        ),
        storage: TemporaryStorage(id: id('storage'), capacity: 4),
        remainingRetrievals: 2,
      ),
      matchingCatalog: MatchingCatalog(
        colorIds: colors,
        sizeIds: sizes.map((size) => size.id),
        conditions: [
          for (final color in colors)
            MatchCondition(
              id: stable('rule-${color.value}'),
              expression: ColorMatch(color),
            ),
        ],
      ),
      groups: (_) => CargoGroupStatus.independent,
    );
    final proof = _physicalRenewalWitness(batch);
    if (proof == null) return null;
    return EndlessWave(
      configuration: batch,
      placements: const [],
      physicalCertificate: proof,
    );
  }

  @override
  EndlessWave? provide(EndlessRequest request) {
    if (!request.cargoRequested ||
        request.shipSlots < 3 ||
        request.sequence < 0)
      return null;
    return waveFor(
      seed: request.seed,
      sequence: request.sequence,
      stage: request.stage,
    );
  }
}

/// Separate save/provider identity. Ordinary Endless presets remain unchanged.
abstract final class PhysicalBalanceEndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    int journalLimit = 20000,
    int checkpointInterval = 128,
  }) {
    const provider = ProceduralBalancedPhysicalEndlessProvider();
    final first = provider.waveFor(seed: seed, sequence: -1, stage: 0);
    if (first == null) throw ArgumentError('No certified initial balance wave');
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
        id: 'development-physical-balance-endless',
        version: 1,
        seed: seed,
        provider: provider,
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: ProceduralBalancedPhysicalEndlessProvider.maximumCargo,
        activeCargoLimit: PhysicalRenewalPlanner.maximumRetainedPlacements,
        arenaCapacityUnits: PhysicalRenewalPlanner.maximumRetainedPlacements,
        queueMinimum: 0,
        queueLimit: 3,
        stages: [
          EndlessStage(id: 'balance-starter', shipped: 0),
          EndlessStage(id: 'balance-dense', shipped: 24),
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
