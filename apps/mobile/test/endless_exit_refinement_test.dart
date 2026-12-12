import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/presentation/prototype/dense_harbor_screen.dart';
import 'package:mobile/presentation/screens/endless_screens.dart';
import 'package:mobile/presentation/widgets/endless_result_art.dart';
import 'package:mobile/presentation/widgets/harbor_pause_art.dart';

import 'endless_widget_test.dart' as ui;
import 'final_ui_refinement_test.dart' as render;
import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class _DelayedStore extends TestStore {
  Completer<void>? gate;
  @override
  Future<void> write(String data) async {
    await gate?.future;
    await super.write(data);
  }
}

void main() {
  testWidgets(
    'pause save failure can retry without ending or settling the voyage',
    (t) async {
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      await ui.mount(t, app);
      await ui.tap(t, 'endless-new');
      final c = t
          .widget<EndlessPlayScreen>(find.byType(EndlessPlayScreen))
          .controller;
      final identity = c.harbor.state.sessionId;
      final progression = app.playerProgression.toJson();
      store.failWrite = true;
      await ui.tap(t, 'dense-pause');
      await ui.tap(t, 'dense-menu');
      expect(find.byType(HarborPauseArt), findsOneWidget);
      expect(find.byType(EndlessResultArt), findsNothing);
      expect(c.harbor.state.sessionId, identity);
      expect(c.harbor.state.runtime.ended, isFalse);
      expect(app.playerProgression.toJson(), progression);
      store.failWrite = false;
      await ui.tap(t, 'endless-retry-save');
      await ui.tap(t, 'dense-menu');
      expect(find.byType(DenseHarborScreen), findsNothing);
      expect(find.byKey(const ValueKey('endless-continue')), findsOneWidget);
      expect(app.playerProgression.toJson(), progression);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'failed manual settlement retries and Continue leaves the ended run',
    (t) async {
      final store = TestStore();
      final app = await proof.owner(store);
      addTearDown(app.dispose);
      await ui.mount(t, app);
      await ui.tap(t, 'endless-new');
      final c = t
          .widget<EndlessPlayScreen>(find.byType(EndlessPlayScreen))
          .controller;
      final previous = app.playerProgression.toJson();
      await ui.tap(t, 'dense-pause');
      expect(find.text('Seferden ayrıl'), findsNothing);
      store.failWrite = true;
      await ui.tap(t, 'endless-end');
      expect(c.harbor.state.runtime.ended, isTrue);
      expect(find.byType(EndlessResultArt), findsNothing);
      expect(app.playerProgression.toJson(), previous);
      store.failWrite = false;
      await ui.tap(t, 'endless-retry-save');
      expect(find.byType(EndlessResultArt), findsOneWidget);
      final result = c.settlement!.endlessResult!;
      expect(result.reason, EndlessEndReason.playerEnded);
      final after = app.playerProgression.toJson();
      await ui.tap(t, 'endless-result-close');
      expect(find.byType(DenseHarborScreen), findsNothing);
      expect(
        t
            .widget<FilledButton>(
              find.byKey(const ValueKey('endless-continue')),
            )
            .onPressed,
        isNull,
      );
      expect(app.playerProgression.toJson(), after);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('pending settlement disables pause actions and settles once', (
    t,
  ) async {
    final store = _DelayedStore();
    final app = await proof.owner(store);
    addTearDown(app.dispose);
    await ui.mount(t, app);
    await ui.tap(t, 'endless-new');
    await ui.tap(t, 'dense-pause');
    final c = t
        .widget<EndlessPlayScreen>(find.byType(EndlessPlayScreen))
        .controller;
    final count = app.playerProgression.recent.length;
    store.gate = Completer<void>();
    await ui.tap(t, 'endless-end');
    expect(t.widget<HarborPauseArt>(find.byType(HarborPauseArt)).busy, isTrue);
    final version = c.harbor.state.version;
    await ui.tap(t, 'endless-end');
    await ui.tap(t, 'dense-menu');
    expect(c.harbor.state.version, version);
    expect(find.byType(EndlessResultArt), findsNothing);
    store.gate!.complete();
    await t.pumpAndSettle();
    expect(find.byType(EndlessResultArt), findsOneWidget);
    expect(app.playerProgression.recent.length, count + 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'zero first score follows Core policy; duplicate never celebrates a record',
    (t) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      await ui.mount(t, app, language: 'tr');
      await ui.tap(t, 'endless-new');
      final c = t
          .widget<EndlessPlayScreen>(find.byType(EndlessPlayScreen))
          .controller;
      await ui.tap(t, 'dense-pause');
      await ui.tap(t, 'endless-end');
      final s = c.settlement!;
      expect(s.endlessResult!.score, 0);
      expect(s.newRecords, contains(PersonalRecordKind.score));
      expect(
        t.widget<Text>(find.byKey(const ValueKey('art14-record-title'))).data,
        'Kişisel Rekor!',
      );
      final state = c.harbor.state;
      final duplicate = PlayerSettlement(
        s.before,
        s.after,
        s.xpAward,
        s.newAchievements,
        s.newClaims,
        s.newRecords,
        endlessResult: s.endlessResult,
        duplicate: true,
      );
      await t.pumpWidget(const SizedBox());
      await render.mount(
        t,
        app,
        EndlessResultArt(
          tr: true,
          state: state,
          settlement: duplicate,
          onMenu: () {},
          onContinue: () {},
        ),
        'tr',
        1,
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('art14-record-title'))).data,
        'En iyi skor',
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
