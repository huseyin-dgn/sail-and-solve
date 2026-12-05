import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/push_api.dart';
import 'package:game_server/push_token_cipher.dart';
import 'package:game_server/social_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import 'local_fixture.dart';

void main() {
  final f = LocalFixture();
  final cipher = PushTokenCipher(Uint8List.fromList(List.filled(32, 42)));
  late SupabaseGateway gateway;
  late HttpServer server;
  late String base;
  Future<http.Response> call(
    String path, {
    LocalUser? user,
    Map<String, Object?>? body,
  }) async {
    final r =
        http.Request(body == null ? 'GET' : 'POST', Uri.parse('$base$path'))
          ..headers.addAll({
            'Content-Type': 'application/json',
            if (user != null) 'Authorization': 'Bearer ${user.access}',
          });
    if (body != null) r.body = jsonEncode(body);
    return http.Response.fromStream(await f.client.send(r));
  }

  Map result(http.Response r) {
    expect(r.statusCode, 200, reason: 'Push fixture request failed');
    return jsonDecode(r.body) as Map;
  }

  Map<String, Object?> registration(String token) => {
    'action': 'register',
    'token': token,
    'language': 'tr',
    'offset': 180,
    'quietStart': 0,
    'quietEnd': 0,
  };
  Future<Map> social(LocalUser u, String action, [String? target]) async =>
      result(
        await call(
          '/v1/social/action',
          user: u,
          body: {'action': action, if (target != null) 'target': target},
        ),
      );
  setUpAll(() async {
    gateway = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
    );
    final api = GameApi(
      gateway,
      origins: {},
      social: SocialApi(gateway).handle,
      push: PushApi(gateway, cipher: cipher).handle,
    );
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen(api.handle);
  });
  tearDownAll(() async {
    await server.close(force: true);
    gateway.close();
    await f.close();
  });

  test('real opt-in, no historical event, concurrent claim, cancellation, closure and opaque token', () async {
    final a = await f.createUser('push-a'),
        b = await f.createUser('push-b'),
        anon = await f.anonymous();
    final token = 'fixture:${operationUuid()}:${operationUuid()}';
    expect((await call('/v1/push')).statusCode, 401);
    expect((await call('/v1/push', user: anon)).statusCode, 403);
    expect(result(await call('/v1/push', user: b))['registered'], false);
    await social(a, 'enable');
    final invite = (await social(b, 'enable'))['inviteCode'] as String;
    final registered = result(
      await call('/v1/push/device', user: b, body: registration(token)),
    );
    expect(registered['registered'], true);
    expect(registered.keys.toSet(), {
      'available',
      'registered',
      'expiresAt',
      'quietStart',
      'quietEnd',
    });
    expect(
      (await call(
        '/v1/push/device',
        user: a,
        body: registration(token),
      )).statusCode,
      400,
    );
    expect(
      (await f.rpc('service_push_claim', {}, token: b.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    expect(await f.adminRpc('service_push_claim', {}), isNull);
    final outgoing = await social(a, 'send', invite);
    final id =
        ((outgoing['connections'] as List).single as Map)['id'] as String;
    final claims = await Future.wait([
      f.adminRpc('service_push_claim', {}),
      f.adminRpc('service_push_claim', {}),
    ]);
    final claim = claims.whereType<Map>().single;
    expect(claim['owner'], b.id);
    expect(claim['edge'], id);
    expect(
      cipher.open(
        b.id,
        claim['session'] as String,
        claim['hash'] as String,
        Map<String, Object?>.from(claim['sealed'] as Map),
      ),
      token,
    );
    final check = {
      'p_session': claim['session'],
      'p_attempt': claim['attempt'],
      'p_hash': claim['hash'],
      'p_edge': claim['edge'],
    };
    expect(await f.adminRpc('service_push_check', check), true);
    await social(a, 'cancel', id);
    expect(await f.adminRpc('service_push_check', check), false);
    expect(await f.adminRpc('service_push_claim', {}), isNull);
    // A new pending request does not bypass the per-session six-hour attempt fence.
    await social(a, 'send', invite);
    expect(await f.adminRpc('service_push_claim', {}), isNull);
    await f.adminRpc('service_closure_request', {
      'p_owner': b.id,
      'p_operation': operationUuid(),
    });
    expect(await f.adminRpc('service_push_check', check), false);
    expect(
      (await call('/v1/push', user: b)).statusCode,
      greaterThanOrEqualTo(400),
    );
  });

  test('explicit opt-out and real session revocation remove registration; other session unchanged', () async {
    final a = await f.createUser('push-revoke'),
        b = await f.createUser('push-other');
    String token() => 'fixture:${operationUuid()}:${operationUuid()}';
    expect(
      result(
        await call('/v1/push/device', user: a, body: registration(token())),
      )['registered'],
      true,
    );
    expect(
      result(
        await call('/v1/push/device', user: b, body: registration(token())),
      )['registered'],
      true,
    );
    expect(
      result(
        await call('/v1/push/device', user: a, body: {'action': 'disable'}),
      )['registered'],
      false,
    );
    expect(result(await call('/v1/push', user: b))['registered'], true);
    expect(
      result(
        await call('/v1/push/device', user: a, body: registration(token())),
      )['registered'],
      true,
    );
    await f.isolatedSql("delete from auth.sessions where user_id='${a.id}'");
    expect((await call('/v1/push', user: a)).statusCode, 401);
    expect(result(await call('/v1/push', user: b))['registered'], true);
    expect(
      result(
        await call('/v1/push/device', user: b, body: {'action': 'disable'}),
      )['registered'],
      false,
    );
  });

  String session(LocalUser u) =>
      (jsonDecode(
            utf8.decode(
              base64Url.decode(base64Url.normalize(u.access.split('.')[1])),
            ),
          ) as Map)['session_id']
          as String;

  test('concurrent registration, cross-session token binding and three-device quota', () async {
    final a = await f.createUser('push-cap');
    String token() => 'fixture:${operationUuid()}:${operationUuid()}';
    final t = token();
    final both = await Future.wait([
      call('/v1/push/device', user: a, body: registration(t)),
      call('/v1/push/device', user: a, body: registration(t)),
    ]);
    expect(both.every((r) => r.statusCode == 200), true);
    final b = await f.login(a.email, a.password),
        c = await f.login(a.email, a.password),
        d = await f.login(a.email, a.password);
    expect(
      (await call(
        '/v1/push/device',
        user: b,
        body: registration(t),
      )).statusCode,
      400,
    );
    result(await call('/v1/push/device', user: b, body: registration(token())));
    result(await call('/v1/push/device', user: c, body: registration(token())));
    expect(
      (await call(
        '/v1/push/device',
        user: d,
        body: registration(token()),
      )).statusCode,
      400,
    );
    result(await call('/v1/push/device', user: a, body: {'action': 'disable'}));
    result(await call('/v1/push/device', user: d, body: registration(token())));
  });

  test('global capacity and bounded expired cleanup use rolled-back local fixtures', () async {
    final a = await f.createUser('push-global');
    final t = 'fixture:${operationUuid()}:${operationUuid()}';
    final config = {
      'hash': contentChecksum(t),
      'sealed': cipher.seal(a.id, session(a), t),
      'language': 'tr',
      'offset': 180,
      'quietStart': 0,
      'quietEnd': 0,
    };
    await f.isolatedSql('''begin;
      create temp table gc38_devices(owner uuid,session uuid) on commit drop;
      insert into gc38_devices select gen_random_uuid(),gen_random_uuid() from generate_series(1,5000);
      insert into auth.users(id) select owner from gc38_devices;
      insert into auth.sessions(id,user_id) select session,owner from gc38_devices;
      insert into app_private.push_devices(session_id,owner,token_hash,sealed,language,utc_offset,quiet_start,quiet_end,expires_at)
       select session,owner,md5(session::text)||md5(session::text),'{}','en',0,0,0,now()-interval '1 hour' from gc38_devices;
      do \$\$ begin
       begin perform public.service_push_device('${a.id}','${session(a)}','register','${jsonEncode(config)}'::jsonb);raise exception 'global cap bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       if public.service_push_cleanup(7)<>7 then raise exception 'unbounded cleanup';end if;
       begin perform public.service_push_cleanup(101);raise exception 'cleanup bound bypass';
        exception when others then if sqlerrm<>'invalid_payload' then raise;end if;end;
       perform public.service_push_device('${a.id}','${session(a)}','register','${jsonEncode(config)}'::jsonb);
      end \$\$;rollback;''');
    expect(result(await call('/v1/push', user: a))['registered'], false);
  });

  test('accept/block/held closure invalidate a claim; expiry, cooldown and offset quiet windows remain bounded', () async {
    final a = await f.createUser('push-race-a'),
        b = await f.createUser('push-race-b');
    await social(a, 'enable');
    final invite = (await social(b, 'enable'))['inviteCode'] as String;
    result(
      await call(
        '/v1/push/device',
        user: b,
        body: registration('fixture:${operationUuid()}:${operationUuid()}'),
      ),
    );
    Future<Map> claim() async {
      final edge =
          ((await social(a, 'send', invite))['connections'] as List).single
              as Map;
      await f.isolatedSql(
        "update app_private.push_devices set last_attempt_at=null,watermark=now()-interval '1 minute' where owner='${b.id}'",
      );
      final c = await f.adminRpc('service_push_claim', {}) as Map;
      expect(c['edge'], edge['id']);
      return c;
    }

    Map<String, Object?> args(Map c) => {
      'p_session': c['session'],
      'p_attempt': c['attempt'],
      'p_hash': c['hash'],
      'p_edge': c['edge'],
    };
    final first = await claim();
    await social(b, 'accept', first['edge'] as String);
    expect(await f.adminRpc('service_push_check', args(first)), false);
    await social(a, 'remove', first['edge'] as String);
    final second = await claim();
    final peer =
        ((result(await call('/v1/social', user: b))['connections'] as List)
                .single
            as Map)['peer'];
    await social(b, 'block', peer as String);
    expect(await f.adminRpc('service_push_check', args(second)), false);
    final blocked = result(await call('/v1/social', user: b));
    await social(
      b,
      'unblock',
      ((blocked['blocked'] as List).single as Map)['id'] as String,
    );
    final third = await claim();
    await f.isolatedSql(
      "update app_private.push_devices set expires_at=now()-interval '1 second' where owner='${b.id}'",
    );
    expect(await f.adminRpc('service_push_check', args(third)), false);
    result(
      await call(
        '/v1/push/device',
        user: b,
        body: registration('fixture:${operationUuid()}:${operationUuid()}'),
      ),
    );
    expect(
      await f.adminRpc('service_push_check', args(third)),
      false,
    ); // renewed token/attempt fences stale claim
    await f.isolatedSql(
      "update app_private.push_devices set last_attempt_at=null,watermark=now()-interval '26 hours' where owner='${b.id}';update app_private.social_edges set created_at=now()-interval '25 hours' where id='${third['edge']}'",
    );
    expect(await f.adminRpc('service_push_claim', {}), isNull);
    await f.isolatedSql(
      "update app_private.social_edges set created_at=now()-interval '1 second' where id='${third['edge']}';update app_private.push_devices set utc_offset=-840,quiet_start=(extract(hour from(now() at time zone 'UTC')-interval '14 hours')::int*60+extract(minute from now())::int),quiet_end=(extract(hour from(now() at time zone 'UTC')-interval '14 hours')::int*60+extract(minute from now())::int+60)%1440 where owner='${b.id}'",
    );
    expect(await f.adminRpc('service_push_claim', {}), isNull);
    // Existing financial right forces held closure; push must disappear immediately.
    final i = await f.adminRpc('service_econ_intent', {
      'p_owner': b.id,
      'p_operation': operationUuid(),
      'p_product': 'dev-rewarded-credit',
      'p_policy': 1,
      'p_provider': true,
    }) as Map;
    final identity = contentChecksum(operationUuid());
    await f.adminRpc('service_econ_provider_grant', {
      'p_owner': b.id,
      'p_intent': i['intent'],
      'p_identity': identity,
      'p_provider': 'admob-test',
      'p_nonce': i['nonce'],
    });
    f.users.remove(b.id);
    final race = await Future.wait([
      call(
        '/v1/push/device',
        user: b,
        body: registration('fixture:${operationUuid()}:${operationUuid()}'),
      ),
      f.adminRpc('service_closure_request', {
        'p_owner': b.id,
        'p_operation': operationUuid(),
      }),
    ]);
    expect((race[1] as Map)['state'], 'held');
    expect(await f.adminRpc('service_push_check', args(third)), false);
    await f.isolatedSql(
      "do \$\$ begin if exists(select 1 from app_private.push_devices where owner='${b.id}') or (select balance from app_private.econ_accounts where owner='${b.id}')<>5 or not exists(select 1 from app_private.econ_provider_events where identity='$identity') then raise exception 'closure integrity';end if;end \$\$;",
    );
  });
}
