import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/economy_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import 'local_fixture.dart';

void main() {
  final f = LocalFixture();
  late SupabaseGateway gateway;
  late HttpServer server;
  late String base;
  Future<LocalUser> user() async {
    final u = await f.createUser('store');
    f.users.remove(u.id);
    return u;
  }

  Future<Map> intent(
    LocalUser u, {
    String product = 'verified-hint',
    String? operation,
  }) async => await f.adminRpc('service_econ_intent', {
    'p_owner': u.id,
    'p_operation': operation ?? operationUuid(),
    'p_product': product,
    'p_policy': 1,
    'p_provider': product != 'verified-hint',
  }) as Map;
  Future<void> credit(LocalUser u) async {
    final i = await intent(u, product: 'dev-credit-pack');
    await f.adminRpc('service_econ_provider_grant', {
      'p_owner': u.id,
      'p_intent': i['intent'],
      'p_identity': contentChecksum(operationUuid()),
      'p_provider': 'play-test',
      'p_nonce': i['nonce'],
    });
  }

  Future<http.Response> call(
    LocalUser u,
    String path, {
    Map<String, Object?>? body,
    String? method,
  }) async {
    final r =
        http.Request(
            method ?? (body == null ? 'GET' : 'POST'),
            Uri.parse('$base$path'),
          )
          ..headers.addAll({
            'Authorization': 'Bearer ${u.access}',
            'Content-Type': 'application/json',
          });
    if (body != null) r.body = jsonEncode(body);
    return http.Response.fromStream(await f.client.send(r));
  }

  Future<int> balance(LocalUser u) async =>
      ((await f.adminRpc('service_econ_view', {'p_owner': u.id}))
              as Map)['balance']
          as int;
  setUpAll(() async {
    gateway = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
    );
    final api = GameApi(
      gateway,
      origins: {'http://127.0.0.1:8767'},
      economy: EconomyApi(gateway).handle,
    );
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) => api.handle(r));
  });
  tearDownAll(() async {
    await server.close(force: true);
    gateway.close();
    await f.close();
  });
  test('runtime ad status is owner-bound, expired intent closes, new ads remain disabled', () async {
    final a = await user(), b = await user();
    final issued = await intent(a, product: 'dev-rewarded-credit');
    final id = issued['intent'] as String;
    final path = '/v1/ads/status/$id';
    final before = await call(a, path);
    expect(before.statusCode, 200);
    expect((jsonDecode(before.body) as Map)['state'], 'pending');
    expect((await call(b, path)).statusCode, 400);
    await f.isolatedSql(
      "update app_private.econ_intents set expires_at=now()-interval '1 second' where id='$id'",
    );
    final after = await call(a, path);
    expect(after.statusCode, 200);
    expect((jsonDecode(after.body) as Map)['state'], 'rejected');
    expect((await call(a, path)).statusCode, 200);
    expect(await balance(a), 0);
    expect(
      (await call(
        a,
        '/v1/ads/intents',
        body: {'operation': operationUuid()},
      )).statusCode,
      503,
    );
  });
  test('real catalog/zero balance, unavailable provider, no client credit and unauthenticated/anonymous isolation', () async {
    final u = await user();
    expect(await balance(u), 0);
    final catalog =
        jsonDecode((await call(u, '/v1/store/catalog')).body) as Map;
    expect(catalog['nativePayments'], false);
    expect(
      (await call(u, '/v1/store/grant', body: {'amount': 999})).statusCode,
      404,
    );
    expect(
      (await call(
        u,
        '/v1/store/intents',
        body: {
          'operation': operationUuid(),
          'product': 'dev-credit-pack',
          'policy': 1,
        },
      )).statusCode,
      400,
    );
    final anonymous = await f.anonymous();
    expect((await call(anonymous, '/v1/store/wallet')).statusCode, 403);
    expect(
      (await f.client.get(Uri.parse('$base/v1/store/wallet'))).statusCode,
      401,
    );
    expect(
      (await f.rpc('service_econ_view', {
        'p_owner': u.id,
      }, token: u.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    final table = await f.client.get(
      Uri.parse('${f.url}/rest/v1/econ_accounts'),
      headers: f.headers(u.access),
    );
    expect(table.statusCode, greaterThanOrEqualTo(400));
  });
  test('purchase uses frozen server price, exact retry and durable receipt; rejects spoofed amount and cross-owner', () async {
    final a = await user(), b = await user();
    await credit(a);
    final op = operationUuid(),
        body = {'operation': op, 'product': 'verified-hint', 'policy': 1};
    expect((await call(a, '/v1/store/intents', body: body)).statusCode, 200);
    expect(
      (await call(
        a,
        '/v1/store/intents',
        body: {...body, 'amount': 1},
      )).statusCode,
      400,
    );
    expect(
      (await call(
        a,
        '/v1/store/intents',
        body: {...body, 'policy': 2},
      )).statusCode,
      400,
    );
    expect((await call(b, '/v1/store/intents', body: body)).statusCode, 409);
    final responses = await Future.wait([
      call(a, '/v1/store/purchase', body: {'intent': op}),
      call(a, '/v1/store/purchase', body: {'intent': op}),
    ]);
    expect(responses.map((r) => r.statusCode), everyElement(200));
    expect(jsonDecode(responses[0].body), jsonDecode(responses[1].body));
    expect(await balance(a), 20);
    expect(await balance(b), 0);
    expect(
      (await call(b, '/v1/store/purchase', body: {'intent': op})).statusCode,
      400,
    );
    expect((await call(b, '/v1/store/status/$op')).statusCode, 400);
    expect((await call(a, '/v1/store/wallet?offset=99999')).statusCode, 400);
  });
  test('concurrent distinct debit cannot double spend, insufficient funds rolls back without receipt', () async {
    final u = await user();
    await credit(u);
    final ids = <String>[];
    for (var n = 0; n < 6; n++) ids.add((await intent(u))['intent'] as String);
    final receipts = await Future.wait([
      for (final id in ids) call(u, '/v1/store/purchase', body: {'intent': id}),
    ]);
    expect(receipts.where((r) => r.statusCode == 200).length, 5);
    expect(
      receipts.where((r) => r.body.contains('insufficient_funds')).length,
      1,
    );
    expect(await balance(u), 0);
    final view =
        await f.adminRpc('service_econ_view', {'p_owner': u.id}) as Map;
    expect((view['entitlements'] as List).length, 5);
    expect((view['history'] as List).length, 6);
  });
  test('owner-bound entitlement binds exact run/action, repeat is exact, other device cannot consume twice or ranked', () async {
    final a = await user(), b = await user();
    await credit(a);
    final i = await intent(a);
    await call(a, '/v1/store/purchase', body: {'intent': i['intent']});
    final request = <String, Object?>{
      'entitlement': i['intent'],
      'operation': operationUuid(),
      'target': 'actual-personal-run',
      'revision': 7,
      'fingerprint': contentChecksum('prepared-core-state'),
      'mode': 'personal-endless',
    };
    final pair = await Future.wait([
      call(a, '/v1/store/consume', body: request),
      call(a, '/v1/store/consume', body: request),
    ]);
    expect(pair.map((r) => r.statusCode), everyElement(200));
    expect(pair[0].body, pair[1].body);
    expect(
      (await call(
        a,
        '/v1/store/consume',
        body: {...request, 'target': 'other-device'},
      )).statusCode,
      409,
    );
    expect(
      (await call(
        a,
        '/v1/store/consume',
        body: {...request, 'mode': 'ranked'},
      )).statusCode,
      400,
    );
    expect((await call(b, '/v1/store/consume', body: request)).statusCode, 400);
    expect(await balance(a), 20);
  });
  test('retained provider identity prevents cross-account grants and reversal is exact or restricts spent funds', () async {
    final a = await user(),
        b = await user(),
        identity = contentChecksum(operationUuid());
    final ia = await intent(a, product: 'dev-credit-pack'),
        ib = await intent(b, product: 'dev-credit-pack');
    Map<String, Object?> grant(LocalUser u, Map i) => {
      'p_owner': u.id,
      'p_intent': i['intent'],
      'p_identity': identity,
      'p_provider': 'play-test',
      'p_nonce': i['nonce'],
    };
    final first = await f.adminRpc('service_econ_provider_grant', grant(a, ia));
    expect(
      await f.adminRpc('service_econ_provider_grant', grant(a, ia)),
      first,
    );
    await expectLater(
      f.adminRpc('service_econ_provider_grant', grant(b, ib)),
      throwsStateError,
    );
    final reversed = await f.adminRpc('service_econ_reverse', {
      'p_identity': identity,
      'p_operation': operationUuid(),
    });
    expect((reversed as Map)['state'], 'reversed');
    expect(
      await f.adminRpc('service_econ_reverse', {
        'p_identity': identity,
        'p_operation': operationUuid(),
      }),
      reversed,
    );
    expect(await balance(a), 0);
    final c = await user();
    final ic = await intent(c, product: 'dev-credit-pack'),
        spent = contentChecksum(operationUuid());
    await f.adminRpc('service_econ_provider_grant', {
      'p_owner': c.id,
      'p_intent': ic['intent'],
      'p_identity': spent,
      'p_provider': 'play-test',
      'p_nonce': ic['nonce'],
    });
    final purchase = await intent(c);
    await call(c, '/v1/store/purchase', body: {'intent': purchase['intent']});
    expect(
      (await f.adminRpc('service_econ_reverse', {
        'p_identity': spent,
        'p_operation': operationUuid(),
      }) as Map)['state'],
      'review',
    );
    expect(await balance(c), 20);
    expect(
      (await call(
        c,
        '/v1/store/intents',
        body: {
          'operation': operationUuid(),
          'product': 'verified-hint',
          'policy': 1,
        },
      )).body,
      contains('account_restricted'),
    );
  });
  test('expired/policy intent, immutable receipt and account deletion preserve financial records', () async {
    final u = await user();
    final i = await intent(u);
    await f.isolatedSql(
      "update app_private.econ_intents set expires_at=now()-interval '1 second' where id='${i['intent']}'",
    );
    expect(
      (await call(u, '/v1/store/purchase', body: {'intent': i['intent']})).body,
      contains('intent_expired'),
    );
    final deletion = await call(
      u,
      '/v1/account',
      body: {'confirm': true},
      method: 'DELETE',
    );
    expect(deletion.statusCode, 409);
    expect(deletion.body, contains('financial_retention_review'));
    expect((await call(u, '/v1/store/wallet')).statusCode, 200);
    final funded = await user();
    await credit(funded);
    await expectLater(
      f.isolatedSql(
        "update app_private.econ_ledger set delta=999 where owner='${funded.id}'",
      ),
      throwsStateError,
    );
    await expectLater(
      f.isolatedSql(
        "update app_private.econ_accounts set balance=1000000000001 where owner='${funded.id}'",
      ),
      throwsStateError,
    );
    expect(await balance(funded), 25);
  });
  test('frozen policy and pre-checkout capacity preserve reserved fulfillment and exact retries', () async {
    final u = await user();
    await credit(u);
    final existing = await intent(u);
    await expectLater(
      f.isolatedSql(
        "update app_private.econ_products set price=9 where id='verified-hint' and policy=1",
      ),
      throwsStateError,
    );
    await f.isolatedSql(
      "insert into app_private.econ_products(id,policy,price,benefit,kind,enabled) values('verified-hint',2,9,1,'hint',true) on conflict do nothing",
    );
    await f.isolatedSql(
      "insert into app_private.econ_intents(id,owner,product,policy,kind,price,benefit,digest) select gen_random_uuid(),'${u.id}','verified-hint',1,'hint',5,1,'capacity-fixture' from generate_series(1,62)",
    );
    expect(
      (await call(
        u,
        '/v1/store/intents',
        body: {
          'operation': operationUuid(),
          'product': 'verified-hint',
          'policy': 1,
        },
      )).body,
      contains('fulfillment_capacity'),
    );
    final paid = await call(
      u,
      '/v1/store/purchase',
      body: {'intent': existing['intent']},
    );
    expect(paid.statusCode, 200);
    expect(await balance(u), 20);
    expect(
      (await call(
        u,
        '/v1/store/purchase',
        body: {'intent': existing['intent']},
      )).body,
      paid.body,
    );
  });

  test('actual lost HTTP acknowledgement after durable commit retries the same receipt without another debit', () async {
    final u = await user();
    await credit(u);
    final i = await intent(u);
    final dropping = await HttpServer.bind('127.0.0.1', 0);
    dropping.listen((r) async {
      await gateway.authenticate(
        r.headers.value('authorization'),
        ranked: true,
      );
      await gateway.rpc('service_econ_purchase', {
        'p_owner': u.id,
        'p_intent': i['intent'],
      });
      final socket = await r.response.detachSocket(writeHeaders: false);
      socket.destroy();
    });
    try {
      await expectLater(
        f.client.get(
          Uri.parse('http://127.0.0.1:${dropping.port}/lost-ack'),
          headers: {'Authorization': 'Bearer ${u.access}'},
        ),
        throwsA(isA<http.ClientException>()),
      );
      expect(await balance(u), 20);
      final recovered = await call(
        u,
        '/v1/store/purchase',
        body: {'intent': i['intent']},
      );
      expect(recovered.statusCode, 200);
      expect((jsonDecode(recovered.body) as Map)['state'], 'committed');
      expect(await balance(u), 20);
    } finally {
      await dropping.close(force: true);
    }
  });
}
