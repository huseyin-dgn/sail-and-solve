part of 'game_engine.dart';

/// Versioned finite generation families. The all-mechanics family intentionally
/// keeps the linked group, station recipes and balance economy together.
enum PhysicalAdvancedGenerationFamily {
  allSix,
  allFive,
  areasAndTransformation,
  areasOnly,
  transformationOnly,
}

/// Deterministic bounded generation recipe. The run seed controls identity;
/// an optional packing mask changes the layout without changing namespaces.
final class PhysicalAdvancedGenerationRecipe {
  PhysicalAdvancedGenerationRecipe({
    required this.seed,
    required this.stage,
    this.family = PhysicalAdvancedGenerationFamily.allSix,
    this.manualBalance = false,
    this.holding = true,
    this.separateStorage = false,
    this.bidirectional = false,
    this.packingSeed,
    this.linkedDelayTurns = 2,
    this.layoutVariant = 0,
    this.wagonFlow = 0,
    this.distributedYard = false,
  }) {
    if (seed < 0 ||
        seed > 2147483646 ||
        stage < 0 ||
        stage > 3 ||
        layoutVariant < 0 ||
        layoutVariant > 2 ||
        wagonFlow < 0 ||
        wagonFlow > 2 ||
        (wagonFlow != 0 && layoutVariant == 0) ||
        (packingSeed != null && (packingSeed! < 0 || packingSeed! > 15)) ||
        linkedDelayTurns < 1 ||
        linkedDelayTurns > 4 ||
        (!combined && linkedDelayTurns != 2) ||
        (manualBalance && !combined) ||
        (!areas && (separateStorage || bidirectional || !holding))) {
      throw ArgumentError('Invalid advanced generation recipe');
    }
  }

  final int seed, stage, linkedDelayTurns, layoutVariant;

  /// 0 = legacy wagon, 1 = two simultaneous wagons, 2 = sequential arrival.
  final int wagonFlow;
  final bool distributedYard;
  final int? packingSeed;
  int get layoutSeed => packingSeed ?? seed;
  final PhysicalAdvancedGenerationFamily family;
  final bool manualBalance, holding, separateStorage, bidirectional;
  bool get combined =>
      family == PhysicalAdvancedGenerationFamily.allSix ||
      family == PhysicalAdvancedGenerationFamily.allFive;
  bool get areas =>
      family != PhysicalAdvancedGenerationFamily.transformationOnly;
  bool get transformations =>
      family != PhysicalAdvancedGenerationFamily.areasOnly;
  bool get mysteryCargo => family == PhysicalAdvancedGenerationFamily.allSix;
  int get blueDepth => stage == 0 ? 0 : stage + 1;
  int get redDepth => stage;
  int get maximumLayers => stage == 0 ? 2 : stage + 2;
  int get cargoCount =>
      (combined ? 8 : 5) +
      redDepth +
      blueDepth +
      (layoutVariant == 0 ? 0 : 2 * maximumLayers) +
      [
        for (var i = 0; i < blueDepth; i++)
          if ((layoutSeed ~/ (1 << i)).isEven) i,
      ].length;
}

/// Only publishes a fully replayed certificate. Candidate geometry changes
/// actual engine inventory and vessel obligations, not renderer coordinates.
final class PhysicalAdvancedProceduralGenerator {
  const PhysicalAdvancedProceduralGenerator();
  static const maximumSteps = 40;
  static const maximumAttempts = 2;

  GameConfiguration? _baseFor(PhysicalAdvancedGenerationRecipe recipe) {
    final provider = PhysicalAdvancedEndlessProvider(
      areas: recipe.areas,
      transformations: recipe.transformations,
      holding: recipe.holding,
      separateStorage: recipe.separateStorage,
      bidirectional: recipe.bidirectional,
      combined: recipe.combined,
      manualBalance: recipe.manualBalance,
      mysteryCargo: recipe.mysteryCargo,
    );
    return provider._batch(recipe.seed, -1);
  }

  /// Materialize an offline-certified finite recipe, without solving it again.
  /// The caller supplies the exact original initial-state fingerprint from a
  /// trusted, independently replayed build artifact. This is not a solver or
  /// a certificate verifier; untrusted imported content still requires proof.
  GameConfiguration reconstruct(
    PhysicalAdvancedGenerationRecipe recipe, {
    required int attempt,
    required String expectedFingerprint,
  }) {
    if (attempt < 0 || attempt >= maximumAttempts) {
      throw ArgumentError('Invalid compiled candidate attempt');
    }
    final base = _baseFor(recipe);
    if (base == null) throw ArgumentError('Invalid compiled recipe');
    final candidate = _candidate(base, recipe, attempt);
    if (gameStateFingerprint(_advancedPhysicalProofState(candidate)) !=
        expectedFingerprint) {
      throw ArgumentError('Compiled physical fingerprint mismatch');
    }
    return candidate;
  }

  EndlessWave? generate(PhysicalAdvancedGenerationRecipe recipe) {
    final base = _baseFor(recipe);
    if (base == null) return null;
    for (var attempt = 0; attempt < maximumAttempts; attempt++) {
      try {
        final configuration = _candidate(base, recipe, attempt);
        final initial = _advancedPhysicalProofState(configuration);
        final proof = _advancedPhysicalWitnessFrom(
          initial,
          limit: maximumSteps,
        );
        if (proof == null || !proof.verify(initial)) continue;
        return EndlessWave(
          configuration: configuration,
          placements: const [],
          physicalCertificate: proof,
        );
      } on ArgumentError {
        // The second deterministic candidate uses unrotated packing. Neither
        // attempt changes the recipe, capacity obligations or mechanics.
      }
    }
    return null;
  }

  GameConfiguration _candidate(
    GameConfiguration base,
    PhysicalAdvancedGenerationRecipe r,
    int attempt, {
    int? endlessSequence,
  }) {
    final t = base.initialTransfer;
    final geometry = t.yard.physicalIndex!.geometry;
    final profile = ArenaProfile(
      size: geometry.profile.size,
      layerLimit: endlessSequence == null ? r.maximumLayers : 5,
      difficultyKey: endlessSequence == null
          ? 'physical-advanced-procedural-v1-stage-${r.stage}'
          : 'physical-advanced-dynamic-endless-v1',
      allowFullyCoveredCargo: true,
      usableRegions: geometry.profile.usableRegions,
    );
    final a = t.yard.trains[0].wagons.single;
    final b = t.yard.trains[1].wagons.single;
    final red = a.cargo.firstWhere((c) => c.id.value.endsWith('/red-b'));
    final blue = b.cargo.firstWhere((c) => c.id.value.endsWith('/blue'));
    final redOrigin = geometry.placements[red.id]!.footprint.origin;
    final blueOrigin = geometry.placements[blue.id]!.footprint.origin;
    final rotated = attempt == 0 && r.stage > 0 && r.layoutSeed.isOdd;
    final placements = <PhysicalCargoPlacement>[
      for (final p in geometry.placements.values)
        if (p.cargoId != blue.id) p,
    ];
    final extraRed = <CargoContainer>[], extraBlue = <CargoContainer>[];
    final extraRedAccess = <WagonCargoAccess>[],
        extraBlueAccess = <WagonCargoAccess>[];
    EntityId stable(String name) =>
        PhysicalAdvancedEndlessProvider._stable(name);
    final namespace = endlessSequence == null
        ? 'advanced-generated-v1/${r.seed}/${r.stage}/'
        : 'endless/${r.seed}/${endlessSequence == -1 ? "initial" : endlessSequence}/';
    EntityId extraId(String name) => EntityId('$namespace$name');

    // Rotate the entire blue tower about its local origin, preserving the exact
    // supporting footprint at every layer. Length and weight stay unchanged.
    PhysicalFootprint blueFootprint(int offset, int units) => PhysicalFootprint(
      origin: rotated
          ? PhysicalPoint(blueOrigin.x + 10, blueOrigin.y + offset)
          : PhysicalPoint(blueOrigin.x + offset, blueOrigin.y),
      longAxis: rotated
          ? PhysicalPoint(0, units * 10)
          : PhysicalPoint(units * 10, 0),
      sideAxis: rotated
          ? const PhysicalPoint(-10, 0)
          : const PhysicalPoint(0, 10),
    );
    placements.add(
      PhysicalCargoPlacement(
        cargoId: blue.id,
        layer: 0,
        footprint: blueFootprint(0, 2),
        isMystery: geometry.placements[blue.id]!.isMystery,
      ),
    );

    // Move selected surplus covers to independent ground positions. Keep
    // mandatory cross-area blockers and lower supports intact. Search actual
    // physical regions rather than inventing renderer-only positions.
    PhysicalFootprint? groundSlot(PhysicalFootprint original, Wagon wagon) {
      final region = profile.usableRegions[wagon.id == a.id ? 0 : 1];
      final units = original.area ~/ 100;
      final candidates = <PhysicalFootprint>[];
      for (var y = region.row + 2; y < region.row + region.length; y += 12) {
        for (
          var x = region.column + 2;
          x < region.column + region.width;
          x += 12
        ) {
          for (final vertical in [true, false]) {
            final width = vertical ? 10 : units * 10;
            final height = vertical ? units * 10 : 10;
            if (x + width > region.column + region.width ||
                y + height > region.row + region.length)
              continue;
            final f = PhysicalFootprint(
              origin: PhysicalPoint(vertical ? x + 10 : x, y),
              longAxis: PhysicalPoint(
                vertical ? 0 : units * 10,
                vertical ? units * 10 : 0,
              ),
              sideAxis: PhysicalPoint(vertical ? -10 : 0, vertical ? 0 : 10),
            );
            if (!placements.any((p) => p.footprint.overlapsInterior(f))) {
              candidates.add(f);
            }
          }
        }
      }
      if (candidates.isEmpty) return null;
      // Prefer a vertical long cargo; vary the actual slot by recipe seed.
      final vertical = candidates.where((f) => f.longAxis.x == 0).toList();
      final pool = units > 1 && vertical.isNotEmpty ? vertical : candidates;
      return pool[(r.layoutSeed + placements.length * 7) % pool.length];
    }

    void add({
      required String name,
      required String color,
      required CargoSize size,
      required Wagon wagon,
      EntityId? sourceWagonId,
      required int layer,
      required PhysicalFootprint footprint,
      required List<CargoContainer> items,
      required List<WagonCargoAccess> access,
    }) {
      final id = extraId(name);
      final distribute =
          r.distributedYard &&
          endlessSequence == null &&
          ((r.layoutVariant == 0 &&
                  name.startsWith('red-cover-') &&
                  layer == r.redDepth &&
                  layer > 1) ||
              (r.layoutVariant == 0 &&
                  name.startsWith('blue-cover-') &&
                  layer == r.blueDepth &&
                  layer > 1) ||
              (name.contains('-extra-') && layer == r.maximumLayers - 1));
      final slot = distribute ? groundSlot(footprint, wagon) : null;
      final actualLayer = slot == null ? layer : 0;
      final actualFootprint = slot ?? footprint;
      items.add(
        CargoContainer(
          id: id,
          size: size,
          sourceWagonId: sourceWagonId ?? wagon.id,
          properties: CargoProperties(
            colorId: stable(color),
            categoryId: stable('cargo'),
          ),
        ),
      );
      access.add(WagonCargoAccess(cargoId: id, layer: actualLayer));
      placements.add(
        PhysicalCargoPlacement(
          cargoId: id,
          layer: actualLayer,
          footprint: actualFootprint,
        ),
      );
    }

    // The second red input becomes deeper at every stage. Its ordinary red
    // covers must be shipped before the actual merge is possible.
    for (var layer = 1; layer <= r.redDepth; layer++) {
      add(
        name: 'red-cover-$layer',
        color: 'red',
        size: red.size,
        wagon: a,
        layer: layer,
        footprint: PhysicalFootprint(
          origin: redOrigin,
          longAxis: const PhysicalPoint(10, 0),
          sideAxis: const PhysicalPoint(0, 10),
        ),
        items: extraRed,
        access: extraRedAccess,
      );
    }
    // Every layer covers the complete long base: one long cargo OR two small
    // cargos. The seed varies count and support composition without a mutable RNG.
    for (var layer = 1; layer <= r.blueDepth; layer++) {
      final split = (r.layoutSeed ~/ (1 << (layer - 1))).isEven;
      for (var i = 0; i < (split ? 2 : 1); i++) {
        add(
          name: 'blue-cover-$layer-$i',
          color: 'blue',
          size: split ? red.size : blue.size,
          wagon: b,
          layer: layer,
          footprint: blueFootprint(i * 10, split ? 1 : 2),
          items: extraBlue,
          access: extraBlueAccess,
        );
      }
    }
    // Extra towers have disjoint support sets. In multi-wagon mode they have
    // independent ownership, so a later arrival cannot lose its foundation.
    final denseRed = <CargoContainer>[], denseBlue = <CargoContainer>[];
    final denseRedAccess = <WagonCargoAccess>[],
        denseBlueAccess = <WagonCargoAccess>[];
    final redWagon = extraId('wagon-extra-a'),
        blueWagon = extraId('wagon-extra-b');
    final multi = r.wagonFlow != 0;
    if (r.layoutVariant != 0) {
      final redExtra = PhysicalFootprint(
        origin: endlessSequence != null
            ? PhysicalPoint(
                redOrigin.x + (r.layoutVariant == 1 ? 15 : 20),
                redOrigin.y,
              )
            : r.layoutVariant == 1
            ? const PhysicalPoint(50, 30)
            : const PhysicalPoint(48, 45),
        longAxis: const PhysicalPoint(10, 0),
        sideAxis: const PhysicalPoint(0, 10),
      );
      final blueExtra = endlessSequence != null
          ? PhysicalFootprint(
              origin: r.layoutVariant == 1
                  ? PhysicalPoint(blueOrigin.x + 20, blueOrigin.y)
                  : PhysicalPoint(blueOrigin.x + 40, blueOrigin.y + 10),
              longAxis: PhysicalPoint(r.layoutVariant == 1 ? 20 : -20, 0),
              sideAxis: PhysicalPoint(0, r.layoutVariant == 1 ? 10 : -10),
            )
          : r.layoutVariant == 1
          ? PhysicalFootprint(
              origin: const PhysicalPoint(115, 25),
              longAxis: const PhysicalPoint(20, 0),
              sideAxis: const PhysicalPoint(0, 10),
            )
          : PhysicalFootprint(
              origin: const PhysicalPoint(140, 55),
              longAxis: const PhysicalPoint(0, 20),
              sideAxis: const PhysicalPoint(-10, 0),
            );
      for (var layer = 0; layer < r.maximumLayers; layer++) {
        add(
          name: 'red-extra-$layer',
          color: 'red',
          size: red.size,
          wagon: a,
          sourceWagonId: multi ? redWagon : null,
          layer: layer,
          footprint: redExtra,
          items: multi ? denseRed : extraRed,
          access: multi ? denseRedAccess : extraRedAccess,
        );
        add(
          name: 'blue-extra-$layer',
          color: 'blue',
          size: blue.size,
          wagon: b,
          sourceWagonId: multi ? blueWagon : null,
          layer: layer,
          footprint: blueExtra,
          items: multi ? denseBlue : extraBlue,
          access: multi ? denseBlueAccess : extraBlueAccess,
        );
      }
    }
    Wagon extend(
      Wagon wagon,
      List<CargoContainer> cargo,
      List<WagonCargoAccess> access,
    ) => Wagon(
      id: wagon.id,
      cargo: [...wagon.cargo, ...cargo],
      access: [...wagon.access, ...access],
    );
    final flow = r.wagonFlow == 2
        ? WagonFlowPolicy.sequential(activeWagonLimit: 1)
        : const WagonFlowPolicy.allAtStart();
    final yard = TrainYard(
      trains: [
        Train.initial(
          id: t.yard.trains[0].id,
          flowPolicy: flow,
          wagons: [
            extend(a, extraRed, extraRedAccess),
            if (multi)
              Wagon(id: redWagon, cargo: denseRed, access: denseRedAccess),
          ],
        ),
        Train.initial(
          id: t.yard.trains[1].id,
          flowPolicy: flow,
          wagons: [
            extend(b, extraBlue, extraBlueAccess),
            if (multi)
              Wagon(id: blueWagon, cargo: denseBlue, access: denseBlueAccess),
          ],
        ),
      ],
      physicalIndex: PhysicalObstructionIndex(
        PhysicalArenaGeometry(profile: profile, placements: placements),
      ),
    );
    final fleet = ShipFleet(
      loadingPoints: [
        for (final point in t.fleet.loadingPoints)
          if (point.ship!.id.value.endsWith('/ship-gold'))
            point
          else
            point.withShip(
              _expandedShip(
                point.ship!,
                point.ship!.id.value.endsWith('/ship-red')
                    ? [...extraRed, ...denseRed]
                    : [...extraBlue, ...denseBlue],
              ),
            ),
      ],
    );
    final future = base.futureMove;
    final suffix =
        '${r.packingSeed == null ? "" : "-packing-${r.packingSeed}"}${r.linkedDelayTurns == 2 ? "" : "-delay-${r.linkedDelayTurns}"}${r.layoutVariant == 0 ? "" : "-layout-${r.layoutVariant}"}${r.wagonFlow == 0 ? "" : "-wagons-${r.wagonFlow}"}${r.distributedYard ? "-distributed-v1" : ""}';
    return GameConfiguration(
      id: EntityId(
        endlessSequence != null
            ? '${base.id.value}-procedural-v1-stage-${r.stage}${r.packingSeed == null ? "" : "-varied-v1"}${r.wagonFlow == 0 ? "" : "-dense-v1"}'
            : 'advanced-generated-v1/${r.seed}/${r.stage}/${r.family.name}/${r.manualBalance ? "manual" : "cycle"}/${r.holding ? "holding" : "direct"}/${r.separateStorage ? "separate" : "shared"}/${r.bidirectional ? "both" : "forward"}/$attempt$suffix',
      ),
      mode: GameMode.journey,
      arenaProfile: profile,
      advancedMysteryPermit: r.mysteryCargo ? _advancedMysteryPermit : null,
      initialTransfer: CargoTransferState(
        yard: yard,
        fleet: fleet,
        storage: t.storage,
        remainingRetrievals: t.remainingRetrievals,
        consequence: t.consequence,
      ),
      matchingCatalog: base.matching.catalog,
      groups: base.groups,
      transformation: base.transformation,
      futureMove: future == null || r.linkedDelayTurns == 2
          ? future
          : FutureMoveConfiguration(
              enabled: future.enabled,
              delays: {
                for (final id in future.delays.keys) id: r.linkedDelayTurns,
              },
              maxPending: future.maxPending,
              cancellationLimit: future.cancellationLimit,
              cancellationConsumesMove: future.cancellationConsumesMove,
              balanceReservationOrder: future.balanceReservationOrder,
            ),
      linkedCargo: base.linkedCargo,
    );
  }

  Ship _expandedShip(Ship ship, List<CargoContainer> extra) {
    final units = extra.fold<int>(0, (n, cargo) => n + cargo.capacityUnits);
    final weight = extra.fold<num>(0, (n, cargo) => n + cargo.weight);
    return Ship(
      id: ship.id,
      capacity: ShipCapacity(
        totalUnits: ship.capacity.totalUnits + units,
        targetUnits: ship.capacity.targetUnits + units,
        maxWeight: ship.capacity.maxWeight + weight,
      ),
      acceptanceConditionIds: ship.acceptanceConditionIds,
      acceptanceCombination: ship.acceptanceCombination,
      departureConditionIds: ship.departureConditionIds,
    );
  }
}

/// Separate save identity; existing fixed and ordinary procedural runs are
/// untouched. Optional live admission still requires a certified merged board.
abstract final class PhysicalAdvancedDynamicEndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    bool manualBalance = true,
    bool holding = true,
    bool mysteryCargo = true,
    bool rollingRenewal = true,
    bool variedWaves = false,
    bool denseWaves = false,
    int checkpointInterval = 128,
    int journalLimit = 20000,
  }) => PhysicalAdvancedEndlessDevelopment.configuration(
    seed: seed,
    combined: true,
    manualBalance: manualBalance,
    holding: holding,
    mysteryCargo: mysteryCargo,
    rollingRenewal: rollingRenewal,
    liveRenewal: rollingRenewal,
    earlyRenewal: rollingRenewal,
    proceduralWaves: true,
    variedWaves: variedWaves,
    denseWaves: denseWaves,
    checkpointInterval: checkpointInterval,
    journalLimit: journalLimit,
  );
}
