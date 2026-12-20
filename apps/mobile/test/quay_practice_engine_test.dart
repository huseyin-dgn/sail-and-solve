import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/quay_practice_game.dart';

void main() {
  final id = QuayPracticeGame.id;
  test(
    'diamond ship loads first and its actual departure brings the star ship',
    () {
      final g = QuayPracticeGame(QuayLesson.loading);
      expect(g.state.status, GameSessionStatus.active);
      final before = canonicalGameState(g.state);
      expect(g.load('load-1'), isFalse);
      expect(canonicalGameState(g.state), before);
      expect(g.load('load-0'), isTrue);
      expect(g.state.transfer.fleet.departedShips.length, 1);
      expect(g.state.transfer.fleet.activeShips.length, 3);
      expect(
        g.state.transfer.fleet.activeShips.any((s) => s.id == id('next')),
        isTrue,
      );
      expect(g.load('load-1'), isTrue);
      expect(g.state.status, GameSessionStatus.won);
    },
  );
  test('real blockers, storage, FIFO ship replacement and LIFO retrieval', () {
    final g = QuayPracticeGame(QuayLesson.layers);
    expect(g.state.transfer.locate(id('lower'))!.cargo.capacityUnits, 2);
    expect(g.load('lower'), isFalse);
    expect(g.move('upper', CargoDestination.storage(id('storage'))), isTrue);
    expect(g.state.transfer.storage.top!.id, id('upper'));
    expect(g.load('lower'), isTrue);
    expect(g.load('upper'), isTrue);
    expect(g.state.status, GameSessionStatus.won);
    expect(g.state.transfer.storage.cargo, isEmpty);
  });
  test('A to B holds the actual cargo; B can load it', () {
    final g = QuayPracticeGame(QuayLesson.transfer);
    expect(
      g.move(
        'transfer',
        CargoDestination.areaTransfer(
          pointId: id('bridge'),
          targetAreaId: id('B'),
        ),
        area: id('A'),
      ),
      isTrue,
    );
    expect(
      g.state.transfer.locate(id('transfer'))!.kind,
      CargoLocationKind.transferPoint,
    );
    expect(g.load('transfer', area: id('B')), isTrue);
    expect(g.state.status, GameSessionStatus.won);
  });
  test('manual four-region weights govern real ship departure', () {
    final g = QuayPracticeGame(QuayLesson.balance);
    for (var i = 1; i < 4; i++) {
      expect(g.load('balance-$i', region: CargoRegion.values[i]), isTrue);
      if (i < 3) expect(g.state.transfer.fleet.departedShips, isEmpty);
    }
    expect(g.state.status, GameSessionStatus.won);
    expect(
      g.state.transfer.fleet.departedShips.single.balance!.isBalanced,
      isTrue,
    );
  });
  test('merge consumes actual raw cargo and output remains loadable', () {
    final g = QuayPracticeGame(QuayLesson.transformation);
    g.selected.add(id('raw-0'));
    expect(g.merge(), isFalse);
    g.selected.add(id('raw-1'));
    expect(g.merge(), isTrue);
    expect(
      g.state.transfer.transformation!.outputs.single.cargo.capacityUnits,
      2,
    );
    expect(
      const GameQueries().legalMoves(g.state).stationToShip,
      greaterThan(0),
    );
    expect(g.loadOutput(), isTrue);
    expect(g.state.status, GameSessionStatus.won);
  });
  test('Future Move reserves, waits exactly one turn and delivers', () {
    final g = QuayPracticeGame(QuayLesson.future);
    expect(g.load('delayed'), isTrue);
    expect(g.state.futureMoves.pending.length, 1);
    expect(g.state.status, GameSessionStatus.active);
    expect(g.wait(), isTrue);
    expect(g.state.futureMoves.pending, isEmpty);
    expect(g.state.status, GameSessionStatus.won);
  });
  test('linked members reject individual shipping and move atomically', () {
    final g = QuayPracticeGame(QuayLesson.linked);
    expect(g.load('linked-0'), isFalse);
    expect(g.loadLinked(), isTrue);
    expect(g.state.transfer.fleet.departedShips.single.loadedCargo.length, 2);
    expect(g.state.status, GameSessionStatus.won);
  });
}
