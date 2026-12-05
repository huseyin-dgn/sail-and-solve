import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/notification_coordinator.dart';
import 'package:mobile/application/reminder_preferences.dart';
import 'package:mobile/infrastructure/game_api_client.dart';
import 'package:mobile/infrastructure/native_notifications.dart';
import 'package:mobile/infrastructure/supabase_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'daily_missions_integration_test.dart' as daily;

import 'test_store.dart';

final class FakeNotifications implements NotificationPlatform {
  @override
  bool get supported => true;
  bool configured = false;
  @override
  bool get pushConfigured => configured;
  bool allowed = false;
  int prompts = 0, tokenCalls = 0, deleted = 0;
  Completer<bool>? permissionGate;
  Completer<String?>? tokenGate;
  String token = 'fixture:${'a' * 64}';
  final changes = StreamController<String>.broadcast();
  List<ReminderSlot> slots = [];
  @override
  Future<bool> permission({required bool request}) async {
    if (request) prompts++;
    if (request && permissionGate != null) return permissionGate!.future;
    return allowed;
  }

  @override
  Future<void> replaceReminders(
    List<ReminderSlot> value,
    String language,
  ) async {
    slots = value;
  }

  @override
  Future<String?> pushToken() async {
    tokenCalls++;
    return tokenGate?.future ?? Future.value(token);
  }

  @override
  Stream<String> get tokenChanges => changes.stream;
  @override
  Future<void> deletePushToken() async {
    deleted++;
  }
}

class PushTransport implements RankedTransport {
  final calls = <Map<String, Object?>>[];
  Completer<Map<String, Object?>>? ack;
  @override
  Future<Map<String, Object?>> request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    calls.add({'method': method, 'path': path, if (body != null) ...body});
    if (body?['action'] == 'register' && ack != null) return ack!.future;
    return {'available': true, 'registered': body?['action'] == 'register'};
  }
}

Future<void> settle() async {
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<SupabaseAccount> account(String id, String session) async {
  final user = {
    'id': id,
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': 'unit@example.test',
    'created_at': '2026-12-05T00:00:00Z',
    'email_confirmed_at': '2026-12-05T00:00:00Z',
    'app_metadata': {},
    'user_metadata': {},
    'identities': [],
    'is_anonymous': false,
  };
  final claims = base64Url.encode(
    utf8.encode(
      jsonEncode({
        'sub': id,
        'session_id': session,
        'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
      }),
    ),
  );
  final sdk = SupabaseClient(
    'http://127.0.0.1:54321',
    'unit',
    httpClient: MockClient(
      (r) async => http.Response(
        jsonEncode(
          r.url.path.endsWith('/token')
              ? {
                  'access_token': 'e30.$claims.signature',
                  'refresh_token': 'fixture',
                  'token_type': 'bearer',
                  'expires_in': 3600,
                  'user': user,
                }
              : user,
        ),
        200,
      ),
    ),
  );
  addTearDown(sdk.dispose);
  await sdk.auth.setSession('fixture');
  final a = SupabaseAccount(sdk);
  addTearDown(a.dispose);
  await settle();
  await a.refreshIdentity();
  return a;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('permission only on explicit opt-in; denied does not persist; reset cancels reminders', () async {
    final app = AppSession(store: TestStore());
    await app.load();
    await app.startGuest();
    final platform = FakeNotifications();
    final c = NotificationCoordinator(
      app,
      platform,
      clock: () => DateTime(2026, 12, 5, 12),
    );
    addTearDown(app.dispose);
    addTearDown(c.dispose);
    c.loaded(true);
    await c.setLocal(daily: true);
    expect(platform.prompts, 1);
    expect(c.error, 'permission_denied');
    expect(app.preferences.reminders.daily, false);
    platform.allowed = true;
    await c.setLocal(daily: true);
    expect(app.preferences.reminders.daily, true);
    expect(platform.slots.length, 7);
    expect(platform.prompts, 2);
    expect(platform.tokenCalls, 0);
    await app.resetProfile();
    await c.setTimes(minute: 19 * 60);
    expect(c.localConsented, false);
    expect(platform.slots, isEmpty);
    expect(platform.prompts, 2);
    await c.setLocal(daily: true);
    expect(platform.slots.length, 7);
    await app.resetSettings();
    await c.setTimes(minute: 18 * 60);
    expect(platform.slots, isEmpty);
    expect(app.preferences.reminders.daily, false);
  });

  test('permission revocation clears slots; late permission cannot authorize a replacement profile', () async {
    final app = AppSession(store: TestStore());
    await app.load();
    await app.startGuest();
    addTearDown(app.dispose);
    final p = FakeNotifications()..allowed = true;
    final c = NotificationCoordinator(app, p);
    addTearDown(c.dispose);
    c.loaded(true);
    await c.setLocal(daily: true);
    expect(p.slots.length, 7);
    p.allowed = false;
    c.refresh(force: true);
    await settle();
    expect(p.slots, isEmpty);
    expect(c.localStatus, 'permission_denied');
    p.permissionGate = Completer<bool>();
    final pending = c.setLocal(rewards: true);
    await settle();
    await app.resetProfile();
    p.permissionGate!.complete(true);
    await pending;
    await settle();
    expect(c.localConsented, false);
    expect(p.slots, isEmpty);
  });

  test('genuine unclaimed reward schedules once; claims/reset cancel without notification grants', () async {
    final app = await daily.dailyApp(TestStore(), daily.DailyTestClock());
    addTearDown(app.dispose);
    await app.refreshDaily();
    await daily.win(app);
    final p = FakeNotifications()..allowed = true;
    final c = NotificationCoordinator(app, p);
    addTearDown(c.dispose);
    c.loaded(true);
    final balance = app.playerProgression.wallet.balance;
    await c.setLocal(rewards: true);
    expect(p.slots.length, 1);
    expect(app.playerProgression.wallet.balance, balance);
    for (final r
        in app.playerProgression.rewards.entries
            .where((e) => !e.value.claimed)
            .toList()) {
      await app.claimPlayerReward(r.key);
    }
    await settle();
    expect(p.slots, isEmpty);
    expect(c.prefs.rewards, true);
    await app.resetSettings();
    await settle();
    expect(c.localConsented, false);
    expect(p.slots, isEmpty);
  });

  test('remote opt-in and token refresh are fenced; OS revocation disables server and native token', () async {
    final app = AppSession(store: TestStore());
    await app.load();
    await app.startGuest();
    addTearDown(app.dispose);
    final a = await account(
      'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa',
      '11111111-1111-4111-8111-111111111111',
    );
    final p = FakeNotifications()
      ..allowed = true
      ..configured = true;
    addTearDown(p.changes.close);
    final t = PushTransport(),
        c = NotificationCoordinator(app, p, transportFactory: (_) => t);
    addTearDown(c.dispose);
    c.attach(a);
    c.loaded(true);
    await settle();
    expect(p.tokenCalls, 0);
    expect(p.prompts, 0);
    expect(
      t.calls.single['action'],
      'disable',
    ); // restored/reset OFF is enforced server-side
    await Future.wait([c.enableRemote(), c.enableRemote()]);
    await settle();
    expect(c.remoteStatus, 'registered');
    expect(p.prompts, 1);
    expect(t.calls.where((x) => x['action'] == 'register').length, 1);
    p.token = 'fixture:${'b' * 64}';
    p.changes.add(p.token);
    await settle();
    expect(t.calls.last['token'], p.token);
    p.allowed = false;
    c.refresh(force: true);
    await settle();
    expect(c.remoteConsented, false);
    expect(p.deleted, greaterThan(0));
    expect(t.calls.last['action'], 'disable');
    expect(p.prompts, 1);
  });

  test('late token after logout never registers and explicit native cleanup occurs', () async {
    final app = AppSession(store: TestStore());
    await app.load();
    await app.startGuest();
    addTearDown(app.dispose);
    final a = await account(
      'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa',
      '11111111-1111-4111-8111-111111111111',
    );
    final p = FakeNotifications()
      ..allowed = true
      ..configured = true
      ..tokenGate = Completer<String?>();
    addTearDown(p.changes.close);
    final t = PushTransport(),
        c = NotificationCoordinator(app, p, transportFactory: (_) => t);
    addTearDown(c.dispose);
    c.attach(a);
    c.loaded(true);
    await settle();
    final pending = c.enableRemote();
    await settle();
    await a.signOut();
    p.tokenGate!.complete(p.token);
    await pending;
    await settle();
    expect(t.calls.where((x) => x['action'] == 'register'), isEmpty);
    expect(p.deleted, greaterThan(0));
    expect(c.remoteConsented, false);
  });

  test('late registration ACK cannot consent or expose status for a different owner', () async {
    final app = AppSession(store: TestStore());
    await app.load();
    await app.startGuest();
    addTearDown(app.dispose);
    final a = await account(
      'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa',
      '11111111-1111-4111-8111-111111111111',
    );
    final b = await account(
      'bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb',
      '22222222-2222-4222-8222-222222222222',
    );
    final p = FakeNotifications()
      ..allowed = true
      ..configured = true;
    addTearDown(p.changes.close);
    final t = PushTransport()..ack = Completer<Map<String, Object?>>();
    final owners = <String?>[];
    final c = NotificationCoordinator(
      app,
      p,
      transportFactory: (a) {
        owners.add(a.identity?.id);
        return t;
      },
    );
    addTearDown(c.dispose);
    c.attach(a);
    c.loaded(true);
    await settle();
    final pending = c.enableRemote();
    await settle();
    c.attach(b);
    t.ack!.complete({'available': true, 'registered': true});
    await pending;
    await settle();
    expect(c.remoteConsented, false);
    expect(c.remoteStatus, isNot('registered'));
    expect(p.deleted, greaterThan(0));
    expect(owners.first, a.identity!.id);
    expect(owners.last, b.identity!.id);
    expect(t.calls.where((x) => x['action'] == 'register').length, 1);
  });
}
