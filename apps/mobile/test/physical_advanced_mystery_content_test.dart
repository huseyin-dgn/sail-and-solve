import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/development/physical_development_content.dart';

void main() {
  test(
    'advanced Mystery content has isolated campaign and live save identity',
    () {
      final old = PhysicalDevelopmentContent.journeyCampaign(
        manualBalance: true,
      );
      final campaign = PhysicalDevelopmentContent.journeyCampaign(
        manualBalance: true,
        mysteryCargo: true,
      );
      expect(campaign.id, isNot(old.id));
      expect(campaign.startLevelId, isNot(old.startLevelId));
      final level = PhysicalDevelopmentContent.journey(
        manualBalance: true,
        mysteryCargo: true,
      );
      final yard = level.configuration.initialTransfer.yard;
      final root = yard.physicalIndex!.geometry.placements.values.singleWhere(
        (p) => p.isMystery,
      );
      expect(yard.isFullyOccluded(root.cargoId), isTrue);
      expect(yard.isColorMasked(root.cargoId), isTrue);
      expect(level.layout.byId.containsKey(root.cargoId), isTrue);
      final endless = PhysicalDevelopmentContent.endless(
        manualBalance: true,
        liveRenewal: true,
        earlyRenewal: true,
        mysteryCargo: true,
      );
      final legacy = PhysicalDevelopmentContent.endless(
        manualBalance: true,
        liveRenewal: true,
        earlyRenewal: true,
      );
      expect(endless.endless!.provider.id, isNot(legacy.endless!.provider.id));
      expect(
        endless.endless!.provider,
        isA<PhysicalAdvancedEndlessProvider>().having(
          (p) => p.mysteryCargo,
          'mysteryCargo',
          isTrue,
        ),
      );
      expect(
        endless.initialTransfer.yard.physicalLayoutData!['policyVersion'],
        2,
      );
    },
  );
}
