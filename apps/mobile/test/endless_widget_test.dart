// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/development/physical_content_routing.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_arena_canvas.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/screens/endless_screens.dart';
import 'package:mobile/presentation/screens/mode_screens.dart';
import 'package:mobile/presentation/theme/app_theme.dart';
import 'package:mobile/presentation/widgets/endless_result_art.dart';
import 'package:mobile/presentation/widgets/harbor_pause_art.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

Future<void> mount(
  WidgetTester t,
  AppSession app, {
  Widget home = const EndlessEntryScreen(),
  String language = 'en',
}) async {
  await t.pumpWidget(
    AppScope(
      session: app,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {
          '/endless-run': (_) => const EndlessEntryScreen(),
          for (final path in ['/settings', '/help'])
            path: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: ValueKey('return-$path'),
                  onPressed: () => Navigator.pop(context),
                  child: Text(path),
                ),
              ),
            ),
        },
        home: home,
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  // These six tests exercise the original six-move, auto-send wave.
  // Run with --dart-define=PHYSICAL_PRODUCTION_CANDIDATE=false.
  // The physical candidate has its own UI regression in a separate file.
  testWidgets(
    'Ending Endless saves and presents actual cumulative results once',
    (t) async {
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      await mount(t, app);
      await tap(t, 'endless-new');
      final s = t
          .widget<DenseHarborScreen>(find.byType(DenseHarborScreen))
          .session!;
      for (var i = 0; i < 6; i++) {
        final hint = const AssistanceQueries().hint(s.state)!;
        await t.tap(find.byKey(ValueKey('arena-${hint.cargoId!.value}')));
        await t.pumpAndSettle();
      }
      final expected = EndlessStatistics(s.state);
      expect(expected.physicalShipped, greaterThan(0));
      await tap(t, 'dense-pause');
      expect(find.byKey(const ValueKey('endless-save')), findsNothing);
      expect(find.byKey(const ValueKey('endless-end')), findsNothing);
      await tap(t, 'dense-menu');
      await tap(t, 'endless-end');
      expect(s.state.runtime.ended, isTrue);
      expect(store.value, isNotNull);
      expect(find.byType(EndlessResultArt), findsOneWidget);
      final statistics = t.widget<EndlessResultArt>(
        find.byKey(const ValueKey('endless-final-statistics')),
      );
      expect(statistics.settlement?.endlessResult, isNotNull);
      expect(
        statistics.settlement?.after.wallet.balance,
        app.playerProgression.wallet.balance,
      );
      expect(find.byKey(const ValueKey('art14-record')), findsOneWidget);
      expect(find.byKey(const ValueKey('art14-currency')), findsOneWidget);
      expect(find.byKey(const ValueKey('art14-xp')), findsOneWidget);
      expect(
        EndlessStatistics(statistics.state).physicalShipped,
        expected.physicalShipped,
      );
      expect(
        EndlessStatistics(statistics.state).departedShips,
        expected.departedShips,
      );
      expect(
        EndlessStatistics(statistics.state).completedWaves,
        expected.completedWaves,
      );
      await tap(t, 'endless-result-close');
      expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
    skip: PhysicalContentRouting.candidateEnabledByBuild,
  );
  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    testWidgets('Endless real wave, assistance, pause and resume fit $size', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPadding);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await mount(t, app, language: size.width == 320 ? 'tr' : 'en');
      await tap(t, 'endless-new');
      expect(find.byType(DenseHarborScreen), findsOneWidget);
      var screen = t.widget<DenseHarborScreen>(find.byType(DenseHarborScreen));
      final s = screen.session!;
      expect(s.state.transfer.fleet.loadingPoints, hasLength(3));
      final camera = t.widget<InteractiveViewer>(
        find.byKey(const ValueKey('arena-camera')),
      );
      expect(camera.panEnabled, isFalse);
      expect(camera.scaleEnabled, isFalse);
      for (var i = 0; i < 6; i++) {
        final hint = const AssistanceQueries().hint(s.state)!;
        final cargo = hint.cargoId!;
        final finder = find.byKey(ValueKey('arena-${cargo.value}'));
        // Tap the top silhouette; the one ordinary target follows PRO-04C.
        await t.tap(finder);
        await t.pumpAndSettle();
        expect(s.state.movesUsed, i + 1);
      }
      screen = t.widget<DenseHarborScreen>(find.byType(DenseHarborScreen));
      expect(s.state.runtime.stage, 1);
      expect(
        screen.level!.layout.placements.any(
          (p) => p.cargoId.value.contains('initial'),
        ),
        isFalse,
      );
      await tap(t, 'assistance-menu');
      await tap(t, 'assist-hint');
      expect(s.state.movesUsed, 6);
      expect(s.state.runtime.used[AssistanceKind.hint], 1);
      expect(find.byType(ArenaCargoToken), findsWidgets);
      await tap(t, 'dense-pause');
      expect(s.state.status, GameSessionStatus.paused);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(HarborPauseArt), findsOneWidget);
      expect(find.byKey(const ValueKey('art13-settings')), findsOneWidget);
      expect(find.byKey(const ValueKey('art13-help')), findsOneWidget);
      expect(find.byKey(const ValueKey('dense-restart')), findsNothing);
      expect(find.text('Level selection'), findsNothing);
      expect(find.text('Bölüm seçimi'), findsNothing);
      expect(find.byKey(const ValueKey('level-hard')), findsNothing);
      if (size.width == 393) {
        await tap(t, 'art13-settings');
        await tap(t, 'return-/settings');
        expect(s.state.status, GameSessionStatus.paused);
        expect(find.byType(HarborPauseArt), findsOneWidget);
        await tap(t, 'art13-help');
        await tap(t, 'return-/help');
        expect(s.state.status, GameSessionStatus.paused);
        expect(s.state.movesUsed, 6);
      }
      await tap(t, 'dense-menu');
      await tap(t, 'endless-save-exit');
      expect(find.byKey(const ValueKey('endless-continue')), findsOneWidget);
      await tap(t, 'endless-continue');
      final restored = t
          .widget<DenseHarborScreen>(find.byType(DenseHarborScreen))
          .session!;
      expect(restored.state.movesUsed, 6);
      expect(restored.state.runtime.used[AssistanceKind.hint], 1);
      expect(restored.state.sessionId, isNot(s.state.sessionId));
      expect(restored.state.status, GameSessionStatus.paused);
      expect(find.byType(HarborPauseArt), findsOneWidget);
      expect(find.byKey(const ValueKey('dense-restart')), findsNothing);
      await tap(t, 'dense-resume');
      expect(restored.state.status, GameSessionStatus.active);
      expect(restored.state.movesUsed, 6);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }, skip: PhysicalContentRouting.candidateEnabledByBuild);
  }
  testWidgets(
    'existing mode artwork keeps its primary action and opens real Endless entry',
    (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await mount(t, app, home: const ModeDetailScreen(journey: false));
      final primary = find.byType(FilledButton).first;
      expect(t.widget<FilledButton>(primary).onPressed, isNotNull);
      await t.ensureVisible(primary);
      await t.pumpAndSettle();
      await t.tap(primary);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('endless-new')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
