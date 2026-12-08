import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_development_content.dart';

void main() {
  test('dense finite variant is exposed as real mobile physical geometry', () {
    final dense = PhysicalDevelopmentContent.advancedDynamicJourney(
      seed: 16,
      stage: 3,
      layoutVariant: 2,
      manualBalance: true,
    );
    expect(dense.configuration.id.value, endsWith('-layout-2'));
    expect(dense.configuration.initialCargoIds, hasLength(29));
    expect(dense.layout.placements, hasLength(29));
  });
}
