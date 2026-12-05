import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/ranked_api.dart';
import 'package:game_server/social_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import '../../../packages/backend_contracts/test/ranked_policy_test.dart'
    show winningSubmission;
import 'local_fixture.dart';

void main() {
  final f = LocalFixture();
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
    expect(r.statusCode, 200, reason: 'Social fixture request failed');
    return jsonDecode(r.body) as Map;
  }

  Future<Map> view(LocalUser u) async =>
      result(await call('/v1/social', user: u));
  Future<http.Response> act(LocalUser u, String action, [String? target]) =>
      call(
        '/v1/social/action',
        user: u,
        body: {'action': action, if (target != null) 'target': target},
      );
  Future<Map> change(LocalUser u, String action, [String? target]) async =>
      result(await act(u, action, target));
  Future<String> enable(LocalUser u) async =>
      (await change(u, 'enable'))['inviteCode'] as String;
  List<Map> connections(Map m) => (m['connections'] as List).cast<Map>();
  List<Map> board(Map m) => (m['leaderboard'] as List).cast<Map>();
  Future<int> rankedScore(LocalUser u) async {
    final issued = result(
      await call('/v1/runs/start', user: u, body: {'protocol': 1}),
    );
    final receipt = result(
      await call(
        '/v1/runs/submit',
        user: u,
        body: winningSubmission(issued['run'] as String, issued['seed'] as int),
      ),
    );
    expect(receipt['verified'], isTrue);
    return receipt['score'] as int;
  }

  setUpAll(() async {
    gateway = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
    );
    final api = GameApi(
      gateway,
      origins: {},
      ranked: RankedApi(gateway).handle,
      social: SocialApi(gateway).handle,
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

  test(
    'auth, opt-in, strict schema, invite privacy and direct RPC denial',
    () async {
      final a = await f.createUser('social-auth');
      final anonymous = await f.anonymous();
      expect((await call('/v1/social')).statusCode, 401);
      expect((await call('/v1/social', user: anonymous)).statusCode, 403);
      final initial = await view(a);
      expect(initial['enabled'], false);
      expect(initial['inviteCode'], isNull);
      expect(connections(initial), isEmpty);
      expect((await call('/v1/social?owner=${a.id}', user: a)).statusCode, 400);
      expect(
        (await call(
          '/v1/social/action',
          user: a,
          body: {'action': 'enable', 'owner': a.id},
        )).statusCode,
        400,
      );
      final invite = await enable(a);
      expect(validUuid(invite), isTrue);
      expect(invite, isNot(a.id));
      expect(await enable(a), invite);
      expect((await act(a, 'send', invite)).statusCode, 400);
      final direct = await f.rpc('service_social', {
        'p_owner': a.id,
        'p_session': operationUuid(),
        'p_action': 'view',
        'p_target': null,
      }, token: a.access);
      expect(direct.statusCode, greaterThanOrEqualTo(400));
    },
  );

  test('opposite concurrent requests, authorization, exact edge fencing and verified friend scores', () async {
    final a = await f.createUser('social-a'),
        b = await f.createUser('social-b'),
        c = await f.createUser('social-c');
    final ac = await enable(a), bc = await enable(b);
    await enable(c);
    final aScore = await rankedScore(a), bScore = await rankedScore(b);
    await rankedScore(c);
    final requests = await Future.wait([
      act(a, 'send', bc),
      act(b, 'send', ac),
    ]);
    expect(requests.every((r) => r.statusCode == 200), isTrue);
    final ar = connections(await view(a)).single,
        br = connections(await view(b)).single;
    expect(ar['id'], br['id']);
    expect({ar['state'], br['state']}, {'incoming', 'outgoing'});
    expect(board(await view(a)).single['score'], aScore);
    expect(board(await view(b)).single['score'], bScore);
    final id = ar['id'] as String;
    final sender = ar['state'] == 'outgoing' ? a : b;
    final receiver = ar['state'] == 'incoming' ? a : b;
    expect((await act(c, 'accept', id)).statusCode, 400);
    expect((await act(sender, 'accept', id)).statusCode, 400);
    await change(receiver, 'accept', id);
    await change(receiver, 'accept', id);
    final accepted = await view(a);
    expect(connections(accepted).single['state'], 'accepted');
    expect(board(accepted).length, 2);
    expect(
      board(accepted).map((r) => r['score']).toList(),
      [aScore, bScore]..sort((a, b) => b.compareTo(a)),
    );
    for (final row in board(accepted)) {
      expect(row.keys.toSet(), {'rank', 'score', 'name', 'own'});
    }
    final encoded = jsonEncode(accepted);
    expect(encoded.contains(b.id), false);
    expect(encoded.contains(c.id), false);
    expect(encoded.contains(bc), false);
    await change(a, 'remove', id);
    expect(connections(await view(b)), isEmpty);
    final next =
        connections(await change(a, 'send', bc)).single['id'] as String;
    expect(next, isNot(id));
    expect((await act(b, 'accept', id)).statusCode, 400);
    await change(b, 'reject', next);
    expect(connections(await view(a)), isEmpty);
    final latest =
        connections(await change(a, 'send', bc)).single['id'] as String;
    await change(a, 'cancel', latest);
    expect(connections(await view(b)), isEmpty);
  });

  test(
    'rotation, block, disable/rejoin, closure and revoked sessions',
    () async {
      final a = await f.createUser('social-block-a'),
          b = await f.createUser('social-block-b');
      await enable(a);
      final old = await enable(b);
      final fresh = (await change(b, 'rotate'))['inviteCode'] as String;
      expect(old, isNot(fresh));
      expect((await act(a, 'send', old)).statusCode, 400);
      await change(a, 'send', fresh);
      final peer = connections(await view(b)).single['peer'] as String;
      final blocked = await change(b, 'block', peer);
      expect(connections(blocked), isEmpty);
      final block = (blocked['blocked'] as List).single as Map;
      expect(connections(await view(a)), isEmpty);
      expect((await act(a, 'send', fresh)).statusCode, 400);
      await change(a, 'disable');
      await enable(a);
      expect((await act(a, 'send', fresh)).statusCode, 400);
      await change(b, 'unblock', block['id'] as String);
      await change(a, 'send', fresh);
      // Use the real closure RPC: social rows are purged even before Auth deletion.
      await f.adminRpc('service_closure_request', {
        'p_owner': b.id,
        'p_operation': operationUuid(),
      });
      expect(connections(await view(a)), isEmpty);
      expect((await act(a, 'send', fresh)).statusCode, 400);
      expect((await call('/v1/social', user: b)).statusCode, 401);
    },
  );

  String session(LocalUser u) =>
      (jsonDecode(
            utf8.decode(
              base64Url.decode(base64Url.normalize(u.access.split('.')[1])),
            ),
          ) as Map)['session_id']
          as String;

  test('blocker opt-out retains blocks; rotation preserves accepted edges; stale concurrent actions cannot replace edges', () async {
    final a = await f.createUser('social-retain-a'),
        b = await f.createUser('social-retain-b');
    await enable(a);
    final bc = await enable(b);
    final edge = connections(await change(a, 'send', bc)).single;
    await change(b, 'accept', edge['id'] as String);
    final fresh = (await change(b, 'rotate'))['inviteCode'] as String;
    expect(connections(await view(a)).single['id'], edge['id']);
    expect((await act(a, 'send', bc)).statusCode, 400);
    await change(a, 'block', edge['peer'] as String);
    final block = ((await view(a))['blocked'] as List).single as Map;
    await change(a, 'disable');
    expect((await view(a))['blocked'], isEmpty);
    await enable(a);
    expect(((await view(a))['blocked'] as List).single['id'], block['id']);
    expect((await act(a, 'send', fresh)).statusCode, 400);
    await change(a, 'unblock', block['id'] as String);
    final next =
        connections(await change(a, 'send', fresh)).single['id'] as String;
    final races = await Future.wait([
      act(b, 'accept', next),
      act(a, 'cancel', next),
    ]);
    expect(races.every((r) => [200, 400].contains(r.statusCode)), isTrue);
    final remaining = connections(await view(a));
    if (remaining.isNotEmpty) await change(a, 'remove', next);
    final replacement = connections(await change(a, 'send', fresh))
        .single['id'];
    expect(replacement, isNot(next));
    expect((await act(b, 'accept', next)).statusCode, 400);
    expect(connections(await view(b)).single['state'], 'incoming');
  });

  test('actual SQL owner, inbound, outbound, block and shared budgets fail closed without persistent fixtures', () async {
    final a = await f.createUser('social-cap-a'),
        b = await f.createUser('social-cap-b');
    final ac = await enable(a), bc = await enable(b);
    await f.isolatedSql('''begin;
      create temp table gc37_peers(id uuid primary key) on commit drop;
      insert into gc37_peers select gen_random_uuid() from generate_series(1,101);
      insert into auth.users(id) select id from gc37_peers;
      insert into app_private.social_profiles(owner) select id from gc37_peers;
      do \$\$ declare target uuid; n integer;
      begin
       delete from app_private.request_budgets where bucket in ('social/${a.id}','social/${b.id}','social/global');
       insert into app_private.social_edges(low_owner,high_owner,sender)
        select least('${a.id}'::uuid,id),greatest('${a.id}'::uuid,id),'${a.id}'::uuid from gc37_peers limit 20;
       begin perform public.service_social('${a.id}','${session(a)}','send','$bc');raise exception 'outbound bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       delete from app_private.social_edges where '${a.id}'::uuid in(low_owner,high_owner);
       insert into app_private.social_edges(low_owner,high_owner,sender)
        select least('${a.id}'::uuid,id),greatest('${a.id}'::uuid,id),id from gc37_peers limit 20;
       begin perform public.service_social('${b.id}','${session(b)}','send','$ac');raise exception 'inbound bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       delete from app_private.social_edges where '${a.id}'::uuid in(low_owner,high_owner);
       insert into app_private.social_edges(low_owner,high_owner,sender,state)
        select least('${a.id}'::uuid,id),greatest('${a.id}'::uuid,id),'${a.id}'::uuid,'accepted' from gc37_peers limit 50;
       begin perform public.service_social('${a.id}','${session(a)}','send','$bc');raise exception 'owner cap bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       begin perform public.service_social('${b.id}','${session(b)}','send','$ac');raise exception 'peer cap bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       insert into app_private.social_blocks(blocker,blocked) select '${a.id}'::uuid,id from gc37_peers limit 100;
       select public_id into target from app_private.social_profiles where owner='${b.id}';
       begin perform public.service_social('${a.id}','${session(a)}','block',target);raise exception 'block cap bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       for n in 1..30 loop perform public.service_social('${a.id}','${session(a)}','view');end loop;
       begin perform public.service_social('${a.id}','${session(a)}','view');raise exception 'owner budget bypass';
        exception when others then if sqlerrm<>'rate_limited' then raise;end if;end;
       perform public.service_social('${b.id}','${session(b)}','view');
       delete from app_private.request_budgets where bucket='social/global';
       for n in 1..240 loop perform app_private.budget('social/global',240);end loop;
       begin perform public.service_social('${b.id}','${session(b)}','view');raise exception 'shared budget bypass';
        exception when others then if sqlerrm<>'rate_limited' then raise;end if;end;
      end \$\$; rollback;''');
    expect(connections(await view(a)), isEmpty);
  });

  test('actual SQL global profile, edge and block capacities reject new work; fixtures rollback', () async {
    final a = await f.createUser('social-global-a'),
        b = await f.createUser('social-global-b'),
        c = await f.createUser('social-global-c');
    await enable(a);
    final bc = await enable(b);
    await view(c);
    await f.isolatedSql('''begin;
      create temp table gc37_peers(id uuid primary key) on commit drop;
      insert into gc37_peers select gen_random_uuid() from generate_series(1,20001);
      insert into auth.users(id) select id from gc37_peers;
      insert into app_private.social_profiles(owner) select id from gc37_peers limit 10000;
      do \$\$ begin
       begin perform public.service_social('${c.id}','${session(c)}','enable');raise exception 'profile cap bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
      end \$\$;
      delete from app_private.social_profiles where owner in(select id from gc37_peers);
      insert into app_private.social_edges(low_owner,high_owner,sender)
       select least(id,next),greatest(id,next),id from (select id,lead(id) over(order by id) next from gc37_peers)s where next is not null;
      do \$\$ begin
       begin perform public.service_social('${a.id}','${session(a)}','send','$bc');raise exception 'global edge bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
      end \$\$;
      delete from app_private.social_edges where low_owner in(select id from gc37_peers);
      insert into app_private.social_blocks(blocker,blocked)
       select id,next from (select id,lead(id) over(order by id) next from gc37_peers)s where next is not null;
      do \$\$ declare target uuid;begin
       select public_id into target from app_private.social_profiles where owner='${b.id}';
       begin perform public.service_social('${a.id}','${session(a)}','block',target);raise exception 'global block bypass';
        exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       perform public.service_social('${a.id}','${session(a)}','rotate');
       perform public.service_social('${a.id}','${session(a)}','disable');
      end \$\$;rollback;''');
    expect((await view(a))['enabled'], isTrue);
  });

  test('held financial closure racing send purges social PII without changing existing money or identities', () async {
    final a = await f.createUser('social-close-a'),
        b = await f.createUser('social-close-b');
    await enable(a);
    final bc = await enable(b);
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
    f.users.remove(
      b.id,
    ); // Financial fixture is retained, never force-delete its history.
    final race = await Future.wait([
      act(a, 'send', bc),
      call(
        '/v1/account/close',
        user: b,
        body: {'confirm': true, 'operation': operationUuid()},
      ),
    ]);
    expect([200, 400].contains(race[0].statusCode), isTrue);
    expect(race[1].statusCode, 202);
    expect((jsonDecode(race[1].body) as Map)['state'], 'held');
    expect(connections(await view(a)), isEmpty);
    await f.isolatedSql('''do \$\$ begin
      if exists(select 1 from app_private.social_profiles where owner='${b.id}') or exists(select 1 from app_private.social_edges where '${b.id}'::uuid in(low_owner,high_owner)) or exists(select 1 from app_private.social_blocks where '${b.id}'::uuid in(blocker,blocked)) then raise exception 'social PII retained';end if;
      if (select balance from app_private.econ_accounts where owner='${b.id}')<>5 or not exists(select 1 from app_private.econ_provider_events where identity='$identity' and owner='${b.id}') or (select count(*) from app_private.econ_ledger where owner='${b.id}')<>1 then raise exception 'finance changed';end if;
    end \$\$;''');
    expect((await call('/v1/social', user: b)).statusCode, 401);
  });
}
