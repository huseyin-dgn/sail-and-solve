import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/harbor_session.dart';
import 'package:mobile/development/dense_arena_levels.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/prototype/harbor_scene_style.dart';
import 'package:mobile/presentation/screens/island_journey_route.dart';
import 'package:mobile/presentation/screens/mode_screens.dart';
import 'package:mobile/presentation/theme/app_theme.dart';
import 'package:mobile/presentation/widgets/harbor_pause_art.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.light,
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  testWidgets(
    'Real supplied stars render; unknown and locked never invent stars',
    (t) async {
      await t.pumpWidget(
        host(
          IslandJourneyRoute(
            subtitle: 'Test catalog',
            levels: [
              ChapterSummary(
                id: 'won',
                title: 'Won',
                description: 'Completed',
                completed: true,
                bestStars: 3,
                onStart: () {},
              ),
              ChapterSummary(
                id: 'two',
                title: 'Two',
                description: 'Completed',
                completed: true,
                bestStars: 2,
                onStart: () {},
              ),
              ChapterSummary(
                id: 'unknown',
                title: 'Unknown',
                description: 'Completed',
                completed: true,
                onStart: () {},
              ),
              const ChapterSummary(
                id: 'locked',
                title: 'Locked',
                description: 'Locked',
                bestStars: 3,
              ),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder inNode(String node, IconData icon) => find.descendant(
        of: find.byKey(ValueKey(node)),
        matching: find.byIcon(icon),
      );
      expect(inNode('won', Icons.star_rounded), findsNWidgets(3));
      expect(inNode('two', Icons.star_rounded), findsNWidgets(2));
      expect(inNode('two', Icons.star_border_rounded), findsOneWidget);
      expect(inNode('unknown', Icons.star_rounded), findsNothing);
      expect(inNode('locked', Icons.star_rounded), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Manual and lifecycle pause have exactly one live panel', (
    t,
  ) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final level = DenseArenaExamples.build(ArenaExample.medium);
    final session = HarborSession(configuration: level.configuration);
    addTearDown(session.dispose);
    await t.pumpWidget(
      host(
        DenseHarborScreen(
          level: level,
          session: session,
          pauseExtras: const Text(
            'Endless pause actions',
            key: ValueKey('test-pause-extras'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('dense-pause')));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(HarborPauseArt), findsOneWidget);
    expect(find.byType(HarborScenePanel), findsNothing);
    expect(find.byKey(const ValueKey('test-pause-extras')), findsOneWidget);
    expect(find.byKey(const ValueKey('dense-result')), findsNothing);
    await t.tap(find.byKey(const ValueKey('dense-resume')));
    await t.pumpAndSettle();
    session.pause();
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(HarborPauseArt), findsOneWidget);
    expect(find.byType(HarborScenePanel), findsNothing);
    expect(find.byKey(const ValueKey('test-pause-extras')), findsOneWidget);
    expect(find.byKey(const ValueKey('dense-result')), findsOneWidget);
    final before = session.state;
    // This dock is above the centered panel, so the barrier must receive the tap.
    await t.tap(
      find.byKey(const ValueKey('dense-dock-dock-a')),
      warnIfMissed: false,
    );
    await t.pumpAndSettle();
    expect(session.state, same(before));
    await t.tap(find.byKey(const ValueKey('dense-resume')));
    await t.pumpAndSettle();
    expect(session.state.status, GameSessionStatus.active);
    expect(find.byType(HarborScenePanel), findsNothing);
    expect(find.byType(HarborPauseArt), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Scene panel works on a compact display with large text', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var pressed = false;
    await t.pumpWidget(
      host(
        Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: HarborScenePanel(
                  title: 'Liman duraklatıldı',
                  illustration: 'anchor_flag',
                  child: HarborSceneAction(
                    label: 'Devam et',
                    primary: true,
                    actionKey: const ValueKey('test-action'),
                    onPressed: () => pressed = true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('test-action')));
    await t.tap(find.byKey(const ValueKey('test-action')));
    expect(pressed, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('Two scene textures are actual decodable bundled assets', (
    t,
  ) async {
    await t.runAsync(() async {
      for (final name in ['pro04d_coast', 'pro04d_sea']) {
        final bytes = await rootBundle.load('assets/art/$name.webp');
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        try {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, greaterThan(0));
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }
    });
  });
}
