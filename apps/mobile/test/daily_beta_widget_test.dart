// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/beta_content_screen.dart';
import 'package:mobile/presentation/screens/daily_missions_screen.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';

import 'daily_missions_integration_test.dart' as daily;
import 'test_store.dart';

void main() {
  for (final lang in ['en', 'tr']) {
    testWidgets('daily missions actual manual claim in $lang', (t) async {
      final app = await daily.dailyApp(TestStore(), daily.DailyTestClock());
      addTearDown(app.dispose);
      await app.refreshDaily();
      await daily.win(app);
      await t.pumpWidget(
        ListenableBuilder(
          listenable: app,
          builder: (context, _) => AppScope(
            session: app,
            child: MaterialApp(
              locale: Locale(lang),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const DailyMissionsScreen(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text(lang == 'tr' ? 'Günlük görevler' : 'Daily missions'),
        findsOneWidget,
      );
      final d = app.dailyProgress;
      final reward = d.missions
          .map(
            (m) => app.playerProgression.rewards[m.claimId(d.owner, d.period)],
          )
          .firstWhere((r) => r != null && !r.claimed)!;
      final claim = find.byKey(ValueKey('claim-${reward.claimId}'));
      await t.scrollUntilVisible(
        claim,
        180,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 100,
      );
      // Let the lazy list lay out after scrollUntilVisible's final jump.
      await t.pumpAndSettle();
      await Scrollable.ensureVisible(t.element(claim), alignment: 0.5);
      await t.pumpAndSettle();
      expect(claim.hitTestable(), findsOneWidget);
      await t.tap(claim);
      await t.pumpAndSettle();
      expect(app.playerProgression.rewards[reward.claimId]!.claimed, isTrue);
      expect(find.text(lang == 'tr' ? 'Alındı' : 'Claimed'), findsWidgets);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('beta profile catalog starts a real rendered Journey level', (
    t,
  ) async {
    final app = await daily.dailyApp(TestStore(), daily.DailyTestClock());
    addTearDown(app.dispose);
    await t.pumpWidget(
      AppScope(
        session: app,
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BetaContentScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Beta level 1'));
    await t.pumpAndSettle();
    expect(find.byType(JourneyPlayScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
