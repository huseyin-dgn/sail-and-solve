import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/dense_arena_levels.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void main() {
  test('All directly blocked loads really overlap their declared blockers', () {
    for (final example in ArenaExample.values) {
      final level = DenseArenaExamples.build(example);
      for (final train in level.configuration.initialTransfer.yard.trains) {
        for (final wagon in train.wagons) {
          for (final entry in wagon.access) {
            final placement = level.layout.byId[entry.cargoId]!;
            for (final blocker in entry.blockedBy) {
              expect(
                placement.overlaps(level.layout.byId[blocker]!),
                isTrue,
                reason: '${entry.cargoId.value} / ${blocker.value}',
              );
            }
          }
        }
      }
    }
  });

  testWidgets('Full island map has real eight level nodes, not fake stars', (
    t,
  ) async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    await journey.mount(t, app, proof.FakeClock());
    expect(find.byKey(const ValueKey('island-journey-map')), findsOneWidget);
    final available = t.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const ValueKey('dense-simple')),
        matching: find.byType(FilledButton),
      ),
    );
    final locked = t.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const ValueKey('dense-medium')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(available.onPressed, isNotNull);
    expect(locked.onPressed, isNull);
    expect(
      find.byKey(const ValueKey('development-transformation-combined')),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('All reference pieces decode as separate assets', (t) async {
    await t.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final reference = manifest.listAssets().where(
        (x) => x.startsWith('assets/art/pro04_ref_'),
      );
      final updated = manifest.listAssets().where(
        (x) => x.startsWith('assets/art/pro04c_'),
      );
      expect(reference.length, 27);
      expect(reference, isNot(contains('assets/art/pro04_ref_journey.webp')));
      expect(updated.length, 22);
      final assets = [...reference, ...updated];
      for (final asset in assets) {
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0));
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }
    });
  });
}
