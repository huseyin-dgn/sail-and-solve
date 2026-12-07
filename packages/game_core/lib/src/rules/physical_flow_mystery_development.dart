part of 'game_engine.dart';

/// Finite review content for the v2 mystery rule, FIFO ship replacement and
/// sequential wagon activation. It deliberately does not change campaigns,
/// existing Endless providers or the five-mechanic compatibility matrix.
abstract final class PhysicalFlowMysteryDevelopment {
  static const _namespace = 'physical-mystery-flow-v2/';
  static EntityId _id(String value) => EntityId('$_namespace$value');

  static GameState proofState(GameConfiguration configuration) {
    final ready = GameState.initial(
      sessionId: _id('proof'),
      configuration: configuration,
    );
    return const GameEngine()
        .execute(ready, StartGame(sessionId: ready.sessionId))
        .state;
  }

  static EndlessWave journey() {
    final profile = ArenaProfile(
      size: GridSize(width: 80, height: 60),
      layerLimit: 2,
      difficultyKey: 'physical-mystery-flow-v2',
      allowFullyCoveredCargo: true,
    );
    final size = CargoSize(id: _id('small'), capacityUnits: 1, weight: 1);
    final colors = ['red', 'blue', 'gold'].map(EntityId.new).toList();
    EntityId rule(EntityId color) => _id('rule-${color.value}');
    final placements = <PhysicalCargoPlacement>[];
    final wagons = <Wagon>[];
    for (var w = 0; w < 2; w++) {
      final wagonId = _id('wagon-$w');
      final cargo = <CargoContainer>[];
      final access = <WagonCargoAccess>[];
      // Red is below blue. Gold remains on one lateral side, so red is
      // physically exposed after blue leaves but still not revealed.
      for (var i = 0; i < colors.length; i++) {
        final color = colors[i];
        final id = _id('cargo-$w-$i');
        final layer = i == 1 ? 1 : 0;
        cargo.add(
          CargoContainer(
            id: id,
            size: size,
            properties: CargoProperties(colorId: color),
            sourceWagonId: wagonId,
          ),
        );
        placements.add(
          PhysicalCargoPlacement(
            cargoId: id,
            layer: layer,
            isMystery: i == 0,
            footprint: PhysicalFootprint(
              origin: PhysicalPoint(10 + w * 40, i == 2 ? 20 : 10),
              longAxis: const PhysicalPoint(10, 0),
              sideAxis: const PhysicalPoint(0, 10),
            ),
          ),
        );
        access.add(WagonCargoAccess(cargoId: id, layer: layer));
      }
      wagons.add(Wagon(id: wagonId, cargo: cargo, access: access));
    }
    final ships = [
      for (var wave = 0; wave < 2; wave++)
        for (var i = 0; i < colors.length; i++)
          Ship(
            id: _id('ship-$wave-${colors[i].value}'),
            capacity: ShipCapacity(totalUnits: 1, maxWeight: 1),
            acceptanceConditionIds: [rule(colors[i])],
          ),
    ];
    final configuration = GameConfiguration(
      id: _id('journey'),
      mode: GameMode.journey,
      arenaProfile: profile,
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [
            Train.initial(
              id: _id('train'),
              wagons: wagons,
              flowPolicy: WagonFlowPolicy.sequential(activeWagonLimit: 1),
            ),
          ],
          physicalIndex: PhysicalObstructionIndex(
            PhysicalArenaGeometry(profile: profile, placements: placements),
          ),
        ),
        fleet: ShipFleet(
          loadingPoints: [
            for (var i = 0; i < 3; i++)
              LoadingPoint(id: _id('dock-$i'), ship: ships[i]),
          ],
          queue: ShipQueue(ships: ships.skip(3)),
        ),
        storage: TemporaryStorage(id: _id('storage'), capacity: 2),
        remainingRetrievals: 0,
      ),
      matchingCatalog: MatchingCatalog(
        colorIds: colors,
        sizeIds: [size.id],
        conditions: [
          for (final color in colors)
            MatchCondition(id: rule(color), expression: ColorMatch(color)),
        ],
      ),
      groups: (_) => CargoGroupStatus.independent,
    );
    final proof = _advancedPhysicalWitnessFrom(proofState(configuration));
    if (proof == null) throw ArgumentError('No certified mystery flow');
    return EndlessWave(
      configuration: configuration,
      placements: const [],
      physicalCertificate: proof,
    );
  }
}
