import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_visual_refinement_test.dart' as visual;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all registered harbor scenes including planned ports decode', () async {
    for (final entry in journeyHarborScenes.entries) {
      final data = await rootBundle.load(entry.value);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 480, reason: entry.key);
      expect(frame.image.height, 240, reason: entry.key);
      frame.image.dispose();
      codec.dispose();
    }
  });
  test(
    'geographic reordering preserves physical and legacy start access',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      for (final physical in [true, false]) {
        final campaign = PhysicalContentRouting.campaign(
          candidateEnabled: physical,
        );
        final progress = app.journeyProgress(campaign);
        final first = campaign.levels.firstWhere(
          (l) => campaign.unlocked(progress, l.id),
        );
        final region = journeyRegions.singleWhere(
          (r) => r.locations.any(
            (p) => p.id == journeyLevelLocations[first.id.value],
          ),
        );
        expect(
          JourneyRegionProgress(region, campaign, progress).nextPlayable?.id,
          first.id,
        );
        final reversed = JourneyRegion(
          id: region.id,
          title: region.title,
          description: region.description,
          bounds: region.bounds,
          plannedLevelCount: region.plannedLevelCount,
          locations: region.locations.reversed.toList(),
        );
        expect(
          JourneyRegionProgress(reversed, campaign, progress).nextPlayable?.id,
          first.id,
        );
      }
      for (final region in journeyRegions) {
        expect(
          region.locations.map((p) => p.displayOrder),
          List.generate(region.locations.length, (i) => i + 1),
        );
      }
    },
  );

  final observations = <String, Object>{};
  for (final language in ['tr', 'en']) {
    for (final size in [const Size(360, 800), const Size(393, 852)]) {
      for (final region in journeyRegions) {
        testWidgets('all-region final render ${region.id} $size $language', (
          t,
        ) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          await journey.fonts(t);
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          await journey.mount(
            t,
            app,
            proof.FakeClock(),
            language: language,
            home: JourneyRegionExplorationScreen(region: region),
          );
          await journey.mapsReady(t);
          final names = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith(
                  'journey-map-label-',
                ),
          );
          final ids = names
              .evaluate()
              .map(
                (e) => (e.widget.key as ValueKey<String>).value.substring(
                  'journey-map-label-'.length,
                ),
              )
              .toList();
          final tag =
              '${region.id}-${size.width.toInt()}x${size.height.toInt()}-$language';
          observations[tag] = ids
              .map(
                (id) => region.locations
                    .singleWhere((p) => p.id == id)
                    .name
                    .resolve(language == 'tr'),
              )
              .toList();
          final file = File('build/journey-refinement/label-observations.json');
          file.parent.createSync(recursive: true);
          file.writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(observations),
          );
          expect(ids.toSet(), hasLength(3), reason: tag);
          for (final id in ids) {
            final label = t.getRect(
              find.byKey(ValueKey('journey-map-label-$id')),
            );
            final badge = t.getRect(
              find.byKey(ValueKey('journey-map-number-$id')),
            );
            expect(label.bottom, lessThan(badge.top), reason: tag);
          }
          if (language == 'tr') await visual.capture(t, 'final-art10-$tag');
          await journey.openRegionRoute(t);
          expect(names, findsNothing);
          for (final location in region.locations) {
            final number = find.byKey(
              ValueKey('journey-map-number-${location.id}'),
            );
            expect(number, findsOneWidget);
            expect(
              find.descendant(
                of: number,
                matching: find.text('${location.displayOrder}'),
              ),
              findsOneWidget,
            );
          }
          if (language == 'tr') await visual.capture(t, 'final-art11-$tag');
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
