// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_map.dart';
import 'package:mobile/presentation/journey/journey_map_layout.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void expectCovered(Size viewport, Size scene, Matrix4 transform) {
  final inverse = Matrix4.inverted(transform);
  for (final corner in [
    Offset.zero,
    Offset(viewport.width, 0),
    Offset(0, viewport.height),
    viewport.bottomRight(Offset.zero),
  ]) {
    final source = MatrixUtils.transformPoint(inverse, corner);
    expect(source.dx, inInclusiveRange(-.00001, scene.width + .00001));
    expect(source.dy, inInclusiveRange(-.00001, scene.height + .00001));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('summary number reveals its matching real section card', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final region = journeyRegions.first;
    final location = region.locations[5];
    await journey.mount(
      t,
      app,
      proof.FakeClock(),
      home: JourneyRegionLevelsScreen(region: region),
    );
    await journey.mapsReady(t);
    await t.tap(find.byKey(ValueKey('journey-map-number-${location.id}')));
    await t.pumpAndSettle();
    final campaign = PhysicalContentRouting.campaign();
    final level = JourneyRegionProgress(
      region,
      campaign,
      app.journeyProgress(campaign),
    ).levelFor(location);
    expect(
      find
          .byKey(ValueKey(level?.id.value ?? 'planned-${location.id}'))
          .hitTestable(),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('all 18 locators focus the region inside their bounded window', (
    t,
  ) async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    for (final region in journeyRegions) {
      for (final width in [328.0, 361.0]) {
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                height: 130,
                child: JourneyGeographicMap(
                  region: region,
                  tr: true,
                  world: true,
                ),
              ),
            ),
          ),
        );
        await journey.mapsReady(t);
        final frame = t.getRect(
          find.byKey(const ValueKey('journey-map-viewport')),
        );
        final focus = t.getRect(
          find.byKey(const ValueKey('journey-map-world-focus')),
        );
        expect(
          frame.inflate(.01).contains(focus.topLeft),
          isTrue,
          reason: region.id,
        );
        expect(
          frame.inflate(.01).contains(focus.bottomRight),
          isTrue,
          reason: region.id,
        );
        expect(
          focus.width / frame.width > .69 || focus.height / frame.height > .69,
          isTrue,
          reason: 'The locator must actually focus ${region.id}.',
        );
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(const SizedBox());
  });
  test(
    'all 18 regions fit routes and every catalog number without overlap',
    () async {
      for (final region in journeyRegions) {
        final routes = await JourneyMapGeometry.load(
          'assets/maps/${region.id}.jrt',
        );
        final normalized = <JourneyLocation, Offset>{
          for (final location in region.locations)
            location: (() {
              final (x, y) = region.projectOnMap(
                location.latitude,
                location.longitude,
              );
              return Offset(x, y);
            })(),
        };
        var extent = routes.path.getBounds();
        for (final point in normalized.values) {
          extent = extent.expandToInclude(Rect.fromPoints(point, point));
        }
        for (final width in [328.0, 361.0]) {
          for (final compact in [false, true]) {
            final viewport = Size(
              width,
              compact
                  ? 138
                  : (width / region.mapAspectRatio + 42).clamp(160.0, 390.0) -
                        38,
            );
            final camera = JourneyMapCamera.fitted(
              viewport: viewport,
              aspectRatio: region.mapAspectRatio,
              extent: extent,
            );
            final rect = camera.geographicRect;
            expect(
              rect.width / rect.height,
              closeTo(region.mapAspectRatio, 1e-8),
            );
            Offset project(Offset p) => Offset(
              rect.left + p.dx * rect.width,
              rect.top + p.dy * rect.height,
            );
            final points = {
              for (final e in normalized.entries) e.key: project(e.value),
            };
            final layout = JourneyMapAnnotations(
              viewport: viewport,
              points: points,
              compact: compact,
              selectedId: region.locations.first.id,
              routes: [
                for (final (a, b) in routes.segments) (project(a), project(b)),
              ],
            );
            expect(
              layout.badges.keys.toSet(),
              region.locations.toSet(),
              reason: '${region.id} $viewport $compact',
            );
            final entries = layout.badges.entries.toList();
            for (var i = 0; i < entries.length; i++) {
              final badge = Rect.fromCircle(
                center: entries[i].value,
                radius: layout.diameter / 2,
              );
              expect((Offset.zero & viewport).contains(badge.topLeft), isTrue);
              expect(
                (Offset.zero & viewport).contains(badge.bottomRight),
                isTrue,
              );
              for (var j = i + 1; j < entries.length; j++) {
                expect(
                  (entries[i].value - entries[j].value).distance,
                  greaterThanOrEqualTo(layout.diameter + 2.99),
                  reason: region.id,
                );
              }
              layout.addLabel(entries[i].key, const Size(80, 22));
            }
            for (final label in layout.labels.values) {
              expect(
                layout.routes.any(
                  (s) => JourneyMapAnnotations.segmentIntersects(
                    label,
                    s.$1,
                    s.$2,
                  ),
                ),
                isFalse,
              );
              for (final center in layout.badges.values) {
                expect(
                  label.overlaps(
                    Rect.fromCircle(
                      center: center,
                      radius: layout.diameter / 2,
                    ),
                  ),
                  isFalse,
                );
              }
            }
            for (final scale in [1.0, 2.0, 8.0]) {
              expectCovered(
                viewport,
                camera.scene,
                camera.centered(scale: scale),
              );
            }
          }
        }
      }
    },
  );

  test('cover camera bounds never reveal a source edge at any zoom or pan', () {
    for (final viewport in [
      const Size(304, 138),
      const Size(337, 200),
      const Size(520, 138),
    ]) {
      for (final aspect in [1.0, 1.24, 1.75, 2.12]) {
        final camera = JourneyMapCamera(
          viewport: viewport,
          aspectRatio: aspect,
        );
        expect(camera.scene.aspectRatio, closeTo(aspect, .000001));
        for (final scale in [.1, 1.0, 1.12, 3.0, 8.0, 100.0]) {
          for (final offset in [
            const Offset(99999, 99999),
            const Offset(-99999, -99999),
            const Offset(200, -500),
          ]) {
            final matrix = camera.clamp(
              Matrix4.identity()
                ..translateByDouble(offset.dx, offset.dy, 0, 1)
                ..scaleByDouble(scale, scale, 1, 1),
            );
            expect(matrix.getMaxScaleOnAxis(), inInclusiveRange(1, 8));
            expectCovered(viewport, camera.scene, matrix);
          }
        }
      }
    }
  });

  test(
    'camera centers on real map coordinates without stretching geography',
    () {
      final camera = JourneyMapCamera(
        viewport: const Size(320, 180),
        aspectRatio: 1.75,
      );
      final region = journeyRegions.first;
      final location = region.locations.first;
      final (x, y) = region.projectOnMap(location.latitude, location.longitude);
      final matrix = camera.centered(scale: 2, focus: Offset(x, y));
      final source = Offset(x * camera.scene.width, y * camera.scene.height);
      final painted = MatrixUtils.transformPoint(matrix, source);
      expectCovered(camera.viewport, camera.scene, matrix);
      expect(
        MatrixUtils.transformPoint(Matrix4.inverted(matrix), painted).dx,
        closeTo(source.dx, .000001),
      );
      expect(matrix.storage[0], matrix.storage[5]);
    },
  );

  for (final compact in [false, true]) {
    testWidgets(
      'map window clamps gestures/buttons and summary hides names $compact',
      (t) async {
        JourneyLocation? tapped;
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 328,
                height: compact ? 176 : 232,
                child: JourneyGeographicMap(
                  region: journeyRegions.first,
                  tr: true,
                  compact: compact,
                  onLocationSelected: (location) => tapped = location,
                ),
              ),
            ),
          ),
        );
        await journey.mapsReady(t);
        final finder = find.byKey(const ValueKey('journey-map-viewport'));
        InteractiveViewer viewer() => t.widget<InteractiveViewer>(finder);
        final initial = viewer().transformationController!.value.clone();
        void covered() => expectCovered(
          t.getSize(finder),
          t.getSize(find.byWidget(viewer().child!)),
          viewer().transformationController!.value,
        );
        covered();
        if (compact) {
          final text = t
              .widgetList<Text>(
                find.descendant(
                  of: find.byType(JourneyGeographicMap),
                  matching: find.byType(Text),
                ),
              )
              .map((w) => w.data ?? '');
          expect(text, isNotEmpty);
          expect(
            text.every((s) => RegExp(r'^(\d+|\+)$').hasMatch(s)),
            isTrue,
            reason: 'The summary map must contain only marker text.',
          );
        } else {
          expect(initial.getMaxScaleOnAxis(), 1);
          // Dense initial views may suppress names; markers remain complete.
          // Text label placement is tested against numbers/routes above.
        }
        final pin = find.byKey(
          ValueKey(
            'journey-map-pin-${journeyRegions.first.locations.first.id}',
          ),
        );
        final first = journeyRegions.first.locations.first;
        final (x, y) = journeyRegions.first.projectOnMap(
          first.latitude,
          first.longitude,
        );
        final tile = t.widget<Positioned>(
          find.byKey(const ValueKey('journey-map-source-tile')),
        );
        final geographicRect = Rect.fromLTWH(
          tile.left!,
          tile.top!,
          tile.width!,
          tile.height!,
        );
        final expected =
            t.getTopLeft(finder) +
            MatrixUtils.transformPoint(
              initial,
              Offset(
                geographicRect.left + x * geographicRect.width,
                geographicRect.top + y * geographicRect.height,
              ),
            );
        // RenderTransform's own layout box is not its painted child bounds.
        final dot = find
            .descendant(of: pin, matching: find.byType(Container))
            .first;
        expect((t.getCenter(dot) - expected).distance, lessThanOrEqualTo(85));
        // Every number has its own geographic identity, including planned ports.
        for (final location in journeyRegions.first.locations) {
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
          final frame = t.getRect(finder);
          final badge = t.getRect(number);
          expect(frame.contains(badge.topLeft), isTrue);
          expect(frame.contains(badge.bottomRight), isTrue);
          await t.tap(number);
          await t.pump();
          expect(
            tapped?.id,
            location.id,
            reason: 'Number ${location.displayOrder} must select its own card.',
          );
        }
        for (var i = 0; i < 10; i++) {
          await t.tap(find.byKey(const ValueKey('journey-map-zoom-in')));
          await t.pump();
          covered();
        }
        expect(viewer().transformationController!.value.getMaxScaleOnAxis(), 8);
        await t.tap(find.byKey(const ValueKey('journey-map-pan')));
        await t.pump();
        for (final delta in [
          const Offset(3000, 3000),
          const Offset(-6000, -6000),
          const Offset(6000, -6000),
        ]) {
          await t.drag(finder, delta);
          await t.pumpAndSettle();
          covered();
        }
        viewer().transformationController!.value = Matrix4.identity()
          ..translateByDouble(1000000, -1000000, 0, 1)
          ..scaleByDouble(100, 100, 1, 1);
        await t.pump();
        covered();
        for (var i = 0; i < 10; i++) {
          await t.tap(find.byKey(const ValueKey('journey-map-zoom-out')));
          await t.pump();
          covered();
        }
        await t.tap(find.byKey(const ValueKey('journey-map-reset')));
        await t.pumpAndSettle();
        covered();
        final reset = viewer().transformationController!.value.storage;
        for (var i = 0; i < 16; i++)
          expect(reset[i], closeTo(initial.storage[i], .000001));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
