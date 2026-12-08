import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_development_content.dart';

void main() {
  test('dynamic review exposes all four certified procedural stages', () {
    for (var stage = 0; stage < 4; stage++) {
      final level = PhysicalDevelopmentContent.dynamicJourney(stage: stage);
      final c = level.configuration;
      expect(c.mode, GameMode.journey);
      expect(c.initialCargoIds.length, [6, 12, 18, 24][stage]);
      expect(level.layout.placements.length, c.initialCargoIds.length);
      expect(c.initialTransfer.fleet.loadingPoints, hasLength(3));
    }
    expect(
      () => PhysicalDevelopmentContent.dynamicJourney(stage: 4),
      throwsArgumentError,
    );
    final c = PhysicalDevelopmentContent.dynamicEndless();
    expect(c.endless!.provider, isA<PartialPhysicalEndlessContentProvider>());
    expect(c.endless!.stages, hasLength(4));
  });

  test('rolling review uses separate advanced provider identity', () {
    final c = PhysicalDevelopmentContent.endless(
      liveRenewal: true,
      earlyRenewal: true,
      mysteryCargo: true,
      rollingRenewal: true,
    );
    final p = c.endless!.provider as PhysicalAdvancedEndlessProvider;
    expect(p.rollingRenewal, isTrue);
    expect(p.mysteryCargo, isTrue);
    expect(c.endless!.activeCargoLimit, 16);
  });
}
