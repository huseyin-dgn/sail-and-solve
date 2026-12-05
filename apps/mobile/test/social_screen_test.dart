// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/online_account.dart';
import 'package:mobile/infrastructure/supabase_account.dart';
import 'package:mobile/presentation/screens/social_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'social_controller_test.dart' show FakeTransport, invitation, snapshot;

void main() {
  Future<SupabaseAccount> account(WidgetTester tester) async {
    final sdk = (await tester.runAsync(
      () async => SupabaseClient('http://127.0.0.1:54321', 'widget-only'),
    ))!;
    final a = SupabaseAccount(sdk);
    addTearDown(() => tester.runAsync(sdk.dispose));
    addTearDown(a.dispose);
    await Future<void>.value();
    a.identity = const AccountIdentity(
      'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa',
      anonymous: false,
      confirmed: true,
    );
    a.phase = AccountPhase.authenticated;
    return a;
  }

  for (final language in ['tr', 'en']) {
    testWidgets(
      '$language opt-in, clipboard, rotation, graph actions and opt-out',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 3200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final a = await account(tester), transport = FakeTransport();
        var enabled = false, invite = invitation;
        final actions = <Map<String, Object?>>[];
        transport.reply = () async {
          if (transport.body != null) {
            actions.add({...transport.body!});
            if (transport.body!['action'] == 'enable') enabled = true;
            if (transport.body!['action'] == 'disable') enabled = false;
            if (transport.body!['action'] == 'rotate')
              invite = 'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa';
          }
          return {
            ...snapshot(),
            'enabled': enabled,
            'inviteCode': enabled ? invite : null,
            'connections': enabled
                ? [
                    for (final state in ['incoming', 'outgoing', 'accepted'])
                      {
                        'id': invitation,
                        'peer': invitation,
                        'name': 'Player-$state',
                        'state': state,
                      },
                  ]
                : [],
            'blocked': enabled
                ? [
                    {'id': invitation, 'name': 'Player-blocked'},
                  ]
                : [],
            'leaderboard': enabled
                ? [
                    {'rank': 1, 'score': 42, 'name': 'Player-own', 'own': true},
                  ]
                : [],
          };
        };
        final tr = language == 'tr';
        String label(String t, String e) => tr ? t : e;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('tr'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: SocialScreen(account: a, transport: transport),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String t, String e) async {
          final f = find.text(label(t, e)).first;
          await tester.ensureVisible(f);
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        await tap('Arkadaş sistemini aç', 'Enable friends');
        expect(find.text(invitation), findsOneWidget);
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData')
              copied = (call.arguments as Map)['text'] as String;
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tap('Kodu kopyala', 'Copy code');
        expect(copied, invitation);
        await tap('Kodu yenile', 'Rotate code');
        await tap('Onayla', 'Confirm');
        expect(find.text(invitation), findsNothing);
        await tester.enterText(find.byType(TextField), invitation);
        await tap('İstek gönder', 'Send request');
        await tap('Kabul et', 'Accept');
        await tap('Reddet', 'Decline');
        await tap('İptal et', 'Cancel');
        await tap('Kaldır', 'Remove');
        await tap('Onayla', 'Confirm');
        await tap('Engelle', 'Block');
        await tap('Onayla', 'Confirm');
        await tap('Engeli kaldır', 'Unblock');
        await tap('Arkadaş sistemini kapat', 'Disable friends');
        await tap('Onayla', 'Confirm');
        expect(find.text('Player-accepted'), findsNothing);
        expect(
          actions.map((a) => a['action']),
          containsAll([
            'enable',
            'rotate',
            'send',
            'accept',
            'reject',
            'cancel',
            'remove',
            'block',
            'unblock',
            'disable',
          ]),
        );
        expect(
          actions.every(
            (a) => !a.containsKey('owner') && !a.containsKey('score'),
          ),
          isTrue,
        );
      },
    );
  }
  testWidgets(
    'session switch clears visible social data and discards a late response',
    (tester) async {
      final a = await account(tester), transport = FakeTransport();
      await tester.pumpWidget(
        MaterialApp(
          home: SocialScreen(account: a, transport: transport),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(invitation), findsOneWidget);
      final gate = Completer<Map<String, Object?>>();
      transport.reply = () => gate.future;
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      await a.signOut();
      await tester.pump();
      expect(find.text(invitation), findsNothing);
      gate.complete(snapshot());
      await tester.pumpAndSettle();
      expect(find.text(invitation), findsNothing);
      expect(
        find.text('A verified online account is required.'),
        findsOneWidget,
      );
      expect(transport.count, 2);
    },
  );
}
