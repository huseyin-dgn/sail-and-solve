import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/online_account.dart';
import 'package:mobile/infrastructure/supabase_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

void main() {
  test('explicit local binding preserves receipts and denies silent multi-account import', () async {
    final store = TestStore(), app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    await app.backupBeforeOnline();
    final before = app.personalSnapshot();
    await app.bindAccount('account-a');
    expect(app.boundAccount, 'account-a');
    expect(app.personalSnapshot(), before);
    await expectLater(app.bindAccount('account-b'), throwsStateError);
    expect(app.boundAccount, 'account-a');
    await app.endGuest();
    expect(app.profile, isNotNull);
    expect(store.value, isNull);
  });
  test(
    'queued online mutation is revoked by the existing local owner epoch',
    () async {
      final app = await proof.owner(TestStore());
      addTearDown(app.dispose);
      final owner = app.journeyOwnerKey!, epoch = app.ownerEpoch;
      await app.resetProfile();
      await expectLater(
        app.updateOnlineLocal((m) => m, localOwner: owner, epoch: epoch),
        throwsStateError,
      );
    },
  );
  test(
    'secure account model is separate from offline guest and OAuth is disabled',
    () {
      expect(
        const AccountIdentity(
          'a',
          anonymous: true,
          confirmed: false,
        ).rankedEligible,
        isFalse,
      );
      expect(
        const AccountIdentity(
          'a',
          anonymous: false,
          confirmed: true,
        ).rankedEligible,
        isTrue,
      );
      expect(OAuthCapability.providers.every((p) => !p.configured), isTrue);
    },
  );
  test(
    'late verified-user callback cannot resurrect a signed-out session',
    () async {
      const id = 'aaaaaaaa-aaaa-4aaa-aaaa-aaaaaaaaaaaa';
      final user = {
        'id': id,
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': 'local@example.test',
        'created_at': '2026-12-04T00:00:00Z',
        'email_confirmed_at': '2026-12-04T00:00:00Z',
        'app_metadata': {'provider': 'email'},
        'user_metadata': {},
        'identities': [],
        'is_anonymous': false,
      };
      final claims = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'sub': id,
            'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
          }),
        ),
      );
      Completer<http.Response>? gate;
      final client = SupabaseClient(
        'http://127.0.0.1:54321',
        'test',
        httpClient: MockClient((r) async {
          if (r.url.path.endsWith('/token'))
            return http.Response(
              jsonEncode({
                'access_token': 'e30.$claims.signature',
                'refresh_token': 'refresh',
                'token_type': 'bearer',
                'expires_in': 3600,
                'user': user,
              }),
              200,
            );
          if (r.url.path.endsWith('/user'))
            return gate == null
                ? http.Response(jsonEncode(user), 200)
                : gate.future;
          return http.Response('{}', 200);
        }),
      );
      addTearDown(client.dispose);
      await client.auth.setSession('refresh');
      final account = SupabaseAccount(client);
      addTearDown(account.dispose);
      await Future<void>.delayed(Duration.zero);
      await account.refreshIdentity();
      expect(account.identity!.id, id);
      gate = Completer<http.Response>();
      final pending = account.refreshIdentity();
      await account.signOut();
      gate.complete(http.Response(jsonEncode(user), 200));
      await pending;
      expect(account.identity, isNull);
      expect(account.phase, AccountPhase.signedOut);
    },
  );
  test('late password sign-in cannot override an explicit sign-out', () async {
    const id = 'bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb';
    final user = {
      'id': id,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': 'late@example.test',
      'created_at': '2026-12-04T00:00:00Z',
      'email_confirmed_at': '2026-12-04T00:00:00Z',
      'app_metadata': {'provider': 'email'},
      'user_metadata': {},
      'identities': [],
      'is_anonymous': false,
    };
    final claims = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'sub': id,
          'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
        }),
      ),
    );
    final gate = Completer<http.Response>();
    final client = SupabaseClient(
      'http://127.0.0.1:54321',
      'test',
      httpClient: MockClient((r) async {
        if (r.url.path.endsWith('/token')) return gate.future;
        return http.Response(
          jsonEncode(r.url.path.endsWith('/user') ? user : {}),
          200,
        );
      }),
    );
    addTearDown(client.dispose);
    final account = SupabaseAccount(client);
    addTearDown(account.dispose);
    await Future<void>.delayed(Duration.zero);
    final login = account.signIn('late@example.test', 'not-a-real-password');
    await Future<void>.delayed(Duration.zero);
    final logout = account.signOut();
    final rejected = expectLater(login, throwsStateError);
    gate.complete(
      http.Response(
        jsonEncode({
          'access_token': 'e30.$claims.signature',
          'refresh_token': 'refresh',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': user,
        }),
        200,
      ),
    );
    await rejected;
    await logout;
    expect(account.identity, isNull);
    expect(client.auth.currentSession, isNull);
    expect(account.phase, AccountPhase.signedOut);
  });
}
