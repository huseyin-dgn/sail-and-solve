import 'package:game_core/game_core.dart';

EntityId id(String s) => EntityId(s);
const engine = GameEngine();
CargoContainer cargo(String s) => CargoContainer(
  id: id(s),
  size: CargoSize(id: id('small'), capacityUnits: 1, weight: 1),
  properties: CargoProperties(colorId: id('red')),
);
Ship ship(String s, {required int units}) => Ship(
  id: id(s),
  capacity: ShipCapacity(totalUnits: units, maxWeight: 10),
  acceptanceConditionIds: [id('red-rule')],
);
CargoTransferState transfer({
  required List<CargoContainer> items,
  required Ship a,
}) => CargoTransferState(
  yard: TrainYard(
    trains: [
      Train.initial(
        id: id('train'),
        wagons: [Wagon(id: id('wagon'), cargo: items)],
      ),
    ],
  ),
  fleet: ShipFleet(
    loadingPoints: [
      LoadingPoint(id: id('dock-a'), ship: a),
      LoadingPoint(id: id('dock-b')),
      LoadingPoint(id: id('dock-c')),
    ],
    queue: ShipQueue(ships: []),
  ),
  storage: TemporaryStorage(id: id('storage'), capacity: 2),
  remainingRetrievals: 1,
);
GameState initial(
  CargoTransferState t, {
  int? limit,
  AssistancePolicy? assistance,
}) => GameState.initial(
  sessionId: id('limit-session'),
  configuration: GameConfiguration(
    id: id('limits'),
    mode: GameMode.journey,
    initialTransfer: t,
    moveLimit: limit,
    assistance: assistance,
    groups: (_) => CargoGroupStatus.independent,
    matchingCatalog: MatchingCatalog(
      colorIds: [id('red')],
      sizeIds: [id('small')],
      conditions: [
        MatchCondition(id: id('red-rule'), expression: ColorMatch(id('red'))),
      ],
    ),
  ),
);
GameState start(GameState s) =>
    engine.execute(s, StartGame(sessionId: s.sessionId)).state;
TransferCargo move(GameState s, String cargo, CargoDestination target) =>
    TransferCargo(
      sessionId: s.sessionId,
      expectedVersion: s.version,
      transfer: CargoTransferCommand(
        cargoId: id(cargo),
        source: s.transfer.locate(id(cargo))!.address,
        destination: target,
      ),
    );
AssistancePolicy policy(Map<AssistanceKind, AssistanceGrant> grants) =>
    AssistancePolicy(
      grants: grants,
      modes: [GameMode.journey],
      rewindPolicy: AssistanceRewindPolicy.preserveSpentAndBarrierOnGrant,
    );
GameState setup({required int moves, required AssistancePolicy assistance}) =>
    start(
      initial(
        transfer(items: [cargo('a'), cargo('b')], a: ship('s', units: 2)),
        limit: moves,
        assistance: assistance,
      ),
    );
GameCommandResult help(GameState s, AssistanceKind kind) => engine.execute(
  s,
  UseAssistance(sessionId: s.sessionId, expectedVersion: s.version, kind: kind),
);
