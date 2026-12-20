import 'package:game_core/game_core.dart';

enum QuayLesson {
  loading,
  layers,
  transfer,
  balance,
  transformation,
  future,
  linked,
}

/// A disposable, offline practice session. It has no AppSession, wallet,
/// persistence, rewards or production-content writes. Every move below uses
/// exactly the same immutable Core commands/queries as gameplay.
final class QuayPracticeGame {
  QuayPracticeGame(this.lesson) {
    final config = _configuration(lesson);
    final ready = GameState.initial(
      sessionId: id('session-${lesson.name}'),
      configuration: config,
    );
    state = engine.execute(ready, StartGame(sessionId: ready.sessionId)).state;
    if (lesson == QuayLesson.balance &&
        !load('balance-0', region: CargoRegion.frontLeft)) {
      throw StateError('Practice balance setup was rejected by Core');
    }
  }
  final QuayLesson lesson;
  static const engine = GameEngine();
  static const queries = GameQueries();
  static EntityId id(String name) => EntityId('practice/$name');
  late GameState state;
  GameCommandResult? last;
  final selected = <EntityId>{};
  CargoBalanceState? get balance =>
      (state.transfer.fleet.activeShips
                  .where((s) => s.id == id('first'))
                  .firstOrNull ??
              state.transfer.fleet.departedShips
                  .where((s) => s.id == id('first'))
                  .firstOrNull)
          ?.balance;

  bool _apply(GameCommand command) {
    last = engine.execute(state, command);
    if (!last!.isApplied) return false;
    state = last!.state;
    return true;
  }

  bool move(
    String name,
    CargoDestination destination, {
    EntityId? area,
    CargoRegion? region,
  }) {
    final source = state.transfer.locate(id(name));
    if (source == null) return false;
    return _apply(
      TransferCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: CargoTransferCommand(
          cargoId: source.cargo.id,
          source: source.address,
          destination: destination,
          areaId: area,
          balanceRegion: region,
          confirmStorage: true,
        ),
      ),
    );
  }

  bool load(String name, {EntityId? area, CargoRegion? region}) {
    final options = queries.selectCargo(state, id(name), areaId: area);
    final target = options.targets.firstOrNull;
    return target != null &&
        move(
          name,
          CargoDestination.ship(target.shipId),
          area: area,
          region: region,
        );
  }

  bool wait() => _apply(
    WaitFutureMove(
      sessionId: state.sessionId,
      expectedVersion: state.version,
      untilNext: false,
    ),
  );
  bool merge() {
    final choice = queries
        .transformations(state, selectedIds: selected)
        .choices
        .where(
          (c) =>
              c.sources.length == selected.length &&
              selected.containsAll(c.sources.keys),
        )
        .firstOrNull;
    if (choice == null) return false;
    return _apply(
      TransformCargo(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        stationId: choice.stationId,
        recipeId: choice.recipeId,
        sources: choice.sources,
        areaId: choice.areaId,
      ),
    );
  }

  bool loadOutput() {
    final output = state.transfer.transformation?.outputs.firstOrNull;
    if (output == null) return false;
    final target = queries
        .selectCargo(state, output.cargo.id)
        .targets
        .firstOrNull;
    return target != null &&
        _apply(
          TransferCargo(
            sessionId: state.sessionId,
            expectedVersion: state.version,
            transfer: CargoTransferCommand(
              cargoId: output.cargo.id,
              source: state.transfer.locate(output.cargo.id)!.address,
              destination: CargoDestination.ship(target.shipId),
            ),
          ),
        );
  }

  bool loadLinked() {
    final options = queries.linkedGroup(state, id('pair'));
    final distribution = options.distributions.firstOrNull;
    if (distribution == null) return false;
    return _apply(
      TransferCargoGroup(
        sessionId: state.sessionId,
        expectedVersion: state.version,
        transfer: LinkedCargoTransferCommand(
          groupId: id('pair'),
          sources: {
            for (final member in options.group!.memberIds)
              member: state.transfer.locate(member)!.address,
          },
          assignments: distribution.assignments,
        ),
      ),
    );
  }

  static GameConfiguration _configuration(QuayLesson lesson) {
    final small = CargoSize(id: id('small'), capacityUnits: 1, weight: 1);
    final long = CargoSize(id: id('long'), capacityUnits: 2, weight: 2);
    CargoContainer cargo(String name, String color, {bool large = false}) =>
        CargoContainer(
          id: id(name),
          size: large ? long : small,
          properties: CargoProperties(
            colorId: EntityId(color),
            categoryId: id('tools'),
          ),
        );
    Ship ship(
      String name,
      String color,
      int units, {
      List<CargoContainer> loaded = const [],
      CargoBalanceConfiguration? balance,
    }) => Ship(
      id: id(name),
      capacity: ShipCapacity(totalUnits: units, maxWeight: 10),
      acceptanceConditionIds: [id('rule-$color')],
      loadedCargo: loaded,
      cargoBalance: balance,
    );
    final balance = CargoBalanceConfiguration(
      loadingOrder: CargoRegion.values,
      frontRearTolerance: 0,
      leftRightTolerance: 0,
      manualPlacement: true,
      vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
    );
    final items = switch (lesson) {
      QuayLesson.loading => [cargo('load-0', 'blue'), cargo('load-1', 'gold')],
      QuayLesson.layers => [
        cargo('lower', 'blue', large: true),
        cargo('upper', 'gold'),
      ],
      QuayLesson.transfer => [cargo('transfer', 'blue')],
      QuayLesson.balance => [
        for (var i = 0; i < 4; i++) cargo('balance-$i', 'blue'),
      ],
      QuayLesson.transformation => [
        cargo('raw-0', 'purple'),
        cargo('raw-1', 'purple'),
      ],
      QuayLesson.future => [cargo('delayed', 'blue')],
      QuayLesson.linked => [
        cargo('linked-0', 'blue'),
        cargo('linked-1', 'blue'),
      ],
    };
    final consequence = lesson == QuayLesson.transfer
        ? ConsequenceConfiguration(
            enabled: true,
            storagePolicy: ConsequenceStoragePolicy.shared,
            areas: [
              for (final area in ['A', 'B'])
                CargoArea(
                  id: id(area),
                  trainIds: [id('train-$area')],
                  loadingPointIds: [
                    id('dock-$area'),
                    if (area == 'A') id('dock-C'),
                  ],
                  storageId: id('storage'),
                  transferPointIds: [id('bridge')],
                ),
            ],
            transferPoints: [
              AreaTransferPoint(
                id: id('bridge'),
                fromAreaId: id('A'),
                toAreaId: id('B'),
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
                releaseOrder: TransferReleaseOrder.fifo,
                releaseTargets: TransferReleaseTargets.shipOnly,
              ),
            ],
          )
        : null;
    final primary = switch (lesson) {
      QuayLesson.loading => ship('first', 'blue', 1),
      QuayLesson.layers => ship('first', 'blue', 2),
      QuayLesson.balance => ship('first', 'blue', 4),
      QuayLesson.transformation => ship('first', 'red', 2),
      QuayLesson.linked => ship('first', 'blue', 2),
      _ => ship('first', 'blue', 1),
    };
    final merge = TransformationRecipe(
      id: id('merge'),
      version: 1,
      kind: TransformationKind.merge,
      inputConditionIds: [id('rule-purple'), id('rule-purple')],
      outputs: [
        TransformationOutputSpec(
          size: long,
          properties: CargoProperties(
            colorId: EntityId('red'),
            categoryId: id('tools'),
          ),
        ),
      ],
      rightCost: 1,
      requiredCapacity: 2,
      sources: [TransformationSource.activeWagon],
      outputPolicy: TransformationOutputPolicy.stationBay,
      outputTransport: TransformationOutputTransport.immediate,
      groupPolicy: TransformationGroupPolicy.independentOnly,
      consumeMove: true,
      advanceTurn: true,
      visibility: MatchVisibility.visible,
    );
    return GameConfiguration(
      id: id('lesson-${lesson.name}'),
      mode: GameMode.journey,
      matchingCatalog: MatchingCatalog(
        colorIds: [
          for (final c in ['blue', 'gold', 'purple', 'red']) EntityId(c),
        ],
        categoryIds: [id('tools')],
        sizeIds: [small.id, long.id],
        conditions: [
          for (final c in ['blue', 'gold', 'purple', 'red'])
            MatchCondition(
              id: id('rule-$c'),
              expression: ColorMatch(EntityId(c)),
            ),
        ],
      ),
      initialTransfer: CargoTransferState(
        yard: TrainYard(
          trains: [
            Train.initial(
              id: id('train-A'),
              wagons: [
                Wagon(
                  id: id('wagon-A'),
                  cargo: items,
                  access: lesson == QuayLesson.layers
                      ? [
                          WagonCargoAccess(
                            cargoId: id('lower'),
                            blockedBy: [id('upper')],
                          ),
                          WagonCargoAccess(cargoId: id('upper'), layer: 1),
                        ]
                      : const [],
                ),
              ],
            ),
            if (consequence != null)
              Train.initial(
                id: id('train-B'),
                wagons: [Wagon(id: id('wagon-B'))],
              ),
          ],
        ),
        fleet: ShipFleet(
          loadingPoints: [
            LoadingPoint(id: id('dock-C'), ship: ship('idle-C', 'purple', 1)),
            LoadingPoint(
              id: id(consequence == null ? 'dock-B' : 'dock-A'),
              ship: ship('idle-other', 'purple', 1),
            ),
            LoadingPoint(
              id: id(consequence == null ? 'dock-A' : 'dock-B'),
              ship: primary,
            ),
          ],
          queue: ShipQueue(
            ships: lesson == QuayLesson.loading || lesson == QuayLesson.layers
                ? [ship('next', 'gold', 1)]
                : const [],
          ),
        ),
        storage: TemporaryStorage(id: id('storage'), capacity: 2),
        remainingRetrievals: 0,
        consequence: consequence == null
            ? null
            : ConsequenceCargoState(configuration: consequence),
      ),
      groups: (_) => CargoGroupStatus.independent,
      undoLimit: 0,
      cargoBalance: lesson == QuayLesson.balance ? balance : null,
      futureMove: lesson == QuayLesson.future
          ? FutureMoveConfiguration(
              enabled: true,
              delays: {id('delayed'): 1},
              maxPending: 1,
              cancellationLimit: 0,
              cancellationConsumesMove: true,
            )
          : null,
      linkedCargo: lesson == QuayLesson.linked
          ? LinkedCargoConfiguration(
              enabled: true,
              groups: [
                LinkedCargoGroup(
                  id: id('pair'),
                  memberIds: [id('linked-0'), id('linked-1')],
                  initialWagonId: id('wagon-A'),
                  rules: LinkedCargoRules(
                    colorId: EntityId('blue'),
                    categoryId: id('tools'),
                  ),
                ),
              ],
              cost: const LinkedCargoCost(consumeMove: true, advanceTurn: true),
            )
          : null,
      transformation: lesson == QuayLesson.transformation
          ? TransformationConfiguration(
              enabled: true,
              recipes: [merge],
              stations: [
                TransformationStation(
                  id: id('station'),
                  enabled: true,
                  capacityUnits: 2,
                  outputCapacityUnits: 2,
                  rights: 1,
                  recipeIds: [merge.id],
                  areaIds: const [],
                ),
              ],
              candidateBudget: 64,
              undoPolicy: TransformationUndoPolicy.preserveSpentRights,
            )
          : null,
    );
  }
}
