// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/info_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  testWidgets(
    'help resumes skips replays tutorials and exposes failed saves for retry',
    (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final store = TestStore();
      final a = await proof.owner(store);
      addTearDown(a.dispose);
      await t.pumpWidget(
        AppScope(
          session: a,
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HelpCenterScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.pumpAndSettle();
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      final before = a.playerProgression.toJson();
      await tap(find.byKey(const ValueKey('help-tutorials')));
      await tap(find.text('First steps'));
      await tap(find.byKey(const ValueKey('tutorial-start')));
      store.failWrite = true;
      await tap(find.byKey(const ValueKey('tutorial-next')));
      expect(a.tutorials.forTopic(TutorialTopic.introduction).step, 0);
      expect(
        find.text(t.element(find.byType(AlertDialog)).l10n.progressSaveError),
        findsOneWidget,
      );
      store.failWrite = false;
      await tap(find.byKey(const ValueKey('tutorial-next')));
      await tap(find.text('Skip'));
      expect(a.tutorials.forTopic(TutorialTopic.introduction).step, 1);
      await tap(find.text('Close'));
      await tap(find.text('First steps'));
      await tap(find.byKey(const ValueKey('tutorial-start')));
      expect(find.text('2/3'), findsOneWidget);
      await tap(find.byKey(const ValueKey('tutorial-next')));
      await tap(find.byKey(const ValueKey('tutorial-next')));
      expect(find.text('Completed'), findsOneWidget);
      await tap(find.text('Replay'));
      expect(find.text('1/3'), findsOneWidget);
      expect(a.playerProgression.toJson(), before);
      expect(t.takeException(), isNull);
      await tap(find.text('Close'));
    },
  );
}
