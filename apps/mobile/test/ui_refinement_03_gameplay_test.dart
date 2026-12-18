// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/transformation_level.dart';
import 'package:mobile/presentation/prototype/transformation_widgets.dart';

import 'dense_harbor_widget_test.dart' as harness;
import 'journey_widget_test.dart' as fonts;
import 'support/refinement_03_journey.dart';
import 'transformation_mobile_test.dart' as transforms;

void main() {
  test('Production Journey 2 loses at 6/9 despite a legal storage route', () {
    final scenario = journeyTwo();
    final s = scenario.session;
    addTearDown(s.dispose);
    expect(s.outcome.completedGoalCount, 6);
    expect(s.outcome.initialCargoCount, 9);
    expect(s.state.transfer.fleet.departedShips, hasLength(2));
    expect(s.view.activeShips.single.usedCapacity, 1);
    expect(s.view.activeShips.single.totalCapacity, 3);
    expect(s.view.stations.single.rights, 1);
    expect(s.state.undoRemaining, 0);
    expect(s.view.storage.usedCapacity, 0);
    expect(s.view.storage.capacity, 4);
    final held = s.state.transfer.consequence!.cargo;
    expect(held, hasLength(2));
    expect(s.state.transfer.yard.remainingCargoCount, 0);
    expect(s.state.transfer.fleet.queue.isEmpty, isTrue);
    expect(s.state.futureMoves.pending, isEmpty);
    expect(s.configuration.assistance, isNull);
    for (final recipe in s.configuration.transformation!.recipes) {
      expect(recipe.sources, {TransformationSource.activeWagon});
    }
    for (final entry in held) {
      for (final ship in s.state.transfer.fleet.activeShips) {
        expect(
          s.configuration.matching.check(ship, entry.cargo),
          CargoMatchingDecision.rejected,
        );
      }
    }
    expect(
      held.where((e) => s.state.transfer.locate(e.cargo.id)!.isAccessible),
      hasLength(1),
    );
    final options = HarborSession.queries.transformations(
      s.state,
      areaId: s.interactionAreaId,
    );
    expect(options.choices, isEmpty);
    expect(options.isIncomplete, isFalse);
    expect(options.issues, contains(TransformationIssue.sourceUnsupported));
    expect(s.outcome.legalMoves.transferPointToStorage, 1);
    expect(s.outcome.kind, GameOutcomeKind.lost);
    expect(s.outcome.reason, GameOutcomeReason.remainingCargoUnshippable);
    expect(s.canInteract, isFalse);
    expect(s.select(held.first.cargo.id), isNull);
  });

  test('Production Journey 2 permits its real merge solution and ships all nine roots', () {
    final scenario = journeyTwo(strand: false);
    final s = scenario.session;
    addTearDown(s.dispose);
    expect(s.outcome.kind, GameOutcomeKind.won);
    expect(s.outcome.completedGoalCount, 9);
    expect(s.view.stations.single.rights, 0);
    expect(s.state.transfer.transformation!.lineage.records, hasLength(3));
    expect(s.canInteract, isFalse);
  });

  test(
    'Production holding release before final stranding preserves FIFO and play',
    () {
      final scenario = journeyTwo(crossings: 1);
      final s = scenario.session;
      addTearDown(s.dispose);
      final first = s.view.consequence.heldCargo.single.cargo.id;
      final selected = s.select(first)!;
      expect(
        s
            .move(
              selected,
              CargoDestination.storage(s.view.storage.id),
              confirmStorage: true,
            )!
            .isApplied,
        isTrue,
      );
      s.finishAnimation(s.transition!.serial);
      expect(s.state.transfer.locate(first)!.kind, CargoLocationKind.storage);
      expect(HarborSession.queries.transformations(s.state).choices, isEmpty);
      expect(s.outcome.kind, GameOutcomeKind.canContinue);
      expect(s.view.stations.single.rights, 1);
    },
  );

  testWidgets(
    'Unavailable production transform opens an explanation and cancellation consumes nothing',
    (t) async {
      final scenario = journeyTwo(crossings: 1);
      final s = scenario.session;
      addTearDown(s.dispose);
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await transforms.pump(t, scenario.level, s, language: 'tr');
      final before = s.state;
      await harness.button(t, 'open-transformation');
      expect(
        find.byKey(const ValueKey('transformation-dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('transform-unavailable')),
        findsOneWidget,
      );
      expect(
        t
            .widget<FilledButton>(
              find.byKey(const ValueKey('transform-confirm')),
            )
            .onPressed,
        isNull,
      );
      await harness.button(t, 'transform-cancel');
      expect(s.state, same(before));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Incompatible initial selection cannot hide valid alternative recipes',
    (t) async {
      final level = TransformationDevelopmentLevel.build();
      final s = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(s.dispose);
      await transforms.pump(t, level, s);
      final context = t.element(find.byType(TransformationStationPanel));
      final dialog = showTransformationDialog(
        context,
        s,
        s.view.stations.single,
        initialCargo: EntityId('stale-cargo-id'),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('recipe-merge')), findsOneWidget);
      expect(find.byKey(const ValueKey('recipe-split')), findsOneWidget);
      await harness.button(t, 'transform-cancel');
      expect(await dialog, isNull);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Double confirmation submits exactly one transform', (t) async {
    final level = TransformationDevelopmentLevel.build();
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    addTearDown(s.dispose);
    await transforms.pump(t, level, s);
    await harness.button(t, 'open-transformation');
    await harness.button(t, 'recipe-convert');
    await harness.button(
      t,
      'transform-input-${TransformationDevelopmentLevel.cargoId(12).value}',
    );
    final confirm = t
        .widget<FilledButton>(find.byKey(const ValueKey('transform-confirm')))
        .onPressed!;
    confirm();
    confirm();
    await t.pumpAndSettle();
    expect(s.state.transfer.transformation!.lineage.records, hasLength(1));
    expect(s.view.stations.single.rights, 2);
  });

  for (final size in [
    const Size(320, 568),
    const Size(375, 667),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    for (final language in ['tr', 'en']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Transformation access $size $language scale $scale', (
          t,
        ) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await fonts.fonts(t);
          final scenario = journeyTwo(beforeSplit: true);
          final s = scenario.session;
          addTearDown(s.dispose);
          await transforms.pump(t, scenario.level, s, language: language);
          await harness.button(t, 'open-transformation');
          final choice = HarborSession.queries
              .transformations(s.state, areaId: s.interactionAreaId)
              .choices
              .first;
          await harness.button(
            t,
            'transform-input-${choice.sources.keys.single.value}',
          );
          expect(
            find.byKey(const ValueKey('transform-confirm')).hitTestable(),
            findsOneWidget,
          );
          expect(
            t
                .widget<FilledButton>(
                  find.byKey(const ValueKey('transform-confirm')),
                )
                .onPressed,
            isNotNull,
          );
          await harness.button(t, 'transform-cancel');
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
