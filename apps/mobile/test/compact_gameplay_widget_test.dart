import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/tutorial_controller.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/prototype/gameplay_viewport_policy.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';

import 'contextual_tutorial_test.dart' as logic;
import 'contextual_tutorial_widget_test.dart' as tutorial;
import 'journey_progress_test.dart' as proof;
import 'rework_04d_1_test.dart' as previous;
import 'test_store.dart';

Rect rendered(WidgetTester t, String key) => tutorial.renderedRect(t, key);

bool hasBridge(WidgetTester t) => t
    .widgetList<DecoratedBox>(find.byType(DecoratedBox))
    .any(
      (w) =>
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).image?.image ==
              const AssetImage('assets/art/gameplay_final/bridge.webp'),
    );

Future<void> measure(
  WidgetTester t,
  String name,
  HarborSession s,
  GlobalKey root,
) async {
  if (!const bool.fromEnvironment('CAPTURE_CONTEXTUAL_TUTORIALS')) return;
  List<double> rect(String key) {
    final r = rendered(t, key);
    return [r.left, r.top, r.width, r.height];
  }

  final file = File('../../build/rework-04d-2/compact-measurements.json');
  final data = file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
      : <String, dynamic>{};
  data[name] = {
    'arena': rect('dense-arena'),
    'header': rect('gameplay-control-center'),
    'ships': rect('gameplay-berths'),
    'panoramaRendered': hasBridge(t),
    'configuration': s.configuration.id.value,
    'cargo': [
      for (final token in t.widgetList<PhysicalCargoToken>(
        find.byType(PhysicalCargoToken),
      ))
        {
          'id': token.cargo.id.value,
          'layer': token.placement.layer,
          'blocked': token.blocked,
          'rect': rect('arena-${token.cargo.id.value}'),
        },
    ],
  };
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data));
  await tutorial.screenshot(t, root, name, s);
}

({DenseArenaLevel level, HarborSession session}) denseLesson(
  AppSession app,
  ContextualLesson lesson,
) {
  for (final entry in PhysicalContentRouting.campaign().levels) {
    final level = PhysicalContentRouting.journeyLevel(entry.id);
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    for (final area in s.configuration.consequence?.areas ?? const []) {
      s.setInteractionArea(area.id);
      final yard = s.state.transfer.yard;
      final cargo = yard.trains
          .where((train) => area.trainIds.contains(train.id))
          .expand((train) => train.activeWagons)
          .expand((wagon) => wagon.cargo)
          .where((c) => !yard.isFullyOccluded(c.id))
          .toList();
      if (cargo.length < 6 ||
          !cargo.any(
            (c) =>
                s
                    .configuration
                    .initialTransfer
                    .yard
                    .physicalIndex!
                    .geometry
                    .placements[c.id]!
                    .layer >
                0,
          ))
        continue;
      final probe = logic.TutorialHarness(app, s);
      final found = probe.tutorial.cue?.lesson == lesson;
      probe.tutorial.dispose();
      probe.selection.dispose();
      probe.drag.dispose();
      if (found) return (level: level, session: s);
    }
    s.dispose();
  }
  throw StateError('No dense layered production opportunity for ${lesson.id}');
}

void main() {
  test(
    'compact policy uses usable phone viewport and preserves tablets/landscape',
    () {
      for (final size in [
        const Size(320, 568),
        const Size(360, 640),
        const Size(375, 667),
      ]) {
        expect(
          GameplayViewportPolicy(
            MediaQueryData(
              size: size,
              padding: const EdgeInsets.only(top: 24, bottom: 16),
            ),
          ).compact,
          isTrue,
        );
      }
      for (final size in [
        const Size(393, 852),
        const Size(430, 932),
        const Size(768, 1024),
        const Size(1024, 768),
        const Size(667, 375),
      ]) {
        for (final scale in [1.0, 2.0]) {
          expect(
            GameplayViewportPolicy(
              MediaQueryData(
                size: size,
                padding: const EdgeInsets.only(top: 24, bottom: 16),
                textScaler: TextScaler.linear(scale),
              ),
            ).compact,
            isFalse,
          );
        }
      }
      expect(
        GameplayViewportPolicy(
          const MediaQueryData(
            size: Size(390, 750),
            padding: EdgeInsets.only(top: 50, bottom: 40),
          ),
        ).compact,
        isTrue,
      );
      expect(
        GameplayViewportPolicy(const MediaQueryData(size: Size(390, 750)))
            .compact,
        isFalse,
      );
      expect(
        GameplayViewportPolicy(
          const MediaQueryData(
            size: Size(390, 750),
            padding: EdgeInsets.only(top: 24, bottom: 16),
            textScaler: TextScaler.linear(2),
          ),
        ).compact,
        isTrue,
      );
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(375, 667),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(1024, 768),
  ]) {
    testWidgets('compact passive real gameplay $size', (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      for (final lesson in ContextualLesson.values)
        await app.recordContextualTutorial(lesson.id, TutorialStatus.completed);
      final dense = size.width == 393 || size.width >= 600
          ? null
          : previous.denseProduction();
      final level = PhysicalContentRouting.journeyLevel(
        dense?.config.id ?? PhysicalContentRouting.campaign().startLevelId,
      );
      final s = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(s.dispose);
      if (dense != null) s.setInteractionArea(dense.area);
      final root = GlobalKey();
      await tutorial.mountTutorial(t, app, level, s, size: size, root: root);
      expect(hasBridge(t), size.height >= 740 || size.width >= 600);
      expect(
        find.byKey(const ValueKey('contextual-tutorial-card')),
        findsNothing,
      );
      for (final key in [
        'compact-harbor-summary',
        'dense-pause',
        'gameplay-settings',
        'gameplay-undo-control',
        'gameplay-cargo-picker',
      ]) {
        final button = find.byKey(ValueKey(key));
        expect(button.hitTestable(), findsOneWidget);
      }
      expect(
        t.widgetList<PhysicalCargoToken>(find.byType(PhysicalCargoToken)),
        isNotEmpty,
      );
      await measure(t, 'compact-${size.width.toInt()}', s, root);
      final before = s.state;
      await t.tap(find.byKey(const ValueKey('compact-harbor-summary')));
      await t.pumpAndSettle();
      expect(find.byType(PopupMenuItem<int>), findsWidgets);
      expect(s.state, same(before));
      await t.tapAt(const Offset(1, 1));
      await t.pumpAndSettle();
      expect(find.byType(PopupMenuItem<int>), findsNothing);
      await t.tap(find.byKey(const ValueKey('dense-pause')));
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.paused);
      await t.tap(find.byKey(const ValueKey('dense-resume')));
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.active);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
  for (final lesson in [
    ContextualLesson.shipping,
    ContextualLesson.transfer,
    ContextualLesson.balance,
    ContextualLesson.storage,
  ]) {
    for (final language in ['tr', 'en']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('compact dense layered ${lesson.id} $language/$scale', (
          t,
        ) async {
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          await logic.focusLesson(app, lesson);
          final scene = denseLesson(app, lesson), s = scene.session;
          addTearDown(s.dispose);
          final probe = logic.TutorialHarness(app, s);
          final id = probe.tutorial.cue!.cargoId!;
          probe.tutorial.dispose();
          probe.selection.dispose();
          probe.drag.dispose();
          final root = GlobalKey();
          await tutorial.mountTutorial(
            t,
            app,
            scene.level,
            s,
            size: const Size(320, 568),
            language: language,
            scale: scale,
            root: root,
          );
          tutorial.verifyProtected(t);
          final tokens = t.widgetList<PhysicalCargoToken>(
            find.byType(PhysicalCargoToken),
          );
          expect(tokens.length, greaterThanOrEqualTo(6));
          expect(tokens.any((w) => w.placement.layer > 0), isTrue);
          expect(hasBridge(t), isFalse);
          final cargo = find.byKey(ValueKey('arena-${id.value}'));
          expect(cargo.hitTestable(), findsOneWidget);
          expect(
            rendered(
              t,
              'contextual-tutorial-card',
            ).overlaps(rendered(t, 'arena-${id.value}')),
            isFalse,
          );
          if (lesson == ContextualLesson.shipping && language == 'tr') {
            await measure(
              t,
              'compact-dense-${lesson.id}-${scale.toInt()}x',
              s,
              root,
            );
          }
          await t.tap(cargo);
          await t.pumpAndSettle();
          if (lesson == ContextualLesson.shipping &&
              app.contextualTutorials['T02']?.completedOnce == true) {
            // A single eligible automatic route is a real completed shipment,
            // not a selected-but-unmoved state in which the card should remain.
            expect(s.lastResult?.isApplied, isTrue);
            expect(
              s.lastResult!.events.any(
                (e) => e.kind == GameEventKind.cargoMoved && e.subjectId == id,
              ),
              isTrue,
            );
            expect(
              find.byKey(const ValueKey('contextual-tutorial-card')),
              findsNothing,
            );
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox());
            return;
          }
          if (lesson == ContextualLesson.transfer) {
            final target =
                'consequence-transfer-${s.select(id)!.options.areaTargets.first.pointId.value}';
            await t.ensureVisible(find.byKey(ValueKey(target)));
            await t.pumpAndSettle();
          }
          tutorial.verifyProtected(t);
          final card = rendered(t, 'contextual-tutorial-card');
          expect(card.overlaps(rendered(t, 'arena-${id.value}')), isFalse);
          for (final key in ['contextual-skip', 'contextual-close']) {
            final button = find.byKey(ValueKey(key));
            expect(button.hitTestable(), findsOneWidget);
            expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(44));
          }
          if (language == 'tr')
            await measure(
              t,
              'compact-dense-${lesson.id}-${scale.toInt()}x',
              s,
              root,
            );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
