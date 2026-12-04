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
      final label = lang == 'tr' ? 'Ödülü al' : 'Claim reward';
      await t.tap(find.text(label).first);
      await t.pumpAndSettle();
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
