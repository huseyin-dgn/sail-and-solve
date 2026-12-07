import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_development_content.dart';

void main() {
  test('manual review content has separate campaign and Endless identity', () {
    final legacy = PhysicalDevelopmentContent.journeyCampaign();
    final manual = PhysicalDevelopmentContent.journeyCampaign(
      manualBalance: true,
    );
    expect(manual.id, isNot(legacy.id));
    expect(manual.startLevelId, isNot(legacy.startLevelId));
    final level = PhysicalDevelopmentContent.journey(manualBalance: true);
    final gold = level.configuration.initialTransfer.fleet.activeShips
        .singleWhere((s) => s.balance != null);
    expect(gold.balance!.configuration.manualPlacement, isTrue);
    final endless = PhysicalDevelopmentContent.endless(manualBalance: true);
    expect(
      endless.endless!.provider.id,
      isNot(PhysicalDevelopmentContent.endless().endless!.provider.id),
    );
    expect(endless.mode, GameMode.endless);
  });
}
