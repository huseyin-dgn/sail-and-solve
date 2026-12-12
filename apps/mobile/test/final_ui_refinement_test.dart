import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/harbor_drag_controller.dart';
import 'package:mobile/application/harbor_selection_controller.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/development/cargo_balance_level.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/manual_balance_picker.dart';
import 'package:mobile/presentation/theme/app_theme.dart';
import 'package:mobile/presentation/widgets/endless_result_art.dart';
import 'package:mobile/presentation/widgets/harbor_approved_art.dart';
import 'package:mobile/presentation/widgets/harbor_celebration.dart';
import 'package:mobile/presentation/widgets/harbor_pause_art.dart';
import 'package:mobile/presentation/widgets/journey_result_art.dart';
import 'package:mobile/presentation/widgets/level_notice_art.dart';

import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as capture_support;
import 'test_store.dart';

final _boundary = GlobalKey();

Future<void> mount(
  WidgetTester t,
  AppSession app,
  Widget child,
  String lang,
  double scale,
) async {
  await t.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: AppScope(
        session: app,
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: child),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> snapshot(WidgetTester t, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_UI')) return;
  FocusManager.instance.primaryFocus?.unfocus();
  for (final state in t.stateList<ScrollableState>(find.byType(Scrollable))) {
    state.position.jumpTo(state.position.minScrollExtent);
  }
  await t.pumpAndSettle();
  final context = t.element(find.byType(MaterialApp));
  final providers = t
      .widgetList<Image>(find.byType(Image))
      .map((w) => w.image)
      .toSet();
  await t.runAsync(() async {
    for (final provider in providers) {
      await precacheImage(provider, context);
    }
  });
  await t.pumpAndSettle();
  for (final state in t.stateList<ScrollableState>(find.byType(Scrollable))) {
    state.position.jumpTo(state.position.minScrollExtent);
  }
  await t.pumpAndSettle();
  final boundary =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final rendered = await boundary.toImage();
    final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
    final file = File(
      '../../build/ui-premium-textured/screenshots/$name-premium.png',
    );
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    rendered.dispose();
  });
}

Future<void> tap(WidgetTester t, String key) async {
  final finder = find.byKey(ValueKey(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(375, 667),
    const Size(393, 852),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    for (final lang in ['tr', 'en']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('refined results and linked deck $size/$lang/$scale', (
          t,
        ) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          await capture_support.fonts(t);
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          final journey = JourneyController(
            app: app,
            campaign: proof.campaign,
            levelId: proof.first,
            autoTick: false,
          );
          addTearDown(journey.dispose);
          await proof.winFirst(journey);
          final wallet = app.playerProgression.toJson();
          final capture =
              size == const Size(393, 852) && lang == 'tr' && scale == 1;
          await mount(
            t,
            app,
            JourneyResultArt(
              controller: journey,
              levelName: lang == 'tr' ? 'İlk liman' : 'First harbor',
              onExit: () {},
            ),
            lang,
            scale,
          );
          expect(find.byType(HarborCompletionEmblem), findsOneWidget);
          expect(t.takeException(), isNull);
          if (capture) await snapshot(t, 'journey');
          await mount(
            t,
            app,
            HarborLevelNoticeDialog(
              app: app,
              owner: app.journeyOwnerKey!,
              epoch: app.ownerEpoch,
            ),
            lang,
            scale,
          );
          expect(find.byKey(const ValueKey('art25-level')), findsOneWidget);
          await t.ensureVisible(
            find.byKey(const ValueKey('art25-acknowledge')),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          if (capture) {
            await t.drag(
              find.byType(SingleChildScrollView).first,
              const Offset(0, 1000),
            );
            await t.pumpAndSettle();
            await snapshot(t, 'level-up');
          }
          expect(app.playerProgression.toJson(), wallet);
          final endless = EndlessController(
            app: app,
            configuration: EndlessDevelopment.configuration(
              assistance: EndlessDevelopment.assistance(),
            ),
            sessionId: EntityId('responsive-$lang-$scale'),
            autoTick: false,
          );
          addTearDown(endless.dispose);
          endless.harbor.endEndless();
          await endless.pendingSave;
          await mount(
            t,
            app,
            EndlessResultArt(
              tr: lang == 'tr',
              state: endless.harbor.state,
              settlement: endless.settlement,
              onMenu: () {},
              onContinue: () {},
            ),
            lang,
            scale,
          );
          expect(find.byKey(const ValueKey('art14-title')), findsOneWidget);
          expect(t.takeException(), isNull);
          if (capture) await snapshot(t, 'endless');
          await mount(
            t,
            app,
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: HarborPauseArt(
                  tr: lang == 'tr',
                  exitLabel: lang == 'tr' ? 'Kaydet ve çık' : 'Save and exit',
                  onResume: () {},
                  onExit: () {},
                  onEnd: () {},
                ),
              ),
            ),
            lang,
            scale,
          );
          expect(t.takeException(), isNull);

          final level = CargoBalanceDevelopmentLevel.build(
            combined: true,
            manualPlacement: true,
          );
          final session = HarborSession(
            configuration: level.configuration,
            autoTick: false,
          );
          final drag = HarborDragController(session);
          final selection = HarborSelectionController(session, drag);
          addTearDown(() {
            selection.dispose();
            drag.dispose();
            session.dispose();
          });
          final cargo = DenseArenaExamples.cargoId(ArenaExample.medium, 0, 0);
          selection.select(cargo);
          final target = CargoDestination.ship(EntityId('red-a'));
          expect(selection.send(target), isNull);
          final assignments = selection.assignmentsFor(target);
          final members = manualBalanceMembers(session.state, assignments);
          expect(members.length, 2);
          Map<EntityId, CargoRegion>? chosen;
          await mount(
            t,
            app,
            Builder(
              builder: (context) => Center(
                child: FilledButton(
                  key: const ValueKey('open-picker'),
                  onPressed: () async {
                    chosen = await chooseManualBalance(
                      context,
                      state: session.state,
                      selection: selection.selection!,
                      assignments: assignments,
                      destination: target,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
            lang,
            scale,
          );
          await tap(t, 'open-picker');
          expect(
            find.byKey(const ValueKey('manual-ship-red-a')),
            findsOneWidget,
          );
          final before = session.state;
          for (final region in CargoRegion.values) {
            await tap(t, 'manual-region-${members.first.value}-${region.name}');
          }
          await tap(t, 'manual-cargo-${members.last.value}');
          await tap(t, 'manual-region-${members.last.value}-frontLeft');
          expect(session.state, same(before));
          if (capture) {
            await t.drag(
              find.byType(SingleChildScrollView).last,
              const Offset(0, 1000),
            );
            await t.pumpAndSettle();
            await snapshot(t, 'cargo-balance');
          }
          await tap(t, 'manual-balance-confirm');
          expect(chosen, {
            members.first: CargoRegion.rearRight,
            members.last: CargoRegion.frontLeft,
          });
          expect(session.state, same(before));
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        });
      }
    }
  }
  testWidgets('linked loads keep two destination decks independent', (t) async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final level = CargoBalanceDevelopmentLevel.build(
      combined: true,
      manualPlacement: true,
    );
    final session = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    final drag = HarborDragController(session);
    final selection = HarborSelectionController(session, drag);
    addTearDown(() {
      selection.dispose();
      drag.dispose();
      session.dispose();
    });
    selection.select(DenseArenaExamples.cargoId(ArenaExample.medium, 0, 0));
    expect(selection.send(CargoDestination.ship(EntityId('red-a'))), isNull);
    final target = CargoDestination.ship(EntityId('red-b'));
    final assignments = selection.assignmentsFor(target);
    final members = manualBalanceMembers(session.state, assignments);
    Map<EntityId, CargoRegion>? chosen;
    final before = session.state;
    await mount(
      t,
      app,
      Builder(
        builder: (context) => Center(
          child: FilledButton(
            key: const ValueKey('open-split'),
            onPressed: () async {
              chosen = await chooseManualBalance(
                context,
                state: before,
                selection: selection.selection!,
                assignments: assignments,
                destination: target,
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
      'en',
      1,
    );
    await tap(t, 'open-split');
    expect(find.byKey(const ValueKey('manual-ship-red-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('manual-ship-red-b')), findsOneWidget);
    await tap(t, 'manual-region-${members.first.value}-frontLeft');
    expect(
      t
          .widget<FilledButton>(
            find.byKey(const ValueKey('manual-balance-confirm')),
          )
          .onPressed,
      isNull,
    );
    await tap(t, 'manual-cargo-${members.last.value}');
    await tap(t, 'manual-region-${members.last.value}-rearRight');
    await tap(t, 'manual-balance-confirm');
    expect(chosen, {
      members.first: CargoRegion.frontLeft,
      members.last: CargoRegion.rearRight,
    });
    expect(session.state, same(before));
    expect(selection.send(target, balanceRegions: chosen!)!.isApplied, isTrue);
    expect(session.state.movesUsed, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Core-valid unbalanced placement stays confirmable', (t) async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final level = CargoBalanceDevelopmentLevel.build(manualPlacement: true);
    final session = HarborSession(
      configuration: level.configuration,
      autoTick: false,
    );
    final drag = HarborDragController(session);
    final selection = HarborSelectionController(session, drag);
    addTearDown(() {
      selection.dispose();
      drag.dispose();
      session.dispose();
    });
    final cargo = session.state.transfer.yard.activeTrains
        .expand((train) => train.activeWagons)
        .expand((wagon) => wagon.cargo)
        .firstWhere(
          (cargo) =>
              cargo.weight > 2 &&
              session.state.transfer.locate(cargo.id)!.isAccessible,
        );
    expect(selection.select(cargo.id), isTrue);
    final ship = selection.selection!.options.targets.first.shipId;
    final target = CargoDestination.ship(ship);
    final assignments = selection.assignmentsFor(target);
    Map<EntityId, CargoRegion>? chosen;
    final before = session.state;
    await mount(
      t,
      app,
      Builder(
        builder: (context) => Center(
          child: FilledButton(
            key: const ValueKey('open-heavy'),
            onPressed: () async {
              chosen = await chooseManualBalance(
                context,
                state: before,
                selection: selection.selection!,
                assignments: assignments,
                destination: target,
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
      'en',
      1,
    );
    await tap(t, 'open-heavy');
    await tap(t, 'manual-region-${cargo.id.value}-frontLeft');
    final preview = HarborSession.queries.previewBalance(
      before,
      assignments,
      areaId: selection.selection!.areaId,
      balanceRegions: {cargo.id: CargoRegion.frontLeft},
    );
    expect(preview[ship]!.isBalanced, isFalse);
    expect(
      t
          .widget<FilledButton>(
            find.byKey(const ValueKey('manual-balance-confirm')),
          )
          .onPressed,
      isNotNull,
    );
    await tap(t, 'manual-balance-confirm');
    expect(session.state, same(before));
    expect(selection.send(target, balanceRegions: chosen!)!.isApplied, isTrue);
    expect(session.state.movesUsed, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'premium action preserves real theme font and disabled semantics',
    (t) async {
      var calls = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                FinalArtButton(
                  label: 'Onayla',
                  actionKey: const ValueKey('active-art-button'),
                  primary: true,
                  onPressed: () => calls++,
                ),
                const FinalArtButton(
                  label: 'Devam et',
                  actionKey: ValueKey('disabled-art-button'),
                  onPressed: null,
                ),
              ],
            ),
          ),
        ),
      );
      final label = t.widget<Text>(find.text('Onayla'));
      expect(label.style!.fontFamily, isNotEmpty);
      expect(
        t
            .widget<FilledButton>(
              find.byKey(const ValueKey('disabled-art-button')),
            )
            .onPressed,
        isNull,
      );
      await t.tap(find.byKey(const ValueKey('active-art-button')));
      expect(calls, 1);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('reduced motion completes entrance without scheduling a ticker', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Center(child: HarborCompletionEmblem()),
        ),
      ),
    );
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
    expect(t.takeException(), isNull);
  });
}
