// SDK compatibility export, consistent with the existing app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/harbor_development_level.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/harbor_prototype_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'foundation_test.dart' as app;
import 'harbor_session_test.dart' as walk;

Future<void> pump(
  WidgetTester tester,
  HarborSession session, {
  String language = 'en',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routes: {'/menu': (_) => const Scaffold(body: Text('MENU'))},
      home: HarborPrototypeScreen(session: session, classic: true),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String key, {bool settle = true}) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  if (settle)
    await tester.pumpAndSettle();
  else
    await tester.pump();
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(393, 852),
    const Size(430, 932),
    const Size(768, 1024),
    const Size(852, 393),
  ]) {
    testWidgets(
      'Playable harbor is usable at $size including safe areas and large text',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        tester.platformDispatcher.textScaleFactorTestValue = size.width == 320
            ? 2
            : 1.25;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final s = HarborSession();
        addTearDown(s.dispose);
        await pump(tester, s, language: 'tr');
        expect(find.text('Deneme Limanı'), findsOneWidget);
        await tap(tester, 'cargo-0-0');
        await tap(tester, 'target-red-a');
        expect(s.state.movesUsed, 1);
        await tap(tester, 'cargo-0-1');
        expect(s.state.movesUsed, 2);
        await tap(tester, 'cargo-0-2');
        await tap(tester, 'confirm-storage');
        expect(
          s.state.transfer.storage.cargo.single.id,
          HarborDevelopmentLevel.cargoId(0, 2),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'English and Turkish copy, blocked cargo and confirmation cancellation',
    (tester) async {
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      expect(find.text('Practice Harbor'), findsOneWidget);
      await tap(tester, 'cargo-0-1');
      expect(s.state.movesUsed, 0);
      expect(
        find.text('This cargo is blocked. Move its covering container first.'),
        findsOneWidget,
      );
      await tap(tester, 'cargo-0-2');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(s.state.movesUsed, 0);
      expect(s.state.transfer.storage.isEmpty, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, s, language: 'tr');
      expect(find.text('Deneme Limanı'), findsOneWidget);
    },
  );
  testWidgets(
    'A target dialog from a previous session cannot dispatch a move',
    (tester) async {
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      await tap(tester, 'cargo-0-0');
      s.restart();
      await tester.pumpAndSettle();
      await tap(tester, 'target-red-a');
      expect(s.state.movesUsed, 0);
      expect(
        find.text('The harbor changed. Select the cargo again.'),
        findsOneWidget,
      );
      expect(s.state.transfer.cargoIds.length, 32);
    },
  );
  testWidgets('Repeated touches during movement do not execute another move', (
    tester,
  ) async {
    final s = HarborSession();
    addTearDown(s.dispose);
    await pump(tester, s);
    await tap(tester, 'cargo-0-0');
    await tap(tester, 'target-red-a', settle: false);
    expect(s.busy, isTrue);
    final version = s.state.version;
    await tester.tap(find.byKey(const ValueKey('cargo-0-4')));
    await tester.pump(const Duration(milliseconds: 80));
    expect(s.state.version, version);
    expect(s.state.movesUsed, 1);
    await tester.pumpAndSettle();
    expect(s.busy, isFalse);
    expect(s.state.transfer.cargoIds.length, 32);
  });
  testWidgets(
    'Ship manifest retrieves cargo through Core and undo uses separate rights',
    (tester) async {
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      await tap(tester, 'cargo-0-0');
      await tap(tester, 'target-red-a');
      await tap(tester, 'dock-a');
      await tap(tester, 'retrieve-cargo-0-0');
      expect(s.state.transfer.remainingRetrievals, 1);
      expect(
        s.state.transfer.storage.cargo.single.id,
        HarborDevelopmentLevel.cargoId(0, 0),
      );
      await tap(tester, 'undo');
      expect(s.state.undoRemaining, 2);
      expect(s.state.transfer.remainingRetrievals, 1);
      expect(
        s.state.transfer.fleet
            .pointById(EntityId('dock-a'))!
            .ship!
            .loadedCargo
            .length,
        1,
      );
    },
  );
  testWidgets(
    'Pause and restart create no extra moves and replace the session',
    (tester) async {
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      final id = s.state.sessionId;
      await tap(tester, 'pause');
      expect(s.state.status, GameSessionStatus.paused);
      expect(find.text('Harbor paused'), findsOneWidget);
      await tap(tester, 'pause');
      expect(s.state.status, GameSessionStatus.active);
      await tap(tester, 'restart');
      await tap(tester, 'confirm-restart');
      expect(s.state.sessionId, isNot(id));
      expect(s.state.movesUsed, 0);
    },
  );
  testWidgets(
    'Reduced motion completes presentation without waiting or a second transition',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      await tap(tester, 'cargo-0-0');
      await tap(tester, 'target-red-a');
      expect(s.busy, isFalse);
      expect(s.state.movesUsed, 1);
    },
  );
  testWidgets(
    'Full UI walkthrough dispatches all 33 moves and shows genuine win metrics',
    (tester) async {
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      for (final (cargo, ship) in walk.developmentWalkthrough()) {
        final decision = s.select(cargo)!.options.decision;
        await tap(tester, cargo.value);
        if (decision == CargoMoveDecision.storageConfirmation) {
          await tap(tester, 'confirm-storage');
        }
        if (decision == CargoMoveDecision.shipChoice) {
          await tap(tester, 'target-${ship!.value}');
        }
        expect(tester.takeException(), isNull);
      }
      expect(s.outcome.kind, GameOutcomeKind.won);
      expect(find.text('Harbor complete!'), findsOneWidget);
      expect(s.outcome.movesUsed, 33);
      expect(s.outcome.departedShipCount, 8);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('undo')))
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets(
    'Recovery is not a loss screen; exhausted recovery displays actual loss',
    (tester) async {
      final s = HarborSession(
        configuration: HarborDevelopmentLevel.configuration(moveLimit: 1),
      );
      addTearDown(s.dispose);
      walk.move(s, HarborDevelopmentLevel.cargoId(0, 0), EntityId('red-a'));
      await pump(tester, s);
      expect(find.byKey(const ValueKey('game-result')), findsNothing);
      expect(
        find.text('Progress is blocked. Undo is still available.'),
        findsOneWidget,
      );
      for (var i = 0; i < 3; i++) {
        s.undo();
        s.finishAnimation(s.transition!.serial);
        walk.move(s, HarborDevelopmentLevel.cargoId(0, 0), EntityId('red-a'));
      }
      await tester.pumpAndSettle();
      expect(find.text('This session has ended'), findsOneWidget);
      expect(find.text('The move allowance is exhausted.'), findsOneWidget);
      await tap(tester, 'restart');
      await tap(tester, 'confirm-restart');
      expect(find.byKey(const ValueKey('game-result')), findsNothing);
    },
  );
  testWidgets(
    'Returning to menu during animation leaves no late callback error',
    (tester) async {
      final s = HarborSession();
      addTearDown(s.dispose);
      await pump(tester, s);
      await tap(tester, 'cargo-0-0');
      await tap(tester, 'target-red-a', settle: false);
      final menu = find.byKey(const ValueKey('menu'));
      await tester.ensureVisible(menu);
      await tester.pump();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('MENU'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Guest Journey flow reaches an explicitly marked development level',
    (tester) async {
      await app.start(tester, locale: const Locale('en'));
      for (final text in [
        'Continue as guest',
        'Play',
        'Journey',
        'View chapters',
      ]) {
        await app.tapText(tester, text);
      }
      // The explicit development entry is behind the science button.
      await tester.tap(find.byIcon(Icons.science_outlined));
      await tester.pumpAndSettle();
      await app.tapText(tester, 'Enter the harbor');
      expect(find.byType(HarborPrototypeScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('dense-arena')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
