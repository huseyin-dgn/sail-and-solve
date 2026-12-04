import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:test/test.dart';

import 'local_fixture.dart';

void main() {
  final fixture = LocalFixture();
  late SupabaseGateway gateway;
  setUpAll(() {
    gateway = SupabaseGateway(
      url: fixture.url,
      publishableKey: fixture.key,
      serviceKey: fixture.service,
    );
  });
  tearDownAll(() async {
    gateway.close();
    await fixture.close();
  });
  test(
    'real email signup, local confirmation, login, wrong password and refresh',
    () async {
      final a = await fixture.createUser('auth-a');
      final verified = await gateway.authenticate(
        'Bearer ${a.access}',
        ranked: true,
      );
      expect(verified.id, a.id);
      final bad = await fixture.auth('token?grant_type=password', {
        'email': a.email,
        'password': 'wrong-password',
      });
      expect(bad.statusCode, 400);
      final refreshed = await fixture.auth('token?grant_type=refresh_token', {
        'refresh_token': a.refresh,
      });
      expect(refreshed.statusCode, 200);
      final token =
          (jsonDecode(refreshed.body) as Map)['access_token'] as String;
      expect((await gateway.authenticate('Bearer $token')).id, a.id);
      await fixture.auth('logout?scope=local', {}, token: token);
      await expectLater(
        gateway.authenticate('Bearer $token'),
        throwsA(isA<ApiFailure>()),
      );
    },
  );
  test('real anonymous identity, email linking retains UUID, conflicting email cannot merge', () async {
    final anonymous = await fixture.anonymous();
    expect(
      (await gateway.authenticate('Bearer ${anonymous.access}')).ranked,
      isFalse,
    );
    await expectLater(
      gateway.authenticate('Bearer ${anonymous.access}', ranked: true),
      throwsA(isA<ApiFailure>()),
    );
    final email = 'linked-${anonymous.id.substring(0, 8)}@example.test',
        password = 'Linked-local-Strong!29';
    final link = await fixture.auth(
      'user',
      {'email': email, 'password': password},
      token: anonymous.access,
      method: 'PUT',
    );
    expect(link.statusCode, 200);
    await fixture.confirmEmail(email);
    final linked = await fixture.login(email, password);
    expect(linked.id, anonymous.id);
    expect(
      (await gateway.authenticate(
        'Bearer ${linked.access}',
        ranked: true,
      )).ranked,
      isTrue,
    );
    final other = await fixture.anonymous();
    final conflict = await fixture.auth(
      'user',
      {'email': email, 'password': password},
      token: other.access,
      method: 'PUT',
    );
    expect(conflict.statusCode, greaterThanOrEqualTo(400));
    expect((await gateway.authenticate('Bearer ${other.access}')).id, other.id);
  });
  test('two owners, anonymous versus unauthenticated RPC grants and owner mapping isolation', () async {
    final a = await fixture.createUser('rls-a'),
        b = await fixture.createUser('rls-b');
    const profile = '0123456789abcdef0123456789abcdef';
    expect(
      (await fixture.rpc('bind_local_profile', {
        'p_local_profile': profile,
      })).statusCode,
      greaterThanOrEqualTo(400),
    );
    expect(
      (await fixture.rpc('bind_local_profile', {
        'p_local_profile': profile,
      }, token: a.access)).statusCode,
      200,
    );
    expect(
      (await fixture.rpc('bind_local_profile', {
        'p_local_profile': profile,
      }, token: b.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    expect(
      jsonDecode(
        (await fixture.rpc('my_owner_mapping', {}, token: b.access)).body,
      ),
      isNull,
    );
    final denied = await fixture.rpc(
      'service_rank_finish',
      {},
      token: a.access,
    );
    expect(denied.statusCode, greaterThanOrEqualTo(400));
  });
  test('real recovery email, password reset, invalid JWT and deletion affect only the caller', () async {
    final a = await fixture.createUser('recover'),
        b = await fixture.createUser('retained');
    final recover = await fixture.auth('recover', {'email': a.email});
    expect(recover.statusCode, 200);
    final location = await fixture.confirmEmail(a.email);
    expect(location, isNotNull);
    final fragment = Uri.splitQueryString(Uri.parse(location!).fragment),
        access = fragment['access_token'];
    expect(access, isNotNull);
    final updated = await fixture.auth(
      'user',
      {'password': 'Recovered-local-Strong!29'},
      token: access,
      method: 'PUT',
    );
    expect(updated.statusCode, 200);
    final relogin = await fixture.login(a.email, 'Recovered-local-Strong!29');
    await expectLater(
      gateway.authenticate('Bearer forged.invalid.signature'),
      throwsA(isA<ApiFailure>()),
    );
    await gateway.deleteAccount(
      await gateway.authenticate('Bearer ${relogin.access}'),
    );
    await expectLater(
      gateway.authenticate('Bearer ${relogin.access}'),
      throwsA(isA<ApiFailure>()),
    );
    expect((await gateway.authenticate('Bearer ${b.access}')).id, b.id);
  });
  test('actual signed expired, wrong issuer and wrong audience tokens are rejected', () async {
    final user = await fixture.createUser('claims');
    final parts = user.access.split('.');
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    ) as Map;
    for (final change in [
      {'exp': 1},
      {'iss': 'https://wrong-issuer.invalid/auth/v1'},
      {'aud': 'other'},
    ]) {
      final body = base64Url
          .encode(utf8.encode(jsonEncode({...claims, ...change})))
          .replaceAll('=', '');
      final data = '${parts[0]}.$body';
      final signature = base64Url
          .encode(
            Hmac(
              sha256,
              utf8.encode(fixture.config['JWT_SECRET'] as String),
            ).convert(utf8.encode(data)).bytes,
          )
          .replaceAll('=', '');
      await expectLater(
        gateway.authenticate('Bearer $data.$signature'),
        throwsA(isA<ApiFailure>()),
      );
    }
  });
  test('real deletion endpoint requires explicit confirmation and never accepts a different owner', () async {
    final a = await fixture.createUser('delete-a'),
        b = await fixture.createUser('delete-b');
    final headers = {
      'Authorization': 'Bearer ${a.access}',
      'Content-Type': 'application/json',
    };
    final uri = Uri.parse('http://127.0.0.1:8088/v1/account');
    expect(
      (await fixture.client.delete(
        uri,
        headers: headers,
        body: '{}',
      )).statusCode,
      400,
    );
    expect(
      (await fixture.client.delete(
        uri,
        headers: headers,
        body: jsonEncode({'confirm': true, 'owner': b.id}),
      )).statusCode,
      400,
    );
    expect((await gateway.authenticate('Bearer ${b.access}')).id, b.id);
    final deleted = await fixture.client.delete(
      uri,
      headers: headers,
      body: jsonEncode({'confirm': true}),
    );
    expect(deleted.statusCode, 200);
    expect((jsonDecode(deleted.body) as Map)['deleted'], isTrue);
    expect(
      (await fixture.client.delete(
        uri,
        headers: headers,
        body: jsonEncode({'confirm': true}),
      )).statusCode,
      401,
    );
    expect((await gateway.authenticate('Bearer ${b.access}')).id, b.id);
  });
}
