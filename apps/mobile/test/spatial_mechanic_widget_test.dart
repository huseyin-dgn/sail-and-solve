// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/spatial_arena_levels.dart';
import 'package:mobile/development/transformation_level.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, button;

void main() {
  testWidgets(
    'one matching ship auto-sends once even on double tap',
    (t) async {
      final level = SpatialArenaExamples.tactical();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final cargo = EntityId('tactical-red-a');
      expect(s.select(cargo)!.options.targets, hasLength(1));
      await reveal(t, level, cargo);
      final point = t.getCenter(find.byKey(ValueKey('arena-${cargo.value}')));
      await t.tapAt(point);
      await t.tapAt(point);
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(s.state.movesUsed, 1);
      expect(
        s.state.transfer.locate(cargo)!.kind,
        CargoLocationKind.departedShip,
      );
    },
  );
  testWidgets('Consequence point is a direct tap target', (t) async {
    final level = ConsequenceDevelopmentLevel.build(futureMove: false);
    final s = HarborSession(configuration: level.configuration);
    addTearDown(s.dispose);
    await pump(t, level, s);
    final cargo = s.view.accessibleCargo
        .firstWhere(
          (source) => s.select(source.cargoId)!.options.areaTargets.isNotEmpty,
        )
        .cargoId;
    await reveal(t, level, cargo);
    final before = s.state;
    await button(t, 'arena-${cargo.value}');
    expect(s.state, same(before));
    await button(t, 'consequence-transfer-bridge');
    expect(s.state.movesUsed, 1);
    expect(
      s.state.transfer.locate(cargo)!.kind,
      CargoLocationKind.transferPoint,
    );
    expect(find.byType(AlertDialog), findsNothing);
  });
  testWidgets(
    'scene inputs feed station preview; background closes it and pauses safely',
    (t) async {
      final level = TransformationDevelopmentLevel.build();
      final s = HarborSession(configuration: level.configuration);
      addTearDown(s.dispose);
      await pump(t, level, s);
      final before = s.state;
      for (final i in [0, 3]) {
        final cargo = DenseArenaExamples.cargoId(ArenaExample.medium, 0, i);
        await reveal(t, level, cargo);
        await button(t, 'arena-${cargo.value}');
      }
      expect(s.state, same(before));
      await button(t, 'open-transformation');
      expect(
        find.byKey(const ValueKey('transformation-dialog')),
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
      expect(s.state, same(before));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.paused);
      expect(s.state.movesUsed, 0);
      expect(s.view.stations.single.rights, 3);
      expect(find.byKey(const ValueKey('transformation-dialog')), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(s.state.status, GameSessionStatus.paused);
      expect(t.takeException(), isNull);
    },
  );
}
