import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/consequence_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/linked_cargo_level.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/development/transformation_level.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as capture;
import 'test_store.dart';

void main() {
  for (final name in [
    'journey-standard',
    'journey-small-phone',
    'consequence-a',
    'consequence-transfer-ready',
    'consequence-small-phone',
    'dense-stacks',
    'multiple-wagons',
    'depot-filled',
    'endless',
  ]) {
    testWidgets('final gameplay render $name', (t) async {
      final size = name.endsWith('small-phone')
          ? const Size(320, 568)
          : const Size(393, 852);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await capture.fonts(t);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final campaign = PhysicalContentRouting.campaign(candidateEnabled: true);
      final endless = name == 'endless'
          ? EndlessController(
              app: app,
              configuration: PhysicalContentRouting.endless(paidHintLimit: 0),
              sessionId: EntityId('art-review-endless'),
              autoTick: false,
            )
          : null;
      final level =
          endless?.level ??
          (name.startsWith('journey')
              ? PhysicalContentRouting.journeyLevel(
                  campaign.startLevelId,
                  candidateEnabled: true,
                )
              : name == 'future-move'
              ? FutureMoveDevelopmentLevel.build()
              : name.startsWith('consequence')
              ? ConsequenceDevelopmentLevel.build()
              : name == 'linked-cargo'
              ? LinkedCargoDevelopmentLevel.build()
              : name == 'transformation'
              ? TransformationDevelopmentLevel.build()
              : DenseArenaExamples.build(
                  name == 'depot-filled'
                      ? ArenaExample.simple
                      : ArenaExample.medium,
                ));
      final session =
          endless?.harbor ??
          HarborSession(configuration: level.configuration, autoTick: false);
      addTearDown(() {
        if (endless != null) {
          endless.dispose();
        } else {
          session.dispose();
        }
      });
      if (name == 'consequence-b') {
        session.setInteractionArea(session.view.consequence.areas.last.id);
      }
      if (name == 'depot-filled') {
        // Fill all five capacity units through real legal session commands.
        for (final (wagon, item, ship) in [
          (0, 0, 'red-a'),
          (0, 1, 'blue-a'),
          (0, 2, null),
          (0, 3, 'red-b'),
          (0, 4, 'blue-a'),
          (0, 5, null),
          (1, 0, 'red-a'),
          (1, 1, 'blue-a'),
          (1, 2, null),
          (0, 0, null),
        ]) {
          final id = DenseArenaExamples.cargoId(
            ArenaExample.simple,
            wagon,
            item,
          );
          final selection = session.select(id);
          expect(selection, isNotNull);
          expect(
            session
                .move(
                  selection!,
                  ship == null
                      ? CargoDestination.storage(session.view.storage.id)
                      : CargoDestination.ship(EntityId(ship)),
                  confirmStorage: true,
                )!
                .isApplied,
            isTrue,
          );
          if (session.transition != null)
            session.finishAnimation(session.transition!.serial);
        }
        expect(
          session.view.storage.usedCapacity,
          session.view.storage.capacity,
        );
      }
      final root = GlobalKey();
      await t.pumpWidget(
        AppScope(
          session: app,
          child: MaterialApp(
            theme: AppTheme.light,
            debugShowCheckedModeBanner: false,
            locale: const Locale('tr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: root,
              child: DenseHarborScreen(
                session: session,
                level: level,
                journeyTitle: name == 'endless' ? 'Endless · 1' : null,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (name == 'consequence-transfer-ready') {
        final cargo = session.state.transfer.allCargo.firstWhere(
          (cargo) =>
              session.select(cargo.id)?.options.areaTargets.isNotEmpty == true,
        );
        await t.tap(find.byKey(ValueKey('arena-${cargo.id.value}')));
        await t.pumpAndSettle();
      }
      if (name == 'multiple-wagons') {
        expect(
          session.view.activeTrains.expand((t) => t.activeWagons).length,
          greaterThan(1),
        );
      }
      final context = t.element(find.byType(DenseHarborScreen));
      await t.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/art/quayside_hd_stone.webp'),
          context,
        );
        for (final img
            in t
                .widgetList<Image>(find.byType(Image))
                .map((x) => x.image)
                .toSet()) {
          await precacheImage(img, context);
        }
      });
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final boundary =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final im = await boundary.toImage();
        final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
        final f = File(
          '../../build/ui-refinement-02/screenshots/${switch (name) {
            'journey-small-phone' => 'small-phone',
            'dense-stacks' => 'journey-dense-stacks',
            'consequence-a' => 'consequence',
            _ => name,
          }}.png',
        );
        await f.parent.create(recursive: true);
        await f.writeAsBytes(bytes!.buffer.asUint8List());
        im.dispose();
      });
      await t.pumpWidget(const SizedBox());
    });
  }
}
