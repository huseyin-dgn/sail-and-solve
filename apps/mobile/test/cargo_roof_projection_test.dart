import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_content_routing.dart';

void main() {
  test('roof elevation leaves certified footprints and layers intact', () {
    final campaign = PhysicalContentRouting.campaign(candidateEnabled: true);
    var elevated = 0;
    for (final entry in campaign.levels) {
      final level = PhysicalContentRouting.journeyLevel(
        entry.id,
        candidateEnabled: true,
      );
      final geometry =
          level.configuration.initialTransfer.yard.physicalIndex!.geometry;
      for (final p in level.layout.placements) {
        final source = geometry.placements[p.cargoId]!;
        expect(p.physicalFootprint, same(source.footprint));
        expect(p.layer, source.layer);
        expect(p.roofY, inInclusiveRange(0.0, p.y));
        if (p.layer == 0) {
          expect(p.roofY, p.y);
        } else if (p.y > 0) {
          expect(p.roofY, lessThan(p.y));
          elevated++;
        }
      }
    }
    expect(elevated, greaterThan(0));
  });
}
