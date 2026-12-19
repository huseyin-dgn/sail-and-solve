import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/development/future_move_level.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/future_move_widgets.dart';
import 'package:mobile/presentation/prototype/physical_cargo_token.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'dense_harbor_widget_test.dart' as harness;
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
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('04a production arena and real actions $size scale $scale', (
        t,
      ) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPadding);
        await capture.fonts(t);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final campaign = PhysicalContentRouting.campaign();
        final level = PhysicalContentRouting.journeyLevel(
          campaign.startLevelId,
        );
        final session = HarborSession(
          configuration: level.configuration,
          autoTick: false,
        );
        addTearDown(session.dispose);
        final root = GlobalKey();
        await t.pumpWidget(
          AppScope(
            session: app,
            child: RepaintBoundary(
              key: root,
              child: MaterialApp(
                theme: AppTheme.light.copyWith(
                  textTheme: AppTheme.light.textTheme.apply(
                    fontFamily: 'Roboto',
                  ),
                ),
                debugShowCheckedModeBanner: false,
                locale: const Locale('tr'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: DenseHarborScreen(level: level, session: session),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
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
        final arena = t.getRect(find.byKey(const ValueKey('dense-arena')));
        final panel = t.getRect(
          find.byKey(const ValueKey('vertical-area-panel')),
        );
        expect(
          panel.width,
          size.width < 350
              ? 56
              : size.width < 390
              ? 64
              : 76,
        );
        expect(arena.width, closeTo(size.width - panel.width, 1));
        expect(panel.right, closeTo(arena.left, 1));
        expect(arena.height, greaterThan(size.height == 568 ? 170 : 200));
        expect(
          t
              .getSize(find.byKey(const ValueKey('gameplay-control-center')))
              .height,
          greaterThanOrEqualTo(size.height < 740 ? 48 : 128),
        );
        final pause = find.byKey(const ValueKey('dense-pause'));
        expect(pause.hitTestable(), findsOneWidget);
        expect(t.getSize(pause), const Size(44, 44));
        expect(
          t.getCenter(pause).dx,
          greaterThan(
            t.getCenter(find.byKey(const ValueKey('dense-level-status'))).dx,
          ),
        );
        expect(
          find.byKey(const ValueKey('compact-area-controls')),
          findsNothing,
        );
        for (final area in session.view.consequence.areas) {
          final button = find.byKey(
            ValueKey('consequence-area-${area.id.value}'),
          );
          expect(button.hitTestable(), findsOneWidget);
          expect(t.getSize(button).height, greaterThanOrEqualTo(44));
          await t.tap(button);
          await t.pumpAndSettle();
          expect(session.interactionAreaId, area.id);
        }
        await t.tap(
          find.byKey(
            ValueKey(
              'consequence-area-${session.view.consequence.areas.first.id.value}',
            ),
          ),
        );
        await t.pumpAndSettle();
        final before = session.state;
        final tokens = t
            .widgetList<PhysicalCargoToken>(find.byType(PhysicalCargoToken))
            .where((w) => !w.blocked && !w.pending)
            .toList();
        expect(tokens, isNotEmpty);
        for (final token in tokens) {
          final cargo = find.byKey(ValueKey('arena-${token.cargo.id.value}'));
          expect(cargo.hitTestable(), findsOneWidget);
          final rect = t.getRect(cargo);
          expect(arena.inflate(1).contains(rect.center), isTrue);
          final box = t.renderObject<RenderBox>(cargo);
          final hit = PhysicalCargoClipper(token.placement).getClip(box.size);
          expect(hit.contains(box.size.center(Offset.zero)), isTrue);
          expect(rect.shortestSide, greaterThan(0));
          // Native footprints stay exact; the full-size cargo picker below
          // remains the alternative when the restored sidebar reduces scale.
        }
        for (final label in ['Geri al', 'İpucu', 'Yük seç']) {
          expect(find.text(label).hitTestable(), findsOneWidget);
        }
        if (scale == 1 &&
            size.width != 430 &&
            const bool.fromEnvironment('CAPTURE_04A')) {
          final context = t.element(find.byType(DenseHarborScreen));
          await t.runAsync(() async {
            await precacheImage(
              const AssetImage('assets/art/quayside_hd_stone.webp'),
              context,
            );
            for (final provider
                in t
                    .widgetList<Image>(find.byType(Image))
                    .map((w) => w.image)
                    .toSet()) {
              await precacheImage(provider, context);
            }
          });
          await t.pumpAndSettle();
          await t.runAsync(() async {
            final im =
                await (root.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final data = await im.toByteData(format: ui.ImageByteFormat.png);
            final file = File(
              '../../build/rework-04a/screenshots/journey-${size.width.toInt()}x${size.height.toInt()}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(data!.buffer.asUint8List());
            im.dispose();
          });
        }
        await t.tap(pause);
        await t.pumpAndSettle();
        expect(session.state.status, GameSessionStatus.paused);
        await harness.button(t, 'dense-resume');
        expect(session.state.status, GameSessionStatus.active);
        expect(session.state.movesUsed, before.movesUsed);
        await t.tap(find.text('Yük seç'));
        await t.pumpAndSettle();
        final pick = find.byKey(
          ValueKey(
            'pick-${tokens.firstWhere((w) => session.select(w.cargo.id)?.options.decision == CargoMoveDecision.storageConfirmation).cargo.id.value}',
          ),
        );
        expect(pick, findsOneWidget);
        await t.tap(pick);
        await t.pumpAndSettle();
        final storage = find.byKey(const ValueKey('dense-storage'));
        expect(storage.hitTestable(), findsOneWidget);
        await t.tap(storage);
        await t.pumpAndSettle();
        await harness.button(t, 'confirm-storage');
        expect(session.view.storage.usedCapacity, greaterThan(0));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets('04a hides empty future panel and keeps real wait and cancel', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final level = FutureMoveDevelopmentLevel.build();
    final session = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    addTearDown(session.dispose);
    await harness.pump(t, level, session);
    expect(find.byType(FutureMoveControls), findsNothing);
    final cargo = level.walkthrough.first;
    final result = session.move(
      session.select(cargo.$1)!,
      CargoDestination.ship(cargo.$2),
    );
    expect(result!.isApplied, isTrue);
    session.finishAnimation(session.transition!.serial);
    await t.pumpAndSettle();
    expect(find.byType(FutureMoveControls), findsOneWidget);
    await harness.button(t, 'future-wait');
    expect(session.view.futureMove.turn, 2);
    await harness.button(t, 'future-cancel');
    await t.tap(find.byType(PopupMenuItem<EntityId>).first);
    await t.pumpAndSettle();
    expect(session.view.futureMove.pending, isEmpty);
    expect(find.byType(FutureMoveControls), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets('04a move limit lives in information and critical warning', (
    t,
  ) async {
    final level = DenseArenaExamples.build(ArenaExample.simple, moveLimit: 3);
    final session = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    addTearDown(session.dispose);
    await harness.pump(t, level, session, language: 'tr');
    expect(find.text('Son 3 hamle'), findsOneWidget);
    await harness.button(t, 'compact-harbor-summary');
    expect(find.text('Kalan hamle: 3'), findsOneWidget);
    expect(find.text('Hamle sınırı: 3'), findsOneWidget);
    expect(session.state.movesUsed, 0);
    expect(t.takeException(), isNull);
  });
}
