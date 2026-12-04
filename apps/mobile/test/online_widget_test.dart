// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/cloud_save_screen.dart';
import 'package:mobile/presentation/screens/online_account_screen.dart';
import 'package:mobile/presentation/screens/ranked_screens.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  for (final language in ['en', 'tr'])
    testWidgets('unconfigured online/cloud/ranked UI is honest in $language', (
      tester,
    ) async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      Future<void> mount(Widget child) => tester.pumpWidget(
        AppScope(
          session: app,
          child: MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child,
          ),
        ),
      );
      await mount(const OnlineAccountScreen(account: null));
      await tester.pumpAndSettle();
      expect(
        find.text(language == 'tr' ? 'Çevrimiçi hesap' : 'Online account'),
        findsOneWidget,
      );
      await mount(const CloudSaveScreen(sync: null));
      await tester.pumpAndSettle();
      expect(
        find.text(
          language == 'tr' ? 'Özel bulut yedeği' : 'Private cloud backup',
        ),
        findsOneWidget,
      );
      await mount(const RankedEntryScreen(account: null));
      await tester.pumpAndSettle();
      final label = language == 'tr'
          ? 'Sunucudan sıralamalı oturum başlat'
          : 'Start server-issued ranked run';
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, label))
            .onPressed,
        isNull,
      );
      expect(app.profile, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
}
