// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/physical_development_content.dart';

import 'dense_harbor_widget_test.dart' as harness;

void main() {
  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  testWidgets(
    'decorative inventory is absent while wagon cargo follows real moves',
    (t) async {
      phone(t);
      final level = DenseArenaExamples.build(ArenaExample.medium);
      final session = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(session.dispose);
      await harness.pump(t, level, session);
      final strip = find.byKey(const ValueKey('wagon-inventory-scroll'));
      final count = session.view.activeTrains
          .expand((t) => t.activeWagons)
          .fold<int>(0, (n, w) => n + w.cargo.length);
      expect(strip, findsNothing);
      final moved = DenseArenaExamples.cargoId(ArenaExample.medium, 0, 0);
      harness.send(session, moved, 'red-a');
      await t.pumpAndSettle();
      expect(
        session.view.activeTrains
            .expand((t) => t.activeWagons)
            .fold<int>(0, (n, w) => n + w.cargo.length),
        count - 1,
      );
      expect(
        find.byKey(ValueKey('wagon-cargo-preview-${moved.value}')),
        findsNothing,
      );
      expect(strip, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'remaining arena keeps mystery color private until Core reveals it',
    (t) async {
      phone(t);
      final level = PhysicalDevelopmentContent.mysteryFlow();
      final session = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(session.dispose);
      await harness.pump(t, level, session);
      final mystery = EntityId('physical-mystery-flow-v2/cargo-0-0');
      expect(session.state.transfer.yard.isColorMasked(mystery), isTrue);
      expect(
        find.byKey(ValueKey('wagon-cargo-preview-${mystery.value}')),
        findsNothing,
      );
      for (final index in [1, 2]) {
        final selected = session.select(
          EntityId('physical-mystery-flow-v2/cargo-0-$index'),
        )!;
        expect(
          session
              .move(
                selected,
                CargoDestination.ship(selected.options.targets.single.shipId),
              )!
              .isApplied,
          isTrue,
        );
        session.finishAnimation(session.transition!.serial);
        await t.pumpAndSettle();
        expect(session.state.transfer.yard.isColorMasked(mystery), index == 1);
        expect(
          find.byKey(ValueKey('wagon-cargo-preview-${mystery.value}')),
          findsNothing,
        );
      }
      expect(t.takeException(), isNull);
    },
  );
}
