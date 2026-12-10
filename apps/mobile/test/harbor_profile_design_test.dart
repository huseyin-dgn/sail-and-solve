// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/profile_screen.dart';
import 'package:mobile/presentation/widgets/components.dart';
import 'package:mobile/presentation/widgets/harbor_support_page.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  for (final language in ['tr', 'en']) {
    testWidgets(
      'Harbor profile renders real saved data and actions in $language',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = language == 'tr'
            ? const Size(320, 568)
            : const Size(393, 852);
        tester.platformDispatcher.textScaleFactorTestValue = language == 'tr'
            ? 2.0
            : 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        await tester.pumpWidget(
          AppScope(
            session: app,
            child: MaterialApp(
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const ProfileScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final l = tester.element(find.byType(ProfileScreen)).l10n;
        expect(find.byType(HarborSupportPage), findsOneWidget);
        expect(find.text(l.profileTitle), findsOneWidget);
        final picker = find.byKey(const ValueKey('profile-avatar-picker'));
        final clip = find.descendant(
          of: picker,
          matching: find.byType(ClipOval),
        );
        expect(clip, findsOneWidget);
        final size = tester.getSize(clip);
        expect(size.width, size.height);
        expect(
          tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).avatar,
          app.profile!.avatar,
        );
        expect(tester.widget<TextButton>(picker).onPressed, isNotNull);
        final p = app.playerProgression;
        final xp = app.playerXp;
        String textFor(String key) =>
            tester.widget<Text>(find.byKey(ValueKey(key))).data!;
        expect(textFor('player-level'), '${l.progressLevel}: ${xp.level}');
        expect(textFor('player-xp'), contains('${l.progressXp}: ${xp.total}'));
        expect(
          textFor('player-wallet'),
          '${l.progressCurrency}: ${p.wallet.balance}',
        );
        expect(
          textFor('profile-unlocked-achievements'),
          '${l.progressAchievements}: ${p.achievements.values.where((a) => a.unlocked).length}',
        );
        expect(
          textFor('profile-unclaimed-rewards'),
          endsWith(': ${p.rewards.values.where((r) => !r.claimed).length}'),
        );
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          xp.fraction,
        );
        expect(find.byType(TextFormField), findsOneWidget);
        expect(find.byKey(const ValueKey('player-rewards')), findsOneWidget);
        expect(
          tester
              .widgetList<HarborSupportAction>(find.byType(HarborSupportAction))
              .map((action) => action.label),
          [
            l.storeTitle,
            l.rankedTitle,
            l.dailyMissions,
            l.onlineAccount,
            l.betaContent,
          ],
        );
        final account = find.text(l.accountManagement);
        await tester.ensureVisible(account);
        await tester.pumpAndSettle();
        expect(account.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
