// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/prototype/harbor_game_art.dart';

import 'dense_harbor_widget_test.dart' show pump, reveal, drag, send;

void main() {
  for (final size in [const Size(320, 568), const Size(768, 1024)]) {
    testWidgets('FIFO departure keeps its manifest and dock scale at $size', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final level = DenseArenaExamples.build(ArenaExample.simple);
      final session = HarborSession(configuration: level.configuration);
      addTearDown(session.dispose);
      final firstWave = level.walkthrough.take(4).toList();
      for (final (id, ship) in firstWave.take(3)) {
        send(session, id, ship.value);
      }
      await pump(t, level, session);
      final dock = find.byKey(const ValueKey('dense-dock-dock-a'));
      Finder ships() =>
          find.descendant(of: dock, matching: find.byType(HarborShipArt));
      final originalSize = t.getSize(ships());
      expect(
        t.widget<HarborShipArt>(ships()).cargo.map((c) => c.id),
        firstWave.take(3).map((step) => step.$1),
      );
      await reveal(t, level, firstWave.last.$1);
      await drag(t, firstWave.last.$1, dock, settle: false);
      expect(session.busy, isTrue);
      expect(
        session.state.transfer.fleet.pointById(EntityId('dock-a'))!.ship!.id,
        EntityId('gold-a'),
      );
      expect(ships(), findsNWidgets(2));
      final incoming = ships().at(0), outgoing = ships().at(1);
      expect(t.widget<HarborShipArt>(incoming).cargo, isEmpty);
      expect(
        t.widget<HarborShipArt>(incoming).acceptanceColor,
        EntityId('gold'),
      );
      expect(
        t.widget<HarborShipArt>(outgoing).cargo.map((c) => c.id),
        firstWave.map((step) => step.$1),
      );
      expect(t.getSize(incoming), originalSize);
      expect(t.getSize(outgoing), originalSize);
      final start = t.getTopLeft(outgoing);
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getTopLeft(outgoing).dx, greaterThan(start.dx));
      expect(t.getSize(outgoing), originalSize);
      await t.pumpAndSettle();
      expect(session.busy, isFalse);
      expect(ships(), findsOneWidget);
      expect(session.state.movesUsed, 4);
      expect(t.takeException(), isNull);
    });
  }
}
