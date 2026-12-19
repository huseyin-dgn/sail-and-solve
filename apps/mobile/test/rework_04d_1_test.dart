import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'dense_harbor_widget_test.dart' as actions;
import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as fonts;
import 'support/refinement_03_journey.dart';
import 'test_store.dart';

({GameConfiguration config, EntityId area, int visible}) denseProduction({
  bool preferVariety = false,
}) {
  ({GameConfiguration config, EntityId area, int visible})? best;
  var bestScore = -1;
  for (final entry in PhysicalContentRouting.campaign().levels) {
    final config = entry.buildConfiguration();
    if (config.consequence?.enabled != true) continue;
    final yard = config.initialTransfer.yard;
    for (final area in config.consequence!.areas) {
      final visible = yard.trains
          .where((t) => area.trainIds.contains(t.id))
          .expand((t) => t.activeWagons)
          .expand((w) => w.cargo)
          .where((cargo) => !yard.isFullyOccluded(cargo.id))
          .toList();
      final geometry = yard.physicalIndex!.geometry;
      final square = visible.any((c) => c.capacityUnits == 1);
      final vertical = visible.any(
        (c) =>
            c.capacityUnits > 1 &&
            geometry.placements[c.id]!.footprint.longAxis.y.abs() >
                geometry.placements[c.id]!.footprint.longAxis.x.abs(),
      );
      final horizontal = visible.any(
        (c) =>
            c.capacityUnits > 1 &&
            geometry.placements[c.id]!.footprint.longAxis.x.abs() >
                geometry.placements[c.id]!.footprint.longAxis.y.abs(),
      );
      final layered = visible.any((c) => geometry.placements[c.id]!.layer > 0);
      final score =
          visible.length +
          (preferVariety
              ? (vertical ? 10000 : 0) +
                    (horizontal ? 1000 : 0) +
                    (square ? 100 : 0) +
                    (layered ? 10 : 0)
              : 0);
      if (score > bestScore) {
        bestScore = score;
        best = (config: config, area: area.id, visible: visible.length);
      }
    }
  }
  return best!;
}

void main() {
  const artFix = bool.fromEnvironment('CAPTURE_04D_ART_FIX');
  const restored = bool.fromEnvironment('CAPTURE_GAMEPLAY_RESTORE');
  const polish = bool.fromEnvironment('CAPTURE_FINAL_POLISH');
  const verifyInactive = bool.fromEnvironment('VERIFY_TUTORIAL_INACTIVE');
  for (final (name, size)
      in polish
          ? [
              ('polish-standard', const Size(393, 852)),
              ('polish-se', const Size(375, 667)),
              ('polish-small', const Size(320, 568)),
              ('polish-360', const Size(360, 640)),
              ('polish-large', const Size(430, 932)),
            ]
          : restored
          ? [
              ('restored-standard', const Size(393, 852)),
              ('restored-dense', const Size(393, 852)),
              ('restored-se', const Size(375, 667)),
            ]
          : artFix
          ? [
              ('dense-toys', const Size(393, 852)),
              ('dense-se', const Size(375, 667)),
              ('transformation', const Size(393, 852)),
              ('mixed-layer', const Size(393, 852)),
            ]
          : [
              ('journey', const Size(393, 852)),
              ('iphone-se', const Size(375, 667)),
              ('dense-small', const Size(320, 568)),
              ('dense-toys', const Size(393, 852)),
              ('transformation', const Size(393, 852)),
              ('transfer', const Size(393, 852)),
            ]) {
    testWidgets('04D-1 production visual and interaction $name', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPadding);
      await fonts.fonts(t);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      if (verifyInactive) {
        for (var i = 1; i <= 10; i++) {
          await app.recordContextualTutorial(
            'T${i.toString().padLeft(2, '0')}',
            TutorialStatus.completed,
          );
        }
      }
      final campaign = PhysicalContentRouting.campaign();
      final journey = name == 'transformation' || name == 'transfer'
          ? journeyTwo(beforeSplit: name == 'transformation', crossings: 0)
          : null;
      final dense =
          name.startsWith('dense') ||
              name == 'mixed-layer' ||
              name == 'restored-dense' ||
              name == 'restored-se' ||
              name == 'polish-se' ||
              name == 'polish-small' ||
              name == 'polish-360' ||
              name == 'polish-large'
          ? denseProduction(preferVariety: name == 'mixed-layer')
          : null;
      final level =
          journey?.level ??
          PhysicalContentRouting.journeyLevel(
            dense?.config.id ?? campaign.startLevelId,
          );
      final s =
          journey?.session ??
          HarborSession(configuration: level.configuration, autoTick: false);
      addTearDown(s.dispose);
      if (dense != null) s.setInteractionArea(dense.area);
      if (name == 'transfer')
        s.setInteractionArea(
          s.state.transfer
              .locate(EntityId('endless/17/initial/red-a'))!
              .areaId!,
        );
      final root = GlobalKey();
      await t.pumpWidget(
        AppScope(
          session: app,
          child: RepaintBoundary(
            key: root,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light.copyWith(
                textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
                primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
                  fontFamily: 'Roboto',
                ),
              ),
              locale: const Locale('tr'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: DenseHarborScreen(
                level: level,
                session: s,
                contextualTutorials: verifyInactive,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (name == 'transformation') {
        await actions.button(t, 'open-transformation');
        final choice = HarborSession.queries
            .transformations(s.state, areaId: s.interactionAreaId)
            .choices
            .firstWhere((c) => c.recipeId.value.endsWith('/split'));
        await actions.button(t, 'recipe-${choice.recipeId.value}');
        await actions.button(
          t,
          'transform-input-${choice.sources.keys.single.value}',
        );
        expect(
          find.byKey(const ValueKey('transformation-equation')),
          findsOneWidget,
        );
      }
      EntityId? transferId;
      if (name == 'transfer') {
        transferId = EntityId('endless/17/initial/red-a');
        final point = s.configuration.consequence!.transferPoints.single;
        final routeButton = find.byKey(
          ValueKey('consequence-transfer-${point.id.value}'),
        );
        final gesture = find.descendant(
          of: routeButton,
          matching: find.byType(GestureDetector),
        );
        expect(t.widget<GestureDetector>(gesture).onTap, isNull);
        await actions.button(t, 'arena-${transferId.value}');
        expect(t.widget<GestureDetector>(gesture).onTap, isNotNull);
        expect(find.byIcon(Icons.move_to_inbox_rounded), findsOneWidget);
      }
      if (name == 'dense-toys') {
        final visible = t
            .widgetList<PhysicalCargoToken>(find.byType(PhysicalCargoToken))
            .firstWhere((w) => !w.blocked && !w.pending);
        await actions.button(t, 'arena-${visible.cargo.id.value}');
      }
      if (restored || polish) {
        final center = find.byKey(const ValueKey('gameplay-control-center'));
        final panel = find.byKey(const ValueKey('vertical-area-panel'));
        final arena = find.byKey(const ValueKey('dense-arena'));
        expect(
          t.getSize(center).height,
          greaterThanOrEqualTo(size.height < 740 ? 48 : 128),
        );
        expect(
          t.getRect(panel).right,
          lessThanOrEqualTo(t.getRect(arena).left + 1),
        );
        expect(t.getRect(panel).top, closeTo(t.getRect(arena).top, 1));
        expect(
          find.byKey(const ValueKey('compact-area-controls')),
          findsNothing,
        );
        expect(
          t.getSize(find.byKey(const ValueKey('gameplay-berths'))).height,
          greaterThanOrEqualTo(
            size.height < 640
                ? 88
                : size.height < 740
                ? 100
                : 126,
          ),
        );
        for (final key in [
          'level-metric-0',
          'quayside-clock',
          'wagon-inventory-scroll',
          'arena-view-menu',
          'cargo-picker',
          'zoom-fit',
        ]) {
          expect(find.byKey(ValueKey(key)), findsNothing);
        }
        expect(
          find.byKey(const ValueKey('dense-pause')).hitTestable(),
          findsOneWidget,
        );
        for (final area in s.view.consequence.areas) {
          final button = find.byKey(
            ValueKey('consequence-area-${area.id.value}'),
          );
          expect(t.getSize(button).height, greaterThanOrEqualTo(44));
          expect(t.getSize(button).width, greaterThanOrEqualTo(44));
        }
      }
      if (polish) {
        final heading = find.byKey(const ValueKey('gameplay-port-heading'));
        final info = find.byKey(const ValueKey('compact-harbor-summary'));
        final badge = find.byKey(const ValueKey('gameplay-level-badge-pill'));
        final pause = find.byKey(const ValueKey('dense-pause'));
        expect(t.getSize(info), const Size(44, 44));
        if (size.height < 740 && size.height > size.width) {
          expect(
            t.getRect(info).right,
            lessThanOrEqualTo(t.getRect(heading).left + .1),
          );
        } else {
          expect(
            t.getRect(info).bottom,
            lessThanOrEqualTo(t.getRect(heading).top + .1),
          );
        }
        expect(t.getRect(badge).overlaps(t.getRect(pause)), isFalse);
        final metrics = File(
          verifyInactive
              ? '../../build/rework-04d-2/inactive-arena-metrics.json'
              : '../../build/final-responsive-polish/arena-metrics.json',
        );
        await t.runAsync(() async {
          final data = metrics.existsSync()
              ? jsonDecode(await metrics.readAsString()) as Map<String, dynamic>
              : <String, dynamic>{};
          Map<String, double> rect(String key) {
            final r = t.getRect(find.byKey(ValueKey(key)));
            return {
              'x': r.left,
              'y': r.top,
              'width': r.width,
              'height': r.height,
            };
          }

          data[name] = {
            'screen': [size.width, size.height],
            'arena': rect('dense-arena'),
            'panel': rect('vertical-area-panel'),
            'bridge': rect('gameplay-control-center'),
            'berths': rect('gameplay-berths'),
          };
          await metrics.writeAsString(
            const JsonEncoder.withIndent('  ').convert(data),
          );
        });
      }
      expect(s.outcome.isTerminal, isFalse);
      expect(t.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_04D_1') ||
          artFix ||
          restored ||
          polish) {
        final context = t.element(find.byType(DenseHarborScreen));
        await t.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/art/gameplay_final/bridge.webp'),
            context,
          );
          await precacheImage(
            const AssetImage('assets/art/gameplay_final/harbor.webp'),
            context,
          );
          for (final provider
              in t
                  .widgetList<Image>(find.byType(Image))
                  .map((image) => image.image)
                  .toSet()) {
            await precacheImage(provider, context);
          }
        });
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final picture =
              await (root.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final data = await picture.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            verifyInactive
                ? '../../build/rework-04d-2/inactive/$name.png'
                : '../../build/${polish
                      ? 'final-responsive-polish'
                      : restored
                      ? 'gameplay-layout-restoration'
                      : artFix
                      ? 'rework-04d-1-art-fix'
                      : 'rework-04d-1'}/screenshots/$name.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(data!.buffer.asUint8List());
          picture.dispose();
          if (artFix) {
            final metadata = File(
              '../../build/rework-04d-1-art-fix/scenes.json',
            );
            final map = metadata.existsSync()
                ? jsonDecode(await metadata.readAsString())
                      as Map<String, dynamic>
                : <String, dynamic>{};
            map[name] = {
              'configuration': s.configuration.id.value,
              'area': s.interactionAreaId?.value,
              'size': [size.width, size.height],
              'visible': [
                for (final token in t.widgetList<PhysicalCargoToken>(
                  find.byType(PhysicalCargoToken),
                ))
                  if (s.state.transfer.locate(token.cargo.id)!.areaId ==
                      s.interactionAreaId)
                    {
                      'units': token.cargo.capacityUnits,
                      'layer': token.placement.layer,
                      'width': token.placement.width,
                      'height': token.placement.height,
                    },
              ],
            };
            await metadata.writeAsString(
              const JsonEncoder.withIndent('  ').convert(map),
            );
          }
        });
      }
      if (transferId != null) {
        final point = s.configuration.consequence!.transferPoints.single;
        await actions.button(t, 'consequence-transfer-${point.id.value}');
        expect(
          s.state.transfer.locate(transferId)!.kind,
          CargoLocationKind.transferPoint,
        );
        expect(s.busy, isFalse);
      }
      if (polish && dense != null) {
        for (final point in s.configuration.consequence!.transferPoints) {
          final transfer = find.byKey(
            ValueKey('consequence-transfer-${point.id.value}'),
          );
          await t.ensureVisible(transfer);
          await t.pumpAndSettle();
          expect(transfer.hitTestable(), findsOneWidget);
          expect(t.getSize(transfer).width, greaterThanOrEqualTo(44));
          expect(t.getSize(transfer).height, greaterThanOrEqualTo(44));
        }
      }
      if (name == 'transformation') {
        final before = s.state;
        await actions.button(t, 'transform-confirm');
        expect(s.state.version, greaterThan(before.version));
        expect(s.view.stations.single.outputs, hasLength(2));
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
