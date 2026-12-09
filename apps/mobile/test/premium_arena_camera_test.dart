// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/prototype/arena_camera_projection.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';

import 'dense_harbor_widget_test.dart' as legacy;

void main() {
  test('Every camera fits bounds and maps a point through the inverse', () {
    const world = Rect.fromLTWH(15, 21, 530, 270);
    const viewport = Size(335, 420);
    for (final iso in [false, true]) {
      for (var q = 0; q < 4; q++) {
        final projection = ArenaCameraProjection(
          quarterTurns: q,
          isometric: iso,
        );
        final matrix = projection.fit(world, viewport);
        final controller = TransformationController(matrix);
        for (final point in [
          world.topLeft,
          world.topRight,
          world.bottomLeft,
          world.bottomRight,
          world.center,
        ]) {
          final screen = Offset(
            matrix.entry(0, 0) * point.dx +
                matrix.entry(0, 1) * point.dy +
                matrix.entry(0, 3),
            matrix.entry(1, 0) * point.dx +
                matrix.entry(1, 1) * point.dy +
                matrix.entry(1, 3),
          );
          expect(screen.dx, inInclusiveRange(0, viewport.width));
          expect(screen.dy, inInclusiveRange(0, viewport.height));
          expect((controller.toScene(screen) - point).distance, lessThan(.001));
        }
        final focal = viewport.center(Offset.zero);
        final before = controller.toScene(focal);
        controller.value = ArenaCameraProjection.zoom(matrix, focal, 1.2);
        expect((controller.toScene(focal) - before).distance, lessThan(.001));
        controller.dispose();
      }
    }
  });
  testWidgets(
    'Production camera changes preserve Core and keep cargo hit geometry',
    (t) async {
      final campaign = PhysicalContentRouting.campaign(candidateEnabled: true);
      final level = PhysicalContentRouting.journeyLevel(
        campaign.startLevelId,
        candidateEnabled: true,
      );
      final session = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(session.dispose);
      t.view.physicalSize = const Size(768, 1024);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await legacy.pump(t, level, session);
      final before = session.state;
      final camera = t
          .widget<InteractiveViewer>(find.byKey(const ValueKey('arena-camera')))
          .transformationController!;
      final initial = List<double>.of(camera.value.storage);
      Future<void> choose(String key) async {
        await t.tap(find.byKey(const ValueKey('arena-view-menu')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(ValueKey(key)));
        await t.pumpAndSettle();
        expect(session.state, same(before));
      }

      await choose('camera-top');
      expect(camera.value.storage, isNot(equals(initial)));
      await choose('camera-right');
      await choose('camera-left');
      await choose('camera-iso');
      await choose('camera-side-docks');
      final dock = t.getRect(
        find.byKey(
          ValueKey('dense-dock-${session.view.loadingPoints.first.id.value}'),
        ),
      );
      final arena = t.getRect(find.byKey(const ValueKey('dense-arena')));
      expect(dock.left, greaterThanOrEqualTo(arena.right - 1));
      await choose('camera-side-docks');
      final tokens = t
          .widgetList<PhysicalCargoToken>(find.byType(PhysicalCargoToken))
          .where((w) => !w.blocked && !w.pending);
      expect(tokens, isNotEmpty);
      final candidate = tokens.firstWhere(
        (w) => find
            .byKey(ValueKey('arena-${w.cargo.id.value}'))
            .hitTestable()
            .evaluate()
            .isNotEmpty,
      );
      final finder = find.byKey(ValueKey('arena-${candidate.cargo.id.value}'));
      expect(finder.hitTestable(), findsOneWidget);
      // A candidate's exact polygon center transforms through the same live world.
      final box = t.renderObject<RenderBox>(finder);
      final path = PhysicalCargoClipper(candidate.placement).getClip(box.size);
      expect(path.contains(box.size.center(Offset.zero)), isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
