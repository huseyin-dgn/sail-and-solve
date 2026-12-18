// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/spatial_arena_levels.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    for (final example in SpatialArenaExample.values) {
      testWidgets(
        '$example fixed arena, polygon selection and tap send at $size',
        (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          addTearDown(t.view.resetPadding);
          final level = SpatialArenaExamples.build(example);
          final s = HarborSession(configuration: level.configuration);
          addTearDown(s.dispose);
          final turkish = size.width == 320;
          await t.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              locale: Locale(turkish ? 'tr' : 'en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: DenseHarborScreen(level: level, session: s),
            ),
          );
          await t.pumpAndSettle();
          final camera = t.widget<InteractiveViewer>(
            find.byKey(const ValueKey('arena-camera')),
          );
          expect(camera.panEnabled, isFalse);
          expect(camera.scaleEnabled, isFalse);
          expect(find.byKey(const ValueKey('zoom-in')), findsNothing);
          final matrix = camera.transformationController!.value.clone();
          final (cargo, ship) = level.walkthrough.first;
          final token = find.byKey(ValueKey('arena-${cargo.value}'));
          // Cargo follows its polygon; standard controls retain 44px targets.
          // Multi-point, overlap and picker contracts are exercised for all
          // three small-screen fixtures in regression_closure_test.dart.
          final before = s.state;
          await t.tap(token);
          await t.pumpAndSettle();
          expect(s.state, same(before));
          expect(find.byType(AlertDialog), findsNothing);
          final visual = t.widget<ArenaCargoToken>(
            find.ancestor(of: token, matching: find.byType(ArenaCargoToken)),
          );
          expect(visual.highlight, isTrue);
          // Reselect cancels, and a background tap also cancels without commands.
          await t.tap(token);
          await t.pumpAndSettle();
          expect(
            t
                .widget<ArenaCargoToken>(
                  find.ancestor(
                    of: token,
                    matching: find.byType(ArenaCargoToken),
                  ),
                )
                .highlight,
            isFalse,
          );
          await t.tap(token);
          await t.pumpAndSettle();
          final world = t.renderObject<RenderBox>(
            find.byType(DenseArenaCanvas),
          );
          await t.tapAt(
            world.localToGlobal(
              Offset(
                level.layout.size.width - 5.0,
                level.layout.size.height - 5.0,
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(
            t
                .widget<ArenaCargoToken>(
                  find.ancestor(
                    of: token,
                    matching: find.byType(ArenaCargoToken),
                  ),
                )
                .highlight,
            isFalse,
          );
          await t.tap(token);
          await t.pumpAndSettle();
          final dock = s.state.transfer.fleet.pointForShip(ship)!;
          await t.tap(find.byKey(ValueKey('dense-dock-${dock.id.value}')));
          await t.pumpAndSettle();
          expect(s.state.movesUsed, 1);
          expect(s.state.transfer.locate(cargo)!.address.ownerId, ship);
          expect(camera.transformationController!.value, matrix);
          final pause = find.byKey(const ValueKey('dense-pause'));
          expect(t.getSize(pause), const Size(44, 44));
          await t.tap(pause);
          await t.pumpAndSettle();
          expect(s.state.status, GameSessionStatus.paused);
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(find.byKey(const ValueKey('level-hard')), findsNothing);
          final paused = s.state;
          // A queued callback cannot bypass the pause barrier.
          visual.onTap();
          await t.pump();
          expect(s.state, same(paused));
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
