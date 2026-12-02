import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/presentation/prototype/harbor_game_art.dart';

void main() {
  testWidgets('All 44 gameplay sprites are bundled and decode', (t) async {
    await t.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().where(
        (asset) =>
            asset.startsWith('assets/art/game_') && asset.endsWith('.webp'),
      );
      expect(assets.length, 44);
      for (final asset in assets) {
        final bytes = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0), reason: asset);
          expect(frame.image.height, greaterThan(0), reason: asset);
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }
    });
  });

  test('Cargo art maps public color and size without changing cargo', () {
    const colors = {
      'red': 'coral',
      'blue': 'blue',
      'gold': 'gold',
      'teal': 'teal',
      'other': 'cream',
    };
    for (final entry in colors.entries) {
      for (final units in [1, 2]) {
        final cargo = CargoContainer(
          id: EntityId('example'),
          size: CargoSize(
            id: EntityId('size'),
            capacityUnits: units,
            weight: 1,
          ),
          properties: CargoProperties(colorId: EntityId(entry.key)),
        );
        expect(
          cargoArtName(cargo),
          'cargo_${entry.value}_${units == 1 ? 'small' : 'long'}',
        );
        expect(cargo.capacityUnits, units);
        expect(cargo.properties.colorId, EntityId(entry.key));
      }
    }
  });
}
