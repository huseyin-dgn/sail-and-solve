import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/spatial_arena_levels.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

void main() {
  for (final example in SpatialArenaExample.values) {
    testWidgets('small spatial target ambiguity and exact selection $example', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPadding);
      final level = SpatialArenaExamples.build(example);
      final session = HarborSession(
        configuration: level.configuration,
        autoTick: false,
      );
      addTearDown(session.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DenseHarborScreen(level: level, session: session),
        ),
      );
      await t.pumpAndSettle();
      final id = level.walkthrough.first.$1;
      final token = find.byKey(ValueKey('arena-${id.value}'));
      final visual = t.getRect(token);
      final expanded = Rect.fromCenter(
        center: visual.center,
        width: 44,
        height: 44,
      );
      final tokens = t
          .widgetList<ArenaCargoToken>(find.byType(ArenaCargoToken))
          .toList();
      final boxes = {
        for (final w in tokens)
          w.cargo.id: t.renderObject<RenderBox>(
            find.byKey(ValueKey('arena-${w.cargo.id.value}')),
          ),
      };
      final hulls = {
        for (final w in tokens)
          w.cargo.id: Pro04CargoClipper(
            long: w.cargo.capacityUnits > 1,
            vertical: w.placement?.rotation.swapsAxes ?? false,
          ).getClip(boxes[w.cargo.id]!.size),
      };
      bool contains(ArenaCargoToken w, Offset point) {
        final box = boxes[w.cargo.id]!;
        final local = box.globalToLocal(point);
        return (Offset.zero & box.size).contains(local) &&
            hulls[w.cargo.id]!.contains(local);
      }

      final own = tokens.singleWhere((w) => w.cargo.id == id);
      final conflicts = <String>{};
      var conflictingSamples = 0;
      for (var y = expanded.top + .5; y < expanded.bottom; y++) {
        for (var x = expanded.left + .5; x < expanded.right; x++) {
          final point = Offset(x, y);
          if (contains(own, point)) continue;
          final others = tokens.where(
            (w) => w.cargo.id != id && contains(w, point),
          );
          if (others.isNotEmpty) {
            conflictingSamples++;
            conflicts.addAll(others.map((w) => w.cargo.id.value));
          }
        }
      }
      final before = session.state;
      final frontToBack = level.layout.backToFront.reversed
          .map((p) => tokens.where((w) => w.cargo.id == p.cargoId).firstOrNull)
          .whereType<ArenaCargoToken>()
          .toList();
      ArenaCargoToken? owner(Offset point) =>
          frontToBack.where((w) => contains(w, point)).firstOrNull;
      bool selected() => t
          .widget<ArenaCargoToken>(
            find.ancestor(of: token, matching: find.byType(ArenaCargoToken)),
          )
          .highlight;
      final visiblePoints = <Offset>[];
      final box = boxes[id]!;
      for (final y in [.25, .5, .75]) {
        for (final x in [.25, .5, .75]) {
          final point = box.localToGlobal(
            Offset(box.size.width * x, box.size.height * y),
          );
          if (owner(point)?.cargo.id == id) visiblePoints.add(point);
        }
      }
      expect(visiblePoints.length, greaterThanOrEqualTo(3));
      for (final point in visiblePoints) {
        expect(
          t.hitTestOnBinding(point).path.any((e) => identical(e.target, box)),
          isTrue,
        );
        await t.tapAt(point);
        await t.pumpAndSettle();
        expect(selected(), isTrue);
        expect(session.state, same(before)); // moves, weight and locations too
        await t.tapAt(point);
        await t.pumpAndSettle();
        expect(selected(), isFalse);
      }
      // A real overlap keeps the top load's existing priority over lower ones.
      final overlap = visiblePoints.firstWhere(
        (point) => tokens.any(
          (w) => w.cargo.id != id && w.blocked && contains(w, point),
        ),
      );
      await t.tapAt(overlap);
      await t.pumpAndSettle();
      expect(selected(), isTrue);
      expect(
        t
            .widgetList<ArenaCargoToken>(find.byType(ArenaCargoToken))
            .where((w) => w.highlight)
            .map((w) => w.cargo.id),
        [id],
      );
      expect(session.state, same(before));
      // Transparent corners inside the RenderBox must not steal another
      // polygon's hit. Compare actual Flutter dispatch with draw precedence.
      final corners = [
        for (final x in [.01, .99])
          for (final y in [.01, .99])
            box.localToGlobal(Offset(box.size.width * x, box.size.height * y)),
      ].where((point) => !contains(own, point)).toList();
      expect(corners, isNotEmpty);
      for (final point in corners) {
        final hits = t.hitTestOnBinding(point).path;
        expect(hits.any((e) => identical(e.target, box)), isFalse);
        final expected = owner(point);
        if (expected != null) {
          expect(
            hits.any((e) => identical(e.target, boxes[expected.cargo.id])),
            isTrue,
          );
        }
        await t.tapAt(point);
        await t.pumpAndSettle();
        expect(session.state, same(before));
      }
      // Empty ground outside every polygon clears, without selecting a fringe.
      final world = t.renderObject<RenderBox>(find.byType(DenseArenaCanvas));
      final outside = world.localToGlobal(
        Offset(level.layout.size.width - 5, level.layout.size.height - 5),
      );
      expect(owner(outside), isNull);
      await t.tapAt(outside);
      await t.pumpAndSettle();
      expect(selected(), isFalse);
      expect(session.state, same(before));
      // Visible blocked cargo remains inspection-only and cannot become a move.
      final blockedPoints = <Offset>[];
      for (final w in tokens.where((w) => w.blocked)) {
        final b = boxes[w.cargo.id]!;
        for (final x in [.1, .5, .9]) {
          for (final y in [.1, .5, .9]) {
            final point = b.localToGlobal(
              Offset(b.size.width * x, b.size.height * y),
            );
            if (owner(point)?.cargo.id == w.cargo.id) blockedPoints.add(point);
          }
        }
      }
      expect(blockedPoints, isNotEmpty);
      await t.tapAt(blockedPoints.first);
      await t.pumpAndSettle();
      expect(session.state, same(before));
      await t.tapAt(outside);
      await t.pumpAndSettle();
      // Full-size alternative selects this exact load, without a move.
      final picker = find.text('Yük seç');
      expect(picker.hitTestable(), findsOneWidget);
      expect(t.getRect(picker).center.dy, lessThan(568 - 16));
      await t.tap(picker);
      await t.pumpAndSettle();
      final item = find.byKey(ValueKey('pick-${id.value}'));
      await t.ensureVisible(item);
      await t.pumpAndSettle();
      expect(t.getSize(item).height, greaterThanOrEqualTo(44));
      await t.tap(item);
      await t.pumpAndSettle();
      expect(selected(), isTrue);
      expect(session.state, same(before));
      expect(tokens.where((w) => w.blocked), isNotEmpty);
      expect(find.text('Yük seç').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final file = File(
          '../../build/regression-closure/touch-${example.name}.json',
        );
        await file.parent.create(recursive: true);
        await file.writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'example': example.name,
            'cargo': id.value,
            'visualWidth': visual.width,
            'visualHeight': visual.height,
            'proposedTargetWidth': 44,
            'proposedTargetHeight': 44,
            'onePixelSamplesInsideOtherPolygonsOutsideOwn': conflictingSamples,
            'conflictingCargoIds': conflicts.toList()..sort(),
          }),
        );
      });
      await t.pumpWidget(const SizedBox());
    });
  }
}
