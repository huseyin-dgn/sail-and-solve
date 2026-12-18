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

import 'dense_harbor_widget_test.dart' as harness;
import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as capture;
import 'support/refinement_03_journey.dart';
import 'support/refinement_03_loss.dart';
import 'test_store.dart';

void main() {
  for (final name in [
    'journey-standard',
    'journey-dense-stacks',
    'toy-containers',
    'multiple-wagons',
    'transformation-valid',
    'transformation-unavailable',
    'consequence-transfer-cargo',
    'journey-no-legal-moves',
    'journey-loss-result',
    'endless',
    'small-phone',
  ]) {
    testWidgets('final gameplay render $name', (t) async {
      final size = name == 'small-phone'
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
      final production =
          name.startsWith('transformation-') ||
              name == 'consequence-transfer-cargo'
          ? journeyTwo(
              beforeSplit: name == 'transformation-valid',
              crossings: 1,
            )
          : null;
      final loss =
          name == 'journey-no-legal-moves' || name == 'journey-loss-result'
          ? noLegalMovesScene()
          : null;
      final dense =
          const {'journey-dense-stacks', 'multiple-wagons'}.contains(name)
          ? campaign.levels
                .map((e) => e.buildConfiguration())
                .firstWhere(
                  (c) =>
                      c.initialCargoIds.length >= 24 &&
                      c.initialTransfer.yard.activeTrains
                              .expand((t) => t.activeWagons)
                              .length >
                          1,
                )
          : null;
      final level =
          production?.level ??
          loss?.level ??
          (dense == null
              ? null
              : PhysicalContentRouting.journeyLevel(dense.id)) ??
          endless?.level ??
          ((name == 'journey-standard' || name == 'small-phone')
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
          production?.session ??
          loss?.session ??
          endless?.harbor ??
          HarborSession(configuration: level.configuration, autoTick: false);
      addTearDown(() {
        if (endless != null) {
          endless.dispose();
        } else {
          session.dispose();
        }
      });
      final root = GlobalKey();
      await t.pumpWidget(
        AppScope(
          session: app,
          child: RepaintBoundary(
            key: root,
            child: MaterialApp(
              theme: AppTheme.light.copyWith(
                textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
                primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
                  fontFamily: 'Roboto',
                ),
              ),
              debugShowCheckedModeBanner: false,
              locale: const Locale('tr'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: DenseHarborScreen(
                session: session,
                level: level,
                journeyTitle: name == 'endless' ? 'Endless · 1' : null,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (name.startsWith('transformation-')) {
        await harness.button(t, 'open-transformation');
        if (name == 'transformation-valid') {
          final options = HarborSession.queries.transformations(
            session.state,
            areaId: session.interactionAreaId,
          );
          final choice = options.choices.firstWhere(
            (c) => c.recipeId.value.endsWith('/split'),
          );
          await harness.button(t, 'recipe-${choice.recipeId.value}');
          await harness.button(
            t,
            'transform-input-${choice.sources.keys.single.value}',
          );
        }
      }
      if (name == 'multiple-wagons') {
        expect(
          session.view.activeTrains.expand((t) => t.activeWagons).length,
          greaterThan(1),
        );
      }
      if (loss != null) {
        expect(session.outcome.kind, GameOutcomeKind.lost);
        expect(session.outcome.legalMoves.count, 0);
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
          '../../build/ui-refinement-03/screenshots/${switch (name) {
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
