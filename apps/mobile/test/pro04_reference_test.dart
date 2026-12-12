import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';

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

  testWidgets('Island map renders real catalog nodes, not fake stars', (
    t,
  ) async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final campaign = PhysicalContentRouting.campaign();
    final port = campaign.ports.first;
    final levels = campaign.levelsInPort(port.id).take(8).toList();
    final progress = app.journeyProgress(campaign);
    expect(levels.length, greaterThan(1));
    // The main menu now opens geographic Journey, not this reference route.
    // Mount the real island screen explicitly to keep its regression coverage.
    await journey.mount(
      t,
      app,
      proof.FakeClock(),
      home: JourneyLevelsScreen(port: port),
    );
    expect(find.byKey(const ValueKey('island-journey-map')), findsOneWidget);
    var available = 0;
    var locked = 0;
    for (final level in levels) {
      final node = find.byKey(ValueKey(level.id.value));
      expect(node, findsOneWidget);
      final action = find.descendant(
        of: node,
        matching: find.byType(FilledButton),
      );
      final open = campaign.unlocked(progress, level.id);
      expect(t.widget<FilledButton>(action).onPressed != null, open);
      if (open) {
        available++;
      } else {
        locked++;
      }
      expect(
        find.descendant(of: node, matching: find.byIcon(Icons.star_rounded)),
        findsNothing,
      );
    }
    expect(available, greaterThan(0));
    expect(locked, greaterThan(0));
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
