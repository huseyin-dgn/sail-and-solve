import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/remote_config.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/infrastructure/remote_config_http.dart';
import 'package:mobile/infrastructure/remote_content_repository.dart';
import 'package:mobile/presentation/app_scope.dart';
import 'package:mobile/presentation/localization.dart';
import 'package:mobile/presentation/screens/journey_screens.dart';
import 'package:mobile/presentation/screens/remote_content_screen.dart';
import 'package:mobile/presentation/screens/remote_status_screen.dart';

import '../../../packages/game_content/test/remote_pack_test.dart'
    show fixturePack, id;
import 'remote_content_repository_test.dart' show MemoryPreferences;
import 'test_store.dart';

void main() {
  for (final lang in ['en', 'tr']) {
    testWidgets(
      'remote policy and cached Journey remain usable during maintenance in $lang',
      (t) async {
        final app = AppSession(store: TestStore());
        await app.load();
        await app.startGuest();
        addTearDown(app.dispose);
        app.setRemoteConfig(
          RemoteConfig.fromJson({
            'revision': 2,
            'config': {
              ...RemoteConfig.defaultValues,
              'maintenance': true,
              'remoteContent': false,
              'minimumBuild': 999,
              'announcementEn': 'Verified notice',
              'announcementTr': 'Verified notice',
            },
          }),
        );
        Widget shell(Widget child) => AppScope(
          session: app,
          child: MaterialApp(
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child,
          ),
        );
        await t.pumpWidget(shell(const RemoteStatusScreen(controller: null)));
        await t.pumpAndSettle();
        expect(find.text('Verified notice'), findsOneWidget);
        expect(
          find.text(
            lang == 'en'
                ? 'A newer application build is recommended.'
                : 'Daha yeni uygulama sürümü öneriliyor.',
          ),
          findsOneWidget,
        );
        final payload = jsonEncode(fixturePack());
        final prefs = MemoryPreferences();
        prefs.values[RemoteContentRepository.cacheKey] = jsonEncode({
          'id': id,
          'digest': contentChecksum(payload),
          'payload': payload,
        });
        var networkCalls = 0;
        final repo = RemoteContentRepository(
          preferences: prefs,
          http: RemoteConfigHttp(
            base: 'http://127.0.0.1:8089',
            client: MockClient((r) async {
              networkCalls++;
              return http.Response('', 503);
            }),
          ),
        );
        addTearDown(repo.close);
        await t.pumpWidget(shell(RemoteContentScreen(repository: repo)));
        // compute performs real certificate validation outside the fake async zone.
        await t.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await t.pumpAndSettle();
        expect(networkCalls, 0);
        expect(find.text('0/3'), findsOneWidget);
        await t.tap(find.byType(ListTile).last);
        await t.pumpAndSettle();
        expect(find.byType(JourneyPlayScreen), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
