import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/balance_deck.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/ship_manifest.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'dense_harbor_widget_test.dart' as harness;
import 'journey_progress_test.dart' as proof;
import 'journey_widget_test.dart' as capture;
import 'support/rework_04b_scenes.dart';
import 'test_store.dart';

Future<void> tap(WidgetTester t, String key) => harness.button(t, key);

void main() {
  test('Production Izmir 3 exactly reproduces 4/4, 6/6, 4/2, 3/3 without arena blockage', () {
    final scene = izmirThree();
    final s = scene.session;
    addTearDown(s.dispose);
    final ship = s.view.activeShips.singleWhere((v) => v.id == scene.ship);
    expect(ship.usedCapacity, 4);
    expect(ship.totalCapacity, 4);
    expect(ship.totalWeight, 6);
    expect(ship.maxWeight, 6);
    expect(ship.balance!.left, 4);
    expect(ship.balance!.right, 2);
    expect(ship.balance!.front, 3);
    expect(ship.balance!.rear, 3);
    expect(ship.departureBlockedByBalance, isTrue);
    expect(s.view.storage.usedCapacity, 0);
    expect(s.view.storage.capacity, 4);
    expect(s.state.transfer.remainingRetrievals, 0);
    final before = s.state;
    for (final cargo in ship.loadedCargo) {
      final location = s.state.transfer.locate(cargo.id)!;
      expect(location.kind, CargoLocationKind.activeShip);
      expect(location.isAccessible, isTrue);
      expect(location.blockingCargoIds, isEmpty);
      final selected = const GameQueries().selectCargo(
        s.state,
        cargo.id,
        areaId: s.interactionAreaId,
      );
      final linked = s.configuration.linkedCargo!.groupFor(cargo.id) != null;
      expect(
        selected.issue,
        linked
            ? CargoTransferIssue.linkedCargoNotRetrievable
            : CargoTransferIssue.noRetrievalRights,
      );
      expect(s.select(cargo.id), isNull);
      expect(s.state, same(before));
    }
  });
  test('Balanced production 4/4 departs, without demanding balance on partial loads', () {
    final scene = izmirThree(balanced: true);
    addTearDown(scene.session.dispose);
    final ship = scene.session.state.transfer.fleet.departedShips.singleWhere(
      (v) => v.id == scene.ship,
    );
    expect(ship.usedCapacity, 4);
    expect(ship.totalWeight, 6);
    expect(ship.balance!.isBalanced, isTrue);
  });
  test('Existing legal recovery spends a retrieval and reloads to depart', () {
    final scene = legalRecovery();
    final s = scene.session;
    addTearDown(s.dispose);
    expect(
      s.view.activeShips
          .singleWhere((v) => v.id == scene.ship)
          .departureBlockedByBalance,
      isTrue,
    );
    final rights = s.state.transfer.remainingRetrievals;
    applyBalance(
      s,
      s.move(
        s.select(scene.heavy)!,
        CargoDestination.storage(s.view.storage.id),
      ),
    );
    expect(s.state.transfer.remainingRetrievals, rights - 1);
    applyBalance(
      s,
      s.move(
        s.select(scene.heavy)!,
        CargoDestination.ship(scene.ship),
        balanceRegion: CargoRegion.rearRight,
      ),
    );
    expect(
      s.state.transfer.fleet.departedShips.any((v) => v.id == scene.ship),
      isTrue,
    );
  });

  for (final size in [
    const Size(320, 568),
    const Size(375, 667),
    const Size(393, 852),
    const Size(430, 932),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        '04b production deck preview and blocked manifest $size/$scale',
        (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          addTearDown(t.view.resetPadding);
          await capture.fonts(t);
          final app = await proof.owner(TestStore());
          addTearDown(app.dispose);
          final scene = izmirThree(beforeLast: true);
          final s = scene.session;
          addTearDown(s.dispose);
          final root = GlobalKey();
          await t.pumpWidget(
            AppScope(
              session: app,
              child: RepaintBoundary(
                key: root,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.light.copyWith(
                    textTheme: AppTheme.light.textTheme.apply(
                      fontFamily: 'Roboto',
                    ),
                    primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
                      fontFamily: 'Roboto',
                    ),
                  ),
                  locale: const Locale('tr'),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: DenseHarborScreen(level: scene.level, session: s),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          Future<void> screenshot(String name) async {
            if (!const bool.fromEnvironment('CAPTURE_04B') ||
                size.width != 393 ||
                scale != 1)
              return;
            final context = t.element(find.byType(DenseHarborScreen));
            await t.runAsync(() async {
              for (final provider
                  in t
                      .widgetList<Image>(find.byType(Image))
                      .map((w) => w.image)
                      .toSet()) {
                await precacheImage(provider, context);
              }
              await precacheImage(
                const AssetImage('assets/art/premium_results/wood_grain.webp'),
                context,
              );
              await precacheImage(
                const AssetImage('assets/art/quayside_hd_stone.webp'),
                context,
              );
            });
            await t.pumpAndSettle();
            await t.runAsync(() async {
              final im =
                  await (root.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage();
              final data = await im.toByteData(format: ui.ImageByteFormat.png);
              final file = File('../../build/rework-04b/screenshots/$name.png');
              await file.parent.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
              im.dispose();
            });
          }

          final dockId = s.view.loadingPoints
              .singleWhere((d) => d.ship?.id == scene.ship)
              .id;
          final before = s.state;
          await tap(t, 'arena-${scene.output.value}');
          await tap(t, 'dense-dock-${dockId.value}');
          expect(find.byType(BalanceDeck), findsOneWidget);
          expect(
            t.widget<BalanceDeck>(find.byType(BalanceDeck)).cargo,
            hasLength(4),
          );
          await tap(t, 'manual-region-${scene.output.value}-rearRight');
          expect(
            find.byKey(const ValueKey('balance-preview-note')),
            findsOneWidget,
          );
          expect(find.text('Sol / Sağ: 4 / 2'), findsOneWidget);
          expect(s.state, same(before));
          await screenshot('load-placement');
          await tap(t, 'manual-balance-cancel');
          expect(s.state, same(before));
          await tap(t, 'dense-dock-${dockId.value}');
          await tap(t, 'manual-region-${scene.output.value}-rearRight');
          await tap(t, 'manual-balance-confirm');
          expect(
            s.view.activeShips
                .singleWhere((v) => v.id == scene.ship)
                .departureBlockedByBalance,
            isTrue,
          );
          expect(s.outcome.kind, GameOutcomeKind.lost);
          expect(s.outcome.reason, GameOutcomeReason.irrecoverableShipBalance);
          expect(
            find.text('Geminin yük dengesi artık düzeltilemiyor.'),
            findsOneWidget,
          );
          expect(s.canInteract, isFalse);
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'Manifest cancellation, stale guard, double submit and actual recovery',
    (t) async {
      final scene = legalRecovery();
      final s = scene.session;
      addTearDown(s.dispose);
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await capture.fonts(t);
      final root = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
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
            home: DenseHarborScreen(level: scene.level, session: s),
          ),
        ),
      );
      await t.pumpAndSettle();
      final dock = s.view.loadingPoints
          .singleWhere((d) => d.ship?.id == scene.ship)
          .id;
      await tap(t, 'dense-dock-${dock.value}');
      await tap(t, 'manifest-repair');
      await tap(t, 'dense-retrieve-${scene.heavy.value}');
      final before = s.state;
      await tap(t, 'manifest-store');
      await tap(t, 'manifest-cancel-confirm');
      expect(s.state, same(before));
      await tap(t, 'manifest-store');
      final button = t
          .widget<FilledButton>(find.byKey(const ValueKey('manifest-confirm')))
          .onPressed!;
      button();
      button();
      await t.pumpAndSettle();
      expect(
        s.state.transfer.locate(scene.heavy)!.kind,
        CargoLocationKind.storage,
      );
      expect(
        s.state.transfer.remainingRetrievals,
        before.transfer.remainingRetrievals - 1,
      );
      expect(s.state.movesUsed, before.movesUsed + 1);
      expect(s.view.storage.cargo.any((c) => c.id == scene.heavy), isTrue);
      await t.tap(find.text('Yük seç'));
      await t.pumpAndSettle();
      await tap(t, 'pick-${scene.heavy.value}');
      await tap(t, 'dense-dock-${dock.value}');
      await tap(t, 'manual-region-${scene.heavy.value}-rearRight');
      expect(find.text('Sol / Sağ: 5 / 3'), findsOneWidget);
      if (const bool.fromEnvironment('CAPTURE_04B')) {
        final context = t.element(find.byType(DenseHarborScreen));
        await t.runAsync(() async {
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
          final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
          final f = File(
            '../../build/rework-04b/screenshots/recovery-reload.png',
          );
          await f.parent.create(recursive: true);
          await f.writeAsBytes(bytes!.buffer.asUint8List());
          im.dispose();
        });
      }
      await tap(t, 'manual-balance-confirm');
      expect(
        s.state.transfer.fleet.departedShips.any((v) => v.id == scene.ship),
        isTrue,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Manifest disables stale confirmation', (t) async {
    final scene = legalRecovery();
    final s = scene.session;
    addTearDown(s.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showShipManifest(
                context,
                s,
                s.view.activeShips.singleWhere((v) => v.id == scene.ship),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await tap(t, 'dense-retrieve-${scene.heavy.value}');
    await tap(t, 'manifest-store');
    s.pause();
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('manifest-stale')), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(find.byKey(const ValueKey('manifest-confirm')))
          .onPressed,
      isNull,
    );
  });
}
