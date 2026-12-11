import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/journey_campaign.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/journey/harbor_information.dart';
import 'package:mobile/presentation/journey/journey_geography.dart';
import 'package:mobile/presentation/journey/journey_map.dart';
import 'package:mobile/presentation/journey/journey_region_screens.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

class _MissingHarborArt extends CachingAssetBundle {
  _MissingHarborArt(this.asset);
  final String asset;
  @override
  Future<ByteData> load(String key) => key == asset
      ? Future.error(FlutterError('Test harbor artwork failure'))
      : rootBundle.load(key);
}

Future<void> captureUx(
  WidgetTester t,
  String name, {
  bool loadImages = true,
}) async {
  if (loadImages) await journey.mapsReady(t);
  await t.runAsync(() async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('journey-test-app-capture')),
    );
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/journey-ux/screens/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

String cardKey(JourneyRegion region, JourneyLocation location, AppSession app) {
  final campaign = PhysicalContentRouting.campaign();
  return JourneyRegionProgress(
        region,
        campaign,
        app.journeyProgress(campaign),
      ).levelFor(location)?.id.value ??
      'planned-${location.id}';
}

void viewport(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'story image error keeps local text, scrolling and back dismissal',
    (t) async {
      viewport(t, const Size(320, 568));
      await journey.fonts(t);
      t.view.padding = const FakeViewPadding(top: 24, bottom: 34);
      addTearDown(t.view.resetPadding);
      final region = journeyRegions.first,
          location = journeyRegions.first.locations.first;
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('journey-test-app-capture'),
          child: DefaultAssetBundle(
            bundle: _MissingHarborArt(location.sceneAsset!),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(fontFamily: 'Roboto'),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showJourneyHarborInformation(
                      context,
                      region,
                      location,
                      true,
                    ),
                    child: const Text('Open story'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Open story'));
        await t.pumpAndSettle();
        final sheet = find.byKey(
          ValueKey('journey-harbor-information-${location.id}'),
        );
        expect(sheet, findsOneWidget);
        expect(find.byIcon(Icons.anchor_rounded), findsOneWidget);
        expect(
          find.text(journeyHarborInformation[location.id]!.didYouKnowTitle!.tr),
          findsOneWidget,
        );
        expect(find.text('Kaynaklar'), findsNothing);
        await t.drag(sheet, const Offset(0, -600));
        await t.pumpAndSettle();
        if (i == 0)
          await captureUx(
            t,
            'information-art-error-scrolled-tr',
            loadImages: false,
          );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(find.text('Open story'), findsOneWidget);
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'ART09 overview and next-chapter shortcut keep the active campaign target',
    (t) async {
      viewport(t, const Size(393, 852));
      await journey.fonts(t);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await journey.mount(t, app, proof.FakeClock(), language: 'tr');
      await journey.mapsReady(t);
      await captureUx(t, 'art09-overview-393x852-tr');
      final last = find.byKey(
        ValueKey('journey-region-${journeyRegions.last.id}'),
      );
      await t.ensureVisible(last);
      await t.pumpAndSettle();
      await captureUx(t, 'art09-last-region-393x852-tr');
      final region = journeyRegions.first,
          campaign = PhysicalContentRouting.campaign();
      final data = JourneyRegionProgress(
        region,
        campaign,
        app.journeyProgress(campaign),
      );
      final next = data.nextPlayable!;
      final location = region.locations.singleWhere(
        (p) => p.id == journeyLevelLocations[next.id.value],
      );
      await journey.mount(
        t,
        app,
        proof.FakeClock(),
        home: JourneyRegionLevelsScreen(region: region),
      );
      await journey.mapsReady(t);
      final jump = find.byKey(const ValueKey('journey-first-playable'));
      await t.ensureVisible(jump);
      await t.tap(jump);
      await t.pumpAndSettle();
      expect(
        find.byKey(ValueKey(cardKey(region, location, app))).hitTestable(),
        findsOneWidget,
      );
      await captureUx(t, 'art11-first-playable-393x852-en');
      await t.tap(find.byKey(const ValueKey('journey-start-next')));
      await t.pumpAndSettle();
      expect(
        t.widget<JourneyPlayScreen>(find.byType(JourneyPlayScreen)).levelId,
        next.id,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('all 332 local harbor scenes decode at the published card size', (
    t,
  ) async {
    await t.runAsync(() async {
      final assets = journeyRegions
          .expand((r) => r.locations)
          .map((p) => p.sceneAsset)
          .toList();
      expect(assets, hasLength(332));
      expect(assets.whereType<String>().toSet(), hasLength(332));
      for (final asset in assets) {
        final bytes = await rootBundle.load(asset!);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 480, reason: asset);
        expect(frame.image.height, 240, reason: asset);
        frame.image.dispose();
        codec.dispose();
      }
    });
  });
  test(
    'all 332 information entries have separate bilingual text and real sources',
    () {
      final locations = journeyRegions.expand((r) => r.locations).toList();
      expect(locations, hasLength(332));
      expect(
        journeyHarborInformation.keys.toSet(),
        locations.map((p) => p.id).toSet(),
      );
      final tr = <String>{}, en = <String>{};
      final factTr = <String>{},
          factEn = <String>{},
          titleTr = <String>{},
          titleEn = <String>{};
      for (final location in locations) {
        final info = journeyHarborInformation[location.id]!;
        expect(info.description.tr.length, greaterThan(50));
        expect(info.description.en.length, greaterThan(50));
        expect(tr.add(info.description.tr), isTrue);
        expect(en.add(info.description.en), isTrue);
        expect(info.didYouKnow, isNotNull);
        expect(info.didYouKnowTitle, isNotNull);
        expect(factTr.add(info.didYouKnow!.tr), isTrue);
        expect(factEn.add(info.didYouKnow!.en), isTrue);
        expect(titleTr.add(info.didYouKnowTitle!.tr), isTrue);
        expect(titleEn.add(info.didYouKnowTitle!.en), isTrue);
        expect(info.didYouKnow!.tr.length, greaterThan(50));
        expect(info.didYouKnow!.en.length, greaterThan(50));
        expect(info.didYouKnowTitle!.tr.trim(), isNotEmpty);
        expect(info.didYouKnowTitle!.en.trim(), isNotEmpty);
        expect(info.sourceIds, isNotEmpty);
        for (final id in info.sourceIds)
          expect(Uri.parse(journeyHarborSources[id]!.url).scheme, 'https');
        expect(journeyCountryNamesTr.containsKey(location.country), isTrue);
      }
    },
  );

  testWidgets('ART10 number opens ART11 at that exact stable location', (
    t,
  ) async {
    viewport(t, const Size(393, 852));
    await journey.fonts(t);
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final region = journeyRegions.first,
        location = journeyRegions.first.locations.singleWhere(
          (p) => p.id == 'wpi-44770',
        );
    await journey.mount(
      t,
      app,
      proof.FakeClock(),
      home: JourneyRegionExplorationScreen(region: region),
    );
    await journey.mapsReady(t);
    final number = find.byKey(ValueKey('journey-map-number-${location.id}'));
    await t.ensureVisible(number);
    await t.tap(number);
    await t.pumpAndSettle();
    await journey.mapsReady(t);
    expect(find.byType(JourneyRegionLevelsScreen), findsOneWidget);
    expect(
      find.byKey(ValueKey(cardKey(region, location, app))).hitTestable(),
      findsOneWidget,
    );
    expect(find.byType(JourneyPlayScreen), findsNothing);
    await captureUx(t, 'art10-to-art11-kusadasi');
    await t.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await t.pumpAndSettle();
    final other = region.locations[2];
    final otherNumber = find.byKey(ValueKey('journey-map-number-${other.id}'));
    await t.ensureVisible(otherNumber);
    await t.tap(otherNumber);
    await t.pumpAndSettle();
    expect(
      find.byKey(ValueKey(cardKey(region, other, app))).hitTestable(),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final compact in [false, true]) {
    testWidgets('only controlled zoom, bounded scale and no drag $compact', (
      t,
    ) async {
      viewport(t, const Size(393, 852));
      await journey.fonts(t);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final region = journeyRegions.first;
      await journey.mount(
        t,
        app,
        proof.FakeClock(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 361,
              height: compact ? 176 : 290,
              child: JourneyGeographicMap(
                region: region,
                tr: true,
                compact: compact,
                selectedLocationId: 'wpi-43420',
              ),
            ),
          ),
        ),
      );
      await journey.mapsReady(t);
      final finder = find.byKey(const ValueKey('journey-map-viewport'));
      InteractiveViewer viewer() => t.widget<InteractiveViewer>(finder);
      final initial = viewer().transformationController!.value.clone();
      expect(viewer().panEnabled, isFalse);
      expect(viewer().scaleEnabled, isFalse);
      expect(find.byKey(const ValueKey('journey-map-pan')), findsNothing);
      expect(find.byKey(const ValueKey('journey-map-reset')), findsNothing);
      await t.drag(finder, const Offset(-80, 40));
      await t.pumpAndSettle();
      expect(viewer().transformationController!.value, initial);
      await t.tap(find.byKey(const ValueKey('journey-map-zoom-in')));
      await t.pumpAndSettle();
      expect(
        viewer().transformationController!.value.getMaxScaleOnAxis(),
        greaterThan(1),
      );
      await captureUx(t, 'zoom-$compact');
      for (var i = 0; i < 12; i++) {
        await t.tap(find.byKey(const ValueKey('journey-map-zoom-in')));
        await t.pump();
      }
      expect(
        viewer().transformationController!.value.getMaxScaleOnAxis(),
        lessThanOrEqualTo(8),
      );
      for (var i = 0; i < 15; i++) {
        await t.tap(find.byKey(const ValueKey('journey-map-zoom-out')));
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(viewer().transformationController!.value, initial);
      for (final p in region.locations)
        expect(
          find.byKey(ValueKey('journey-map-number-${p.id}')),
          findsOneWidget,
        );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'real saved completion remains red when selected and after reload',
    (t) async {
      viewport(t, const Size(393, 852));
      await journey.fonts(t);
      final store = TestStore();
      final owner = await proof.owner(store);
      addTearDown(owner.dispose);
      final campaign = JourneyDevelopmentCampaign.catalog,
          first = JourneyDevelopmentCampaign.catalog.levels.first;
      final controller = JourneyController(
        app: owner,
        campaign: campaign,
        levelId: first.id,
        clock: proof.FakeClock(),
        autoTick: false,
      );
      proof.solve(
        controller.harbor,
        JourneyDevelopmentCampaign.level(first.id),
      );
      await controller.pendingSave;
      expect(controller.saveStatus, JourneySaveStatus.saved);
      controller.dispose();
      final region = journeyRegions.first;
      final id = journeyLevelLocations[first.id.value]!;
      final saved = JourneyRegionProgress(
        region,
        campaign,
        owner.journeyProgress(campaign),
      );
      final nextId = journeyLevelLocations[saved.nextPlayable!.id.value]!;
      final locked = region.locations.firstWhere((p) {
        final level = saved.levelFor(p);
        return level != null && !campaign.unlocked(saved.progress, level.id);
      });
      for (final compact in [false, true]) {
        await journey.mount(
          t,
          owner,
          proof.FakeClock(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 361,
                height: compact ? 176 : 290,
                child: JourneyGeographicMap(
                  region: region,
                  tr: true,
                  compact: compact,
                  selectedLocationId: id,
                  progress: JourneyRegionProgress(
                    region,
                    campaign,
                    owner.journeyProgress(campaign),
                  ),
                ),
              ),
            ),
          ),
        );
        await journey.mapsReady(t);
        final badge = t.widget<Container>(
          find.byKey(ValueKey('journey-map-number-$id')),
        );
        expect(
          (badge.decoration! as BoxDecoration).color,
          const Color(0xFFB7353F),
        );
        Color numberColor(String id) =>
            (t
                        .widget<Container>(
                          find.byKey(ValueKey('journey-map-number-$id')),
                        )
                        .decoration!
                    as BoxDecoration)
                .color!;
        expect(numberColor(nextId), const Color(0xFFF4CD78));
        expect(numberColor(locked.id), const Color(0xF0174356));
        expect(numberColor('wpi-44380'), const Color(0xF0174356));
        await captureUx(t, 'completed-red-$compact');
        await t.pumpWidget(const SizedBox());
      }
      final reopened = AppSession(store: store);
      addTearDown(reopened.dispose);
      await reopened.load();
      await journey.mount(
        t,
        reopened,
        proof.FakeClock(),
        home: Scaffold(
          body: SizedBox(
            height: 290,
            child: JourneyGeographicMap(
              region: region,
              tr: true,
              selectedLocationId: id,
              progress: JourneyRegionProgress(
                region,
                campaign,
                reopened.journeyProgress(campaign),
              ),
            ),
          ),
        ),
      );
      await journey.mapsReady(t);
      expect(
        (t
                    .widget<Container>(
                      find.byKey(ValueKey('journey-map-number-$id')),
                    )
                    .decoration!
                as BoxDecoration)
            .color,
        const Color(0xFFB7353F),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final language in ['tr', 'en']) {
    testWidgets(
      'planned and locked information is readable without launching $language',
      (t) async {
        viewport(t, const Size(320, 568));
        await journey.fonts(t);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final region = journeyRegions.first;
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          language: language,
          home: JourneyRegionLevelsScreen(region: region),
        );
        await journey.mapsReady(t);
        for (final id in ['wpi-44380', 'wpi-44690']) {
          final icon = find.byKey(ValueKey('journey-harbor-info-$id'));
          await t.scrollUntilVisible(
            icon,
            220,
            scrollable: find.byType(Scrollable).last,
          );
          await Scrollable.ensureVisible(t.element(icon), alignment: .5);
          await t.pumpAndSettle();
          expect(icon.hitTestable(), findsOneWidget);
          await t.tap(icon);
          await t.pumpAndSettle();
          expect(
            find.byKey(ValueKey('journey-harbor-information-$id')),
            findsOneWidget,
          );
          expect(
            find.text(
              journeyHarborInformation[id]!.description.resolve(
                language == 'tr',
              ),
            ),
            findsOneWidget,
          );
          expect(find.byType(JourneyPlayScreen), findsNothing);
          expect(
            find.text(language == 'tr' ? 'Kaynaklar' : 'Sources'),
            findsNothing,
          );
          expect(
            find.byKey(ValueKey('journey-harbor-info-image-$id')),
            findsOneWidget,
          );
          if (id == 'wpi-44380') {
            expect(
              find.byKey(const ValueKey('journey-harbor-did-you-know')),
              findsOneWidget,
            );
            expect(
              find.text(
                journeyHarborInformation[id]!.didYouKnow!.resolve(
                  language == 'tr',
                ),
              ),
              findsOneWidget,
            );
          }
          await captureUx(t, 'information-$id-$language');
          await t.ensureVisible(
            find.byKey(const ValueKey('journey-harbor-info-close')),
          );
          await t.tap(find.byKey(const ValueKey('journey-harbor-info-close')));
          await t.pumpAndSettle();
          expect(
            find.byKey(ValueKey('journey-harbor-information-$id')),
            findsNothing,
          );
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final language in ['tr', 'en']) {
    for (final size in [
      const Size(320, 568),
      const Size(800, 360),
      const Size(768, 1024),
    ]) {
      testWidgets('large text $language $size', (t) async {
        viewport(t, size);
        await journey.fonts(t);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final region = journeyRegions.singleWhere((r) => r.id == 'middle_east');
        await journey.mount(
          t,
          app,
          proof.FakeClock(),
          language: language,
          home: JourneyRegionExplorationScreen(region: region),
        );
        await journey.mapsReady(t);
        expect(t.takeException(), isNull);
        await journey.openRegionRoute(t);
        await journey.mapsReady(t);
        final id = region.locations.first.id;
        final icon = find.byKey(ValueKey('journey-harbor-info-$id'));
        await t.scrollUntilVisible(
          icon,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await t.ensureVisible(icon);
        await t.pumpAndSettle();
        await t.tap(icon);
        await t.pumpAndSettle();
        expect(
          find.byKey(ValueKey('journey-harbor-information-$id')),
          findsOneWidget,
        );
        if (size.width == 320) {
          expect(
            t
                .renderObject<RenderBox>(
                  find.byKey(const ValueKey('journey-harbor-info-title')),
                )
                .constraints
                .maxWidth,
            greaterThanOrEqualTo(200),
            reason: 'Large type needs readable title width',
          );
        }
        await captureUx(t, 'large-text-$language-${size.width.toInt()}');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
  const sizes = [
    Size(320, 568),
    Size(360, 640),
    Size(360, 800),
    Size(375, 812),
    Size(393, 852),
    Size(412, 915),
    Size(768, 1024),
    Size(800, 360),
  ];
  for (final region in journeyRegions) {
    for (var i = 0; i < sizes.length; i++) {
      final size = sizes[i], language = i.isEven ? 'tr' : 'en';
      testWidgets('responsive ${region.id} $size $language', (t) async {
        viewport(t, size);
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
        expect(find.byKey(const ValueKey('journey-map-pan')), findsNothing);
        expect(find.byKey(const ValueKey('journey-map-reset')), findsNothing);
        final labels = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith(
                'journey-map-label-',
              ),
        );
        expect(labels, findsNWidgets(3), reason: region.id);
        final title = find.byKey(const ValueKey('journey-route-heading'));
        final chart = find.byKey(const ValueKey('journey-geographic-chart'));
        expect(t.getCenter(title).dx, closeTo(t.getCenter(chart).dx, .5));
        if (size == const Size(360, 800) || size == const Size(393, 852))
          await captureUx(
            t,
            'art10-${region.id}-${size.width.toInt()}x${size.height.toInt()}-$language',
          );
        await journey.openRegionRoute(t);
        await journey.mapsReady(t);
        expect(labels, findsNothing);
        expect(find.byKey(const ValueKey('journey-map-pan')), findsNothing);
        expect(find.byKey(const ValueKey('journey-map-reset')), findsNothing);
        if (size == const Size(360, 800) || size == const Size(393, 852))
          await captureUx(
            t,
            'art11-${region.id}-${size.width.toInt()}x${size.height.toInt()}-$language',
          );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
