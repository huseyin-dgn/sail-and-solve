import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_selection_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/tutorial_controller.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/journey_campaign.dart';
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/development/spatial_arena_levels.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

Future<void> focusLesson(AppSession app, ContextualLesson lesson) async {
  for (final other in ContextualLesson.values) {
    await app.recordContextualTutorial(
      other.id,
      other == lesson ? TutorialStatus.inProgress : TutorialStatus.completed,
    );
  }
}

class TutorialHarness {
  TutorialHarness(this.app, this.session) {
    drag = HarborDragController(session);
    selection = HarborSelectionController(session, drag);
    tutorial = ContextualTutorialController(
      app: app,
      session: session,
      selection: selection,
    );
  }
  final AppSession app;
  final HarborSession session;
  late final HarborDragController drag;
  late final HarborSelectionController selection;
  late final ContextualTutorialController tutorial;
  void dispose() {
    tutorial.dispose();
    selection.dispose();
    drag.dispose();
    session.dispose();
  }
}

void finishMove(HarborSession session, GameCommandResult? result) {
  expect(
    result?.isApplied,
    isTrue,
    reason: '${result?.issue}/${result?.transfer?.issue}',
  );
  if (session.transition case final HarborTransition t)
    session.finishAnimation(t.serial);
}

Future<void> drained() => Future<void>.delayed(Duration.zero);

({DenseArenaLevel level, HarborSession session})? productionUndoScene() {
  for (final entry in PhysicalContentRouting.campaign().levels) {
    final level = PhysicalContentRouting.journeyLevel(entry.id);
    if (level.configuration.undoLimit == 0) continue;
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    for (final area in [
      null,
      ...?s.configuration.consequence?.areas.map((a) => a.id),
    ]) {
      if (area != null) s.setInteractionArea(area);
      for (final cargo in s.view.accessibleCargo) {
        final pick = s.select(cargo.cargoId)!;
        for (final target in pick.options.targets) {
          final result = s.move(
            pick,
            CargoDestination.ship(target.shipId),
            balanceRegion: target.balanceRegions.firstOrNull,
          );
          if (result?.isApplied == true) {
            if (s.transition != null) s.finishAnimation(s.transition!.serial);
            if (s.view.canUndo) return (level: level, session: s);
            break;
          }
        }
      }
    }
    s.dispose();
  }
  return null;
}

({DenseArenaLevel level, HarborSession session}) productionStorageScene() {
  for (final entry in PhysicalContentRouting.campaign().levels) {
    final level = PhysicalContentRouting.journeyLevel(entry.id);
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    for (final area in [
      null,
      ...?s.configuration.consequence?.areas.map((a) => a.id),
    ]) {
      if (area != null) s.setInteractionArea(area);
      if (s.view.accessibleCargo.any((c) {
        final options = HarborSession.queries.selectCargo(
          s.state,
          c.cargoId,
          areaId: s.interactionAreaId,
        );
        return options.decision == CargoMoveDecision.storageConfirmation &&
            options.targets.isEmpty &&
            options.areaTargets.isEmpty;
      }))
        return (level: level, session: s);
    }
    s.dispose();
  }
  throw StateError('No real production depot opportunity');
}

void main() {
  test(
    'audit real production Journey and Endless undo opportunities',
    () async {
      final campaign = PhysicalContentRouting.campaign();
      final counts = <String, int>{};
      for (final entry in campaign.levels) {
        final limit = entry.buildConfiguration().undoLimit.toString();
        counts[limit] = (counts[limit] ?? 0) + 1;
      }
      final endless = PhysicalContentRouting.endless(paidHintLimit: 0);
      final scene = productionUndoScene();
      if (scene != null) {
        expect(scene.session.view.canUndo, isTrue);
        expect(scene.session.undo()?.isApplied, isTrue);
        scene.session.dispose();
      }
      final file = File('../../build/rework-04d-2/production-undo-audit.json');
      await file.parent.create(recursive: true);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'journeyLevels': campaign.levels.length,
          'journeyUndoLimits': counts,
          'journeyRealUndoScene': scene?.level.configuration.id.value,
          'endlessConfiguration': endless.id.value,
          'endlessUndoLimit': endless.undoLimit,
          'artificialRightsAdded': false,
        }),
      );
    },
  );
  test(
    'clock expiry completes an active outcome lesson from its real receipt',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await focusLesson(app, ContextualLesson.outcome);
      final level = JourneyDevelopmentCampaign.level(proof.first);
      final clock = proof.FakeClock();
      final h = TutorialHarness(
        app,
        HarborSession(
          configuration: level.configuration,
          clock: clock,
          autoTick: false,
        ),
      );
      addTearDown(h.dispose);
      final step = level.walkthrough.first;
      finishMove(
        h.session,
        h.session.move(
          h.session.select(step.$1)!,
          CargoDestination.ship(step.$2),
        ),
      );
      expect(h.tutorial.cue?.lesson, ContextualLesson.outcome);
      final player = app.playerProgression.toJson();
      clock.now = level.configuration.timePolicy!.limitMilliseconds! + 1;
      h.session.pulseTime();
      await drained();
      expect(h.session.outcome.kind, GameOutcomeKind.lost);
      expect(app.contextualTutorials['T10']?.completedOnce, isTrue);
      expect(h.tutorial.cue, isNull);
      expect(app.playerProgression.toJson(), player);
    },
  );
  test(
    'a retired shipping target cannot leave its cue or falsely complete it',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await focusLesson(app, ContextualLesson.shipping);
      final h = TutorialHarness(
        app,
        HarborSession(
          configuration: ConsequenceDevelopmentLevel.build(futureMove: false)
              .configuration,
          autoTick: false,
        ),
      );
      addTearDown(h.dispose);
      final old = h.tutorial.cue!;
      final before = h.session.state;
      h.session.setInteractionArea(
        h.session.configuration.consequence!.areas.last.id,
      );
      await drained();
      expect(app.contextualTutorials['T02']?.completedOnce, isNot(true));
      expect(h.tutorial.cue?.targetKey, isNot(old.targetKey));
      expect(h.session.state, same(before));
    },
  );
  test('real move-limit loss completes an active outcome lesson without reward changes', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    await focusLesson(app, ContextualLesson.outcome);
    final level = CargoBalanceDevelopmentLevel.build(
      moveLimit: 2,
      undoLimit: 0,
    );
    final h = TutorialHarness(
      app,
      HarborSession(configuration: level.configuration, autoTick: false),
    );
    addTearDown(h.dispose);
    final player = app.playerProgression.toJson();
    for (final step in level.walkthrough.take(2)) {
      finishMove(
        h.session,
        h.session.move(
          h.session.select(step.$1)!,
          CargoDestination.ship(step.$2),
        ),
      );
    }
    await drained();
    expect(h.session.outcome.kind, GameOutcomeKind.lost);
    expect(h.tutorial.cue, isNull);
    expect(app.contextualTutorials['T10']?.completedOnce, isTrue);
    expect(app.playerProgression.toJson(), player);
  });
  test('owner reset revokes cues without mutating the external game', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final h = TutorialHarness(
      app,
      HarborSession(
        configuration: DenseArenaExamples.build(ArenaExample.simple)
            .configuration,
        autoTick: false,
      ),
    );
    addTearDown(h.dispose);
    final before = h.session.state;
    await app.resetProfile();
    expect(h.tutorial.validOwner, isFalse);
    expect(h.tutorial.cue, isNull);
    expect(h.session.state, same(before));
    expect(app.contextualTutorials, isEmpty);
  });
  test(
    'Journey completion is shared with Endless without an introductory replay',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await app.recordContextualTutorial('T01', TutorialStatus.completed);
      await app.recordContextualTutorial('T02', TutorialStatus.completed);
      final configuration = PhysicalContentRouting.endless(paidHintLimit: 0);
      final h = TutorialHarness(
        app,
        HarborSession(configuration: configuration, autoTick: false),
      );
      addTearDown(h.dispose);
      expect(h.session.state.mode, GameMode.endless);
      expect(h.tutorial.cue?.lesson, isNot(ContextualLesson.selection));
      expect(h.tutorial.cue?.lesson, isNot(ContextualLesson.shipping));
    },
  );
  test('new guest selects real cargo, invalid shipping does not complete, valid does', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final level = DenseArenaExamples.build(ArenaExample.simple);
    final h = TutorialHarness(
      app,
      HarborSession(configuration: level.configuration, autoTick: false),
    );
    addTearDown(h.dispose);
    final before = h.session.state;
    expect(h.tutorial.cue?.lesson, ContextualLesson.selection);
    final id = h.tutorial.cue!.cargoId!;
    expect(h.selection.select(id), isTrue);
    expect(h.session.state, same(before));
    await drained();
    expect(app.contextualTutorials['T01']?.completedOnce, isTrue);
    expect(h.tutorial.cue?.lesson, ContextualLesson.shipping);
    final selected = h.session.select(id)!;
    final invalid = h.session.move(
      selected,
      CargoDestination.ship(EntityId('missing')),
    );
    expect(invalid?.isApplied, isFalse);
    await drained();
    expect(app.contextualTutorials['T02']?.completedOnce, isNot(true));
    finishMove(
      h.session,
      h.session.move(
        h.session.select(id)!,
        CargoDestination.ship(selected.options.targets.first.shipId),
      ),
    );
    await drained();
    expect(app.contextualTutorials['T02']?.completedOnce, isTrue);
    expect(h.tutorial.cue?.lesson, isNot(ContextualLesson.selection));
    expect(h.tutorial.cue?.lesson, isNot(ContextualLesson.shipping));
  });

  test(
    'skip/close, guest reload and existing guide writes preserve shared data',
    () async {
      final store = TestStore();
      final saved = await proof.owner(store);
      addTearDown(saved.dispose);
      final before = saved.playerProgression.toJson();
      final h = TutorialHarness(
        saved,
        HarborSession(
          configuration: DenseArenaExamples.build(ArenaExample.simple)
              .configuration,
          autoTick: false,
        ),
      );
      addTearDown(h.dispose);
      h.tutorial.skipContextual();
      await drained();
      expect(saved.contextualTutorials['T01']?.status, TutorialStatus.skipped);
      h.tutorial.closeContextual();
      await drained();
      expect(h.tutorial.cue, isNull);
      h.session.pause();
      h.session.resume();
      expect(h.tutorial.cue, isNull);
      await saved.startTutorial(TutorialTopic.introduction);
      await saved.advanceTutorial(TutorialTopic.introduction);
      expect(saved.contextualTutorials['T01']?.status, TutorialStatus.skipped);
      expect(saved.playerProgression.toJson(), before);
      final reload = await proof.owner(store);
      addTearDown(reload.dispose);
      expect(reload.contextualTutorials['T01']?.status, TutorialStatus.skipped);
      await reload.recordContextualTutorial('T01', TutorialStatus.inProgress);
      final replay = TutorialHarness(
        reload,
        HarborSession(configuration: h.session.configuration, autoTick: false),
      );
      addTearDown(replay.dispose);
      expect(replay.tutorial.cue?.lesson, ContextualLesson.selection);
    },
  );

  test('failed tutorial writes retry without changing the game or losing the receipt', () async {
    final store = TestStore();
    final saved = await proof.owner(store);
    addTearDown(saved.dispose);
    final h = TutorialHarness(
      saved,
      HarborSession(
        configuration: DenseArenaExamples.build(ArenaExample.simple)
            .configuration,
        autoTick: false,
      ),
    );
    addTearDown(h.dispose);
    store.failWrite = true;
    final before = h.session.state;
    h.selection.select(h.tutorial.cue!.cargoId!);
    await drained();
    expect(h.tutorial.saveFailed, isTrue);
    expect(saved.contextualTutorials['T01']?.completedOnce, isNot(true));
    expect(h.session.state, same(before));
    store.failWrite = false;
    await h.tutorial.retrySave();
    expect(saved.contextualTutorials['T01']?.completedOnce, isTrue);
  });

  test('completed introduction is not forced on an existing player', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    await app.startTutorial(TutorialTopic.introduction);
    for (
      var i = 0;
      i < TutorialDefinition.forTopic(TutorialTopic.introduction).steps.length;
      i++
    ) {
      await app.advanceTutorial(TutorialTopic.introduction);
    }
    final before = app.playerProgression.toJson();
    final h = TutorialHarness(
      app,
      HarborSession(
        configuration: DenseArenaExamples.build(ArenaExample.simple)
            .configuration,
        autoTick: false,
      ),
    );
    addTearDown(h.dispose);
    expect(h.tutorial.cue?.lesson, isNot(ContextualLesson.selection));
    expect(app.playerProgression.toJson(), before);
  });

  test(
    'pause, restart and disposal never dispose the external live session',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final s = HarborSession(
        configuration: DenseArenaExamples.build(ArenaExample.simple)
            .configuration,
        autoTick: false,
      );
      final h = TutorialHarness(app, s);
      addTearDown(h.dispose);
      s.pause();
      expect(h.tutorial.cue, isNull);
      s.resume();
      expect(h.tutorial.cue?.lesson, ContextualLesson.selection);
      s.restart();
      expect(h.tutorial.cue?.lesson, ContextualLesson.selection);
      final temporary = ContextualTutorialController(
        app: app,
        session: s,
        selection: h.selection,
      );
      temporary.dispose();
      s.pause();
      s.resume();
      expect(s.canInteract, isTrue);
    },
  );

  for (final lesson in ContextualLesson.values.skip(2)) {
    test('${lesson.id} completes only on its real mechanic receipt', () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await focusLesson(app, lesson);
      final storage = lesson == ContextualLesson.storage
          ? productionStorageScene()
          : null;
      final level =
          storage?.level ??
          switch (lesson) {
            ContextualLesson.layers => SpatialArenaExamples.build(
              SpatialArenaExample.normal,
            ),
            ContextualLesson.balance => CargoBalanceDevelopmentLevel.build(),
            ContextualLesson.transfer => ConsequenceDevelopmentLevel.build(
              futureMove: false,
            ),
            ContextualLesson.linked => LinkedCargoDevelopmentLevel.build(
              futureMove: false,
            ),
            ContextualLesson.future => FutureMoveDevelopmentLevel.build(),
            _ => DenseArenaExamples.build(ArenaExample.medium),
          };
      final s =
          storage?.session ??
          HarborSession(configuration: level.configuration, autoTick: false);
      if (lesson == ContextualLesson.future ||
          lesson == ContextualLesson.undo ||
          lesson == ContextualLesson.outcome) {
        final step = level.walkthrough.first;
        finishMove(
          s,
          s.move(s.select(step.$1)!, CargoDestination.ship(step.$2)),
        );
      }
      final h = TutorialHarness(app, s);
      addTearDown(h.dispose);
      expect(h.tutorial.cue?.lesson, lesson);
      final attempted = s.view.accessibleCargo.firstOrNull;
      if (attempted != null) {
        final invalid = s.move(
          s.select(attempted.cargoId)!,
          CargoDestination.ship(EntityId('missing')),
        );
        expect(invalid?.isApplied, isFalse);
        expect(app.contextualTutorials[lesson.id]?.completedOnce, isNot(true));
      }
      final id = h.tutorial.cue?.cargoId;
      switch (lesson) {
        case ContextualLesson.layers || ContextualLesson.balance:
          final selected = s.select(id!)!;
          final target = selected.options.targets.first;
          finishMove(
            s,
            s.move(
              selected,
              CargoDestination.ship(target.shipId),
              balanceRegion: target.balanceRegions.firstOrNull,
            ),
          );
        case ContextualLesson.storage:
          finishMove(
            s,
            s.move(
              s.select(id!)!,
              CargoDestination.storage(s.view.storage.id),
              confirmStorage: true,
            ),
          );
        case ContextualLesson.transfer:
          final selected = s.select(id!)!;
          finishMove(
            s,
            s.move(selected, selected.options.areaTargets.first.destination),
          );
        case ContextualLesson.linked:
          final selected = s.select(id!)!;
          finishMove(
            s,
            s.moveGroup(selected, selected.linkedGroup!.distributions.first),
          );
        case ContextualLesson.future:
          finishMove(s, s.waitFutureMove());
        case ContextualLesson.undo:
          finishMove(s, s.undo());
        case ContextualLesson.outcome:
          for (final step in level.walkthrough.skip(1)) {
            finishMove(
              s,
              s.move(s.select(step.$1)!, CargoDestination.ship(step.$2)),
            );
          }
          expect(s.outcome.kind, GameOutcomeKind.won);
        default:
          throw StateError('Unexpected lesson');
      }
      await drained();
      expect(app.contextualTutorials[lesson.id]?.completedOnce, isTrue);
      expect(h.tutorial.cue?.lesson, isNot(lesson));
      final next = TutorialHarness(
        app,
        HarborSession(configuration: level.configuration, autoTick: false),
      );
      addTearDown(next.dispose);
      expect(next.tutorial.cue, isNull);
    });
  }

  test('real Journey content determines first eligible mechanics without ordinal gates', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final first = <String, Object?>{};
    for (final entry in PhysicalContentRouting.campaign().levels) {
      final s = HarborSession(
        configuration: entry.buildConfiguration(),
        autoTick: false,
      );
      for (final area in [
        null,
        ...?s.configuration.consequence?.areas.map((a) => a.id),
      ]) {
        if (area != null) s.setInteractionArea(area);
        for (final lesson in ContextualLesson.values) {
          if (first.containsKey(lesson.id)) continue;
          await focusLesson(app, lesson);
          final h = TutorialHarness(app, s);
          if (h.tutorial.cue?.lesson == lesson)
            first[lesson.id] = {
              'level': entry.id.value,
              'order': entry.order + 1,
              'target': h.tutorial.cue!.targetKey,
            };
          h.tutorial.dispose();
          h.selection.dispose();
          h.drag.dispose();
        }
      }
      s.dispose();
    }
    expect(first.keys, containsAll(['T01', 'T02', 'T03', 'T04', 'T06']));
    final file = File('../../build/rework-04d-2/first-opportunities.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(first));
  });
}
