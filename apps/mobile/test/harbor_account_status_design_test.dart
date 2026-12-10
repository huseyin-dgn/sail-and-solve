// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/notification_coordinator.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/notification_settings_screen.dart';
import 'package:mobile/presentation/widgets/harbor_support_page.dart';

import 'journey_progress_test.dart' as proof;
import 'notification_settings_test.dart' show UnsupportedNotifications;
import 'test_store.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('Harbor time picker preserves cancel and saves each time field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final platform = UnsupportedNotifications();
    final coordinator = NotificationCoordinator(app, platform);
    addTearDown(coordinator.dispose);
    coordinator.loaded(true);
    await tester.pumpWidget(
      AppScope(
        session: app,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
          home: NotificationSettingsScreen(service: coordinator),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HarborSupportPage), findsOneWidget);
    final dialog = find.byType(TimePickerDialog);
    Future<void> open(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
      expect(
        Theme.of(tester.element(dialog)).timePickerTheme.backgroundColor,
        HarborSupportColors.panel,
      );
      expect(tester.takeException(), isNull);
    }

    final before = app.preferences.reminders;
    await open('Reminder time');
    final material = MaterialLocalizations.of(tester.element(dialog));
    await tester.tap(find.text(material.cancelButtonLabel));
    await tester.pumpAndSettle();
    expect(app.preferences.reminders.minute, before.minute);
    expect(app.preferences.reminders.quietStart, before.quietStart);
    expect(app.preferences.reminders.quietEnd, before.quietEnd);

    for (final entry in [
      ('Reminder time', '19', '15'),
      ('Quiet hours start', '21', '30'),
      ('Quiet hours end', '07', '45'),
    ]) {
      await open(entry.$1);
      await tester.tap(find.byTooltip(material.inputTimeModeButtonLabel));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.first, entry.$2);
      await tester.enterText(fields.last, entry.$3);
      await tester.tap(find.text(material.okButtonLabel));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(tester.takeException(), isNull);
    }
    final saved = app.preferences.reminders;
    expect(saved.minute, 19 * 60 + 15);
    expect(saved.quietStart, 21 * 60 + 30);
    expect(saved.quietEnd, 7 * 60 + 45);
    expect(saved.daily, before.daily);
    expect(saved.rewards, before.rewards);
    expect(platform.prompts, 0);
    expect(platform.tokens, 0);
    await tester.pumpWidget(const SizedBox());
  });
}
