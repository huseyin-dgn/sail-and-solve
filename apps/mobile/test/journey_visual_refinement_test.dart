import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

Future<void> capture(WidgetTester t, String name) async {
  await journey.mapsReady(t);
  await t.runAsync(() async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/journey-refinement/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'configured scene coverage and real star policy totals remain exact',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final candidate = PhysicalContentRouting.campaign(candidateEnabled: true);
      final locations = journeyRegions.expand((r) => r.locations).toList();
      expect(candidate.levels, hasLength(28));
      for (final level in candidate.levels) {
        final location = locations.singleWhere(
          (l) => l.id == journeyLevelLocations[level.id.value],
        );
        expect(location.sceneAsset, isNotNull);
        final bytes = await rootBundle.load(location.sceneAsset!);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 480);
        expect(frame.image.height, 240);
        frame.image.dispose();
        codec.dispose();
      }
      final progress = app.journeyProgress(candidate);
      final data = [
        for (final region in journeyRegions)
          JourneyRegionProgress(region, candidate, progress),
      ];
      expect(data.fold(0, (n, r) => n + r.maximumStars), 72);
      expect(data.first.maximumStars, 18);
      expect(data.first.configured, 10);
      expect(data.fold(0, (n, r) => n + r.planned), 304);
    },
  );
  test(
    'polar camera uses shared real-coordinate projection without moving ports',
    () {
      final region = journeyRegions.singleWhere((r) => r.id == 'arctic');
      expect(region.northPolar, isTrue);
      expect(region.mapAspectRatio, 1);
      expect(region.projectOnMap(90, 0), (.5, .5));
      expect(region.projectOnMap(region.bounds.south, 0), (.5, 1.0));
      for (final location in region.locations) {
        final (x, y) = region.projectOnMap(
          location.latitude,
          location.longitude,
        );
        expect(x, inInclusiveRange(0, 1));
        expect(y, inInclusiveRange(0, 1));
      }
    },
  );

  for (final size in [const Size(360, 800), const Size(393, 852)]) {
    for (final id in ['turkey', 'aegean', 'indian', 'pacific', 'arctic']) {
      testWidgets('reference refinement $id $size', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await journey.fonts(t);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final storeBefore = app
            .journeyProgress(PhysicalContentRouting.campaign())
            .records
            .length;
        final region = journeyRegions.singleWhere((r) => r.id == id);
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          language: 'tr',
          home: JourneyRegionExplorationScreen(region: region),
        );
        final dimensions = '${size.width.toInt()}x${size.height.toInt()}';
        await capture(t, 'art10-$id-$dimensions');
        await journey.openRegionRoute(t);
        await capture(t, 'art11-$id-$dimensions');
        expect(find.byType(JourneyPlayScreen), findsNothing);
        if (id != 'turkey')
          expect(
            t
                .widget<FilledButton>(
                  find.byKey(const ValueKey('journey-start-next')),
                )
                .onPressed,
            isNull,
          );
        expect(
          app.journeyProgress(PhysicalContentRouting.campaign()).records.length,
          storeBefore,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets('approved ART09 layout retains gray discovery locks', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await journey.fonts(t);
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    await journey.mount(t, app, proof.FakeClock(), language: 'tr');
    await capture(t, 'art09-360x800');
    final button = t.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const ValueKey('journey-region-aegean')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(button.onPressed, isNotNull);
    expect(button.style!.backgroundColor!.resolve({}), const Color(0xFF435866));
    expect(find.byType(JourneyMapScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  for (final size in [
    const Size(320, 568),
    const Size(800, 360),
    const Size(768, 1024),
  ]) {
    for (final language in ['tr', 'en']) {
      testWidgets('refined layout accessible $size $language 2x', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          language: language,
          home: JourneyRegionExplorationScreen(region: journeyRegions.first),
        );
        await journey.openRegionRoute(t);
        await journey.mapsReady(t);
        await t.scrollUntilVisible(
          find.byKey(
            ValueKey(PhysicalContentRouting.campaign().startLevelId.value),
          ),
          120,
          scrollable: find.byType(Scrollable).last,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
