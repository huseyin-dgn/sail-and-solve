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
import 'package:mobile/application/tutorial_controller.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/gameplay_viewport_policy.dart';
import 'package:mobile/presentation/screens/info_screens.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'contextual_tutorial_test.dart' as flow;
import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as fonts;
import 'test_store.dart';

Future<void> mountTutorial(
  WidgetTester t,
  AppSession app,
  DenseArenaLevel level,
  HarborSession s, {
  Size size = const Size(393, 852),
  String language = 'tr',
  double scale = 1,
  GlobalKey? root,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPadding);
  await fonts.fonts(t);
  await t.pumpWidget(
    RepaintBoundary(
      key: root,
      child: AppScope(
        session: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
            primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
              fontFamily: 'Roboto',
            ),
          ),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: DenseHarborScreen(
            level: level,
            session: s,
            contextualTutorials: true,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> screenshot(
  WidgetTester t,
  GlobalKey root,
  String name,
  HarborSession s,
) async {
  if (!const bool.fromEnvironment('CAPTURE_CONTEXTUAL_TUTORIALS')) return;
  const names = String.fromEnvironment('CAPTURE_TUTORIAL_NAMES');
  if (names.isNotEmpty && !names.split(',').contains(name)) return;
  final context = t.element(find.byType(DenseHarborScreen));
  await t.runAsync(() async {
    for (final provider
        in t
            .widgetList<Image>(find.byType(Image))
            .map((w) => w.image)
            .toSet()) {
      await precacheImage(provider, context);
    }
    for (final asset in ['bridge', 'harbor']) {
      if (asset == 'bridge' &&
          GameplayViewportPolicy(MediaQuery.of(context)).compact)
        continue;
      await precacheImage(
        AssetImage('assets/art/gameplay_final/$asset.webp'),
        context,
      );
    }
  });
  await t.pumpAndSettle();
  await t.runAsync(() async {
    final picture =
        await (root.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
    final file = File('../../build/rework-04d-2/screenshots/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    picture.dispose();
    final metadata = File('../../build/rework-04d-2/scenes.json');
    final data = metadata.existsSync()
        ? jsonDecode(metadata.readAsStringSync()) as Map<String, dynamic>
        : <String, dynamic>{};
    data[name] = {
      'renderRects': {
        for (final key in [
          'contextual-tutorial-card',
          ...s.view.accessibleCargo.map((c) => 'arena-${c.cargoId.value}'),
        ])
          if (find.byKey(ValueKey(key)).evaluate().isNotEmpty)
            key: (() {
              final box = t.renderObject<RenderBox>(find.byKey(ValueKey(key)));
              final rect = MatrixUtils.transformRect(
                box.getTransformTo(root.currentContext!.findRenderObject()),
                Offset.zero & box.size,
              );
              return [rect.left, rect.top, rect.width, rect.height];
            })(),
      },
      'configuration': s.configuration.id.value,
      'area': s.interactionAreaId?.value,
      'productionJourney': PhysicalContentRouting.campaign().levels.any(
        (e) => e.id == s.configuration.id,
      ),
      'screen': [t.view.physicalSize.width, t.view.physicalSize.height],
      'moves': s.state.movesUsed,
      'futurePending': s.view.futureMove.pending.length,
    };
    metadata.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(data),
    );
  });
}

({DenseArenaLevel level, HarborSession session}) sceneFor(
  AppSession app,
  ContextualLesson lesson,
) {
  if (lesson == ContextualLesson.future) {
    for (final entry in PhysicalContentRouting.campaign().levels) {
      final level = PhysicalContentRouting.journeyLevel(entry.id);
      final s = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      for (final group
          in s.configuration.linkedCargo?.groups ?? <LinkedCargoGroup>[]) {
        final id = group.memberIds.first;
        final area = s.state.transfer.locate(id)?.areaId;
        if (area != null) s.setInteractionArea(area);
        final pick = s.select(id);
        final options = pick?.linkedGroup;
        if (options?.canMove != true || options!.delayTurns == 0) continue;
        for (final distribution in options.distributions) {
          final regions = {
            for (var i = 0; i < group.memberIds.length; i++)
              group.memberIds[i]: [
                CargoRegion.frontLeft,
                CargoRegion.rearLeft,
                CargoRegion.frontRight,
                CargoRegion.rearRight,
              ][i % 4],
          };
          final result = s.moveGroup(
            pick!,
            distribution,
            balanceRegions: regions,
          );
          if (result?.isApplied == true) {
            if (s.transition != null) s.finishAnimation(s.transition!.serial);
            if (s.view.futureMove.canWait) return (level: level, session: s);
            break;
          }
        }
      }
      s.dispose();
    }
    // A real authored fixture is explicit evidence if no release scene allows it.
    final level = FutureMoveDevelopmentLevel.build();
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    final step = level.walkthrough.first;
    flow.finishMove(
      s,
      s.move(s.select(step.$1)!, CargoDestination.ship(step.$2)),
    );
    return (level: level, session: s);
  }
  if (lesson == ContextualLesson.undo) {
    final production = flow.productionUndoScene();
    if (production != null) return production;
    final level = DenseArenaExamples.build(ArenaExample.medium);
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    final step = level.walkthrough.first;
    flow.finishMove(
      s,
      s.move(s.select(step.$1)!, CargoDestination.ship(step.$2)),
    );
    return (level: level, session: s);
  }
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
      if (lesson == ContextualLesson.outcome && s.state.movesUsed == 0) {
        for (final cargo in s.view.accessibleCargo) {
          final pick = s.select(cargo.cargoId)!;
          if (pick.options.targets.isEmpty) continue;
          final target = pick.options.targets.first;
          final r = s.move(
            pick,
            CargoDestination.ship(target.shipId),
            balanceRegion: target.balanceRegions.firstOrNull,
          );
          if (r?.isApplied == true) {
            if (s.transition != null) s.finishAnimation(s.transition!.serial);
            break;
          }
        }
      }
      final h = flow.TutorialHarness(app, s);
      final eligible = h.tutorial.cue?.lesson == lesson;
      h.tutorial.dispose();
      h.selection.dispose();
      h.drag.dispose();
      if (eligible) return (level: level, session: s);
    }
    s.dispose();
  }
  throw StateError('No eligible real scene for ${lesson.id}');
}

Rect renderedRect(WidgetTester t, String key) {
  final box = t.renderObject<RenderBox>(find.byKey(ValueKey(key)));
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

void verifyProtected(WidgetTester t) {
  final card = t.getRect(
    find.byKey(const ValueKey('contextual-tutorial-card')),
  );
  final center = t.getRect(
    find.byKey(const ValueKey('gameplay-control-center')),
  );
  expect(
    card.top,
    greaterThanOrEqualTo(center.top),
    reason: 'Profile, wallet, logo and settings stay visible',
  );
  for (final key in [
    'compact-harbor-summary',
    'gameplay-settings',
    'assistance-menu',
    'journey-checkpoint-menu',
    'gameplay-port-heading',
    'vertical-area-panel',
    'open-transformation',
    'future-wait',
    'future-next',
    'future-cancel',
    'gameplay-berths',
    'dense-pause',
    'dense-storage',
    'gameplay-cargo-picker',
    'gameplay-undo-control',
  ]) {
    final target = find.byKey(ValueKey(key));
    if (target.evaluate().isNotEmpty)
      expect(card.overlaps(t.getRect(target)), isFalse, reason: key);
  }
}

void main() {
  for (final size in [const Size(320, 568), const Size(393, 852)]) {
    for (final lesson in [
      ContextualLesson.shipping,
      ContextualLesson.transfer,
    ]) {
      testWidgets(
        'polished selected ${lesson.id} $size protected controls and copy',
        (t) async {
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          await flow.focusLesson(app, lesson);
          final scene = sceneFor(app, lesson), s = scene.session;
          addTearDown(s.dispose);
          final probe = flow.TutorialHarness(app, s);
          final id = probe.tutorial.cue!.cargoId!;
          probe.tutorial.dispose();
          probe.selection.dispose();
          probe.drag.dispose();
          final root = GlobalKey();
          await mountTutorial(t, app, scene.level, s, root: root, size: size);
          await t.tap(find.byKey(ValueKey('arena-${id.value}')));
          await t.pumpAndSettle();
          if (lesson == ContextualLesson.transfer) {
            final key =
                'consequence-transfer-${s.select(id)!.options.areaTargets.first.pointId.value}';
            await t.ensureVisible(find.byKey(ValueKey(key)));
            await t.pumpAndSettle();
          }
          expect(
            find.text(
              lesson == ContextualLesson.shipping
                  ? 'Gemiye dokun'
                  : 'Yükü aktar',
            ),
            findsOneWidget,
          );
          verifyProtected(t);
          final card = t.getRect(
            find.byKey(const ValueKey('contextual-tutorial-card')),
          );
          expect(
            card.overlaps(renderedRect(t, 'arena-${id.value}')),
            isFalse,
            reason: 'Selected load remains visible while the ship or transfer arrow is highlighted',
          );
          await screenshot(
            t,
            root,
            '${lesson.id}-selected-${size.width.toInt()}',
            s,
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
  for (final lesson in [ContextualLesson.storage, ContextualLesson.transfer]) {
    testWidgets('real selected ${lesson.id} executes through the overlay', (
      t,
    ) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await flow.focusLesson(app, lesson);
      final scene = sceneFor(app, lesson), s = scene.session;
      addTearDown(s.dispose);
      final root = GlobalKey();
      final probe = flow.TutorialHarness(app, s);
      final id = probe.tutorial.cue!.cargoId!;
      probe.tutorial.dispose();
      probe.selection.dispose();
      probe.drag.dispose();
      await mountTutorial(
        t,
        app,
        scene.level,
        s,
        root: root,
        size: lesson == ContextualLesson.transfer
            ? const Size(320, 568)
            : const Size(393, 852),
      );
      await t.tap(find.byKey(ValueKey('arena-${id.value}')));
      await t.pumpAndSettle();
      final key = lesson == ContextualLesson.storage
          ? 'dense-storage'
          : 'consequence-transfer-${s.select(id)!.options.areaTargets.first.pointId.value}';
      final target = find.byKey(ValueKey(key));
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      expect(target.hitTestable(), findsOneWidget);
      final card = t.getRect(
        find.byKey(const ValueKey('contextual-tutorial-card')),
      );
      expect(card.overlaps(t.getRect(target)), isFalse);
      await screenshot(t, root, '${lesson.id}-selected', s);
      await t.tap(target);
      await t.pumpAndSettle();
      if (lesson == ContextualLesson.storage) {
        // This production T05 scene selects a transformation input. 06B must
        // explain that irreversible strategy before the ordinary depot prompt.
        // Neither showing the warning nor explicit consent completes T05.
        final current = s.state;
        expect(
          const TransformationSafetyQueries().beforeTransfer(
            current,
            CargoTransferCommand(
              cargoId: id,
              source: s.select(id)!.source,
              destination: CargoDestination.storage(s.view.storage.id),
              areaId: s.interactionAreaId,
              confirmStorage: true,
            ),
          ),
          isNotNull,
        );
        expect(
          find.byKey(const ValueKey('transformation-source-warning')),
          findsOneWidget,
        );
        expect(app.contextualTutorials[lesson.id]?.completedOnce, isNot(true));
        await t.tap(
          find.byKey(const ValueKey('transformation-warning-continue')),
        );
        await t.pumpAndSettle();
        expect(s.state, same(current));
        expect(app.contextualTutorials[lesson.id]?.completedOnce, isNot(true));
        await t.tap(find.byKey(const ValueKey('confirm-storage')));
        await t.pumpAndSettle();
      }
      expect(s.lastResult?.isApplied, isTrue);
      expect(app.contextualTutorials[lesson.id]?.completedOnce, isTrue);
      expect(
        find.byKey(const ValueKey('contextual-tutorial-card')),
        findsNothing,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
    'active tutorial survives real pause/resume and is cleaned on exit',
    (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final level = PhysicalContentRouting.journeyLevel(
        PhysicalContentRouting.campaign().startLevelId,
      );
      final s = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(s.dispose);
      await mountTutorial(t, app, level, s);
      expect(
        find.byKey(const ValueKey('contextual-title-T01')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('dense-pause')));
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.paused);
      expect(
        find.byKey(const ValueKey('contextual-tutorial-card')),
        findsNothing,
      );
      await t.tap(find.byKey(const ValueKey('dense-resume')));
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.active);
      expect(
        find.byKey(const ValueKey('contextual-title-T01')),
        findsOneWidget,
      );
      expect(app.contextualTutorials['T01']?.completedOnce, isNot(true));
      await t.pumpWidget(const SizedBox());
      await app.recordContextualTutorial('T01', TutorialStatus.completed);
      s.pause();
      s.resume();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('contextual-highlight')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'help replays a completed interactive lesson in the next real game',
    (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await app.recordContextualTutorial('T01', TutorialStatus.completed);
      final before = app.playerProgression.toJson();
      await t.pumpWidget(
        AppScope(
          session: app,
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HelpCenterScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final key in [
        'help-tutorials',
        'help-contextual-tutorials',
        'help-contextual-T01',
      ]) {
        final control = find.byKey(ValueKey(key));
        await t.ensureVisible(control);
        await t.pumpAndSettle();
        await t.tap(control);
        await t.pumpAndSettle();
      }
      expect(app.contextualTutorials['T01']?.status, TutorialStatus.inProgress);
      expect(app.contextualTutorials['T01']?.completedOnce, isTrue);
      final level = PhysicalContentRouting.journeyLevel(
        PhysicalContentRouting.campaign().startLevelId,
      );
      final s = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(s.dispose);
      await mountTutorial(t, app, level, s);
      expect(
        find.byKey(const ValueKey('contextual-title-T01')),
        findsOneWidget,
      );
      expect(app.playerProgression.toJson(), before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'actual shipping completes and removes the tutorial; pause and route exit stay safe',
    (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await flow.focusLesson(app, ContextualLesson.shipping);
      final scene = sceneFor(app, ContextualLesson.shipping), s = scene.session;
      addTearDown(s.dispose);
      final root = GlobalKey();
      await mountTutorial(t, app, scene.level, s, root: root);
      final cargo = s.view.accessibleCargo.first.cargoId;
      final pick = s.select(cargo)!;
      await t.tap(find.byKey(ValueKey('arena-${cargo.value}')));
      await t.pumpAndSettle();
      if (app.contextualTutorials['T02']?.completedOnce != true) {
        final dock = s.state.transfer.fleet.pointForShip(
          pick.options.targets.first.shipId,
        )!;
        await screenshot(t, root, 'T02-selected', s);
        await t.tap(find.byKey(ValueKey('dense-dock-${dock.id.value}')));
        await t.pumpAndSettle();
      }
      expect(app.contextualTutorials['T02']?.completedOnce, isTrue);
      expect(
        find.byKey(const ValueKey('contextual-tutorial-card')),
        findsNothing,
      );
      await screenshot(t, root, 'after-complete', s);
      await t.tap(find.byKey(const ValueKey('dense-pause')));
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.paused);
      expect(find.byKey(const ValueKey('contextual-highlight')), findsNothing);
      s.resume();
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      expect(
        find.byKey(const ValueKey('contextual-tutorial-card')),
        findsNothing,
      );
      expect(t.takeException(), isNull);
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(360, 640),
    const Size(375, 667),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
  ]) {
    for (final language in ['tr', 'en']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('contextual real target $size/$language/$scale', (t) async {
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          final level = PhysicalContentRouting.journeyLevel(
            PhysicalContentRouting.campaign().startLevelId,
          );
          final s = HarborSession(
            configuration: level.configuration,
            autoTick: false,
          );
          addTearDown(s.dispose);
          final root = GlobalKey();
          await mountTutorial(
            t,
            app,
            level,
            s,
            size: size,
            language: language,
            scale: scale,
            root: root,
          );
          final title = find.byKey(const ValueKey('contextual-title-T01'));
          expect(title, findsOneWidget);
          verifyProtected(t);
          final card = t.getRect(
            find.byKey(const ValueKey('contextual-tutorial-card')),
          );
          final id = s.view.accessibleCargo.first.cargoId;
          final cargo = find.byKey(ValueKey('arena-${id.value}'));
          expect(card.overlaps(t.getRect(cargo)), isFalse);
          expect(
            card.overlaps(t.getRect(find.byKey(const ValueKey('dense-pause')))),
            isFalse,
          );
          expect(
            card.overlaps(
              t.getRect(find.byKey(const ValueKey('gameplay-cargo-picker'))),
            ),
            isFalse,
          );
          expect(
            card.overlaps(
              t.getRect(find.byKey(const ValueKey('gameplay-berths'))),
            ),
            isFalse,
          );
          expect(card.top, greaterThanOrEqualTo(24));
          expect(card.bottom, lessThanOrEqualTo(size.height - 16));
          for (final key in ['contextual-skip', 'contextual-close']) {
            final control = find.byKey(ValueKey(key));
            expect(control.hitTestable(), findsOneWidget);
            expect(t.getSize(control).shortestSide, greaterThanOrEqualTo(44));
          }
          expect(t.takeException(), isNull);
          if (size == const Size(320, 568) && language == 'tr' && scale == 2)
            await screenshot(t, root, 'small-tr-2x', s);
          await t.tap(cargo);
          await t.pumpAndSettle();
          expect(app.contextualTutorials['T01']?.completedOnce, isTrue);
          final before = s.state;
          if (find
              .byKey(const ValueKey('contextual-close'))
              .evaluate()
              .isNotEmpty) {
            await t.tap(find.byKey(const ValueKey('contextual-close')));
            await t.pumpAndSettle();
          }
          expect(
            find.byKey(const ValueKey('contextual-tutorial-card')),
            findsNothing,
          );
          expect(s.state, same(before));
          expect(t.takeException(), isNull);
          if (size == const Size(393, 852) && language == 'tr' && scale == 1)
            await screenshot(t, root, 'after-close', s);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
  for (final lesson in ContextualLesson.values) {
    for (final size in [const Size(320, 568), const Size(393, 852)]) {
      for (final language in ['tr', 'en']) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
            'real active ${lesson.id} $size $language/$scale render and dismiss',
            (t) async {
              final app = await proof.owner(TestStore());
              addTearDown(app.dispose);
              await flow.focusLesson(app, lesson);
              final scene = sceneFor(app, lesson), s = scene.session;
              addTearDown(s.dispose);
              final root = GlobalKey();
              final probe = flow.TutorialHarness(app, s);
              final targetKey = probe.tutorial.cue!.targetKey;
              probe.tutorial.dispose();
              probe.selection.dispose();
              probe.drag.dispose();
              await mountTutorial(
                t,
                app,
                scene.level,
                s,
                root: root,
                size: size,
                language: language,
                scale: scale,
              );
              expect(
                find.byKey(ValueKey('contextual-title-${lesson.id}')),
                findsOneWidget,
              );
              final card = t.getRect(
                find.byKey(const ValueKey('contextual-tutorial-card')),
              );
              verifyProtected(t);
              for (final key in ['contextual-skip', 'contextual-close']) {
                final button = find.byKey(ValueKey(key));
                expect(button.hitTestable(), findsOneWidget);
                expect(
                  t.getSize(button).shortestSide,
                  greaterThanOrEqualTo(44),
                );
              }
              expect(
                card.overlaps(t.getRect(find.byKey(ValueKey(targetKey)))),
                isFalse,
              );
              expect(
                card.overlaps(
                  t.getRect(find.byKey(const ValueKey('gameplay-berths'))),
                ),
                isFalse,
              );
              expect(
                card.overlaps(
                  t.getRect(find.byKey(const ValueKey('dense-pause'))),
                ),
                isFalse,
              );
              expect(
                card.overlaps(
                  t.getRect(
                    find.byKey(const ValueKey('gameplay-cargo-picker')),
                  ),
                ),
                isFalse,
              );
              if (size == const Size(393, 852) &&
                  language == 'tr' &&
                  scale == 1) {
                await screenshot(t, root, lesson.id, s);
              }
              if (lesson == ContextualLesson.future &&
                  size == const Size(320, 568) &&
                  language == 'tr' &&
                  scale == 2) {
                await screenshot(t, root, 'T08-small-tr-2x', s);
                final copyScroll = find.byKey(
                  const ValueKey('contextual-copy-scroll'),
                );
                await t.drag(copyScroll, const Offset(0, -200));
                await t.pumpAndSettle();
                final scroll = t.state<ScrollableState>(
                  find
                      .descendant(
                        of: copyScroll,
                        matching: find.byType(Scrollable),
                      )
                      .first,
                );
                expect(
                  scroll.position.pixels,
                  greaterThan(0),
                  reason: 'The safe strip keeps the full explanation reachable at text scale 2',
                );
              }
              final before = s.state;
              await t.tap(find.byKey(const ValueKey('contextual-close')));
              await t.pumpAndSettle();
              expect(s.state, same(before));
              expect(
                find.byKey(const ValueKey('contextual-highlight')),
                findsNothing,
              );
              expect(t.takeException(), isNull);
              await t.pumpWidget(const SizedBox());
            },
          );
        }
      }
    }
  }
}
