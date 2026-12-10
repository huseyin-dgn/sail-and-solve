import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_map.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    '18 unique scopes, 332 sourced coordinates, explicit campaign links',
    () {
      expect(journeyRegions, hasLength(18));
      expect(journeyRegions.map((r) => r.id).toSet(), hasLength(18));
      expect(journeyRegions.fold(0, (n, r) => n + r.plannedLevelCount), 332);
      final locations = journeyRegions.expand((r) => r.locations).toList();
      expect(locations, hasLength(332));
      expect(locations.map((l) => l.id).toSet(), hasLength(332));
      expect(
        locations.map((l) => (l.latitude, l.longitude)).toSet(),
        hasLength(332),
      );
      for (final region in journeyRegions) {
        expect(region.plannedLevelCount, inInclusiveRange(15, 25));
        expect(region.locations, hasLength(region.plannedLevelCount));
        for (final location in region.locations) {
          expect(location.regionId, region.id);
          expect(location.latitude, inInclusiveRange(-90, 90));
          expect(location.longitude, inInclusiveRange(-180, 180));
          expect(
            region.bounds.contains(location.latitude, location.longitude),
            isTrue,
            reason: location.id,
          );
          expect(location.sourceId, 'NGA-WPI:${location.id.substring(4)}');
          if (region.id == 'turkey') expect(location.country, 'Turkey');
          if (region.id == 'aegean') expect(location.country, 'Greece');
          if (region.id == 'arctic')
            expect(location.latitude, greaterThanOrEqualTo(66.563));
        }
      }
      for (final candidate in [true, false]) {
        final campaign = PhysicalContentRouting.campaign(
          candidateEnabled: candidate,
        );
        for (final level in campaign.levels) {
          expect(
            journeyLevelLocations.containsKey(level.id.value),
            isTrue,
            reason: level.id.value,
          );
          expect(
            locations.where(
              (l) => l.id == journeyLevelLocations[level.id.value],
            ),
            hasLength(1),
          );
        }
        expect(
          campaign.levels.map((l) => journeyLevelLocations[l.id.value]).toSet(),
          hasLength(campaign.levels.length),
        );
      }
    },
  );

  test(
    'locator and marker projection agree at Turkey, Indian and date line',
    () {
      final turkey = journeyRegions.first.bounds;
      final (x, y) = turkey.project(41.016667, 28.966667);
      expect(x, inInclusiveRange(0, 1));
      expect(y, inInclusiveRange(0, 1));
      final pacific = journeyRegions
          .firstWhere((r) => r.id == 'pacific')
          .bounds;
      final a = pacific.project(0, 179).$1, b = pacific.project(0, -179).$1;
      expect((a - b).abs(), closeTo(2 / 115, .000001));
      final indian = journeyRegions.firstWhere((r) => r.id == 'indian').bounds;
      expect(indian.contains(6.93, 79.85), isTrue);
      expect(indian.contains(41, 29), isFalse);
      const world = GeoBounds(-180, -85, 180, 85);
      expect(world.project(41, 29).$1, closeTo(209 / 360, .000001));
    },
  );

  test(
    'every offline geometry is finite and cache remains bounded and shared',
    () async {
      var bytes = 0;
      final timings = <String, int>{};
      for (final asset in [
        'world',
        for (final r in journeyRegions) ...[
          '${r.id}_overview',
          '${r.id}_detail',
        ],
      ]) {
        final path = 'assets/maps/$asset.jgm';
        final buffer = await rootBundle.load(path);
        bytes += buffer.lengthInBytes;
        expect(buffer.getUint32(0, Endian.little), 0x314d474a);
        var offset = 8;
        for (var ring = 0; ring < buffer.getUint32(4, Endian.little); ring++) {
          final count = buffer.getUint32(offset, Endian.little);
          offset += 4;
          expect(count, greaterThanOrEqualTo(4));
          for (var point = 0; point < count; point++) {
            expect(
              buffer.getFloat32(offset, Endian.little),
              inInclusiveRange(-.000001, 1.000001),
            );
            expect(
              buffer.getFloat32(offset + 4, Endian.little),
              inInclusiveRange(-.000001, 1.000001),
            );
            offset += 8;
          }
        }
        expect(offset, buffer.lengthInBytes);
        final first = JourneyMapGeometry.load(path),
            second = JourneyMapGeometry.load(path);
        expect(identical(first, second), isTrue);
        final geometry = await first;
        expect(geometry.path.getBounds().isFinite, isTrue);
        timings[asset] = geometry.prepareMicroseconds;
        expect(JourneyMapGeometry.cachedAssets, lessThanOrEqualTo(5));
      }
      expect(bytes, lessThan(3 * 1024 * 1024));
      final file = File('build/journey-review/geometry-test-metrics.json');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode({
          'environment': 'Windows flutter test; not mobile profile',
          'assetBytes': bytes,
          'prepareMicroseconds': timings,
        }),
      );
    },
  );

  testWidgets(
    'planned region, zoom/pan/reset, repeated back navigation preserve saves',
    (t) async {
      final store = TestStore(), app = await proof.owner(store);
      addTearDown(app.dispose);
      await journey.mount(t, app, proof.FakeClock());
      final before = store.value;
      for (var i = 0; i < 3; i++) {
        await journey.card(t, 'journey-region-turkey');
        expect(find.byType(JourneyRegionExplorationScreen), findsOneWidget);
        expect(find.byType(JourneyPlayScreen), findsNothing);
        final initialCamera = t
            .widget<InteractiveViewer>(
              find.byKey(const ValueKey('journey-map-viewport')).last,
            )
            .transformationController!
            .value
            .clone();
        final zoom = find.byKey(const ValueKey('journey-map-zoom-in'));
        await t.ensureVisible(zoom);
        await t.tap(zoom);
        await t.tap(zoom);
        await t.pumpAndSettle();
        final map = t.widget<InteractiveViewer>(
          find.byKey(const ValueKey('journey-map-viewport')).last,
        );
        expect(
          map.transformationController!.value.getMaxScaleOnAxis(),
          greaterThan(2),
        );
        final pan = find.byKey(const ValueKey('journey-map-pan'));
        await t.tap(pan);
        await t.pump();
        expect(
          t
              .widget<InteractiveViewer>(
                find.byKey(const ValueKey('journey-map-viewport')).last,
              )
              .panEnabled,
          isTrue,
        );
        await t.drag(
          find.byKey(const ValueKey('journey-geographic-chart')),
          const Offset(-30, 20),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('journey-map-reset')));
        await t.pumpAndSettle();
        expect(
          map.transformationController!.value.storage,
          orderedEquals(initialCamera.storage),
        );
        await journey.openRegionRoute(t);
        expect(find.byType(JourneyRegionLevelsScreen), findsOneWidget);
        // Marker callback must reveal the exact stable location in a lazy list.
        final geographic = t.widget<JourneyGeographicMap>(
          find.byType(JourneyGeographicMap),
        );
        geographic.onLocationSelected!(journeyRegions.first.locations.last);
        await t.pumpAndSettle();
        expect(
          find.byKey(
            ValueKey('planned-${journeyRegions.first.locations.last.id}'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('journey-start-next')),
          findsOneWidget,
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(JourneyRegionExplorationScreen), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(JourneyMapScreen), findsOneWidget);
      }
      await journey.card(t, 'journey-region-arctic');
      await journey.openRegionRoute(t);
      final start = find.byKey(const ValueKey('journey-start-next'));
      await t.scrollUntilVisible(
        start,
        400,
        scrollable: find.byType(Scrollable).last,
      );
      expect(t.widget<FilledButton>(start).onPressed, isNull);
      expect(find.byType(JourneyPlayScreen), findsNothing);
      expect(store.value, before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(800, 360),
  ]) {
    for (final language in ['tr', 'en']) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets('Journey three screens $size $language text $scale', (
          t,
        ) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          t.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
          await journey.fonts(t);
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          await journey.mount(t, app, proof.FakeClock(), language: language);
          final capture =
              language == 'tr' && scale == 1 && [360, 393].contains(size.width);
          Future<void> shot(String name) async {
            await journey.mapsReady(t);
            if (!capture) return;
            await t.runAsync(() async {
              final boundary = t.renderObject<RenderRepaintBoundary>(
                find.byType(RepaintBoundary).first,
              );
              final image = await boundary.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'build/journey-review/${name}-${size.width.toInt()}x${size.height.toInt()}.png',
              );
              file.parent.createSync(recursive: true);
              file.writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }

          await shot('art09');
          await journey.card(t, 'journey-region-turkey');
          expect(t.takeException(), isNull);
          await shot('art10');
          await journey.openRegionRoute(t);
          expect(t.takeException(), isNull);
          await shot('art11');
          await t.scrollUntilVisible(
            find.byKey(
              ValueKey(PhysicalContentRouting.campaign().startLevelId.value),
            ),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
