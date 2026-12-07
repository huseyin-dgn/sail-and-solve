// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_selection_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, drag, button;

EntityId get cargo => DenseArenaExamples.cargoId(ArenaExample.medium, 0, 0);
final ship = EntityId('red-a');
final target = CargoDestination.ship(ship);

void main() {
  test('Manual selection never auto sends and forwards the chosen region', () {
    final level = CargoBalanceDevelopmentLevel.build(manualPlacement: true);
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    final d = HarborDragController(s);
    final c = HarborSelectionController(s, d);
    addTearDown(() {
      c.dispose();
      d.dispose();
      s.dispose();
    });
    expect(c.select(cargo), isTrue);
    expect(c.automaticDestination, isNull);
    expect(c.assignmentsFor(target), {cargo: ship});
    expect(s.state.movesUsed, 0);
    final result = c.send(
      target,
      balanceRegions: {cargo: CargoRegion.rearRight},
    );
    expect(result!.isApplied, isTrue);
    expect(
      s.state.transfer.fleet.shipById(ship)!.balance!.assignments[cargo],
      CargoRegion.rearRight,
    );
    expect(s.state.movesUsed, 1);
  });

  test('Linked selection gathers a full assignment before one command', () {
    final level = CargoBalanceDevelopmentLevel.build(
      combined: true,
      manualPlacement: true,
    );
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    final d = HarborDragController(s);
    final c = HarborSelectionController(s, d);
    addTearDown(() {
      c.dispose();
      d.dispose();
      s.dispose();
    });
    expect(c.select(cargo), isTrue);
    final group = c.selection!.linkedGroup!.group!;
    expect(group.memberIds, hasLength(2));
    final before = s.state;
    expect(c.assignmentsFor(target), isEmpty);
    expect(c.send(target), isNull);
    expect(s.state, same(before));
    final assignments = c.assignmentsFor(target);
    expect(assignments.keys.toSet(), group.memberIds.toSet());
    final regions = {
      group.memberIds.first: CargoRegion.rearRight,
      group.memberIds.last: CargoRegion.frontLeft,
    };
    final preview = HarborSession.queries.previewBalance(
      s.state,
      assignments,
      areaId: s.interactionAreaId,
      groupId: group.id,
      balanceRegions: regions,
    );
    expect(preview[ship], isNotNull);
    expect(s.state, same(before));
    expect(c.send(target, balanceRegions: regions)!.isApplied, isTrue);
    final actual = s.state.transfer.fleet.shipById(ship)!.balance!;
    if (s.state.futureMoves.pending.isEmpty) {
      expect(
        actual.assignments,
        containsPair(group.memberIds.first, CargoRegion.rearRight),
      );
      expect(
        actual.assignments,
        containsPair(group.memberIds.last, CargoRegion.frontLeft),
      );
    } else {
      expect(
        s.state.futureMoves.pending.single.members
            .map((m) => m.balanceReservation!.region)
            .toSet(),
        regions.values.toSet(),
      );
    }
  });

  testWidgets('Tap route requires a region before a move is committed', (
    t,
  ) async {
    final level = CargoBalanceDevelopmentLevel.build(manualPlacement: true);
    final s = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    addTearDown(s.dispose);
    await pump(t, level, s, language: 'tr');
    await reveal(t, level, cargo);
    await t.tap(find.byKey(ValueKey('arena-${cargo.value}')));
    await t.pumpAndSettle();
    expect(s.state.movesUsed, 0);
    await t.tap(find.byKey(const ValueKey('dense-dock-dock-a')));
    await t.pumpAndSettle();
    expect(find.text('Yük bölgesini seç'), findsOneWidget);
    await button(t, 'manual-region-${cargo.value}-frontLeft');
    await button(t, 'manual-balance-confirm');
    expect(s.state.movesUsed, 1);
    expect(
      s.state.transfer.fleet.shipById(ship)!.balance!.assignments[cargo],
      CargoRegion.frontLeft,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Drag opens explicit region picker; cancel is free; confirm commits once',
    (t) async {
      final level = CargoBalanceDevelopmentLevel.build(manualPlacement: true);
      final s = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(s.dispose);
      await pump(t, level, s);
      await reveal(t, level, cargo);
      final dock = find.byKey(const ValueKey('dense-dock-dock-a'));
      final before = s.state;
      await drag(t, cargo, dock);
      final confirm = find.byKey(const ValueKey('manual-balance-confirm'));
      expect(t.widget<FilledButton>(confirm).onPressed, isNull);
      await button(t, 'manual-balance-cancel');
      expect(s.state, same(before));
      await reveal(t, level, cargo);
      await drag(t, cargo, dock);
      await button(t, 'manual-region-${cargo.value}-rearRight');
      expect(t.widget<FilledButton>(confirm).onPressed, isNotNull);
      expect(s.state, same(before));
      await button(t, 'manual-balance-confirm');
      expect(s.state.movesUsed, 1);
      expect(
        s.state.transfer.fleet.shipById(ship)!.balance!.assignments[cargo],
        CargoRegion.rearRight,
      );
      expect(t.takeException(), isNull);
    },
  );
}
