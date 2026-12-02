import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/presentation/widgets/avatar_visuals.dart';

void main() {
  testWidgets('Harbor artwork and all existing avatar IDs decode', (tester) async {
    await tester.runAsync(() async {
      final assets = [
        'assets/art/brand.png',
        'assets/art/harbor.webp',
        'assets/art/auth_harbor.webp',
        'assets/art/water.webp',
        for (final avatar in PlayerAvatar.values) avatar.artAsset,
      ];
      expect(assets.toSet().length, 12);
      for (final asset in assets) {
        final bytes = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            expect(frame.image.width, greaterThan(0), reason: asset);
            expect(frame.image.height, greaterThan(0), reason: asset);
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
