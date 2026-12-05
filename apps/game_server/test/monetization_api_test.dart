import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/monetization_api.dart';
import 'package:game_server/play_token_journal.dart';
import 'package:game_server/provider_fulfillment.dart';
import 'package:game_server/provider_verification.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'local_fixture.dart';
import 'provider_fixture.dart';
import 'push_fixture.dart';

void main() {
  final f = LocalFixture();
  late SupabaseGateway gateway;
  final servers = <HttpServer>[];
  Future<String> serve(
    MonetizationApi providers, {
    bool fixture = false,
  }) async {
    final api = GameApi(
      gateway,
      origins: {},
      monetization: providers,
      allowFixtureProviders: fixture,
    );
    final s = await HttpServer.bind('127.0.0.1', 0);
    servers.add(s);
    s.listen(api.handle);
    return 'http://127.0.0.1:${s.port}';
  }

  Future<http.Response> call(
    String base,
    String path, {
    LocalUser? user,
    Map<String, Object?>? body,
    String? authorization,
  }) async {
    final req = http.Request(
      body == null ? 'GET' : 'POST',
      Uri.parse('$base$path'),
    );
    if (path.startsWith('/v1/providers/admob/ssv?')) {
      req.headers['X-Ssv-Raw-Query'] = path.substring(path.indexOf('?') + 1);
    }
    req.headers['Content-Type'] = 'application/json';
    if (user != null) req.headers['Authorization'] = 'Bearer ${user.access}';
    if (authorization != null) req.headers['Authorization'] = authorization;
    if (body != null) req.body = jsonEncode(body);
    return http.Response.fromStream(await f.client.send(req));
  }

  Future<LocalUser> user() async {
    final u = await f.createUser('monetization');
    f.users.remove(u.id); // financial retention is intentional, not bypassed.
    return u;
  }

  Future<Map> issue(String base, LocalUser u, String kind) async {
    final r = await call(
      base,
      '/v1/$kind/intents',
      user: u,
      body: {'operation': operationUuid()},
    );
    expect(r.statusCode, 200, reason: r.body);
    return jsonDecode(r.body) as Map;
  }

  setUpAll(() {
    gateway = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
    );
  });
  tearDownAll(() async {
    for (final s in servers) {
      await s.close(force: true);
    }
    gateway.close();
    await f.close();
  });
  test('runtime exposes disabled contracts and independent provider routes; refuses fixture trust', () async {
    final base = await serve(MonetizationApi(gateway)), u = await user();
    expect(
      (await call(
        base,
        '/v1/ads/intents',
        body: {'operation': operationUuid()},
      )).statusCode,
      401,
    );
    final caps = await call(base, '/v1/monetization/capabilities', user: u);
    expect(jsonDecode(caps.body), containsPair('rewarded', false));
    expect(jsonDecode(caps.body), containsPair('play', false));
    for (final kind in ['ads', 'iap']) {
      expect(
        (await call(
          base,
          '/v1/$kind/intents',
          user: u,
          body: {'operation': operationUuid()},
        )).statusCode,
        503,
      );
    }
    expect(
      (await call(base, '/v1/providers/admob/ssv?invalid=1')).statusCode,
      503,
    );
    expect(
      (await call(base, '/v1/providers/google/rtdn', body: {})).statusCode,
      503,
    );
    final fixture = MonetizationApi.fixture(
      gateway,
      fulfillment: ProviderFulfillment(gateway),
    );
    expect(
      () => GameApi(gateway, origins: {}, monetization: fixture),
      throwsStateError,
    );
    final wallet =
        await f.adminRpc('service_econ_view', {'p_owner': u.id}) as Map;
    expect(wallet['balance'], 0);
  });
  test('isolated shared HTTP routes prove SSV raw query, owner status and exact recovery; signed RTDN re-verifies refund', () async {
    final u = await user(), other = await user(), keys = FixtureSsvKeys();
    var state = 'PURCHASED', failConsume = true, calls = 0, refunded = 1;
    final token = 'fixture-${operationUuid()}';
    final client = MockClient((req) async {
      expect(req.url.host, 'androidpublisher.googleapis.com');
      if (req.method == 'POST') {
        calls++;
        final w =
            await f.adminRpc('service_econ_view', {'p_owner': u.id}) as Map;
        expect(w['balance'], 30, reason: '5 SSV + durable 25 BEFORE consume');
        return http.Response('', failConsume ? 503 : 204);
      }
      return http.Response(
        jsonEncode({
          'purchaseStateContext': {'purchaseState': state},
          'obfuscatedExternalAccountId': contentChecksum('play-owner/${u.id}'),
          'testPurchaseContext': {'fopType': 'TEST'},
          'productLineItem': [
            {
              'productId': 'dev.harbor.credit25',
              'productOfferDetails': {
                'quantity': 1,
                'refundableQuantity': refunded,
                'consumptionState': 'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
              },
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);
    final push = PushFixture();
    addTearDown(push.client.close);
    PlayTokenJournal journal({bool rotated = false}) => PlayTokenJournal(
      gateway,
      cipher: PlayTokenCipher(
        keyId: rotated ? 'new' : 'old',
        key: Uint8List.fromList(List.filled(32, rotated ? 2 : 1)),
      ),
      previous: {
        'old': PlayTokenCipher(
          keyId: 'old',
          key: Uint8List.fromList(List.filled(32, 1)),
        ),
      },
    );
    final play = GooglePlayVerifier(
      client: client,
      accessToken: () async => 'fixture',
      packageName: 'dev.sail.fixture',
      testEnvironment: true,
    );
    MonetizationApi providers({bool rotated = false}) =>
        MonetizationApi.fixture(
          gateway,
          rewarded: AdmobSsvVerifier(
            keys: keys,
            adUnit: 'fixture-unit',
            fixtureMode: true,
          ),
          play: play,
          push: push.verifier(),
          subscription: 'projects/fixture/subscriptions/fixture',
          fulfillment: ProviderFulfillment(
            gateway,
            playJournal: journal(rotated: rotated),
          ),
        );
    final base = await serve(providers(), fixture: true);
    final ad = await issue(base, u, 'ads');
    final signed = keys.sign(ad['nonce'] as String);
    // No normalized-query fallback is allowed when ingress did not preserve it.
    expect(
      (await f.client.get(Uri.parse('$base/v1/providers/admob/ssv?$signed')))
          .statusCode,
      503,
    );
    expect(
      (await call(base, '/v1/providers/admob/ssv?$signed')).statusCode,
      200,
    );
    expect(
      (await call(base, '/v1/providers/admob/ssv?$signed')).statusCode,
      200,
    );
    expect(
      (await call(
        base,
        '/v1/providers/admob/ssv?${signed.replaceFirst('ad_network=fixture', 'ad_network=fi%78ture')}',
      )).statusCode,
      400,
    );
    expect(
      (await call(
        base,
        '/v1/ads/status/${ad['intent']}',
        user: other,
      )).statusCode,
      400,
    );
    final i = await issue(base, u, 'iap');
    expect(i.containsKey('nonce'), false);
    expect(i['accountBinding'], contentChecksum('play-owner/${u.id}'));
    final verified = await call(
      base,
      '/v1/iap/verify',
      user: u,
      body: {'intent': i['intent'], 'token': token},
    );
    expect(verified.statusCode, 200, reason: verified.body);
    expect(jsonDecode(verified.body)['state'], 'committed');
    expect(
      (await call(
        base,
        '/v1/iap/status/${i['intent']}',
        user: other,
      )).statusCode,
      400,
    );
    expect(
      (await call(
        base,
        '/v1/iap/recover',
        user: other,
        body: {'intent': i['intent']},
      )).statusCode,
      400,
    );
    final restarted = await serve(providers(rotated: true), fixture: true);
    failConsume = false;
    final recovered = await call(
      restarted,
      '/v1/iap/recover',
      user: u,
      body: {'intent': i['intent']},
    );
    expect(jsonDecode(recovered.body)['state'], 'finalized');
    expect(calls, 2);
    final repeated = await call(
      restarted,
      '/v1/iap/recover',
      user: u,
      body: {'intent': i['intent']},
    );
    expect(jsonDecode(repeated.body)['state'], 'finalized');
    expect(calls, 2);
    final notification = {
      'subscription': 'projects/fixture/subscriptions/fixture',
      'message': {
        'messageId': operationUuid(),
        'data': base64Encode(
          utf8.encode(
            jsonEncode({
              'version': '1.0',
              'packageName': 'dev.sail.fixture',
              'oneTimeProductNotification': {
                'notificationType': 2,
                'sku': 'dev.harbor.credit25',
                'purchaseToken': token,
              },
            }),
          ),
        ),
      },
    };
    expect(
      (await call(
        restarted,
        '/v1/providers/google/rtdn',
        body: notification,
      )).statusCode,
      401,
    );
    // An authenticated envelope alone cannot reverse a still PURCHASED token.
    var r = await call(
      restarted,
      '/v1/providers/google/rtdn',
      body: notification,
      authorization: 'Bearer ${push.token()}',
    );
    expect(r.statusCode, 200, reason: r.body);
    state = 'CANCELLED';
    refunded = 0;
    r = await call(
      restarted,
      '/v1/providers/google/rtdn',
      body: notification,
      authorization: 'Bearer ${push.token()}',
    );
    expect(r.statusCode, 200, reason: r.body);
    expect(
      (await call(
        restarted,
        '/v1/providers/google/rtdn',
        body: notification,
        authorization: 'Bearer ${push.token()}',
      )).statusCode,
      200,
    );
    final wallet =
        await f.adminRpc('service_econ_view', {'p_owner': u.id}) as Map;
    expect(wallet['balance'], 5);
    final status = jsonDecode(
      (await call(restarted, '/v1/iap/status/${i['intent']}', user: u)).body,
    ) as Map;
    expect(status['state'], 'reversed');
    expect(status.containsKey('providerIdentity'), false);
  });
}
