import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';

import 'contextual_tutorial_widget_test.dart' as render;
import 'journey_progress_test.dart' as owner;
import 'physical_advanced_dynamic_campaign_test.dart' as certified;
import 'rework_06b_mechanics_test.dart' as reproduction;
import 'rework_06b_visual_test.dart' as visual;
import 'test_store.dart';

void main() {
  testWidgets(
    'Legacy stranded save warns before its final real transformation',
    (t) async {
      final replay = reproduction.productionReproduction(2);
      final commands = replay['commands'] as List<Map<String, Object?>>;
      final session = HarborSession(
        configuration: reproduction.productionWave(2).configuration,
        firstSessionId: EntityId('06b-2'),
        clock: owner.FakeClock(),
        autoTick: false,
      );
      addTearDown(session.dispose);
      for (final data in commands.take(commands.length - 1)) {
        certified.execute(session, certified.rebase(data, session.state));
      }
      final command =
          certified.rebase(commands.last, session.state) as TransformCargo;
      if (command.areaId != null) session.setInteractionArea(command.areaId!);
      final store = TestStore(), app = await owner.owner(store);
      addTearDown(app.dispose);
      for (var i = 1; i <= 10; i++) {
        await app.recordContextualTutorial(
          'T${i.toString().padLeft(2, '0')}',
          TutorialStatus.completed,
        );
      }
      final level = PhysicalContentRouting.journeyLevel(
        PhysicalContentRouting.campaign().levels[1].id,
      );
      final root = GlobalKey();
      await render.mountTutorial(t, app, level, session, root: root);
      final before = jsonEncode(canonicalGameState(session.state)),
          saved = store.value;
      Future<void> tap(String key) async {
        final f = find.byKey(ValueKey(key));
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('open-transformation');
      await tap('recipe-${command.recipeId.value}');
      for (final id in command.sources.keys)
        await tap('transform-input-${id.value}');
      await tap('transform-confirm');
      expect(
        find.byKey(const ValueKey('transformation-source-warning')),
        findsOneWidget,
      );
      await visual.png(t, root, 'legacy-warning-before-final-transform-393');
      await tap('transformation-warning-cancel');
      expect(jsonEncode(canonicalGameState(session.state)), before);
      expect(store.value, saved);
      expect(session.state.status, GameSessionStatus.active);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final size in [const Size(320, 568), const Size(393, 852)]) {
    testWidgets('Raw-source warning cancels without a command at $size', (
      t,
    ) async {
      final store = TestStore();
      final app = await owner.owner(store);
      addTearDown(app.dispose);
      for (var i = 1; i <= 10; i++) {
        await app.recordContextualTutorial(
          'T${i.toString().padLeft(2, '0')}',
          TutorialStatus.completed,
        );
      }
      final wave = reproduction.productionWave(2);
      final session = HarborSession(
        configuration: wave.configuration,
        clock: owner.FakeClock(),
        firstSessionId: EntityId('06b-warning'),
        autoTick: false,
      );
      addTearDown(session.dispose);
      late TransformCargo transform;
      for (final step in wave.physicalCertificate!.steps) {
        final command = certified.rebase(step['command'] as Map, session.state);
        final splitReady = const GameQueries()
            .transformations(session.state)
            .choices
            .any(
              (c) =>
                  session.configuration.transformation!
                      .recipeById(c.recipeId)!
                      .kind ==
                  TransformationKind.split,
            );
        if (command is TransformCargo && splitReady) {
          transform = command;
          break;
        }
        certified.execute(session, command);
      }
      final split = const GameQueries()
          .transformations(session.state)
          .choices
          .firstWhere(
            (c) =>
                session.configuration.transformation!
                    .recipeById(c.recipeId)!
                    .kind ==
                TransformationKind.split,
          );
      final id = split.sources.keys.single;
      final source = session.state.transfer.locate(id)!;
      final area = session.configuration
          .transfersFor(session.state)
          .sourceAreas(session.state.transfer, source)
          .first;
      session.setInteractionArea(area.id);
      final level = PhysicalContentRouting.journeyLevel(
        PhysicalContentRouting.campaign().levels[1].id,
      );
      final root = GlobalKey();
      await render.mountTutorial(
        t,
        app,
        level,
        session,
        size: size,
        root: root,
      );
      final state = jsonEncode(canonicalGameState(session.state)),
          saved = store.value;
      await visual.png(t, root, 'transform-before-${size.width.toInt()}');
      await t.tap(find.byKey(ValueKey('arena-${id.value}')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('dense-storage')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('transformation-source-warning')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await visual.png(t, root, 'raw-source-warning-${size.width.toInt()}');
      await t.tap(find.byKey(const ValueKey('transformation-warning-cancel')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('transformation-source-warning')),
        findsNothing,
      );
      expect(jsonEncode(canonicalGameState(session.state)), state);
      expect(store.value, saved);
      // The very same state retains a real, legal transformation and output.
      if (transform.areaId != null)
        session.setInteractionArea(transform.areaId!);
      owner.apply(session, session.transform(transform));
      await t.pumpAndSettle();
      expect(session.state.status, GameSessionStatus.active);
      expect(session.state.transfer.transformation!.outputs, isNotEmpty);
      expect(
        const GameQueries().legalMoves(session.state).count,
        greaterThan(0),
      );
      await visual.png(t, root, 'transform-after-legal-${size.width.toInt()}');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
