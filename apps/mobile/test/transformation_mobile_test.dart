import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/transformation_level.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/transformation_widgets.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'dense_harbor_widget_test.dart' show button, reveal, drag;
import 'future_move_mobile_test.dart' show finish;

Future<void> pump(
  WidgetTester t,
  DenseArenaLevel level,
  HarborSession session, {
  String language = 'en',
}) async {
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light.copyWith(
        textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
      ),
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: DenseHarborScreen(level: level, session: session),
    ),
  );
  await t.pumpAndSettle();
}

EntityId id(String value) => EntityId(value);
EntityId cid(int index) => TransformationDevelopmentLevel.cargoId(index);
void apply(HarborSession s, GameCommandResult? result) {
  expect(result, isNotNull);
  expect(
    result!.isApplied,
    isTrue,
    reason:
        '${result.issue}/${result.transformationIssue}/${result.transfer?.issue}',
  );
  finish(s, result);
  final lineage = s.state.transfer.transformation!.lineage;
  expect(s.state.transfer.cargoIds, lineage.liveIds);
}

TransformCargo command(HarborSession s, String recipe, List<EntityId> inputs) =>
    TransformCargo(
      sessionId: s.state.sessionId,
      expectedVersion: s.state.version,
      stationId: id('station'),
      recipeId: id(recipe),
      areaId: s.interactionAreaId,
      sources: {
        for (final input in inputs)
          input: s.state.transfer.locate(input)!.address,
      },
    );
void prepare(HarborSession s, {bool combined = false}) {
  apply(s, s.transform(command(s, 'merge', [cid(0), cid(3)])));
  apply(s, s.transform(command(s, 'split', [cid(9)])));
  if (combined) s.setInteractionArea(id('area-b'));
  apply(s, s.transform(command(s, 'convert', [cid(12)])));
}

void solve(HarborSession s, DenseArenaLevel level, {bool combined = false}) {
  prepare(s, combined: combined);
  for (final (cargo, ship) in level.walkthrough) {
    while (!s.state.transfer.locate(cargo)!.isAccessible ||
        s.state.futureMoves.isLocked(cargo)) {
      apply(s, s.waitFutureMove(untilNext: true));
    }
    final location = s.state.transfer.locate(cargo)!;
    if (combined) {
      final areas = s.configuration
          .transfersFor(s.state)
          .sourceAreas(s.state.transfer, location);
      s.setInteractionArea(areas.first.id);
    }
    var selection = s.select(cargo)!;
    if (!selection.options.targets.any((t) => t.shipId == ship)) {
      final dock = s.state.transfer.fleet.pointForShip(ship)!;
      final crossing = selection.options.areaTargets.firstWhere(
        (t) => s.configuration.consequence!
            .area(t.targetAreaId)!
            .loadingPointIds
            .contains(dock.id),
      );
      apply(s, s.move(selection, crossing.destination));
      s.setInteractionArea(crossing.targetAreaId);
      selection = s.select(cargo)!;
    }
    apply(s, s.move(selection, CargoDestination.ship(ship)));
  }
  while (s.view.futureMove.canWait) {
    apply(s, s.waitFutureMove(untilNext: true));
  }
}

void main() {
  for (final combined in [false, true]) {
    test('Real engine transformation solution all mechanics=$combined', () {
      final level = TransformationDevelopmentLevel.build(combined: combined);
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      expect(s.configuration.initialCargoIds, hasLength(24));
      solve(s, level, combined: combined);
      expect(s.outcome.kind, GameOutcomeKind.won);
      expect(s.outcome.completedGoalCount, 24);
      expect(s.outcome.shippedCargoCount, 24);
      expect(s.outcome.physicalCargoCount, 24);
      expect(s.state.transfer.transformation!.lineage.records, hasLength(3));
      expect(s.state.transfer.fleet.departedShips, hasLength(6));
      expect(s.state.futureMoves.pending, isEmpty);
      if (combined) {
        expect(
          s.state.futureMoves.operations.any(
            (op) => op.status == PendingTransferStatus.completed,
          ),
          isTrue,
        );
        expect(
          s
              .state
              .transfer
              .transformation!
              .lineage
              .records
              .first
              .retiredGroupIds,
          {id('raw-group')},
        );
        expect(
          s.state.transfer.fleet.departedShips.every(
            (ship) => ship.balance?.isBalanced == true,
          ),
          isTrue,
        );
        expect(
          s.state.transfer.transformation!.lineage.records
              .map((r) => r.areaId)
              .toSet(),
          {id('area-a'), id('area-b')},
        );
      }

      expect(
        s.state.transfer.transformation!.remainingRights[id('station')],
        0,
      );
    });
  }
  testWidgets('Disabled levels contain no transformation station', (t) async {
    final level = DenseArenaExamples.build(ArenaExample.medium);
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    await pump(t, level, s);
    expect(find.byType(TransformationStationPanel), findsNothing);
  });
  testWidgets(
    'Merge selection preview cancellation and real output hit testing',
    (t) async {
      final level = TransformationDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final before = s.state;
      await button(t, 'open-transformation');
      expect(find.byKey(const ValueKey('recipe-merge')), findsOneWidget);
      await button(t, 'transform-input-${cid(0).value}');
      expect(s.state, same(before));
      await button(t, 'transform-cancel');
      expect(s.state, same(before));
      await button(t, 'open-transformation');
      await button(t, 'transform-input-${cid(0).value}');
      await button(t, 'transform-input-${cid(3).value}');
      await t.tap(find.byKey(const ValueKey('transform-confirm')));
      await t.pump();
      expect(s.busy, isTrue);
      expect(find.byType(TransformationAnimation), findsOneWidget);
      await t.pumpAndSettle();
      final output = s.state.transfer.transformation!.outputs.single.cargo;
      expect(find.byKey(ValueKey('arena-${output.id.value}')), findsOneWidget);
      expect(s.view.stations.single.rights, 2);
      await drag(t, output.id, find.byKey(const ValueKey('dense-dock-dock-a')));
      expect(
        s.state.transfer.locate(output.id)!.kind,
        CargoLocationKind.activeShip,
      );
      expect(t.takeException(), isNull);
    },
  );
  for (final recipe in ['split', 'convert']) {
    testWidgets(
      '$recipe animates every committed output and supports reduced motion',
      (t) async {
        final level = TransformationDevelopmentLevel.build();
        final s = HarborSession(configuration: level.configuration);
        addTearDown(s.dispose);
        await pump(t, level, s);
        await button(t, 'open-transformation');
        await button(t, 'recipe-$recipe');
        await button(
          t,
          'transform-input-${cid(recipe == 'split' ? 9 : 12).value}',
        );
        await t.tap(find.byKey(const ValueKey('transform-confirm')));
        await t.pump();
        expect(find.byType(TransformationAnimation), findsOneWidget);
        await t.pumpAndSettle();
        expect(
          s.view.stations.single.outputs,
          hasLength(recipe == 'split' ? 2 : 1),
        );
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Drag to station keeps selection read-only and cancellation unlocks new drag',
    (t) async {
      final level = TransformationDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      await reveal(t, level, cid(0));
      final before = s.state;
      await drag(
        t,
        cid(0),
        find.byKey(const ValueKey('transformation-station-station')),
      );
      expect(
        find.byKey(const ValueKey('transformation-dialog')),
        findsOneWidget,
      );
      expect(s.state, same(before));
      await button(t, 'transform-cancel');
      await drag(
        t,
        cid(0),
        find.byKey(const ValueKey('transformation-station-station')),
      );
      expect(
        find.byKey(const ValueKey('transformation-dialog')),
        findsOneWidget,
      );
      await button(t, 'transform-cancel');
      expect(s.state, same(before));
    },
  );
  test('Stale transform selection rejects after restart and input highlight stays authoritative', () {
    final s = HarborSession(
      configuration: TransformationDevelopmentLevel.build().configuration,
    );
    final d = HarborDragController(s);
    addTearDown(d.dispose);
    addTearDown(s.dispose);
    final old = command(s, 'merge', [cid(0), cid(3)]);
    expect(d.canTransformCargo(cid(0)), isTrue);
    expect(d.canTransformCargo(cid(2)), isFalse);
    final ticket = d.begin(cid(0))!;
    s.restart();
    expect(
      d.accepts(ticket, CargoDestination.transformation(id('station'))),
      isFalse,
    );
    final before = s.state;
    final rejected = s.transform(old)!;
    expect(rejected.isApplied, isFalse);
    expect(s.state, same(before));
  });
  testWidgets(
    'Restart during committed animation and stale dialog cannot affect the new session',
    (t) async {
      final level = TransformationDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      await button(t, 'open-transformation');
      await button(t, 'recipe-convert');
      await button(t, 'transform-input-${cid(12).value}');
      await t.tap(find.byKey(const ValueKey('transform-confirm')));
      await t.pump(const Duration(milliseconds: 100));
      expect(s.state.transfer.transformation!.lineage.records, hasLength(1));
      s.restart();
      await t.pumpAndSettle();
      expect(s.view.stations.single.rights, 3);
      expect(s.state.transfer.cargoIds, level.configuration.initialCargoIds);
      expect(find.byType(TransformationAnimation), findsNothing);
      await button(t, 'open-transformation');
      await button(t, 'recipe-convert');
      await button(t, 'transform-input-${cid(12).value}');
      s.restart();
      final before = s.state;
      await button(t, 'transform-confirm');
      expect(s.state, same(before));
      expect(s.state.transfer.transformation!.lineage.records, isEmpty);
    },
  );
  testWidgets(
    'Reduced motion split publishes all outputs immediately with correct progress',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final level = TransformationDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      await button(t, 'open-transformation');
      await button(t, 'recipe-split');
      await button(t, 'transform-input-${cid(9).value}');
      await button(t, 'transform-confirm');
      expect(s.busy, isFalse);
      expect(s.view.stations.single.outputs, hasLength(2));
      expect(s.outcome.physicalCargoCount, 25);
      expect(s.outcome.completedGoalCount, 0);
      expect(find.textContaining('0/24'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    for (final language in ['en', 'tr']) {
      testWidgets(
        'Transformation combined station and selection fit $size $language',
        (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          t.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          final fonts = Platform.environment['PROTOTYPE_FONT_DIR'];
          if (fonts != null)
            await t.runAsync(() async {
              for (final family in ['Roboto', 'Ahem']) {
                final font = FontLoader(family)
                  ..addFont(
                    File('$fonts/roboto-regular.ttf')
                        .readAsBytes()
                        .then(ByteData.sublistView),
                  );
                await font.load();
              }
              final icons = FontLoader('MaterialIcons')
                ..addFont(
                  File('$fonts/materialicons-regular.otf')
                      .readAsBytes()
                      .then(ByteData.sublistView),
                );
              await icons.load();
            });
          final level = TransformationDevelopmentLevel.build(combined: true);
          final s = HarborSession(configuration: level.configuration);
          addTearDown(s.dispose);
          await pump(t, level, s, language: language);
          expect(find.byType(TransformationStationPanel), findsOneWidget);
          if (language == 'en')
            await t.runAsync(() async {
              final boundary = t.renderObject<RenderRepaintBoundary>(
                find.byType(RepaintBoundary).first,
              );
              final image = await boundary.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'build/gc14/transformation-${size.width.toInt()}.png',
              );
              file.parent.createSync(recursive: true);
              file.writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          await button(t, 'open-transformation');
          if (language == 'en')
            await t.runAsync(() async {
              final boundary = t.renderObject<RenderRepaintBoundary>(
                find
                    .ancestor(
                      of: find.byKey(const ValueKey('transformation-dialog')),
                      matching: find.byType(RepaintBoundary),
                    )
                    .first,
              );
              final image = await boundary.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'build/gc14/selection-${size.width.toInt()}.png',
              );
              file.parent.createSync(recursive: true);
              file.writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          expect(
            find.byKey(const ValueKey('transformation-dialog')),
            findsOneWidget,
          );
          await button(t, 'transform-cancel');
          await button(t, 'dense-pause');
          await button(t, 'dense-resume');
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
