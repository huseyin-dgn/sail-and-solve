import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';

void main() {
  for (final example in ArenaExample.values) {
    test(
      '${example.name} authored dense arena is valid and wins through real commands',
      () {
        final level = DenseArenaExamples.build(example);
        final s = HarborSession(configuration: level.configuration);
        addTearDown(s.dispose);
        final ids = s.state.transfer.cargoIds;
        final events = <GameEvent>[];
        for (final (id, ship) in level.walkthrough) {
          final selection = s.select(id)!;
          final r = s.move(selection, CargoDestination.ship(ship))!;
          expect(
            r.isApplied,
            isTrue,
            reason: '$id -> $ship: ${r.issue}/${r.transfer?.issue}',
          );
          events.addAll(r.events);
          s.finishAnimation(s.transition!.serial);
          expect(s.state.transfer.cargoIds, ids);
          expect(s.state.transfer.allCargo.length, ids.length);
        }
        expect(s.outcome.kind, GameOutcomeKind.won);
        expect(s.outcome.shippedCargoCount, ids.length);
        expect(s.state.movesUsed, ids.length);
        expect(events.where((e) => e.kind == GameEventKind.gameWon).length, 1);
        expect(level.layout.placements.length, ids.length);
      },
    );
  }
}
