// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/endless_controller.dart';
import 'package:mobile/application/journey_controller.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/endless_screens.dart';
import 'package:mobile/presentation/screens/profile_screen.dart';
import 'package:mobile/presentation/theme/app_theme.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  for (final language in ['tr', 'en']) {
    testWidgets(
      'Existing profile shows saved XP wallet and retryable manual claims in $language',
      (t) async {
        t.view.physicalSize = const Size(393, 852);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final store = TestStore(), app = await proof.owner(store);
        addTearDown(app.dispose);
        final c = JourneyController(
          app: app,
          campaign: proof.campaign,
          levelId: proof.first,
          autoTick: false,
        );
        await proof.winFirst(c);
        c.dispose();
        await t.pumpWidget(
          AppScope(
            session: app,
            child: MaterialApp(
              theme: AppTheme.light,
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const ProfileScreen(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(find.byKey(const ValueKey('player-xp'))).data,
          contains('${app.playerProgression.xp}'),
        );
        final more = find.byKey(const ValueKey('profile-more'));
        await t.ensureVisible(more);
        await t.pumpAndSettle();
        await t.tap(more);
        await t.pumpAndSettle();
        final tile = find.byKey(const ValueKey('player-rewards'));
        await t.ensureVisible(tile);
        await t.pumpAndSettle();
        await t.tap(tile);
        await t.pumpAndSettle();
        final r = app.playerProgression.rewards.values.firstWhere(
          (r) => !r.claimed,
        );
        final claim = find.byKey(ValueKey('claim-${r.claimId}'));
        final before = app.playerProgression.wallet.balance;
        store.failWrite = true;
        await t.ensureVisible(claim);
        await t.pumpAndSettle();
        await t.tap(claim);
        await t.pumpAndSettle();
        expect(app.playerProgression.wallet.balance, before);
        expect(app.playerProgression.rewards[r.claimId]!.claimed, isFalse);
        expect(t.widget<TextButton>(claim).onPressed, isNotNull);
        store.failWrite = false;
        await t.tap(claim);
        await t.pumpAndSettle();
        expect(
          app.playerProgression.wallet.balance,
          before + r.bundle.currency,
        );
        expect(t.widget<TextButton>(claim).onPressed, isNull);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Existing help menu purchases a real hint with confirmation and preserved free rights',
    (t) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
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
        configuration: EndlessDevelopment.configuration(
          assistance: EndlessDevelopment.assistance(paidHintLimit: 3),
        ),
        sessionId: EntityId('widget-paid'),
        autoTick: false,
      );
      await t.pumpWidget(
        AppScope(
          session: app,
          child: MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EndlessPlayScreen(controller: c),
          ),
        ),
      );
      await t.pumpAndSettle();
      final before = app.playerProgression.wallet.balance;
      await t.tap(find.byKey(const ValueKey('assistance-menu')));
      await t.pumpAndSettle();
      final buy = find.byKey(const ValueKey('buy-paid-hint'));
      await t.ensureVisible(buy);
      await t.tap(buy);
      await t.pumpAndSettle();
      expect(c.harbor.state.runtime.paidHints, 0);
      expect(app.playerProgression.wallet.balance, before);
      await t.tap(find.byKey(const ValueKey('confirm-paid-hint')));
      await t.pumpAndSettle();
      expect(c.harbor.state.runtime.paidHints, 1);
      expect(app.playerProgression.wallet.balance, before - 5);
      expect(
        const AssistanceQueries()
            .snapshot(c.harbor.state)
            .firstWhere((v) => v.kind == AssistanceKind.hint)
            .remaining,
        3,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
