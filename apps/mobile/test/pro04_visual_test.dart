import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/journey_campaign.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as journey;
import 'test_store.dart';

void main() {
  test(
    'Authored hard yard is narrower relative to its depth and more dense',
    () {
      final easy = DenseArenaExamples.build(ArenaExample.simple);
      final medium = DenseArenaExamples.build(ArenaExample.medium);
      final hard = DenseArenaExamples.build(ArenaExample.hard);
      expect(easy.layout.placements.length, 12);
      expect(medium.layout.placements.length, 24);
      expect(hard.layout.placements.length, 36);
      expect(hard.layout.size.width, lessThan(medium.layout.size.width));
      expect(
        hard.layout.size.width / hard.layout.size.height,
        lessThan(medium.layout.size.width / medium.layout.size.height),
      );
      expect(hard.layout.placements.any((p) => p.rotation.swapsAxes), isTrue);
    },
  );

  test('Arrival is a presentation gate, not a move or a Core command', () {
    final level = DenseArenaExamples.build(ArenaExample.simple);
    final session = HarborSession(configuration: level.configuration);
    addTearDown(session.dispose);
    final before = session.state;
    expect(session.beginPresentationIntro(), isTrue);
    expect(session.canInteract, isFalse);
    expect(session.select(level.walkthrough.first.$1), isNull);
    expect(session.state, same(before));
    session.finishPresentationIntro();
    expect(session.canInteract, isTrue);
    expect(session.state, same(before));
  });

  test('Timed Journey intro does not consume active time', () {
    final clock = proof.FakeClock();
    final config = JourneyDevelopmentCampaign.level(EntityId('dense-simple'))
        .configuration;
    final session = HarborSession(
      configuration: config,
      clock: clock,
      autoTick: false,
    );
    addTearDown(session.dispose);
    expect(session.beginPresentationIntro(), isTrue);
    clock.now = 1100;
    session.pulseTime();
    expect(session.state.activeElapsedMilliseconds, 0);
    session.finishPresentationIntro();
    clock.now = 1600;
    session.pulseTime();
    expect(session.state.activeElapsedMilliseconds, 500);
  });

  testWidgets(
    'Later content can be browsed but its locked level cannot start',
    (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final campaign = PhysicalContentRouting.campaign();
      final progress = app.journeyProgress(campaign);
      final firstPort = campaign.ports.first;
      final laterPort = campaign.ports[1];
      final first = campaign.levelsInPort(firstPort.id).first;
      final later = campaign.levelsInPort(laterPort.id).first;
      expect(campaign.unlocked(progress, first.id), isTrue);
      expect(campaign.unlocked(progress, later.id), isFalse);
      final pages = (campaign.levelsInPort(firstPort.id).length + 7) ~/ 8;
      await journey.mount(
        t,
        app,
        proof.FakeClock(),
        home: JourneyLevelsScreen(port: firstPort),
      );
      Future<void> browse(String key) async {
        final control = find.byKey(ValueKey(key));
        await t.ensureVisible(control);
        await t.pumpAndSettle();
        expect(t.widget<TextButton>(control).onPressed, isNotNull);
        await t.tap(control);
        await t.pumpAndSettle();
      }

      Finder actionFor(String id) => find.descendant(
        of: find.byKey(ValueKey(id)),
        matching: find.byType(FilledButton),
      );
      for (var page = 0; page < pages; page++) {
        await browse('pro04-port-next');
      }
      final locked = actionFor(later.id.value);
      expect(t.widget<FilledButton>(locked).onPressed, isNull);
      await t.ensureVisible(locked);
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(locked));
      await t.pumpAndSettle();
      expect(find.byType(JourneyLevelsScreen), findsOneWidget);
      expect(app.journeyProgress(campaign).records, isEmpty);
      for (var page = 0; page < pages; page++) {
        await browse('pro04-port-previous');
      }
      expect(
        t.widget<FilledButton>(actionFor(first.id.value)).onPressed,
        isNotNull,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  test('Directional sprite hulls exclude transparent corners', () {
    for (final long in [false, true]) {
      for (final vertical in [false, true]) {
        final path = Pro04CargoClipper(
          long: long,
          vertical: vertical,
        ).getClip(const ui.Size(100, 100));
        expect(path.contains(const ui.Offset(50, 50)), isTrue);
        expect(path.contains(ui.Offset.zero), isFalse);
      }
    }
  });

  testWidgets('All 25 PRO-04 sprites decode from the bundle', (tester) async {
    final names = <String>[
      for (final color in ['blue', 'coral', 'gold', 'teal', 'cream'])
        for (final size in ['small', 'long'])
          for (final direction in ['x', 'y'])
            'pro04_cargo_${color}_${size}_$direction',
      for (final color in ['blue', 'coral', 'gold', 'teal'])
        'pro04_boat_$color',
      'pro04_water',
    ];
    expect(names.length, 25);
    await tester.runAsync(() async {
      for (final name in names) {
        final data = await rootBundle.load('assets/art/$name.webp');
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0), reason: name);
          expect(frame.image.height, greaterThan(0), reason: name);
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }
    });
  });
}
