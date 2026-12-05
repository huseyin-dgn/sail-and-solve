import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:basic_utils/basic_utils.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/economy_api.dart';
import 'package:game_server/play_token_journal.dart';
import 'package:game_server/provider_fulfillment.dart';
import 'package:game_server/provider_verification.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'local_fixture.dart';
import 'provider_fixture.dart';

void main() {
  final keys = FixtureSsvKeys(),
      verifier = AdmobSsvVerifier(
        keys: FixtureSsvKeys(),
        adUnit: 'fixture-unit',
        fixtureMode: true,
      );
  test('SSV verifies original ECDSA raw bytes, rejects signature/key/order/encoding/time/metadata and fixture trust crossing', () async {
    final v = AdmobSsvVerifier(
          keys: keys,
          adUnit: 'fixture-unit',
          fixtureMode: true,
        ),
        nonce = operationUuid();
    final raw = keys.sign(nonce);
    expect((await v.verify(raw))['custom_data'], nonce);
    for (final bad in [
      raw.replaceFirst('key_id=7', 'key_id=8'),
      raw.replaceFirst('fixture-unit', 'other'),
      raw.replaceFirst('ad_network=fixture', 'ad_network=fi%78ture'),
      raw.replaceFirst('reward_amount=1', 'reward_amount=2'),
      raw.replaceFirst('&signature=', '&ad_unit=fixture-unit&signature='),
      keys.sign(nonce, now: DateTime.now().subtract(const Duration(hours: 1))),
      keys.sign(nonce, now: DateTime.now().add(const Duration(hours: 1))),
    ]) {
      await expectLater(v.verify(bad), throwsA(isA<ApiFailure>()));
    }
    expect(
      () => AdmobSsvVerifier(
        keys: keys,
        adUnit: 'fixture-unit',
        fixtureMode: false,
      ),
      throwsStateError,
    );
    await expectLater(verifier.verify(raw), throwsA(isA<ApiFailure>()));
    await expectLater(
      AppleVerificationUnavailable().verify('eyJ.fake.jws'),
      throwsA(isA<ApiFailure>()),
    );
  });
  test('fixed Google HTTPS key source caches known keys and rejects unknown keys without network amplification', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(
        request.url.toString(),
        'https://www.gstatic.com/admob/reward/verifier-keys.json',
      );
      return http.Response(
        jsonEncode({
          'keys': [
            {
              'keyId': 7,
              'pem': CryptoUtils.encodeEcPublicKeyToPem(
                keys.pair.publicKey as ECPublicKey,
              ),
            },
          ],
        }),
        200,
      );
    });
    final google = GoogleSsvKeys(client);
    expect(await google.key('7'), isNotNull);
    expect(await google.key('7'), isNotNull);
    expect(await google.key('999'), isNull);
    expect(requests, 1);
    client.close();
  });
  group('real HTTP fixture + real PostgreSQL, never Google/Apple provider success', () {
    final f = LocalFixture();
    late SupabaseGateway gateway;
    late ProviderFulfillment fulfillment;
    Future<LocalUser> user() async {
      final u = await f.createUser('provider');
      f.users.remove(u.id);
      return u;
    }

    Future<Map> intent(LocalUser u, String product) async =>
        await f.adminRpc('service_econ_intent', {
          'p_owner': u.id,
          'p_operation': operationUuid(),
          'p_product': product,
          'p_policy': 1,
          'p_provider': true,
        }) as Map;
    Future<int> balance(LocalUser u) async =>
        (await f.adminRpc('service_econ_view', {'p_owner': u.id})
                as Map)['balance']
            as int;
    setUpAll(() async {
      gateway = SupabaseGateway(
        url: f.url,
        publishableKey: f.key,
        serviceKey: f.service,
      );
      fulfillment = ProviderFulfillment(
        gateway,
        playJournal: PlayTokenJournal(
          gateway,
          cipher: PlayTokenCipher(keyId: 'fixture', key: Uint8List(32)),
        ),
      );
    });
    tearDownAll(() async {
      gateway.close();
      await f.close();
    });
    test('SSV callback is signature-authenticated, idempotent across reconnect, invalid nonce/expiry/cap reject', () async {
      final a = await user(), b = await user();
      final v = AdmobSsvVerifier(
        keys: keys,
        adUnit: 'fixture-unit',
        fixtureMode: true,
      );
      final server = await HttpServer.bind('127.0.0.1', 0);
      // Registered only in this test fixture, never the runtime router.
      final api = GameApi(
        gateway,
        origins: {},
        ranked: (method, path, body, user) async {
          if (method == 'POST' && path == '/v1/ads/intents') {
            EconomyApi.keys(body, {'operation'});
            EconomyApi.uuid(body['operation']);
            return gateway.rpc('service_econ_intent', {
              'p_owner': user.id,
              'p_operation': body['operation'],
              'p_product': 'dev-rewarded-credit',
              'p_policy': 1,
              'p_provider': true,
            });
          }
          throw const ApiFailure(404, 'not_found');
        },
      );
      server.listen((r) async {
        if (r.uri.path != '/ssv') {
          await api.handle(r);
          return;
        }
        try {
          final result = await fulfillment.rewarded(v, r.uri.query);
          r.response.write(jsonEncode(result));
        } catch (_) {
          r.response.statusCode = 400;
          r.response.write('{"error":"invalid_evidence"}');
        }
        await r.response.close();
      });
      try {
        final start = await f.client.post(
          Uri.parse('http://127.0.0.1:${server.port}/v1/ads/intents'),
          headers: {
            'Authorization': 'Bearer ${a.access}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'operation': operationUuid()}),
        );
        expect(start.statusCode, 200);
        final i = jsonDecode(start.body) as Map;
        final query = keys.sign(i['nonce'] as String),
            url = 'http://127.0.0.1:${server.port}/ssv?$query';
        expect((await f.client.get(Uri.parse(url))).statusCode, 200);
        expect(await balance(a), 5);
        expect(await balance(b), 0);
        expect((await f.client.get(Uri.parse(url))).statusCode, 200);
        expect(await balance(a), 5);
        expect(
          (await f.client.get(
            Uri.parse(url.replaceFirst('reward_amount=1', 'reward_amount=999')),
          )).statusCode,
          400,
        );
        await expectLater(
          fulfillment.rewarded(v, keys.sign(operationUuid())),
          throwsA(isA<ApiFailure>()),
        );
        await expectLater(intent(a, 'dev-rewarded-credit'), throwsStateError);
        final exp = await intent(b, 'dev-rewarded-credit');
        await f.isolatedSql(
          "update app_private.econ_intents set expires_at=now()-interval '1 second' where id='${exp['intent']}'",
        );
        await expectLater(
          fulfillment.rewarded(v, keys.sign(exp['nonce'] as String)),
          throwsA(isA<ApiFailure>()),
        );
      } finally {
        await server.close(force: true);
      }
    });
    test('Play HTTP adapter pending/account/SKU/environment/quantity verification, grant-before-consume and ack-loss retry', () async {
      final u = await user(),
          other = await user(),
          i = await intent(u, 'dev-credit-pack'),
          token = 'fixture-token-${operationUuid()}';
      var state = 'PENDING',
          account = contentChecksum('play-owner/${u.id}'),
          sku = 'dev.harbor.credit25',
          test = true,
          quantity = 1,
          consumeFails = true,
          calls = 0;
      final server = await HttpServer.bind('127.0.0.1', 0);
      server.listen((r) async {
        if (r.method == 'POST') {
          calls++;
          expect(
            await balance(u),
            25,
            reason: 'Grant must be durable before consume',
          );
          r.response.statusCode = consumeFails ? 503 : 204;
        } else {
          r.response.write(
            jsonEncode({
              'purchaseStateContext': {'purchaseState': state},
              'obfuscatedExternalAccountId': account,
              if (test) 'testPurchaseContext': {'fopType': 'TEST'},
              'productLineItem': [
                {
                  'productId': sku,
                  'productOfferDetails': {
                    'quantity': quantity,
                    'refundableQuantity': 1,
                    'consumptionState': 'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
                  },
                },
              ],
            }),
          );
        }
        await r.response.close();
      });
      final client = _LoopbackProviderClient(server.port),
          play = GooglePlayVerifier(
            client: _LoopbackProviderClient(server.port),
            accessToken: () async => 'fixture-only',
            packageName: 'dev.sail.fixture',
            testEnvironment: true,
          );
      try {
        Future<Map<String, Object?>> purchase() => fulfillment.play(
          verifier: play,
          owner: u.id,
          intent: i['intent'] as String,
          token: token,
        );
        await expectLater(purchase(), throwsA(isA<ApiFailure>()));
        expect(await balance(u), 0);
        state = 'PURCHASED';
        account = 'other';
        await expectLater(purchase(), throwsA(isA<ApiFailure>()));
        account = contentChecksum('play-owner/${u.id}');
        sku = 'wrong';
        await expectLater(purchase(), throwsA(isA<ApiFailure>()));
        sku = 'dev.harbor.credit25';
        test = false;
        await expectLater(purchase(), throwsA(isA<ApiFailure>()));
        test = true;
        quantity = 2;
        await expectLater(purchase(), throwsA(isA<ApiFailure>()));
        quantity = 1;
        final canceledIntent = await intent(u, 'dev-credit-pack');
        state = 'PENDING';
        await expectLater(
          fulfillment.play(
            verifier: play,
            owner: u.id,
            intent: canceledIntent['intent'] as String,
            token: '$token-canceled',
          ),
          throwsA(isA<ApiFailure>()),
        );
        state = 'CANCELLED';
        // Same owner, different token: cannot cancel the bound intent.
        await expectLater(
          fulfillment.play(
            verifier: play,
            owner: u.id,
            intent: canceledIntent['intent'] as String,
            token: '$token-other',
          ),
          throwsA(isA<ApiFailure>()),
        );
        final canceled = await fulfillment.play(
          verifier: play,
          owner: u.id,
          intent: canceledIntent['intent'] as String,
          token: '$token-canceled',
        );
        expect(canceled['state'], 'canceled');
        expect(await balance(u), 0);
        state = 'PURCHASED';
        await expectLater(
          fulfillment.play(
            verifier: play,
            owner: u.id,
            intent: canceledIntent['intent'] as String,
            token: '$token-canceled',
          ),
          throwsA(isA<ApiFailure>()),
        );
        final first = await purchase();
        expect(first['state'], 'committed');
        expect(first['finalization'], 'retry');
        expect(await balance(u), 25);
        consumeFails = false;
        final recovered = ProviderFulfillment(
          gateway,
          playJournal: PlayTokenJournal(
            gateway,
            cipher: PlayTokenCipher(keyId: 'fixture', key: Uint8List(32)),
          ),
        );
        expect(
          (await recovered.resumePlay(
            verifier: play,
            owner: u.id,
            intent: i['intent'] as String,
          ))['state'],
          'finalized',
        );
        expect(await balance(u), 25);
        expect(calls, 2);
        expect((await purchase())['state'], 'finalized');
        expect(calls, 2);
        final foreign = await intent(other, 'dev-credit-pack');
        await expectLater(
          fulfillment.play(
            verifier: play,
            owner: other.id,
            intent: foreign['intent'] as String,
            token: token,
          ),
          throwsA(isA<ApiFailure>()),
        );
        final identity = contentChecksum('play/dev.sail.fixture/$token');
        await fulfillment.reverseVerifiedIdentity(identity);
        expect(await balance(u), 0);
        await expectLater(purchase(), throwsA(isA<ApiFailure>()));
        expect(await balance(u), 0);
      } finally {
        client.close();
        play.client.close();
        await server.close(force: true);
      }
    });
  });
}

// Test transport forwards real official-adapter HTTP requests to a real local
// HTTP fixture. Production adapter has no configurable request/trust endpoint.
final class _LoopbackProviderClient extends http.BaseClient {
  _LoopbackProviderClient(this.port);
  final int port;
  final _client = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    expect(request.url.host, 'androidpublisher.googleapis.com');
    expect(request.headers['Authorization'], 'Bearer fixture-only');
    final r = http.Request(
      request.method,
      Uri.parse('http://127.0.0.1:$port${request.url.path}'),
    )..headers.addAll(request.headers);
    return _client.send(r);
  }

  @override
  void close() => _client.close();
}
