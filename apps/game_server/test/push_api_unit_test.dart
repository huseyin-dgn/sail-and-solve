import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/push_api.dart';
import 'package:game_server/push_dispatch.dart';
import 'package:game_server/push_token_cipher.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final token = 'fixture:${'a' * 64}';
PushTokenCipher cipher([int byte = 17]) =>
    PushTokenCipher(Uint8List.fromList(List.filled(32, byte)));

void main() {
  test('push encryption authenticates owner/session/hash, rejects wrong key/tampering', () {
    final c = cipher(),
        owner = operationUuid(),
        session = operationUuid(),
        hash = contentChecksum(token);
    final a = c.seal(owner, session, token), b = c.seal(owner, session, token);
    expect(a['nonce'], isNot(b['nonce']));
    expect(c.open(owner, session, hash, a), token);
    expect(jsonEncode(a), isNot(contains(token)));
    expect(
      () => c.open(operationUuid(), session, hash, a),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      () => c.open(owner, operationUuid(), hash, a),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      () => c.open(owner, session, contentChecksum('other'), a),
      throwsA(isA<ApiFailure>()),
    );
    expect(
      () => cipher(18).open(owner, session, hash, a),
      throwsA(isA<ApiFailure>()),
    );
    final bytes = base64Decode(a['ciphertext'] as String);
    bytes[0] ^= 1;
    expect(
      () => c.open(owner, session, hash, {
        ...a,
        'ciphertext': base64Encode(bytes),
      }),
      throwsA(isA<ApiFailure>()),
    );
  });

  test('strict actor binding, disabled registration and projection never echo token', () async {
    final owner = operationUuid(), session = operationUuid(), c = cipher();
    var calls = 0;
    final gateway = SupabaseGateway(
      url: 'http://127.0.0.1:54321',
      publishableKey: 'test-publishable',
      serviceKey: 'test-service',
      client: MockClient((r) async {
        calls++;
        expect(r.url.path, '/rest/v1/rpc/service_push_device');
        final data = jsonDecode(r.body) as Map;
        expect(data['p_owner'], owner);
        expect(data['p_session'], session);
        if (data['p_action'] == 'register') {
          final p = data['p_config'] as Map;
          expect(
            c.open(
              owner,
              session,
              p['hash'] as String,
              Map<String, Object?>.from(p['sealed'] as Map),
            ),
            token,
          );
          expect(r.body, isNot(contains(token)));
        }
        return http.Response(
          jsonEncode({
            'registered': data['p_action'] == 'register',
            'token': token,
          }),
          200,
        );
      }),
    );
    addTearDown(gateway.close);
    final actor = VerifiedUser(owner, session, ranked: true),
        disabled = PushApi(gateway),
        api = PushApi(gateway, cipher: c);
    final input = {
      'action': 'register',
      'token': token,
      'language': 'tr',
      'offset': 180,
      'quietStart': 1320,
      'quietEnd': 480,
    };
    await expectLater(
      disabled.handle('POST', '/v1/push/device', input, actor),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(
      api.handle('POST', '/v1/push/device', {...input, 'owner': owner}, actor),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(
      api.handle('POST', '/v1/push/device', {...input, 'offset': 999}, actor),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(
      api.handle('GET', '/v1/push?owner=$owner', {}, actor),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(
      api.handle(
        'GET',
        '/v1/push',
        {},
        VerifiedUser(owner, session, ranked: false),
      ),
      throwsA(isA<ApiFailure>()),
    );
    expect(calls, 0);
    final registered =
        await api.handle('POST', '/v1/push/device', input, actor) as Map;
    expect(registered['registered'], true);
    expect(registered['available'], true);
    expect(registered.containsKey('token'), false);
    expect(
      (await disabled.handle('GET', '/v1/push', {}, actor) as Map)['available'],
      false,
    );
    expect(
      (await disabled.handle('POST', '/v1/push/device', {
        'action': 'disable',
      }, actor) as Map)['registered'],
      false,
    );
  });

  test('FCM v1 fixed endpoint, generic payload, bounded no-redirect call and exact UNREGISTERED', () async {
    var response = http.Response('{"name":"projects/example/messages/1"}', 200);
    var calls = 0;
    final client = MockClient((r) async {
      calls++;
      expect(
        r.url.toString(),
        'https://fcm.googleapis.com/v1/projects/sail-fixture/messages:send',
      );
      expect(r.followRedirects, false);
      final message = (jsonDecode(r.body) as Map)['message'] as Map;
      expect(message['token'], token);
      expect(message.keys.toSet(), {
        'token',
        'notification',
        'android',
        'apns',
      });
      expect((message['android'] as Map)['ttl'], '300s');
      expect(message.containsKey('data'), false);
      return response;
    });
    addTearDown(client.close);
    final sender = FcmSender(
      client,
      project: 'sail-fixture',
      accessToken: 'fixture-oauth',
    );
    expect(await sender.send(token, 'tr'), PushOutcome.accepted);
    response = http.Response('{"error":{"status":"NOT_FOUND"}}', 404);
    expect(await sender.send(token, 'tr'), PushOutcome.rejected);
    response = http.Response(
      '{"error":{"details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":"UNREGISTERED"}]}}',
      404,
    );
    expect(await sender.send(token, 'en'), PushOutcome.unregistered);
    response = http.Response('', 503);
    expect(await sender.send(token, 'en'), PushOutcome.rejected);
    expect(calls, 4);
  });

  test('bounded dispatcher mocks accepted, unregistered, timeout and pre-send race without provider I/O', () async {
    for (final outcome in ['accepted', 'unregistered', 'timeout', 'blocked']) {
      final c = cipher(),
          owner = operationUuid(),
          session = operationUuid(),
          hash = contentChecksum(token),
          attempt = operationUuid(),
          edge = operationUuid();
      var sends = 0, forgets = 0, claims = 0;
      final gateway = SupabaseGateway(
        url: 'http://127.0.0.1:54321',
        publishableKey: 'unit',
        serviceKey: 'unit',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/service_push_claim')) {
            claims++;
            return http.Response(
              jsonEncode({
                'owner': owner,
                'session': session,
                'hash': hash,
                'sealed': c.seal(owner, session, token),
                'attempt': attempt,
                'edge': edge,
                'language': 'en',
              }),
              200,
            );
          }
          if (r.url.path.endsWith('/service_push_check'))
            return http.Response(outcome == 'blocked' ? 'false' : 'true', 200);
          if (r.url.path.endsWith('/service_push_forget')) {
            forgets++;
            expect(jsonDecode(r.body), {
              'p_session': session,
              'p_attempt': attempt,
              'p_hash': hash,
            });
            return http.Response('true', 200);
          }
          throw StateError('Unexpected fixture RPC');
        }),
      );
      final client = MockClient((r) async {
        sends++;
        expect(r.followRedirects, false);
        if (outcome == 'timeout')
          throw TimeoutException('Mock transport timeout');
        if (outcome == 'unregistered')
          return http.Response(
            '{"error":{"details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":"UNREGISTERED"}]}}',
            404,
          );
        return http.Response(
          '{"name":"projects/sail-fixture/messages/1"}',
          200,
        );
      });
      try {
        final d = PushDispatcher(
          gateway,
          c,
          FcmSender(client, project: 'sail-fixture', accessToken: 'fixture'),
        );
        final counts = await d.run(limit: 1);
        expect(claims, 1);
        expect(sends, outcome == 'blocked' ? 0 : 1);
        expect(forgets, outcome == 'unregistered' ? 1 : 0);
        expect(
          counts[outcome == 'blocked'
              ? 'skipped'
              : outcome == 'timeout'
              ? 'rejected'
              : outcome],
          1,
        );
        await expectLater(d.run(limit: 11), throwsArgumentError);
      } finally {
        gateway.close();
        client.close();
      }
    }
  });
}
