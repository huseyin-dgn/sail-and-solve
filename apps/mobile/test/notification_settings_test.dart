// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/notification_coordinator.dart';
import 'package:mobile/application/reminder_preferences.dart';
import 'package:mobile/infrastructure/native_notifications.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/notification_settings_screen.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

class UnsupportedNotifications implements NotificationPlatform {
  int prompts = 0, tokens = 0;
  @override
  bool get supported => false;
  @override
  bool get pushConfigured => false;
  @override
  Future<bool> permission({required bool request}) async {
    prompts++;
    return false;
  }

  @override
  Future<String?> pushToken() async {
    tokens++;
    return null;
  }

  @override
  Stream<String> get tokenChanges => const Stream.empty();
  @override
  Future<void> deletePushToken() async {
    tokens++;
  }

  @override
  Future<void> replaceReminders(
    List<ReminderSlot> slots,
    String language,
  ) async {}
}

void main() {
  for (final language in ['tr', 'en']) {
    testWidgets(
      'unsupported $language notification UI stays disabled without permission/token requests',
      (tester) async {
        final app = await proof.owner(TestStore());
        addTearDown(app.dispose);
        final platform = UnsupportedNotifications();
        final visible = NotificationCoordinator(app, platform);
        addTearDown(visible.dispose);
        visible.loaded(true);
        await tester.pumpWidget(
          AppScope(
            session: app,
            child: MaterialApp(
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: NotificationSettingsScreen(service: visible),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(language == 'tr' ? 'Bildirimler' : 'Notifications'),
          findsOneWidget,
        );
        expect(find.byType(SwitchListTile), findsNWidgets(2));
        for (final tile in tester.widgetList<SwitchListTile>(
          find.byType(SwitchListTile),
        )) {
          expect(tile.value, false);
          expect(tile.onChanged, isNull);
        }
        final refresh = find.text(
          language == 'tr' ? 'Durumu yenile' : 'Refresh status',
        );
        await tester.scrollUntilVisible(
          refresh,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(refresh);
        await tester.pumpAndSettle();
        expect(platform.prompts, 0);
        expect(platform.tokens, 0);
        expect(app.preferences.reminders.daily, false);
        expect(app.preferences.reminders.pushSession, isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
