import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_selection_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/spatial_arena_levels.dart';

void main() {
  test('tactical choice is legal, loses on B, wins on A through FIFO', () {
    final level = SpatialArenaExamples.tactical();
    final bad = HarborSession(configuration: level.configuration);
    final good = HarborSession(configuration: level.configuration);
    addTearDown(bad.dispose);
    addTearDown(good.dispose);
    final failed = bad.move(
      bad.select(EntityId('tactical-red-b'))!,
      CargoDestination.ship(EntityId('tactical-red')),
    )!;
    expect(failed.isApplied, isTrue);
    expect(bad.outcome.kind, GameOutcomeKind.lost);
    for (final (cargo, ship) in level.walkthrough) {
      final result = good.move(
        good.select(cargo)!,
        CargoDestination.ship(ship),
      )!;
      expect(
        result.isApplied,
        isTrue,
        reason: '${result.issue}/${result.transfer?.issue}',
      );
      good.finishAnimation(good.transition!.serial);
    }
    expect(good.outcome.kind, GameOutcomeKind.won);
  });
  for (final example in SpatialArenaExample.values) {
    test('${example.name} global geometry and real solution proof', () {
      final watch = Stopwatch()..start();
      final level = SpatialArenaExamples.build(example);
      final construction = watch.elapsedMicroseconds;
      final facts = ArenaDifficultyFacts(level);
      expect(facts.cargoCount, switch (example) {
        SpatialArenaExample.normal => 30,
        SpatialArenaExample.narrow => 48,
        SpatialArenaExample.dense => 96,
      });
      expect(facts.maxDirectBlockers, 2);
      final s = HarborSession(configuration: level.configuration);
      final drag = HarborDragController(s);
      final selection = HarborSelectionController(s, drag);
      addTearDown(() {
        selection.dispose();
        drag.dispose();
        s.dispose();
      });
      final ids = s.state.transfer.cargoIds;
      final (firstCargo, firstShip) = level.walkthrough.first;
      selection.select(firstCargo);
      expect(
        selection.send(CargoDestination.ship(firstShip))!.isApplied,
        isTrue,
      );
      s.finishAnimation(s.transition!.serial);
      final movedVersion = s.state.version;
      expect(s.undo()!.isApplied, isTrue);
      s.finishAnimation(s.transition!.serial);
      expect(s.state.version, greaterThan(movedVersion));
      expect(
        s.state.transfer.locate(firstCargo)!.kind,
        CargoLocationKind.activeWagon,
      );
      expect(s.state.movesUsed, 0);
      expect(selection.selection, isNull);
      var won = 0;
      for (final (cargo, ship) in level.walkthrough) {
        final before = s.state;
        expect(selection.select(cargo), isTrue);
        expect(s.state, same(before));
        expect(selection.accepts(CargoDestination.ship(ship)), isTrue);
        final r = selection.send(CargoDestination.ship(ship))!;
        expect(
          r.isApplied,
          isTrue,
          reason: '$cargo: ${r.issue}/${r.transfer?.issue}',
        );
        won += r.events.where((e) => e.kind == GameEventKind.gameWon).length;
        s.finishAnimation(s.transition!.serial);
        expect(s.state.transfer.cargoIds, ids);
      }
      expect(s.outcome.kind, GameOutcomeKind.won);
      expect(won, 1);
      s.restart();
      expect(s.state.movesUsed, 0);
      expect(selection.selection, isNull);
      // ignore: avoid_print
      print(
        'PRO04B ${example.name}: build=$construction us; solution+checks=${watch.elapsedMicroseconds} us',
      );
    });
  }
}
