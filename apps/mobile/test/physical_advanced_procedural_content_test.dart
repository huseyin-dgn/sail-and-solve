import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_development_content.dart';

void main() {
  test('advanced generated review uses real physical inventory and separate identity', () {
    final level = PhysicalDevelopmentContent.advancedDynamicJourney(
      seed: 17,
      stage: 3,
      manualBalance: true,
    );
    final c = level.configuration;
    expect(c.mode, GameMode.journey);
    expect(c.endless, isNull);
    expect(c.initialCargoIds.length, greaterThan(8));
    expect(level.layout.placements.length, c.initialCargoIds.length);
    expect(c.arenaProfile!.layerLimit, 5);
    expect(c.initialTransfer.fleet.loadingPoints, hasLength(3));
    expect(c.initialTransfer.yard.physicalIndex!.geometry.hasMystery, isTrue);
    expect(
      c.initialTransfer.fleet.activeShips
          .singleWhere((s) => s.balance != null)
          .balance!
          .configuration
          .manualPlacement,
      isTrue,
    );
    final ordinary = PhysicalDevelopmentContent.dynamicJourney(stage: 3);
    expect(c.id, isNot(ordinary.configuration.id));
    expect(
      () => PhysicalDevelopmentContent.advancedDynamicJourney(stage: 4),
      throwsArgumentError,
    );
  });
}
