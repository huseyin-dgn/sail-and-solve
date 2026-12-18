import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'game_engine_test.dart' as f;

const engine = GameEngine();
GameState loaded({
  bool balanced = false,
  int rights = 2,
  bool fullStorage = false,
}) {
  final items = [
    f.cargo('a', weight: 2),
    f.cargo('b', weight: 2),
    f.cargo('c'),
    f.cargo('d'),
  ];
  final ship = Ship(
    id: f.id('balanced-ship'),
    capacity: ShipCapacity(totalUnits: 4, maxWeight: 6),
    acceptanceConditionIds: [f.id('red-rule')],
    cargoBalance: CargoBalanceConfiguration(
      manualPlacement: true,
      loadingOrder: CargoRegion.values,
      frontRearTolerance: 0,
      leftRightTolerance: 0,
      vacancyPolicy: CargoBalanceVacancyPolicy.continueSequence,
    ),
  );
  final config = GameConfiguration(
    id: f.id('04b-independent-retrieval'),
    mode: GameMode.journey,
    groups: f.independent,
    initialTransfer: f.transfer(
      items: items,
      a: ship,
      rights: rights,
      stored: fullStorage
          ? [for (var i = 0; i < 20; i++) f.cargo('stored-$i')]
          : [],
    ),
    matchingCatalog: MatchingCatalog(
      colorIds: [f.id('red'), f.id('blue')],
      sizeIds: items.map((c) => c.size.id).toSet(),
      conditions: [
        MatchCondition(
          id: f.id('red-rule'),
          expression: ColorMatch(f.id('red')),
        ),
      ],
    ),
  );
  var s = GameState.initial(sessionId: f.id('04b-test'), configuration: config);
  s = engine
      .execute(s, StartGame(sessionId: s.sessionId, expectedVersion: s.version))
      .state;
  final regions = [
    CargoRegion.frontLeft,
    balanced ? CargoRegion.rearRight : CargoRegion.rearLeft,
    CargoRegion.frontRight,
    balanced ? CargoRegion.rearLeft : CargoRegion.rearRight,
  ];
  for (var i = 0; i < 4; i++) {
    s = move(
      s,
      items[i].id,
      CargoDestination.ship(ship.id),
      region: regions[i],
    ).state;
  }
  return s;
}

GameCommandResult move(
  GameState s,
  EntityId id,
  CargoDestination destination, {
  CargoRegion? region,
}) => engine.execute(
  s,
  TransferCargo(
    sessionId: s.sessionId,
    expectedVersion: s.version,
    transfer: CargoTransferCommand(
      cargoId: id,
      source: s.transfer.locate(id)!.address,
      destination: destination,
      balanceRegion: region,
    ),
  ),
);
void main() {
  test('4/4 and 6/6 waits while unbalanced, balanced route departs', () {
    final held = loaded();
    final ship = held.transfer.fleet.activeShips.single;
    expect(ship.usedCapacity, 4);
    expect(ship.totalWeight, 6);
    expect(ship.balance!.left, 4);
    expect(ship.balance!.right, 2);
    expect(const GameQueries().legalMoves(held).shipToStorage, 4);
    expect(loaded(balanced: true).transfer.fleet.departedShips, hasLength(1));
  });
  test('Two legal retrieval/reloads repair 4/2 without free deck moves', () {
    var s = loaded();
    final ship = s.transfer.fleet.activeShips.single.id;
    final store = CargoDestination.storage(s.transfer.storage.id);
    for (final pair in [
      ('b', CargoRegion.rearRight),
      ('d', CargoRegion.rearLeft),
    ]) {
      final r = move(s, f.id(pair.$1), store);
      expect(r.isApplied, isTrue);
      s = r.state;
      final load = move(
        s,
        f.id(pair.$1),
        CargoDestination.ship(ship),
        region: pair.$2,
      );
      expect(load.isApplied, isTrue);
      s = load.state;
    }
    expect(s.transfer.remainingRetrievals, 0);
    expect(s.transfer.fleet.departedShips, hasLength(1));
    expect(s.transfer.fleet.departedShips.single.balance!.isBalanced, isTrue);
    expect(s.movesUsed, 8);
  });
  test(
    'Full storage rejects with storageFull, preserving regions and rights',
    () {
      final s = loaded(fullStorage: true);
      final r = move(
        s,
        f.id('a'),
        CargoDestination.storage(s.transfer.storage.id),
      );
      f.unchanged(s, r);
      expect(
        const GameQueries().selectCargo(s, f.id('a')).issue,
        CargoTransferIssue.storageFull,
      );
    },
  );
  test('No rights and departed source keep their real causes', () {
    final s = loaded(rights: 0);
    final r = move(
      s,
      f.id('a'),
      CargoDestination.storage(s.transfer.storage.id),
    );
    f.unchanged(s, r);
    expect(s.outcome!.reason, GameOutcomeReason.irrecoverableShipBalance);
    expect(r.issue, GameCommandIssue.sessionCompleted);
    expect(
      const GameQueries().selectCargo(s, f.id('a')).issue,
      CargoTransferIssue.noRetrievalRights,
    );
    final departed = loaded(balanced: true);
    final rejected = move(
      departed,
      f.id('a'),
      CargoDestination.storage(departed.transfer.storage.id),
    );
    expect(rejected.isApplied, isFalse);
    expect(
      const GameQueries().selectCargo(departed, f.id('a')).issue,
      CargoTransferIssue.cargoShipped,
    );
  });
}
