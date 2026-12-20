import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';

import 'contextual_tutorial_widget_test.dart' as render;
import 'journey_progress_test.dart' as owner;
import 'test_store.dart';

const capture06b = bool.fromEnvironment('CAPTURE_06B');
const baseline06a = bool.fromEnvironment('CAPTURE_06A_BASELINE');
const evidenceRoot = String.fromEnvironment(
  'CAPTURE_06B_OUTPUT',
  defaultValue: '../../build/rework-06b',
);

Rect globalRect(WidgetTester t, Finder finder) {
  final box = t.renderObject<RenderBox>(finder);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

Future<void> png(WidgetTester t, GlobalKey root, String name) async {
  if (!capture06b && !baseline06a) return;
  await t.runAsync(() async {
    final providers = {
      ...t.widgetList<Image>(find.byType(Image)).map((w) => w.image),
      for (final box in t.widgetList<DecoratedBox>(find.byType(DecoratedBox)))
        if (box.decoration case BoxDecoration(image: final image?)) image.image,
    };
    for (final provider in providers) {
      await precacheImage(provider, root.currentContext!);
    }
  });
  await t.pump();
  await t.runAsync(() async {
    final image =
        await (root.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(
      '$evidenceRoot/${baseline06a ? 'baseline-06a' : 'screenshots'}/$name.png',
    );
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  final cases = <(int, Size, String, double)>[
    (1, const Size(320, 568), 'tr', 1),
    (25, const Size(360, 640), 'tr', 1),
    (3, const Size(375, 667), 'tr', 1),
    (7, const Size(390, 844), 'tr', 1),
    for (final level in [1, 2, 3, 7, 10, 13, 23, 25])
      (level, const Size(393, 852), 'tr', 1),
    (25, const Size(430, 932), 'tr', 1),
    for (final language in ['tr', 'en'])
      (25, const Size(320, 568), language, 2),
    (2, const Size(375, 667), 'en', 2),
  ];
  for (final (number, size, language, scale) in cases) {
    if (baseline06a && !(size.width == 393 && (number == 1 || number == 25)))
      continue;
    final name =
        'journey-${number.toString().padLeft(2, '0')}-${size.width.toInt()}x${size.height.toInt()}-$language-${scale.toInt()}x';
    testWidgets('06B real scene $name', (t) async {
      final app = await owner.owner(TestStore());
      addTearDown(app.dispose);
      for (var i = 1; i <= 10; i++) {
        await app.recordContextualTutorial(
          'T${i.toString().padLeft(2, '0')}',
          TutorialStatus.completed,
        );
      }
      final entry = PhysicalContentRouting.campaign().levels[number - 1];
      final level = PhysicalContentRouting.journeyLevel(entry.id);
      final session = HarborSession(
        configuration: level.configuration,
        firstSessionId: EntityId('visual-06b-$number'),
        autoTick: false,
      );
      addTearDown(session.dispose);
      if (number == 25) {
        final areas = session.configuration.consequence?.areas ?? [];
        if (areas.isNotEmpty) {
          int count(CargoArea a) => level
              .configuration
              .initialTransfer
              .yard
              .trains
              .where((tr) => a.trainIds.contains(tr.id))
              .expand((tr) => tr.activeWagons)
              .fold(0, (n, w) => n + w.cargo.length);
          final ranked = areas.toList()
            ..sort((a, b) => count(b).compareTo(count(a)));
          session.setInteractionArea(ranked.first.id);
        }
      }
      final before = jsonEncode(canonicalGameState(session.state));
      final root = GlobalKey();
      await render.mountTutorial(
        t,
        app,
        level,
        session,
        size: size,
        language: language,
        scale: scale,
        root: root,
      );
      expect(t.takeException(), isNull);
      final arena = globalRect(t, find.byKey(const ValueKey('dense-arena')));
      expect(arena.width, greaterThan(200));
      expect(arena.height, greaterThan(100));
      expect(
        find.byKey(const ValueKey('gameplay-cargo-picker')).hitTestable(),
        findsOneWidget,
      );
      final cargo = <Map<String, Object?>>[];
      for (final element in find.byType(PhysicalCargoToken).evaluate()) {
        final widget = element.widget as PhysicalCargoToken;
        final rect = globalRect(t, find.byWidget(widget));
        cargo.add({
          'id': widget.cargo.id.value,
          'units': widget.cargo.capacityUnits,
          'layer': widget.placement.layer,
          'rect': [rect.left, rect.top, rect.width, rect.height],
        });
        if (!baseline06a && number == 1 && size.width == 393) {
          expect(rect.width, lessThanOrEqualTo(size.width * .15));
        }
      }
      expect(cargo, isNotEmpty);
      expect(jsonEncode(canonicalGameState(session.state)), before);
      if (capture06b || baseline06a) {
        List<double>? rect(String key) {
          final finder = find.byKey(ValueKey(key));
          if (finder.evaluate().isEmpty) return null;
          final value = globalRect(t, finder);
          return [value.left, value.top, value.width, value.height];
        }

        final file = File(
          '$evidenceRoot/measurements-${baseline06a ? '06a' : '06b'}.json',
        );
        final data = file.existsSync()
            ? jsonDecode(file.readAsStringSync()) as Map
            : <String, Object?>{};
        data[name] = {
          'configuration': session.configuration.id.value,
          'canonicalState': before,
          'screen': [size.width, size.height],
          'arena': [arena.left, arena.top, arena.width, arena.height],
          'arenaScreenFraction':
              arena.width * arena.height / (size.width * size.height),
          'upperInterfaceHeight': arena.top - 24,
          'lowerInterfaceHeight': size.height - 16 - arena.bottom,
          'header': rect('gameplay-control-center'),
          'ships': rect('gameplay-berths'),
          'footerUndo': rect('gameplay-undo-control'),
          'footerPicker': rect('gameplay-cargo-picker'),
          'area': session.interactionAreaId?.value,
          'cargo': cargo,
        };
        file.parent.createSync(recursive: true);
        file.writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(data),
        );
      }
      await png(t, root, name);
      await t.pumpWidget(const SizedBox());
    });
  }
}
