// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/profile_screen.dart';
import 'package:mobile/presentation/widgets/components.dart';
import 'package:mobile/presentation/widgets/harbor_final_art.dart';
import 'package:mobile/presentation/widgets/profile_final_art.dart';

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
        expect(find.byType(FinalProfilePage), findsOneWidget);
        expect(find.text(app.profile!.name), findsOneWidget);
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
        expect(
          textFor('player-level'),
          '${language == 'tr' ? 'Seviye' : 'Level'} ${xp.level}',
        );
        expect(
          textFor('player-xp'),
          '${xp.total}${xp.nextThreshold == null ? '' : ' / ${xp.nextThreshold}'} XP',
        );
        expect(textFor('profile-header-wallet'), '${p.wallet.balance}');
        expect(
          textFor('profile-completed-ports'),
          '${p.statistics[PlayerMetric.ports] ?? 0}',
        );
        expect(
          textFor('profile-completed-puzzles'),
          '${p.statistics[PlayerMetric.uniqueLevels] ?? 0}',
        );
        expect(
          textFor('profile-unlocked-achievements'),
          '${p.achievements.values.where((a) => a.unlocked).length}',
        );
        expect(
          tester
              .widget<HarborFinalProgress>(find.byType(HarborFinalProgress))
              .value,
          xp.fraction,
        );
        expect(find.byType(TextFormField), findsNothing);
        final editor = find.byKey(const ValueKey('profile-edit-name'));
        await tester.ensureVisible(editor);
        await tester.pumpAndSettle();
        await tester.tap(editor);
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsOneWidget);
        await tester.ensureVisible(editor);
        await tester.pumpAndSettle();
        await tester.tap(editor);
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsNothing);
        expect(find.byKey(const ValueKey('player-rewards')), findsNothing);
        expect(
          tester
              .widgetList<FinalProfileAction>(find.byType(FinalProfileAction))
              .map((action) => action.label),
          [
            language == 'tr' ? 'Mağaza' : 'Store',
            l.rankedTitle,
            l.progressAchievements,
            l.dailyMissions,
            language == 'tr' ? 'Diğer özellikler' : 'More features',
          ],
        );
        final account = find.text(l.accountManagement);
        await tester.ensureVisible(account);
        await tester.pumpAndSettle();
        expect(account.hitTestable(), findsOneWidget);
        final more = find.byKey(const ValueKey('profile-more'));
        await tester.ensureVisible(more);
        await tester.pumpAndSettle();
        await tester.tap(more);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('player-rewards')), findsOneWidget);
        expect(
          textFor('player-wallet'),
          '${l.progressCurrency}: ${p.wallet.balance}',
        );
        expect(
          textFor('profile-unclaimed-rewards'),
          endsWith(': ${p.rewards.values.where((r) => !r.claimed).length}'),
        );
        expect(find.text(l.onlineAccount), findsOneWidget);
        expect(find.text(l.betaContent), findsOneWidget);
        final back = find.byTooltip(l.back);
        await tester.ensureVisible(back);
        await tester.pumpAndSettle();
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'Avatar gallery previews, cancels and saves only after confirmation in $language',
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
        final store = TestStore();
        final app = await proof.owner(store);
        addTearDown(app.dispose);
        await tester.pumpWidget(
          AppScope(
            session: app,
            child: MaterialApp(
              locale: Locale(language),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const ProfileScreen(),
              routes: {'/avatars': (_) => const AvatarSelectionScreen()},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final l = tester.element(find.byType(ProfileScreen)).l10n;
        final original = app.profile!.avatar;
        final picker = find.byKey(const ValueKey('profile-avatar-picker'));
        final confirm = find.byKey(const ValueKey('avatar-confirm'));
        final choice = find.byKey(const ValueKey('avatar-choice-compass'));
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(picker);
        expect(find.byType(AvatarSelectionScreen), findsOneWidget);
        final tiles = [
          for (final avatar in PlayerAvatar.values)
            find.byKey(ValueKey('avatar-choice-${avatar.name}')),
        ];
        final size = tester.getSize(tiles.first);
        for (final tile in tiles) {
          expect(tile, findsOneWidget);
          expect(tester.getSize(tile), size);
        }
        await tap(choice);
        expect(app.profile!.avatar, original);
        expect(LocalAppData.decode(store.value).profile!.avatar, original);
        expect(find.byType(AvatarSelectionScreen), findsOneWidget);
        expect(
          tester
              .widgetList<ProfileAvatar>(find.byType(ProfileAvatar))
              .first
              .avatar,
          PlayerAvatar.compass,
        );
        await tap(find.byTooltip(l.back));
        expect(app.profile!.avatar, original);
        await tap(picker);
        await tap(choice);
        store.failWrite = true;
        await tap(confirm);
        expect(find.text(l.saveFailed), findsOneWidget);
        expect(LocalAppData.decode(store.value).profile!.avatar, original);
        await tap(find.text(l.ok));
        expect(find.byType(AvatarSelectionScreen), findsOneWidget);
        store.failWrite = false;
        await tap(confirm);
        expect(find.byType(AvatarSelectionScreen), findsNothing);
        expect(app.profile!.avatar, PlayerAvatar.compass);
        expect(
          LocalAppData.decode(store.value).profile!.avatar,
          PlayerAvatar.compass,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
