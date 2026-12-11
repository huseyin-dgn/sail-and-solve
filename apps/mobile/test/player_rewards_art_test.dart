// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/daily_missions_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'daily_missions_integration_test.dart' as daily;
import 'test_store.dart';

Future<void> mount(
  WidgetTester t,
  AppSession app,
  PlayerRewardsTab tab,
  String language,
) async {
  await t.pumpWidget(
    AppScope(
      session: app,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DailyMissionsScreen(initialTab: tab),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  final finder = find.byKey(ValueKey(key));
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> reveal(WidgetTester t, String key, PlayerRewardsTab tab) async {
  final list = find.descendant(
    of: find.byKey(ValueKey('art21-23-scroll-${tab.name}')),
    matching: find.byType(Scrollable),
  );
  await t.scrollUntilVisible(
    find.byKey(ValueKey(key)),
    180,
    scrollable: list,
    maxScrolls: 150,
  );
  await t.pumpAndSettle();
}

void main() {
  for (final language in ['tr', 'en']) {
    testWidgets(
      'ART21–23 disabled login and three tabs fit 320px at 2x $language',
      (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final app = await daily.dailyApp(
          TestStore(),
          daily.DailyTestClock(),
          count: 3,
        );
        addTearDown(app.dispose);
        await mount(t, app, PlayerRewardsTab.achievements, language);
        expect(find.byKey(const ValueKey('art21-23-title')), findsOneWidget);
        expect(t.takeException(), isNull);
        await reveal(t, 'art21-filter-locked', PlayerRewardsTab.achievements);
        await tapKey(t, 'art21-filter-locked');
        expect(t.takeException(), isNull);
        await tapKey(t, 'art21-23-tab-missions');
        expect(t.takeException(), isNull);
        await tapKey(t, 'art21-23-tab-login');
        await reveal(t, 'art23-disabled', PlayerRewardsTab.login);
        expect(find.byKey(const ValueKey('art23-disabled')), findsOneWidget);
        await reveal(t, 'art23-day-7', PlayerRewardsTab.login);
        expect(find.byKey(const ValueKey('art23-day-7')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('art23-current-reward')),
          findsNothing,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'ART21 claims a genuine achievement once and updates the wallet',
    (t) async {
      final app = await daily.dailyApp(TestStore(), daily.DailyTestClock());
      addTearDown(app.dispose);
      await daily.win(app);
      final reward = app.playerProgression.rewards.values.firstWhere(
        (r) =>
            r.source == RewardSource.achievement &&
            r.mode == RewardClaimMode.manual &&
            !r.claimed,
      );
      final before = app.playerProgression.wallet.balance;
      await mount(t, app, PlayerRewardsTab.achievements, 'en');
      await reveal(t, 'claim-${reward.claimId}', PlayerRewardsTab.achievements);
      await tapKey(t, 'claim-${reward.claimId}');
      expect(app.playerProgression.rewards[reward.claimId]!.claimed, isTrue);
      expect(
        app.playerProgression.wallet.balance,
        greaterThanOrEqualTo(before + reward.bundle.currency),
      );
      expect(find.byKey(ValueKey('claim-${reward.claimId}')), findsNothing);
      await tapKey(t, 'art21-23-tab-login');
      await tapKey(t, 'art21-23-tab-achievements');
      expect(app.playerProgression.rewards[reward.claimId]!.claimed, isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'ART23 uses the enabled login ledger and does not fabricate a seven-day grant',
    (t) async {
      final app = await daily.dailyApp(
        TestStore(),
        daily.DailyTestClock(),
        login: true,
      );
      addTearDown(app.dispose);
      final reward = app.dailyLogin.reward!;
      expect(app.dailyLogin.claimable, isTrue);
      await mount(t, app, PlayerRewardsTab.login, 'en');
      expect(find.byKey(const ValueKey('art23-disabled')), findsNothing);
      await reveal(t, 'claim-${reward.claimId}', PlayerRewardsTab.login);
      await tapKey(t, 'claim-${reward.claimId}');
      expect(app.dailyLogin.reward!.claimed, isTrue);
      expect(app.dailyLogin.claimable, isFalse);
      expect(app.dailyLogin.streak, 1);
      expect(find.byKey(ValueKey('claim-${reward.claimId}')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
