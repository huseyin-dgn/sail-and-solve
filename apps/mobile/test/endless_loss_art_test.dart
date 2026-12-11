// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/development/spatial_arena_levels.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/endless_screens.dart';
import 'package:mobile/presentation/widgets/endless_result_art.dart';

import 'endless_persistence_test.dart' as persistence;
import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  for (final (size, scale, tr) in [
    (const Size(320, 568), 2.0, true),
    (const Size(393, 852), 1.0, false),
  ]) {
    testWidgets(
      'ART-15 actual loss waits for durable save and returns retry $size',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final store = TestStore();
        final app = await proof.owner(store);
        addTearDown(app.dispose);
        final level = SpatialArenaExamples.tactical();
        final c = EndlessController(
          app: app,
          configuration: EndlessDevelopment.configuration(
            initial: level.configuration,
            placements: persistence.positions(level),
          ),
          sessionId: EntityId('art15-loss'),
          autoTick: false,
        );
        await c.save();
        expect(c.currentVersionSaved, isTrue);
        store.failWrite = true;
        proof.apply(
          c.harbor,
          c.harbor.move(
            c.harbor.select(EntityId('tactical-red-b'))!,
            CargoDestination.ship(EntityId('tactical-red')),
          ),
        );
        expect(isEndlessGameLoss(c.harbor.state), isTrue);
        await c.pendingSave;
        expect(c.saveStatus, EndlessSaveStatus.failed);
        expect(c.currentVersionSaved, isFalse);
        expect(app.playerProgression.recent, isEmpty);
        bool? retry;
        await t.pumpWidget(
          AppScope(
            session: app,
            child: MaterialApp(
              locale: Locale(tr ? 'tr' : 'en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    key: const ValueKey('open-loss'),
                    onPressed: () async {
                      retry = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute<bool>(
                          builder: (_) => EndlessPlayScreen(controller: c),
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        Future<void> tap(String key) async {
          final target = find.byKey(ValueKey(key));
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          await t.tap(target);
          await t.pumpAndSettle();
        }

        await t.pumpAndSettle();
        await tap('open-loss');
        expect(find.byKey(const ValueKey('art15-loss-screen')), findsOneWidget);
        expect(find.text(tr ? 'KAYBETTİNİZ!' : 'VOYAGE LOST!'), findsOneWidget);
        expect(find.byKey(const ValueKey('art15-loss-reason')), findsOneWidget);
        expect(find.byKey(const ValueKey('art14-title')), findsNothing);
        expect(
          t
              .widget<Text>(find.byKey(const ValueKey('endless-player-score')))
              .data,
          '—',
        );
        expect(
          t
              .widget<FilledButton>(find.byKey(const ValueKey('art15-retry')))
              .onPressed,
          isNull,
        );
        expect(
          t
              .widget<FilledButton>(
                find.byKey(const ValueKey('art15-main-menu')),
              )
              .onPressed,
          isNull,
        );
        expect(find.byKey(const ValueKey('art14-currency')), findsNothing);
        store.failWrite = false;
        await tap('art15-retry-save');
        expect(c.currentVersionSaved, isTrue);
        expect(c.settlement?.endlessResult?.reason, EndlessEndReason.gameLoss);
        expect(app.playerProgression.recent, hasLength(1));
        expect(find.byKey(const ValueKey('art15-save-status')), findsNothing);
        expect(find.byKey(const ValueKey('art14-currency')), findsOneWidget);
        final before = app.playerProgression.toJson();
        await tap('art15-retry');
        expect(retry, isTrue);
        expect(app.playerProgression.toJson(), before);
        expect(find.byKey(const ValueKey('art15-loss-screen')), findsNothing);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
