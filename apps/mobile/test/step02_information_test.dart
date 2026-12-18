import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as capture;
import 'test_store.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(375, 667),
    const Size(360, 640),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    for (final lang in ['tr', 'en']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('step02 player HUD $size/$lang/$scale', (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          await capture.fonts(t);
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          final campaign = PhysicalContentRouting.campaign(
            candidateEnabled: true,
          );
          final level = PhysicalContentRouting.journeyLevel(
            campaign.startLevelId,
            candidateEnabled: true,
          );
          final session = HarborSession(
            configuration: level.configuration,
            autoTick: false,
          );
          addTearDown(session.dispose);
          final root = GlobalKey();
          Future<void> mount(Widget child) async {
            await t.pumpWidget(
              RepaintBoundary(
                key: root,
                child: AppScope(
                  session: app,
                  child: MaterialApp(
                    theme: AppTheme.light,
                    debugShowCheckedModeBanner: false,
                    locale: Locale(lang),
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(scale)),
                      child: child!,
                    ),
                    home: child,
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
          }

          Future<void> screenshot(String name) async {
            if (!const bool.fromEnvironment('CAPTURE_STEP02') &&
                !const bool.fromEnvironment('CAPTURE_STEP03'))
              return;
            final ctx = t.element(find.byType(DenseHarborScreen));
            final images = t
                .widgetList<Image>(find.byType(Image))
                .map((w) => w.image)
                .toSet();
            await t.runAsync(() async {
              for (final img in images) {
                await precacheImage(img, ctx);
              }
              await precacheImage(
                const AssetImage('assets/art/premium_results/wood_grain.webp'),
                ctx,
              );
              await precacheImage(
                const AssetImage('assets/art/quayside_hd_stone.webp'),
                ctx,
              );
            });
            await t.pumpAndSettle();
            await t.runAsync(() async {
              final im =
                  await (root.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
              final file = File(
                '../../build/${const bool.fromEnvironment('CAPTURE_STEP03') ? 'step03' : 'step02'}/screenshots/information-bar-$name.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
              im.dispose();
            });
          }

          await mount(DenseHarborScreen(level: level, session: session));
          final title = t
              .widget<Text>(find.byKey(const ValueKey('dense-level-status')))
              .data!;
          expect(title, isNot(contains(' · ')));
          expect(
            find.text(lang == 'tr' ? 'Bölüm 1' : 'Level 1'),
            findsOneWidget,
          );
          final info = find.byKey(const ValueKey('compact-harbor-summary'));
          expect(info.hitTestable(), findsOneWidget);
          expect(
            t.getCenter(find.byKey(const ValueKey('gameplay-logo'))).dx,
            closeTo(size.width / 2, .1),
          );
          expect(
            find.byKey(const ValueKey('gameplay-store')).hitTestable(),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('gameplay-settings')).hitTestable(),
            findsOneWidget,
          );
          expect(t.getSize(info).height, greaterThanOrEqualTo(44));
          expect(
            find.byKey(const ValueKey('dense-pause')).hitTestable(),
            findsOneWidget,
          );
          expect(
            RegExp(
              r'GC-\d|PRO-\d|Geliştirme|development',
              caseSensitive: false,
            ).hasMatch(title),
            isFalse,
          );
          expect(find.byKey(const ValueKey('level-metric-0')), findsNothing);
          final chooseCargo = find.text(
            lang == 'tr' ? 'Yük seç' : 'Select cargo',
          );
          expect(chooseCargo.hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
          if (lang == 'tr' && scale == 1 && size == const Size(393, 852))
            await screenshot('journey');
          if (lang == 'tr' && scale == 1 && size == const Size(320, 568))
            await screenshot('small-phone');
          if (lang == 'tr' && scale == 1 && size == const Size(393, 852)) {
            final endless = EndlessController(
              app: app,
              configuration: PhysicalContentRouting.endless(paidHintLimit: 0),
              sessionId: EntityId('step02-endless'),
              autoTick: false,
            );
            addTearDown(endless.dispose);
            final previous = session.state;
            await mount(
              DenseHarborScreen(
                level: endless.level,
                session: endless.harbor,
                journeyTitle: 'Endless · WRONG',
              ),
            );
            expect(
              t
                  .widget<Text>(
                    find.byKey(const ValueKey('dense-level-status')),
                  )
                  .data,
              'Endless',
            );
            expect(
              find.text('Aşama ${endless.harbor.state.runtime.stage + 1}'),
              findsOneWidget,
            );
            expect(session.state, same(previous));
            session.pause();
            await t.pumpAndSettle();
            expect(endless.harbor.state.status, GameSessionStatus.active);
            expect(
              t
                  .widget<Text>(
                    find.byKey(const ValueKey('dense-level-status')),
                  )
                  .data,
              contains('Endless'),
            );
            await screenshot('endless');
            expect(t.takeException(), isNull);
          }
          await t.tap(info);
          await t.pumpAndSettle();
          expect(
            find.textContaining(
              lang == 'tr' ? 'Aktif vagonlar' : 'Active wagons',
            ),
            findsOneWidget,
          );
          Navigator.of(t.element(find.byType(DenseHarborScreen))).pop();
          await t.pumpAndSettle();
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
