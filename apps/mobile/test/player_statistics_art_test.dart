// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/player_statistics_screen.dart';
import 'package:mobile/presentation/widgets/tutorial_step_art.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  test(
    'Journey log reads real attempt records, keeps best values by chapter',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final c = JourneyController(
        app: app,
        campaign: proof.campaign,
        levelId: proof.first,
        autoTick: false,
      );
      addTearDown(c.dispose);
      await proof.winFirst(c);
      c.restart();
      await proof.winFirst(c);
      final progress = app.journeyProgress(proof.campaign);
      final log = JourneyLogProjection(proof.campaign, progress);
      final level = proof.campaign.levels.first;
      expect(log.recent, hasLength(2));
      expect(log.records, hasLength(1));
      expect(log.records[level.id]!.stars, progress.bestStars(level));
      expect(log.records[level.id]!.moves, progress.bestMoves(level));
      expect(log.records[level.id]!.milliseconds, progress.bestTime(level));
      expect(log.recent.first.attemptId, c.launch.attempt.sessionId);
    },
  );

  testWidgets('ART-28 live mode counters and records stay separate at 320px', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final j = JourneyController(
      app: app,
      campaign: proof.campaign,
      levelId: proof.first,
      autoTick: false,
    );
    await proof.winFirst(j);
    j.dispose();
    final c = EndlessController(
      app: app,
      configuration: EndlessDevelopment.configuration(),
      sessionId: EntityId('art28-run'),
      autoTick: false,
    );
    addTearDown(c.dispose);
    final hint = const AssistanceQueries().hint(c.harbor.state)!;
    proof.apply(
      c.harbor,
      c.harbor.move(c.harbor.select(hint.cargoId!)!, hint.destination!),
    );
    proof.apply(c.harbor, c.harbor.endEndless());
    await c.pendingSave;
    final p = app.playerProgression;
    expect(p.journeyStatistics.runs, 1);
    expect(p.endlessStatistics.runs, 1);
    expect(p.recent, hasLength(1));
    final before = p.toJson();
    await t.pumpWidget(
      AppScope(
        session: app,
        child: const MaterialApp(
          locale: Locale('tr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlayerStatisticsScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    String? value(String key) => t.widget<Text>(find.byKey(ValueKey(key))).data;
    Future<void> reveal(String key) async {
      final f = find.byKey(ValueKey(key));
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          180,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(f);
      await t.pumpAndSettle();
    }

    await reveal('statistics-cargo');
    expect(value('statistics-runs'), '${p.journeyStatistics.runs}');
    expect(
      value('statistics-cargo'),
      '${p.journeyStatistics.value(PlayerMetric.physicalCargo)}',
    );
    await reveal('statistics-endless');
    await t.tap(find.byKey(const ValueKey('statistics-endless')));
    await t.pumpAndSettle();
    await reveal('statistics-cargo');
    expect(value('statistics-runs'), '${p.endlessStatistics.runs}');
    expect(
      value('statistics-cargo'),
      '${p.endlessStatistics.value(PlayerMetric.physicalCargo)}',
    );
    await reveal('statistics-best-score');
    expect(value('statistics-best-score'), '${p.recent.single.score}');
    expect(app.playerProgression.toJson(), before);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('ART-28 incomplete older statistics are explicitly labelled', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ModeStatisticsCard(
              stats: ModeStatistics(completeHistory: false),
              endless: false,
              tr: false,
            ),
          ),
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('statistics-incomplete-history')),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'ART-27 every defined step illustration fits narrow and wide layouts',
    (t) async {
      for (final width in [180.0, 390.0]) {
        for (final definition in TutorialDefinition.catalog) {
          for (var step = 0; step < definition.steps.length; step++) {
            await t.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: width,
                      child: TutorialStepArt(
                        topic: definition.topic,
                        step: step,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            expect(t.getSize(find.byType(TutorialStepArt)).width, width);
            expect(t.takeException(), isNull);
          }
        }
      }
      await t.pumpWidget(const SizedBox());
    },
  );
}
