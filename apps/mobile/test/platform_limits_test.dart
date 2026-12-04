import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/journey_campaign.dart';

void main() {
  test('Journey zero-move start, real first transfer and clean restart', () {
    final level = JourneyDevelopmentCampaign.level(
      JourneyDevelopmentCampaign.catalog.levels.first.id,
    );
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    addTearDown(s.dispose);
    expect(s.state.status, GameSessionStatus.active);
    expect(s.state.movesUsed, 0);
    final action = enumerateLegalActions(s.state).commands
        .whereType<TransferCargo>()
        .first;
    final selection = s.select(action.transfer.cargoId)!;
    final r = s.move(selection, action.transfer.destination)!;
    expect(r.isApplied, isTrue);
    if (s.transition != null) s.finishAnimation(s.transition!.serial);
    final old = s.state.sessionId;
    s.restart();
    expect(s.state.sessionId, isNot(old));
    expect(s.state.movesUsed, 0);
    expect(s.state.outcome?.isTerminal, isNot(true));
    expect(s.state.status, GameSessionStatus.active);
    expect(
      DenseArenaExamples.build(ArenaExample.medium).configuration.moveLimit,
      isNotNull,
    );
  });
}
