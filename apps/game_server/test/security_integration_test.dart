import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/economy_api.dart';
import 'package:game_server/monetization_api.dart';
import 'package:game_server/play_token_journal.dart';
import 'package:game_server/provider_fulfillment.dart';
import 'package:game_server/provider_verification.dart';
import 'package:game_server/ranked_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'local_fixture.dart';

void main() {
  final f = LocalFixture();
  late SupabaseGateway gateway;
  late HttpServer server;
  late String base;
  Future<LocalUser> user() async {
    final u = await f.createUser('security');
    f.users.remove(u.id);
    return u;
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

  Future<Map> intent(LocalUser u, String product) async =>
      await f.adminRpc('service_econ_intent', {
        'p_owner': u.id,
        'p_operation': operationUuid(),
        'p_product': product,
        'p_policy': 1,
        'p_provider': product != 'verified-hint',
      }) as Map;
  Future<void> fund(LocalUser u) async {
    final i = await intent(u, 'dev-rewarded-credit');
    await f.adminRpc('service_econ_provider_grant', {
      'p_owner': u.id,
      'p_intent': i['intent'],
      'p_identity': contentChecksum(operationUuid()),
      'p_provider': 'admob-test',
      'p_nonce': i['nonce'],
    });
  }

  String payload(LocalUser u, String profile) => canonicalJson({
    'schema': 1,
    'owner': u.id,
    'contentVersion': 1,
    'policyVersion': 1,
    'snapshot': {
      'localProfile': {'id': profile},
      'localOwner': 'guest/$profile',
    },
  });
  setUpAll(() async {
    gateway = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
    );
    final api = GameApi(
      gateway,
      origins: {},
      economy: EconomyApi(gateway).handle,
      ranked: RankedApi(gateway).handle,
      monetization: MonetizationApi(gateway),
    );
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen(api.handle);
    base = 'http://127.0.0.1:${server.port}';
  });
  tearDownAll(() async {
    await server.close(force: true);
    gateway.close();
    await f.close();
  });
  test('revoked JWT cannot bypass API via direct cloud RPC; owner and privilege isolation', () async {
    final a = await user(), b = await user();
    final refreshes = await Future.wait(
      List.generate(
        2,
        (_) => f.auth('token?grant_type=refresh_token', {
          'refresh_token': a.refresh,
        }),
      ),
    );
    for (final response in refreshes) {
      expect(response.statusCode, 200);
      expect((jsonDecode(response.body)['user'] as Map)['id'], a.id);
    }
    expect((await f.rpc('cloud_get', {}, token: a.access)).statusCode, 200);
    expect(
      (await f.rpc('service_financial_report', {}, token: b.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    await f.auth('logout', {}, token: a.access);
    expect(
      (await f.rpc('cloud_get', {}, token: a.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    expect((await call(a, '/v1/store/catalog')).statusCode, 401);
    expect((await call(b, '/v1/store/catalog')).statusCode, 200);
  });
  test('ambiguous queries, unknown fields, bad method, malformed/oversized JSON and large headers rejected', () async {
    final u = await user();
    expect((await call(u, '/v1/leaderboard?limit=1&limit=2')).statusCode, 400);
    expect(
      (await call(
        u,
        '/v1/runs/start?owner=other',
        body: {'protocol': 1},
      )).statusCode,
      400,
    );
    expect(
      (await call(u, '/v1/store/wallet?offset=0&unexpected=true')).statusCode,
      400,
    );
    expect(
      (await call(u, '/v1/account', method: 'PATCH', body: {})).statusCode,
      405,
    );
    expect(
      (await call(
        u,
        '/v1/store/intents',
        body: {
          'operation': operationUuid(),
          'product': 'verified-hint',
          'policy': 1,
          'owner': u.id,
        },
      )).statusCode,
      400,
    );
    final large = http.Request('POST', Uri.parse('$base/v1/runs/start'))
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'payload': 'x' * 262145});
    expect(
      (await http.Response.fromStream(await f.client.send(large))).statusCode,
      413,
    );
    final broken = http.Request('POST', Uri.parse('$base/v1/runs/start'))
      ..headers['Content-Type'] = 'application/json'
      ..body = '{bad';
    expect(
      (await http.Response.fromStream(await f.client.send(broken))).statusCode,
      400,
    );
    final h = http.Request('GET', Uri.parse('$base/v1/store/catalog'))
      ..headers['X-Test-Large'] = 'x' * 17000;
    expect(
      (await http.Response.fromStream(await f.client.send(h))).statusCode,
      431,
    );
  });
  test('one exhausted owner does not spend global budget before its rejection', () async {
    final a = await user(), b = await user();
    await f.isolatedSql(
      "do \$\$ begin for n in 1..60 loop perform public.service_api_budget('${a.id}'); end loop; end \$\$;",
    );
    expect((await call(a, '/v1/store/catalog')).statusCode, 429);
    expect((await call(b, '/v1/store/catalog')).statusCode, 200);
  });
  test('eight slow bodies are bounded, ninth request is busy, deadlines release admission', () async {
    final u = await user(),
        sockets = <Socket>[],
        responses = <Future<List<int>>>[];
    try {
      for (var n = 0; n < 8; n++) {
        final socket = await Socket.connect('127.0.0.1', server.port);
        sockets.add(socket);
        responses.add(
          socket.fold<List<int>>([], (all, part) => all..addAll(part)),
        );
        socket.write(
          'POST /v1/runs/start HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: 100\r\nConnection: close\r\n\r\n{',
        );
        await socket.flush();
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final rejected = await call(u, '/v1/store/catalog');
      expect(rejected.statusCode, 503);
      expect(jsonDecode(rejected.body)['error'], 'busy');
      for (final pending in responses) {
        final response = latin1.decode(
          await pending.timeout(const Duration(seconds: 8)),
        );
        expect(response, contains('408'));
      }
      expect((await call(u, '/v1/store/catalog')).statusCode, 200);
    } finally {
      for (final socket in sockets) {
        socket.destroy();
      }
    }
  });
  test('held financial closure clears personal data and sessions, stops transactions without erasing funds/rights', () async {
    final u = await user();
    await fund(u);
    final profile = contentChecksum(u.id).substring(0, 32),
        data = payload(u, contentChecksum(u.id).substring(0, 32));
    expect(
      (await f.rpc('bind_local_profile', {
        'p_local_profile': profile,
      }, token: u.access)).statusCode,
      200,
    );
    expect(
      (await f.rpc('cloud_put', {
        'p_parent': 0,
        'p_operation': operationUuid(),
        'p_payload': data,
        'p_checksum': contentChecksum(data),
      }, token: u.access)).statusCode,
      200,
    );
    final op = operationUuid();
    final response = await call(
      u,
      '/v1/account/close',
      body: {'confirm': true, 'operation': op},
    );
    expect(response.statusCode, 202, reason: response.body);
    final status = jsonDecode(response.body) as Map;
    expect(status['state'], 'held');
    expect(status['deleted'], false);
    expect((status['holds'] as Map)['balance'], 5);
    expect((await call(u, '/v1/store/catalog')).statusCode, 401);
    expect(
      (await f.rpc('cloud_get', {}, token: u.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    await expectLater(
      f.adminRpc('service_closure_approve', {
        'p_owner': u.id,
        'p_operation': op,
        'p_approval_ref': 'fixture-review',
      }),
      throwsStateError,
    );
    await expectLater(intent(u, 'verified-hint'), throwsStateError);
    await f.isolatedSql(
      "do \$\$ begin if exists(select 1 from app_private.cloud_versions where owner='${u.id}') or exists(select 1 from app_private.owner_links where owner='${u.id}') then raise exception 'PII remains'; end if; if (select balance from app_private.econ_accounts where owner='${u.id}')<>5 then raise exception 'value erased'; end if; end \$\$;",
    );
    final fresh = await f.login(u.email, u.password);
    final retry = await call(
      fresh,
      '/v1/account/close',
      body: {'confirm': true, 'operation': op},
    );
    expect(retry.statusCode, 202);
    expect(jsonDecode(retry.body)['operation'], op);
  });
  test('reauth required; approved closure recovers Auth ACK failure, unlinks Auth and retains exact financial/token identities', () async {
    final u = await user();
    // A stale proof cannot start closure even with an otherwise live subject.
    await expectLater(
      gateway.closeAccount(
        VerifiedUser(u.id, 'unused', ranked: true),
        operationUuid(),
      ),
      throwsA(isA<ApiFailure>()),
    );
    final claims = jsonDecode(
      utf8.decode(
        base64Url.decode(base64Url.normalize(u.access.split('.')[1])),
      ),
    ) as Map;
    final session = claims['session_id'] as String;
    await f.isolatedSql(
      "update auth.mfa_amr_claims set created_at=now()-interval '10 minutes',updated_at=now()-interval '10 minutes' where session_id='$session';",
    );
    final refreshed = await f.auth('token?grant_type=refresh_token', {
      'refresh_token': u.refresh,
    });
    expect(refreshed.statusCode, 200);
    final oldProof = LocalUser(
      u.id,
      u.email,
      u.password,
      jsonDecode(refreshed.body)['access_token'] as String,
      u.refresh,
    );
    expect(
      (await call(
        oldProof,
        '/v1/account/close',
        body: {'confirm': true, 'operation': operationUuid()},
      )).statusCode,
      403,
    );
    final purchase = await intent(u, 'dev-credit-pack'),
        token = 'fixture-${operationUuid()}';
    final journal = PlayTokenJournal(
      gateway,
      cipher: PlayTokenCipher(keyId: 'security-fixture', key: Uint8List(32)),
    );
    final client = MockClient(
      (r) async => r.method == 'POST'
          ? http.Response('', 204)
          : http.Response(
              jsonEncode({
                'purchaseStateContext': {'purchaseState': 'PURCHASED'},
                'testPurchaseContext': {'fopType': 'TEST'},
                'obfuscatedExternalAccountId': contentChecksum(
                  'play-owner/${u.id}',
                ),
                'productLineItem': [
                  {
                    'productId': 'dev.harbor.credit25',
                    'productOfferDetails': {
                      'quantity': 1,
                      'refundableQuantity': 1,
                      'consumptionState':
                          'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
                    },
                  },
                ],
              }),
              200,
            ),
    );
    addTearDown(client.close);
    final fulfillment = ProviderFulfillment(gateway, playJournal: journal);
    final play = GooglePlayVerifier(
      client: client,
      accessToken: () async => 'fixture',
      packageName: 'dev.sail.fixture',
      testEnvironment: true,
    );
    expect(
      (await fulfillment.play(
        verifier: play,
        owner: u.id,
        intent: purchase['intent'] as String,
        token: token,
      ))['state'],
      'finalized',
    );
    final identity = contentChecksum('play/dev.sail.fixture/$token');
    await fulfillment.reverseVerifiedIdentity(identity);
    final op = operationUuid();
    expect(
      (await call(
        u,
        '/v1/account/close',
        body: {'confirm': true, 'operation': op},
      )).statusCode,
      202,
    );
    await f.adminRpc('service_closure_approve', {
      'p_owner': u.id,
      'p_operation': op,
      'p_approval_ref': 'isolated-fixture-approval-not-legal-policy',
    });
    final real = http.Client();
    addTearDown(real.close);
    final failing = MockClient((r) async {
      if (r.method == 'DELETE') {
        final req = http.Request(r.method, r.url)..headers.addAll(r.headers);
        final committed = await http.Response.fromStream(await real.send(req));
        expect(committed.statusCode, 200);
        return http.Response('{}', 503); // Auth deletion committed; ACK lost.
      }
      final request = http.Request(r.method, r.url)
        ..headers.addAll(r.headers)
        ..body = r.body;
      return http.Response.fromStream(await real.send(request));
    });
    addTearDown(failing.close);
    final crashed = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
      client: failing,
    );
    await expectLater(crashed.finishClosure(u.id), throwsA(isA<ApiFailure>()));
    expect((await gateway.finishClosure(u.id))['deleted'], true);
    expect((await gateway.finishClosure(u.id))['deleted'], true);
    expect(
      await journal.load(owner: u.id, intent: purchase['intent'] as String),
      token,
    );
    expect(
      (await fulfillment.reverseVerifiedIdentity(identity) as Map)['state'],
      'reversed',
    );
    await f.isolatedSql(
      "do \$\$ begin if exists(select 1 from auth.users where id='${u.id}') then raise exception 'Auth remains'; end if; if not exists(select 1 from app_private.financial_subjects where id='${u.id}' and auth_owner is null and state='closed') or (select count(*) from app_private.econ_ledger where owner='${u.id}')<>2 or not exists(select 1 from app_private.econ_play_tokens where owner='${u.id}') then raise exception 'financial identity lost'; end if; end \$\$;",
    );
  });
  test('bounded batch and concurrent recovery grant once; reversal during consume is not reported committed', () async {
    final u = await user(),
        journal = PlayTokenJournal(
          gateway,
          cipher: PlayTokenCipher(keyId: 'batch-fixture', key: Uint8List(32)),
        );
    var state = 'PENDING', reverseDuringConsume = false;
    late ProviderFulfillment fulfillment;
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        if (reverseDuringConsume) {
          final token = request.url.pathSegments.last.replaceFirst(
            ':consume',
            '',
          );
          await fulfillment.reverseVerifiedIdentity(
            contentChecksum('play/dev.sail.fixture/$token'),
          );
          return http.Response('', 503);
        }
        return http.Response('', 204);
      }
      return http.Response(
        jsonEncode({
          'purchaseStateContext': {'purchaseState': state},
          'testPurchaseContext': {'fopType': 'TEST'},
          'obfuscatedExternalAccountId': contentChecksum('play-owner/${u.id}'),
          'productLineItem': [
            {
              'productId': 'dev.harbor.credit25',
              'productOfferDetails': {
                'quantity': 1,
                'refundableQuantity': 1,
                'consumptionState': 'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
              },
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);
    final verifier = GooglePlayVerifier(
      client: client,
      accessToken: () async => 'fixture',
      packageName: 'dev.sail.fixture',
      testEnvironment: true,
    );
    fulfillment = ProviderFulfillment(gateway, playJournal: journal);
    final a = await intent(u, 'dev-credit-pack'),
        b = await intent(u, 'dev-credit-pack');
    for (final i in [a, b]) {
      await expectLater(
        fulfillment.play(
          verifier: verifier,
          owner: u.id,
          intent: i['intent'] as String,
          token: 'fixture-${i['intent']}',
        ),
        throwsA(isA<ApiFailure>()),
      );
    }
    await expectLater(
      fulfillment.resumeBatch(verifier: verifier, owner: u.id, limit: 11),
      throwsA(isA<ApiFailure>()),
    );
    state = 'PURCHASED';
    expect(
      (await fulfillment.resumeBatch(
        verifier: verifier,
        owner: u.id,
        limit: 1,
      )).length,
      1,
    );
    final rows =
        await f.adminRpc('service_recovery_page', {'p_owner': u.id}) as List;
    expect(rows.length, 1);
    final remaining = (rows.single as Map)['intent'] as String;
    await Future.wait(
      List.generate(
        2,
        (_) => fulfillment.resumePlay(
          verifier: verifier,
          owner: u.id,
          intent: remaining,
        ),
      ),
    );
    expect(
      (await f.adminRpc('service_econ_view', {'p_owner': u.id})
          as Map)['balance'],
      50,
    );
    final wrong = PlayTokenJournal(
      gateway,
      cipher: PlayTokenCipher(
        keyId: 'batch-fixture',
        key: Uint8List.fromList(List.filled(32, 1)),
      ),
    );
    await expectLater(
      wrong.load(owner: u.id, intent: remaining),
      throwsA(isA<ApiFailure>()),
    );
    final c = await intent(u, 'dev-credit-pack');
    reverseDuringConsume = true;
    final result = await fulfillment.play(
      verifier: verifier,
      owner: u.id,
      intent: c['intent'] as String,
      token: 'fixture-${c['intent']}',
    );
    expect(result['state'], 'reversed');
    expect(
      (await f.adminRpc('service_econ_view', {'p_owner': u.id})
          as Map)['balance'],
      50,
    );
  });
  test('unfunded expiry frees safe reservations without losing late paid evidence or archived exact identity', () async {
    final u = await user(), other = await user();
    final hint = await intent(u, 'verified-hint'),
        ad = await intent(u, 'dev-rewarded-credit'),
        iap = await intent(u, 'dev-credit-pack');
    await f.isolatedSql(
      "update app_private.econ_intents set expires_at=now()-interval '1 second' where owner='${u.id}';",
    );
    final closed = await call(u, '/v1/store/status/${hint['intent']}');
    expect(closed.statusCode, 200);
    expect(jsonDecode(closed.body)['state'], 'rejected');
    await f.adminRpc('service_econ_expire_unfunded', {
      'p_owner': u.id,
      'p_limit': 20,
    });
    expect(
      (await f.adminRpc('service_econ_provider_status', {
        'p_owner': u.id,
        'p_intent': ad['intent'],
      }) as Map)['state'],
      'rejected',
    );
    expect(
      (await f.adminRpc('service_econ_provider_status', {
        'p_owner': u.id,
        'p_intent': iap['intent'],
      }) as Map)['state'],
      'pending',
    );
    final identity = contentChecksum(operationUuid());
    final original = await f.adminRpc('service_econ_provider_grant', {
      'p_owner': u.id,
      'p_intent': iap['intent'],
      'p_identity': identity,
      'p_provider': 'play-test',
      'p_nonce': iap['nonce'],
    });
    await f.adminRpc('service_econ_reverse', {
      'p_identity': identity,
      'p_operation': operationUuid(),
    });
    await f.isolatedSql(
      "update app_private.econ_intents set expires_at=now()+interval '1 hour' where id='${hint['intent']}';",
    );
    final terminal = await call(
      u,
      '/v1/store/purchase',
      body: {'intent': hint['intent']},
    );
    expect(terminal.statusCode, 400);
    expect(jsonDecode(terminal.body)['error'], 'intent_unavailable');
    expect(
      await f.adminRpc('service_econ_archive', {
        'p_owner': u.id,
        'p_limit': 20,
      }),
      3,
    );
    expect(
      await f.adminRpc('service_econ_provider_grant', {
        'p_owner': u.id,
        'p_intent': iap['intent'],
        'p_identity': identity,
        'p_provider': 'play-test',
        'p_nonce': iap['nonce'],
      }),
      original,
    );
    expect(
      (await f.adminRpc('service_econ_view', {'p_owner': u.id})
          as Map)['balance'],
      0,
    );
    final foreign = await intent(other, 'dev-credit-pack');
    await expectLater(
      f.adminRpc('service_econ_provider_grant', {
        'p_owner': other.id,
        'p_intent': foreign['intent'],
        'p_identity': identity,
        'p_provider': 'play-test',
        'p_nonce': foreign['nonce'],
      }),
      throwsStateError,
    );
  });
  test('closure can settle an existing paid IAP and explicitly refund unused rights without reopening user transactions', () async {
    final u = await user();
    await fund(u);
    final right = await intent(u, 'verified-hint');
    await f.adminRpc('service_econ_purchase', {
      'p_owner': u.id,
      'p_intent': right['intent'],
    });
    final pending = await intent(u, 'dev-credit-pack');
    final journal = PlayTokenJournal(
      gateway,
      cipher: PlayTokenCipher(keyId: 'held-fixture', key: Uint8List(32)),
    );
    var state = 'PENDING';
    final client = MockClient(
      (r) async => r.method == 'POST'
          ? http.Response('', 204)
          : http.Response(
              jsonEncode({
                'purchaseStateContext': {'purchaseState': state},
                'testPurchaseContext': {'fopType': 'TEST'},
                'obfuscatedExternalAccountId': contentChecksum(
                  'play-owner/${u.id}',
                ),
                'productLineItem': [
                  {
                    'productId': 'dev.harbor.credit25',
                    'productOfferDetails': {
                      'quantity': 1,
                      'refundableQuantity': 1,
                      'consumptionState':
                          'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
                    },
                  },
                ],
              }),
              200,
            ),
    );
    addTearDown(client.close);
    final verifier = GooglePlayVerifier(
      client: client,
      accessToken: () async => 'fixture',
      packageName: 'dev.sail.fixture',
      testEnvironment: true,
    );
    final fulfill = ProviderFulfillment(gateway, playJournal: journal),
        token = 'fixture-${operationUuid()}';
    await expectLater(
      fulfill.play(
        verifier: verifier,
        owner: u.id,
        intent: pending['intent'] as String,
        token: token,
      ),
      throwsA(isA<ApiFailure>()),
    );
    final close = operationUuid();
    expect(
      (await call(
        u,
        '/v1/account/close',
        body: {'confirm': true, 'operation': close},
      )).statusCode,
      202,
    );
    state = 'PURCHASED';
    expect(
      (await fulfill.resumePlay(
        verifier: verifier,
        owner: u.id,
        intent: pending['intent'] as String,
      ))['state'],
      'finalized',
    );
    expect(
      (await f.adminRpc('service_closure_status', {'p_owner': u.id})
          as Map)['state'],
      'held',
    );
    await expectLater(intent(u, 'verified-hint'), throwsStateError);
    final refund = operationUuid(),
        args = <String, Object?>{
          'p_owner': u.id,
          'p_entitlement': right['intent'],
          'p_operation': refund,
          'p_approval_ref': 'fixture-unused-right-settlement',
        };
    final result = await f.adminRpc('service_closure_refund_right', args);
    expect(await f.adminRpc('service_closure_refund_right', args), result);
    expect(
      (await f.rpc(
        'service_closure_refund_right',
        args,
        token: u.access,
      )).statusCode,
      greaterThanOrEqualTo(400),
    );
    state = 'CANCELLED';
    expect(
      (await fulfill.resumePlay(
        verifier: verifier,
        owner: u.id,
        intent: pending['intent'] as String,
      ))['state'],
      'reversed',
    );
    // The original signed/ad fixture is also reconciled explicitly, not erased.
    await f.isolatedSql(
      "do \$\$ declare identity text; begin select provider_identity into identity from app_private.econ_intents where owner='${u.id}' and kind='ad'; perform public.service_econ_reverse(identity,gen_random_uuid()); end \$\$;",
    );
    await f.adminRpc('service_closure_approve', {
      'p_owner': u.id,
      'p_operation': close,
      'p_approval_ref': 'fixture-final-review',
    });
    expect((await gateway.finishClosure(u.id))['deleted'], true);
    expect(await f.adminRpc('service_closure_refund_right', args), result);
    final page =
        await f.adminRpc('service_closure_status', {'p_owner': u.id}) as Map;
    expect((page['holds'] as Map)['balance'], 0);
    expect((page['holds'] as Map)['rights'], 0);
  });
  test('safe financial archive retains original receipt and exact retry, excludes provider exposure', () async {
    final u = await user();
    await fund(u);
    final hint = await intent(u, 'verified-hint');
    final receipt = await f.adminRpc('service_econ_purchase', {
      'p_owner': u.id,
      'p_intent': hint['intent'],
    });
    await f.adminRpc('service_econ_consume', {
      'p_owner': u.id,
      'p_entitlement': hint['intent'],
      'p_operation': operationUuid(),
      'p_target': 'personal-archive-test',
      'p_revision': 0,
      'p_fingerprint': contentChecksum('archive'),
      'p_mode': 'personal-endless',
    });
    expect(
      await f.adminRpc('service_econ_archive', {
        'p_owner': u.id,
        'p_limit': 50,
      }),
      1,
    );
    expect(
      await f.adminRpc('service_econ_archive', {
        'p_owner': u.id,
        'p_limit': 50,
      }),
      0,
    );
    expect(
      await f.adminRpc('service_econ_purchase', {
        'p_owner': u.id,
        'p_intent': hint['intent'],
      }),
      receipt,
    );
    await f.isolatedSql(
      "do \$\$ begin for n in 1..63 loop perform public.service_econ_intent('${u.id}',gen_random_uuid(),'verified-hint',1,false); end loop; end \$\$;",
    );
    await expectLater(intent(u, 'verified-hint'), throwsStateError);
    final exact = await f.adminRpc('service_econ_intent', {
      'p_owner': u.id,
      'p_operation': hint['intent'],
      'p_product': 'verified-hint',
      'p_policy': 1,
    });
    expect((exact as Map)['receipt'], receipt);
  });
  test('cloud receipt compaction preserves exact operation/parent/hash/result and A/B separation', () async {
    final u = await user(),
        profile = contentChecksum(operationUuid()).substring(0, 32),
        op = operationUuid();
    final data = payload(u, profile),
        hash = contentChecksum(payload(u, profile));
    await f.rpc('bind_local_profile', {
      'p_local_profile': profile,
    }, token: u.access);
    final original = await f.rpc('cloud_put', {
      'p_parent': 0,
      'p_operation': op,
      'p_payload': data,
      'p_checksum': hash,
    }, token: u.access);
    final result = jsonDecode(original.body);
    await f.isolatedSql(
      "insert into app_private.cloud_operations(owner,operation,parent,checksum,result) select '${u.id}',gen_random_uuid(),n,'$hash',jsonb_build_object('revision',n+1) from generate_series(1,200)n; update app_private.cloud_heads set revision=201 where owner='${u.id}';",
    );
    final saved = await f.rpc('cloud_put', {
      'p_parent': 201,
      'p_operation': operationUuid(),
      'p_payload': data,
      'p_checksum': hash,
    }, token: u.access);
    expect(saved.statusCode, 200);
    expect(jsonDecode(saved.body)['revision'], 202);
    final retry = await f.rpc('cloud_put', {
      'p_parent': 0,
      'p_operation': op,
      'p_payload': data,
      'p_checksum': hash,
    }, token: u.access);
    expect(jsonDecode(retry.body), result);
    final conflict = await f.rpc('cloud_put', {
      'p_parent': 1,
      'p_operation': op,
      'p_payload': data,
      'p_checksum': hash,
    }, token: u.access);
    expect(jsonDecode(conflict.body)['error'], 'operation_conflict');
    final other = await user();
    expect(
      (await f.rpc('gc34_cloud_put_impl', {
        'p_parent': 0,
        'p_operation': op,
        'p_payload': data,
        'p_checksum': hash,
      }, token: other.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
  });
  test('bounded read-only consistency detects corruption without repairing balances; explicit restriction only', () async {
    final u = await user();
    await f.adminRpc('service_econ_view', {'p_owner': u.id});
    final page =
        await f.adminRpc('service_financial_report', {'p_limit': 1}) as Map;
    expect((page['rows'] as List).length, lessThanOrEqualTo(1));
    await expectLater(
      f.adminRpc('service_financial_report', {'p_limit': 51}),
      throwsStateError,
    );
    await f.isolatedSql(
      "begin; update app_private.econ_accounts set balance=1 where owner='${u.id}'; do \$\$ declare r jsonb; cursor uuid; begin select owner into cursor from app_private.econ_accounts where owner<'${u.id}' order by owner desc limit 1; r:=public.service_financial_report(cursor,1)->'rows'->0; if r->>'owner'<>'${u.id}' or not (r->>'balance_conflict')::boolean or (r->>'ledger_total')::bigint<>0 then raise exception 'missed financial corruption'; end if; perform public.service_financial_restrict('${u.id}'); if (select balance from app_private.econ_accounts where owner='${u.id}')<>1 then raise exception 'automatic repair'; end if; end \$\$; rollback;",
    );
  });
}
