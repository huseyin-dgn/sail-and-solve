part of 'game_engine.dart';

/// Versioned opt-in for geometry-derived, wave-local atomic groups.
abstract interface class LinkedPhysicalEndlessContentProvider
    implements PartialPhysicalEndlessContentProvider {}

/// Pair four stacks as two pairs; three stacks form one triple. A group is
/// always on a single layer of a single wagon. IDs survive translation.
LinkedCargoConfiguration _physicalLinkedPolicy(CargoTransferState t) {
  final geometry = t.yard.physicalIndex!.geometry;
  final groups = <LinkedCargoGroup>[];
  for (final item in t.allCargo) {
    final source = t.yard.sourceOf(item.id);
    if (source == null || item.sourceWagonId != source.wagon.id) {
      throw ArgumentError('Invalid linked source identity');
    }
  }
  for (final train in t.yard.trains) {
    for (final wagon in train.wagons) {
      final items = t.allCargo
          .where((c) => c.sourceWagonId == wagon.id)
          .toList();
      final layers = <int, List<CargoContainer>>{};
      for (final item in items) {
        final placement = geometry.placements[item.id];
        if (placement == null) throw ArgumentError('Missing linked placement');
        (layers[placement.layer] ??= []).add(item);
      }
      for (final layer in layers.keys.toList()..sort()) {
        final members = layers[layer]!
          ..sort((a, b) => a.id.value.compareTo(b.id.value));
        for (var i = 0; i < members.length;) {
          final remaining = members.length - i;
          if (remaining == 1) break;
          final count = remaining == 3 ? 3 : 2;
          final part = members.sublist(i, i + count);
          final first = part.first.properties;
          if (first.colorId == null ||
              first.categoryId == null ||
              part.any(
                (c) =>
                    c.properties.colorId != first.colorId ||
                    c.properties.categoryId != first.categoryId,
              )) {
            throw ArgumentError('Invalid linked colors/category');
          }
          groups.add(
            LinkedCargoGroup(
              id: EntityId('${wagon.id.value}/linked-$layer-$i'),
              memberIds: part.map((c) => c.id),
              initialWagonId: wagon.id,
              rules: LinkedCargoRules(
                colorId: first.colorId!,
                categoryId: first.categoryId!,
              ),
            ),
          );
          i += count;
        }
      }
    }
  }
  return LinkedCargoConfiguration(
    enabled: true,
    groups: groups,
    cost: const LinkedCargoCost(consumeMove: true, advanceTurn: true),
  );
}

bool _physicalSupportedGroups(GameConfiguration c, CargoTransferState t) =>
    t.allCargo.every(
      (cargo) =>
          c.groupStatus(cargo) ==
          (c.linkedCargo?.groupFor(cargo.id) == null
              ? CargoGroupStatus.independent
              : CargoGroupStatus.linked),
    );

bool _physicalLinkedPolicyMatches(GameConfiguration c, EndlessConfiguration p) {
  final l = c.linkedCargo;
  if (p.provider is! LinkedPhysicalEndlessContentProvider) return l == null;
  final t = c.initialTransfer;
  if (l == null ||
      !l.enabled ||
      l.cost?.consumeMove != true ||
      l.cost?.advanceTurn != true ||
      t.yard.physicalIndex == null)
    return false;
  try {
    final expected = _physicalLinkedPolicy(t);
    if (l.groups.length != expected.groups.length) return false;
    for (final g in expected.groups) {
      final a = l.group(g.id);
      if (a == null ||
          a.initialWagonId != g.initialWagonId ||
          a.rules.colorId != g.rules.colorId ||
          a.rules.categoryId != g.rules.categoryId ||
          a.delayTurns != null ||
          a.memberIds.length != g.memberIds.length ||
          !a.memberIds.toSet().containsAll(g.memberIds))
        return false;
      final locations = a.memberIds.map(t.locate).toList();
      if (locations.any((x) => x == null)) return false;
      final inYard = locations.every(
        (x) =>
            x != null &&
            (x.kind == CargoLocationKind.activeWagon ||
                x.kind == CargoLocationKind.notArrivedWagon),
      );
      final onShips = locations.every(
        (x) =>
            x != null &&
            (x.kind == CargoLocationKind.activeShip ||
                x.kind == CargoLocationKind.departedShip),
      );
      if (!inYard && !onShips) return false;
      if (inYard &&
          locations.any((x) => x!.address.ownerId != a.initialWagonId))
        return false;
      if (a.memberIds
              .map((id) => c.futureMove?.delayFor(id) ?? 0)
              .toSet()
              .length !=
          1)
        return false;
    }
    return _physicalSupportedGroups(c, t);
  } on ArgumentError {
    return false;
  }
}

/// The finite proof starts with already loaded groups omitted from the policy;
/// the real configuration and receipts still retain those group identities.
LinkedCargoConfiguration? _physicalProofLinked(
  LinkedCargoConfiguration? l,
  CargoTransferState t,
) {
  if (l == null) return null;
  return LinkedCargoConfiguration(
    enabled: l.enabled,
    cost: l.cost,
    groups: l.groups.where(
      (g) => g.memberIds.every((id) => t.yard.sourceOf(id)?.cargo != null),
    ),
  );
}

bool _physicalFutureGroupMatches(GameState s, PendingCargoTransfer op) {
  if (op.groupId == null)
    return op.additionalMembers.isEmpty &&
        s.configuration.linkedCargo?.groupFor(op.cargoId) == null;
  final group = s.configuration.linkedCargo?.group(op.groupId!);
  if (group == null ||
      op.members.length != group.memberIds.length ||
      !group.memberIds.toSet().containsAll(op.members.map((m) => m.cargoId)))
    return false;
  return op.members.every(
    (m) =>
        m.areaId == null &&
        m.source.kind == CargoLocationKind.activeWagon &&
        m.source.ownerId == group.initialWagonId &&
        s.configuration.futureMove?.delayFor(m.cargoId) == 2 &&
        (op.status != PendingTransferStatus.pending ||
            (s.transfer.fleet.shipById(m.shipId)?.balance != null) ==
                (m.balanceReservation != null)),
  );
}

/// Each live wagon identity must be loaded exactly once; only direct singles,
/// complete atomic groups and bounded waits are allowed. Real replay is separate.
bool _physicalLinkedProofShape(SolutionCertificate proof, GameConfiguration c) {
  final remaining = c.initialTransfer.yard.trains
      .expand((t) => t.wagons)
      .expand((w) => w.cargo)
      .map((c) => c.id.value)
      .toSet();
  final count = remaining.length;
  var waits = 0;
  for (final step in proof.steps) {
    final cmd = step['command'];
    if (cmd is! Map || cmd['area'] != null) return false;
    if (cmd['kind'] == 'wait' && cmd['next'] == true && c.futureMove != null) {
      if (++waits > count) return false;
    } else if (cmd['kind'] == 'transfer') {
      final source = cmd['source'], target = cmd['target'], id = cmd['cargo'];
      if (id is! String ||
          source is! Map ||
          target is! Map ||
          source['kind'] != CargoLocationKind.activeWagon.name ||
          target['kind'] != CargoDestinationKind.ship.name ||
          c.linkedCargo?.groupFor(EntityId(id)) != null ||
          !remaining.remove(id))
        return false;
    } else if (cmd['kind'] == 'group') {
      final id = cmd['group'],
          sources = cmd['sources'],
          assignments = cmd['assignments'];
      if (id is! String || sources is! Map || assignments is! Map) return false;
      final group = c.linkedCargo?.group(EntityId(id));
      if (group == null ||
          sources.length != group.memberIds.length ||
          assignments.length != group.memberIds.length)
        return false;
      for (final member in group.memberIds) {
        final source = sources[member.value];
        if (source is! Map ||
            source['kind'] != CargoLocationKind.activeWagon.name ||
            assignments[member.value] is! String ||
            !remaining.remove(member.value))
          return false;
      }
    } else {
      return false;
    }
  }
  return remaining.isEmpty;
}

/// Deterministic group-first finite witness. No storage, help, cancellation,
/// rewind or recursive renewal; actual engine verifies every action.
SolutionCertificate? _physicalLinkedWitness(GameConfiguration c) {
  final initial = physicalEndlessProofState(c);
  var s = initial;
  final count = s.transfer.yard.remainingCargoCount;
  if (count < 1 || count > PhysicalRenewalPlanner.maximumRetainedPlacements)
    return null;
  final first = gameStateFingerprint(initial);
  var bytes = first.length * 4;
  final commands = <GameCommand>[], results = <GameCommandResult>[];
  final steps = <Map<String, Object?>>[];
  const engine = GameEngine(), queries = GameQueries();
  while (s.status == GameSessionStatus.active && commands.length < count * 2) {
    GameCommand? cmd;
    if (s.futureMoves.pending.isNotEmpty) {
      cmd = WaitFutureMove(
        sessionId: s.sessionId,
        expectedVersion: s.version,
        untilNext: true,
      );
    } else {
      // Wagon order, then group membership order from the actual yard.
      for (final item
          in s.transfer.yard.activeTrains
              .expand((t) => t.activeWagons)
              .expand((w) => w.cargo)) {
        final g = s.configuration.linkedCargo?.groupFor(item.id);
        if (g != null) {
          final option = queries.linkedGroup(s, g.id);
          if (option.distributions.isEmpty) continue;
          cmd = TransferCargoGroup(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            transfer: LinkedCargoTransferCommand(
              groupId: g.id,
              sources: option.sources,
              assignments: option.distributions.first.assignments,
            ),
          );
        } else {
          final source = s.transfer.locate(item.id);
          if (source == null || !source.isAccessible) continue;
          final targets = queries.selectCargo(s, item.id).targets;
          if (targets.isEmpty) continue;
          cmd = TransferCargo(
            sessionId: s.sessionId,
            expectedVersion: s.version,
            transfer: CargoTransferCommand(
              cargoId: item.id,
              source: source.address,
              destination: CargoDestination.ship(targets.first.shipId),
            ),
          );
        }
        break;
      }
    }
    if (cmd == null) return null;
    final result = engine.execute(s, cmd);
    if (!result.isApplied ||
        result.events.any((e) => e.kind == GameEventKind.futureMoveFailed))
      return null;
    s = result.state;
    final after = gameStateFingerprint(s);
    bytes += after.length * 2 + 2048;
    if (bytes > PhysicalRenewalPlanner.maximumProofBytes) return null;
    commands.add(cmd);
    results.add(result);
    steps.add({'command': encodeGameCommand(cmd), 'after': after});
  }
  if (s.status != GameSessionStatus.won || s.futureMoves.pending.isNotEmpty)
    return null;
  final last = gameStateFingerprint(s);
  if (bytes + last.length * 2 > PhysicalRenewalPlanner.maximumProofBytes)
    return null;
  final proof = SolutionCertificate(
    levelId: c.id,
    levelVersion: 1,
    initialFingerprint: first,
    finalFingerprint: last,
    steps: steps,
    budget: SolverBudget(
      maxVisited: count * 2 + 1,
      maxExpanded: count * 2,
      maxDepth: count * 2,
      maxBytes: PhysicalRenewalPlanner.maximumProofBytes,
      strategy: SolverStrategy.greedy,
    ),
    optimal: false,
    finiteHorizon: false,
    costs: _certificateCosts(initial, commands, results),
  );
  return _physicalLinkedProofShape(proof, initial.configuration) &&
          proof.verify(initial)
      ? proof
      : null;
}

/// Four opt-in profiles with independent provider identities. Geometry has
/// pairs (stage 0), triples (normal stage 1), or two pairs (balance stage 1).
class ProceduralLinkedPhysicalEndlessProvider
    implements LinkedPhysicalEndlessContentProvider {
  const ProceduralLinkedPhysicalEndlessProvider();
  @override
  String get id => 'development-physical-linked-waves';
  @override
  int get version => 1;
  @override
  int get partialRefillThreshold => 3;
  EndlessWave? waveFor({
    required int seed,
    required int sequence,
    required int stage,
  }) {
    if (seed < 0 ||
        seed > 2147483646 ||
        sequence < -1 ||
        sequence > 2147483645 ||
        stage < 0 ||
        stage > 1 ||
        (sequence == -1 && stage != 0))
      return null;
    final balanced = this is BalancedPhysicalEndlessContentProvider;
    final future = this is FuturePhysicalEndlessContentProvider;
    final ns = sequence == -1
        ? 'endless/$seed/initial/'
        : 'endless/$seed/$sequence/';
    EntityId id(String name) => EntityId('$ns$name');
    EntityId stable(String name) => EntityId('physical-linked-v1/$name');
    final category = stable('category');
    final colors = ['red', 'blue', 'gold'].map(EntityId.new).toList();
    final sizes = [
      CargoSize(id: stable('light'), capacityUnits: 1, weight: 1),
      CargoSize(id: stable('heavy'), capacityUnits: 1, weight: 2),
    ];
    final stacks = stage == 0
        ? 2
        : balanced
        ? 4
        : 3;
    final mixed = seed + (sequence + 1) * 48271 + stage * 104729;
    final arena = ArenaProfile(
      size: GridSize(width: 160, height: 100),
      layerLimit: 2,
      difficultyKey: 'physical-linked-v1',
      allowFullyCoveredCargo: true,
    );
    final placements = <PhysicalCargoPlacement>[], wagons = <Wagon>[];
    for (var color = 0; color < colors.length; color++) {
      final wagonId = id('wagon-$color');
      final cargo = <CargoContainer>[], access = <WagonCargoAccess>[];
      for (var stack = 0; stack < stacks; stack++) {
        for (var layer = 0; layer < 2; layer++) {
          final cargoId = id('cargo-$color-$stack-$layer');
          final heavy =
              (stack.isEven && layer == 0) || (stack.isOdd && layer == 1);
          cargo.add(
            CargoContainer(
              id: cargoId,
              size: sizes[heavy ? 1 : 0],
              properties: CargoProperties(
                colorId: colors[color],
                categoryId: category,
              ),
              sourceWagonId: wagonId,
            ),
          );
          access.add(WagonCargoAccess(cargoId: cargoId, layer: layer));
          placements.add(
            PhysicalCargoPlacement(
              cargoId: cargoId,
              layer: layer,
              footprint: PhysicalFootprint(
                origin: PhysicalPoint(
                  8 + stack * 24 + mixed % 7,
                  5 + color * 30 + (mixed ~/ 7) % 7,
                ),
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
          capacity: ShipCapacity(totalUnits: stacks * 2, maxWeight: stacks * 3),
          acceptanceConditionIds: [stable('rule-${color.value}')],
          cargoBalance: balanced
              ? (this as BalancedPhysicalEndlessContentProvider).balancePolicy
              : null,
        ),
    ];
    final transfer = CargoTransferState(
      yard: yard,
      fleet: ShipFleet(
        loadingPoints: [
          for (var i = 0; i < ships.length; i++)
            LoadingPoint(id: id('dock-$i'), ship: ships[i]),
        ],
      ),
      storage: TemporaryStorage(id: id('storage'), capacity: 4),
      remainingRetrievals: 2,
    );
    final batch = GameConfiguration(
      id: id('level'),
      mode: GameMode.journey,
      arenaProfile: arena,
      initialTransfer: transfer,
      matchingCatalog: MatchingCatalog(
        colorIds: colors,
        categoryIds: [category],
        sizeIds: sizes.map((s) => s.id),
        conditions: [
          for (final color in colors)
            MatchCondition(
              id: stable('rule-${color.value}'),
              expression: ColorMatch(color),
            ),
        ],
      ),
      groups: (_) => CargoGroupStatus.independent,
      linkedCargo: _physicalLinkedPolicy(transfer),
      futureMove: future
          ? _physicalFuturePolicy(yard.physicalIndex!.geometry)
          : null,
    );
    final proof = _physicalLinkedWitness(batch);
    return proof == null
        ? null
        : EndlessWave(
            configuration: batch,
            placements: const [],
            physicalCertificate: proof,
          );
  }

  @override
  EndlessWave? provide(EndlessRequest r) =>
      !r.cargoRequested || r.shipSlots < 3 || r.sequence < 0
      ? null
      : waveFor(seed: r.seed, sequence: r.sequence, stage: r.stage);
}

final class ProceduralLinkedFuturePhysicalEndlessProvider
    extends ProceduralLinkedPhysicalEndlessProvider
    implements FuturePhysicalEndlessContentProvider {
  const ProceduralLinkedFuturePhysicalEndlessProvider();
  @override
  String get id => 'development-physical-linked-future-waves';
}

class ProceduralLinkedBalancedPhysicalEndlessProvider
    extends ProceduralLinkedPhysicalEndlessProvider
    implements BalancedPhysicalEndlessContentProvider {
  const ProceduralLinkedBalancedPhysicalEndlessProvider();
  @override
  String get id => 'development-physical-linked-balance-waves';
  @override
  CargoBalanceConfiguration get balancePolicy =>
      const ProceduralBalancedPhysicalEndlessProvider().balancePolicy;
}

final class ProceduralLinkedFutureBalancedPhysicalEndlessProvider
    extends ProceduralLinkedBalancedPhysicalEndlessProvider
    implements FuturePhysicalEndlessContentProvider {
  const ProceduralLinkedFutureBalancedPhysicalEndlessProvider();
  @override
  String get id => 'development-physical-linked-future-balance-waves';
}

abstract final class PhysicalLinkedEndlessDevelopment {
  static GameConfiguration configuration({
    int seed = 17,
    bool future = false,
    bool balance = false,
    int journalLimit = 20000,
    int checkpointInterval = 128,
  }) {
    final ProceduralLinkedPhysicalEndlessProvider provider = balance
        ? (future
              ? const ProceduralLinkedFutureBalancedPhysicalEndlessProvider()
              : const ProceduralLinkedBalancedPhysicalEndlessProvider())
        : (future
              ? const ProceduralLinkedFuturePhysicalEndlessProvider()
              : const ProceduralLinkedPhysicalEndlessProvider());
    final first = provider.waveFor(seed: seed, sequence: -1, stage: 0);
    if (first == null)
      throw ArgumentError('No certified initial physical Linked wave');
    final batch = first.configuration;
    return GameConfiguration(
      id: batch.id,
      mode: GameMode.endless,
      arenaProfile: batch.arenaProfile,
      initialTransfer: batch.initialTransfer,
      matchingCatalog: batch.matching.catalog,
      groups: batch.groups,
      linkedCargo: batch.linkedCargo,
      futureMove: batch.futureMove,
      endless: EndlessConfiguration(
        id: '${provider.id}-run',
        version: 1,
        seed: seed,
        provider: provider,
        measure: EndlessRefillMeasure.clearedWave,
        refillThreshold: 0,
        refillAmount: 24,
        activeCargoLimit: 48,
        arenaCapacityUnits: 48,
        queueMinimum: 0,
        queueLimit: 3,
        stages: [
          EndlessStage(id: 'linked-starter', shipped: 0),
          EndlessStage(id: 'linked-dense', shipped: 24),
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
