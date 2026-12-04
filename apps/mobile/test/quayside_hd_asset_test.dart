import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/presentation/prototype/quayside_cargo_art.dart';

void main() {
  test('HD palette keeps matching IDs distinct and unknown neutral', () {
    const expected = {
      'red': 'coral',
      'blue': 'blue',
      'gold': 'gold',
      'yellow': 'gold',
      'green': 'green',
      'teal': 'teal',
      'cream': 'cream',
      'white': 'cream',
      'unknown': 'neutral',
    };
    for (final entry in expected.entries) {
      expect(quaysideAssetColor(EntityId(entry.key)), entry.value);
    }
    expect(quaysideAssetColor(null), 'neutral');
  });

  test('HD sprite clip stays inside each authored placement', () {
    for (final long in [false, true]) {
      for (final vertical in [false, true]) {
        const size = ui.Size(80, 120);
        final hull = quaysideCargoHull(size, vertical: vertical, long: long);
        expect(hull.getBounds(), ui.Offset.zero & size);
        expect(hull.contains(ui.Offset.zero), isFalse);
        expect(hull.contains(const ui.Offset(40, 60)), isTrue);
        expect(hull.contains(const ui.Offset(40, 118)), isTrue);
      }
    }
  });

  testWidgets('45 HD runtime sprites decode from the asset bundle', (t) async {
    const colors = ['blue', 'coral', 'gold', 'green', 'teal', 'cream', 'neutral'];
    final names = [
      for (final color in colors)
        for (final size in ['small', 'long'])
          for (final direction in ['x', 'y'])
            'cargo_${color}_${size}_$direction',
      for (final color in colors) ...['boat_$color', 'boat_${color}_front'],
      'crane',
      'props',
      'stone',
    ];
    expect(names.toSet().length, 45);
    await t.runAsync(() async {
      for (final name in names) {
        final data = await rootBundle.load('assets/art/quayside_hd_$name.webp');
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            expect(frame.image.width, greaterThan(0), reason: name);
            expect(frame.image.height, greaterThan(0), reason: name);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    });
  });
}
