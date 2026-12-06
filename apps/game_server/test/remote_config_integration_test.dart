import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/remote_config.dart';
import 'package:game_server/api_server.dart';
import 'package:game_server/config_admin_panel.dart';
import 'package:game_server/economy_api.dart';
import 'package:game_server/push_api.dart';
import 'package:game_server/ranked_api.dart';
import 'package:game_server/remote_content_api.dart';
import 'package:game_server/social_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../../../packages/backend_contracts/test/ranked_policy_test.dart'
    show winningSubmission;
import '../../../packages/game_content/test/remote_pack_test.dart'
    show fixturePack;
import 'local_fixture.dart';

void main() {
  final f = LocalFixture();
  late SupabaseGateway gateway;
  late HttpServer server;
  late String base;
  late LocalUser publisher, editor, outsider;
  Future<http.Response> call(
    String path, {
    LocalUser? actor,
    Map<String, Object?>? body,
    String? origin,
  }) async {
    final r =
        http.Request(body == null ? 'GET' : 'POST', Uri.parse('$base$path'))
          ..headers.addAll({
            if (actor != null) 'Authorization': 'Bearer ${actor.access}',
            if (origin != null) 'Origin': origin,
            'Content-Type': 'application/json',
          });
    if (body != null) r.body = jsonEncode(body);
    return http.Response.fromStream(await f.client.send(r));
  }

  Map result(http.Response r) {
    expect(r.statusCode, 200, reason: 'Config fixture request failed');
    return jsonDecode(r.body) as Map;
  }

  Future<Map> view(LocalUser actor) async =>
      result(await call('/v1/admin/config', actor: actor));
  Future<http.Response> act(
    LocalUser actor,
    String action,
    Map<String, Object?> args,
  ) => call(
    '/v1/admin/config',
    actor: actor,
    body: {'action': action, 'args': args},
  );
  Map<String, Object?> expected(Map state) => {
    'expectedRevision': (state['active'] as Map)['revision'],
    'expectedDraft': state['draftVersion'],
  };
  Future<void> role(LocalUser actor, String role) async {
    expect(
      await f.adminRpc('service_config_role', {
        'p_owner': actor.id,
        'p_role': role,
      }),
      true,
    );
  }

  setUpAll(() async {
    gateway = SupabaseGateway(
      url: f.url,
      publishableKey: f.key,
      serviceKey: f.service,
    );
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    final api = GameApi(
      gateway,
      origins: {},
      adminPanel: ConfigAdminPanel(gateway, base),
      push: PushApi(gateway).handle,
      ranked: RankedApi(gateway).handle,
      social: SocialApi(gateway).handle,
      economy: EconomyApi(gateway).handle,
    );
    server.listen(api.handle);
    publisher = await f.createUser('config-publisher');
    editor = await f.createUser('config-editor');
    outsider = await f.createUser('config-outsider');
    await role(publisher, 'publisher');
    await role(editor, 'editor');
  });
  tearDownAll(() async {
    await server.close(force: true);
    gateway.close();
    await f.close();
  });

  test('public projection, local panel, verified roles, draft CAS, pause, monotonic rollback', () async {
    final start = result(await call('/v1/config'));
    final original = start['revision'] as int;
    expect(start.keys.toSet(), {'revision', 'config'});
    expect((await call('/v1/config', actor: outsider)).statusCode, 400);
    expect((await call('/v1/admin/config')).statusCode, 401);
    expect((await call('/v1/admin/config', actor: outsider)).statusCode, 403);
    expect(
      (await call(
        '/admin/config',
        origin: 'https://invalid.example',
      )).statusCode,
      404,
    );
    final panel = await call('/admin/config');
    expect(panel.statusCode, 200);
    expect(
      panel.headers['content-security-policy'],
      contains("frame-ancestors 'none'"),
    );
    expect(panel.body, isNot(contains(f.service)));
    final initial = await view(editor);
    try {
      final staged = result(
        await act(editor, 'stage', {
          ...expected(initial),
          'config': {
            ...RemoteConfig.defaultValues,
            'maintenance': true,
            'dailyCount': 2,
            'announcementEn': 'Local fixture',
          },
        }),
      );
      expect((await act(editor, 'publish', expected(staged))).statusCode, 403);
      expect(
        (await act(publisher, 'publish', expected(initial))).statusCode,
        409,
      );
      final published = result(
        await act(publisher, 'publish', expected(staged)),
      );
      expect((published['active'] as Map)['revision'], original + 1);
      expect(
        (result(await call('/v1/config'))['config'] as Map)['maintenance'],
        true,
      );
      expect(
        (await call(
          '/v1/runs/start',
          actor: outsider,
          body: {'protocol': 1},
        )).statusCode,
        503,
      );
      expect(
        (await call(
          '/v1/social/action',
          actor: outsider,
          body: {'action': 'enable'},
        )).statusCode,
        503,
      );
      expect((await call('/v1/leaderboard', actor: outsider)).statusCode, 200);
      expect((await call('/v1/social', actor: outsider)).statusCode, 200);
    } finally {
      final state = await view(publisher);
      if ((state['active'] as Map)['revision'] != original) {
        final restored = result(
          await act(publisher, 'rollback', {
            ...expected(state),
            'targetRevision': original,
          }),
        );
        expect((restored['active'] as Map)['revision'], greaterThan(original));
        expect((restored['active'] as Map)['config'], start['config']);
      }
    }
  });
  test('publisher-only real Core verification, immutable idempotent content and digest', () async {
    final pack = fixturePack();
    expect(
      (await call(
        '/v1/admin/content',
        actor: editor,
        body: {'pack': pack},
      )).statusCode,
      403,
    );
    expect(
      (await call(
        '/v1/admin/content',
        actor: publisher,
        body: {
          'pack': {...pack, 'entries': []},
        },
      )).statusCode,
      400,
    );
    final first = result(
      await call('/v1/admin/content', actor: publisher, body: {'pack': pack}),
    );
    expect(
      result(
        await call('/v1/admin/content', actor: publisher, body: {'pack': pack}),
      ),
      first,
    );
    final wire = result(await call('/v1/content/${first['id']}'));
    expect(wire['digest'], contentChecksum(wire['payload'] as String));
    expect(jsonDecode(wire['payload'] as String)['id'], first['id']);
    final items = result(await call('/v1/content'))['packs'] as List;
    expect(items.where((e) => e['id'] == first['id']).length, 1);
    expect(wire.keys.toSet(), {'id', 'digest', 'payload'});
  });
  test(
    'explicit role revocation immediately denies the same live session',
    () async {
      await role(editor, 'revoke');
      expect((await call('/v1/admin/config', actor: editor)).statusCode, 403);
      await role(editor, 'editor');
    },
  );

  Future<LocalUser> operator(String kind) async {
    final u = await f.createUser('config-$kind');
    await role(u, kind);
    return u;
  }

  String session(LocalUser u) =>
      (jsonDecode(
            utf8.decode(
              base64Url.decode(base64Url.normalize(u.access.split('.')[1])),
            ),
          ) as Map)['session_id']
          as String;
  Future<String> financialDigest() async {
    final r = await Process.run('docker', [
      'exec',
      'supabase_db_sail-solve-gc29',
      'psql',
      '-U',
      'postgres',
      '-d',
      'postgres',
      '-At',
      '-c',
      "select md5(coalesce(string_agg(x,'' order by x),'')) from (select t::text x from app_private.econ_accounts t union all select t::text from app_private.econ_ledger t union all select t::text from app_private.econ_intents t union all select t::text from app_private.econ_provider_events t union all select t::text from app_private.econ_play_tokens t)s",
    ]);
    if (r.exitCode != 0) throw StateError('Local digest unavailable');
    return (r.stdout as String).trim();
  }

  test('viewer/auditor isolation, readonly review, direct RPC denial and revoked session', () async {
    final viewer = await operator('viewer'),
        auditor = await operator('auditor');
    final state = await view(viewer);
    expect(state['role'], 'viewer');
    expect(
      (await act(viewer, 'stage', {
        ...expected(state),
        'config': RemoteConfig.defaultValues,
      })).statusCode,
      403,
    );
    expect((await act(viewer, 'finance', {'after': null})).statusCode, 403);
    final before = await financialDigest();
    final report = result(await act(auditor, 'finance', {'after': null}));
    expect((report['rows'] as List).length, lessThanOrEqualTo(20));
    result(await act(auditor, 'account', {'owner': outsider.id}));
    expect(await financialDigest(), before);
    expect(
      (await act(auditor, 'stage', {
        ...expected(await view(auditor)),
        'config': RemoteConfig.defaultValues,
      })).statusCode,
      403,
    );
    expect(
      (await f.rpc('service_config_admin', {
        'p_owner': viewer.id,
        'p_session': session(viewer),
        'p_recent': true,
        'p_action': 'view',
        'p_args': {},
      }, token: viewer.access)).statusCode,
      greaterThanOrEqualTo(400),
    );
    await f.isolatedSql(
      "delete from auth.sessions where user_id='${viewer.id}'",
    );
    expect((await call('/v1/admin/config', actor: viewer)).statusCode, 401);
  });
  test('concurrent draft CAS, real stale AMR proof, downgrade and held closure clear unpublished authority', () async {
    final p = await operator('publisher');
    final before = await view(p);
    final race = await Future.wait([
      for (final word in ['first', 'second'])
        act(p, 'stage', {
          ...expected(before),
          'config': {...RemoteConfig.defaultValues, 'announcementEn': word},
        }),
    ]);
    expect(race.map((r) => r.statusCode).toList()..sort(), [200, 409]);
    await role(p, 'viewer');
    expect((await view(p))['draft'], isNull);
    await role(p, 'publisher');
    await f.isolatedSql(
      "update auth.mfa_amr_claims set created_at=now()-interval '10 minutes',updated_at=now()-interval '10 minutes' where session_id='${session(p)}'",
    );
    final refreshed = await f.auth('token?grant_type=refresh_token', {
      'refresh_token': p.refresh,
    });
    expect(refreshed.statusCode, 200);
    final tokens = jsonDecode(refreshed.body) as Map,
        stale = LocalUser(
          p.id,
          p.email,
          p.password,
          tokens['access_token'] as String,
          tokens['refresh_token'] as String,
        );
    expect(
      (await act(stale, 'stage', {
        ...expected(await view(stale)),
        'config': RemoteConfig.defaultValues,
      })).statusCode,
      403,
    );
    final fresh = await f.login(p.email, p.password);
    result(
      await act(fresh, 'stage', {
        ...expected(await view(fresh)),
        'config': RemoteConfig.defaultValues,
      }),
    );
    final i = await f.adminRpc('service_econ_intent', {
      'p_owner': p.id,
      'p_operation': operationUuid(),
      'p_product': 'dev-rewarded-credit',
      'p_policy': 1,
      'p_provider': true,
    }) as Map;
    await f.adminRpc('service_econ_provider_grant', {
      'p_owner': p.id,
      'p_intent': i['intent'],
      'p_identity': contentChecksum(operationUuid()),
      'p_provider': 'admob-test',
      'p_nonce': i['nonce'],
    });
    f.users.remove(p.id);
    expect(
      (await f.adminRpc('service_closure_request', {
        'p_owner': p.id,
        'p_operation': operationUuid(),
      }) as Map)['state'],
      'held',
    );
    await f.isolatedSql(
      "do \$\$ begin if exists(select 1 from app_private.config_admins where owner='${p.id}') or exists(select 1 from app_private.config_head where draft is not null) or (select balance from app_private.econ_accounts where owner='${p.id}')<>5 then raise exception 'closure integrity';end if;end \$\$;",
    );
  });
  test('immutable content conflicts and bounded revision/role/pack capacity rollback fixtures', () async {
    final p = await operator('publisher');
    final changed = fixturePack(seed: 4);
    expect(
      (await call(
        '/v1/admin/content',
        actor: p,
        body: {'pack': changed},
      )).statusCode,
      409,
    );
    final payload = canonicalJson(fixturePack(packId: operationUuid()))
        .replaceAll("'", "''");
    final config = jsonEncode(RemoteConfig.defaultValues);
    await f.isolatedSql('''begin;
      create temp table gc39_owners(id uuid) on commit drop;insert into gc39_owners select gen_random_uuid() from generate_series(1,32);
      insert into auth.users(id) select id from gc39_owners;insert into app_private.config_admins(owner,role) select id,'viewer' from gc39_owners;
      do \$\$ begin begin perform public.service_config_role('${outsider.id}','viewer');raise exception 'role cap bypass';exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;end \$\$;
      insert into app_private.config_revisions(revision,payload) select n,'$config'::jsonb from generate_series((select max(revision)+1 from app_private.config_revisions),512)n;
      update app_private.config_head set revision=512;
      do \$\$ declare h app_private.config_head;v jsonb;begin
       select * into h from app_private.config_head where singleton;
       v:=public.service_config_admin('${p.id}','${session(p)}',true,'stage',jsonb_build_object('expectedRevision',512,'expectedDraft',h.draft_version,'config','$config'::jsonb));
       begin perform public.service_config_admin('${p.id}','${session(p)}',true,'publish',jsonb_build_object('expectedRevision',512,'expectedDraft',(v->>'draftVersion')::bigint));raise exception 'revision cap bypass';exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;
       begin update app_private.config_revisions set payload=payload where revision=1;raise exception 'immutable bypass';exception when others then if sqlerrm<>'operation_conflict' then raise;end if;end;
      end \$\$;
      insert into app_private.remote_content_packs(id,digest,payload,levels,operator_id) select gen_random_uuid(),encode(extensions.digest('{}','sha256'),'hex'),'{}',1,gen_random_uuid() from generate_series(1,16);
      do \$\$ begin begin perform public.service_content_publish('${p.id}','${session(p)}',true,'$payload',encode(extensions.digest('$payload','sha256'),'hex'));raise exception 'pack cap bypass';exception when others then if sqlerrm<>'operation_limit' then raise;end if;end;end \$\$;
      rollback;''');
  });
  test('maintenance preserves issued replay, exact financial retry/settlement/refund and social/push withdrawal', () async {
    final p = await operator('publisher'),
        u = await f.createUser('config-existing'),
        peer = await f.createUser('config-peer');
    f.users.remove(u.id);
    final old = result(await call('/v1/config')), revision = old['revision'];
    final run = result(
      await call('/v1/runs/start', actor: u, body: {'protocol': 1}),
    );
    Future<Map> intent(String product, {LocalUser? owner}) async =>
        await f.adminRpc('service_econ_intent', {
          'p_owner': (owner ?? u).id,
          'p_operation': operationUuid(),
          'p_product': product,
          'p_policy': 1,
          'p_provider': product != 'verified-hint',
        }) as Map;
    Future<void> grant(Map i, String identity, {LocalUser? owner}) async {
      await f.adminRpc('service_econ_provider_grant', {
        'p_owner': (owner ?? u).id,
        'p_intent': i['intent'],
        'p_identity': identity,
        'p_provider': 'admob-test',
        'p_nonce': i['nonce'],
      });
    }

    final funding = await intent('dev-rewarded-credit');
    await grant(funding, contentChecksum(operationUuid()));
    final hint = await intent('verified-hint'),
        pending = await intent('dev-rewarded-credit', owner: peer);
    f.users.remove(peer.id);
    Future<Map> social(LocalUser a, String action, [String? target]) async =>
        result(
          await call(
            '/v1/social/action',
            actor: a,
            body: {'action': action, if (target != null) 'target': target},
          ),
        );
    await social(u, 'enable');
    final invite = (await social(peer, 'enable'))['inviteCode'] as String;
    final edge =
        ((await social(u, 'send', invite))['connections'] as List).single
            as Map;
    final state = await view(p);
    final staged = result(
      await act(p, 'stage', {
        ...expected(state),
        'config': {...RemoteConfig.defaultValues, 'maintenance': true},
      }),
    );
    result(await act(p, 'publish', expected(staged)));
    try {
      expect(
        (await call(
          '/v1/runs/start',
          actor: u,
          body: {'protocol': 1},
        )).statusCode,
        503,
      );
      result(
        await call(
          '/v1/runs/submit',
          actor: u,
          body: winningSubmission(run['run'] as String, run['seed'] as int),
        ),
      );
      final retry = await f.adminRpc('service_econ_intent', {
        'p_owner': u.id,
        'p_operation': hint['intent'],
        'p_product': 'verified-hint',
        'p_policy': 1,
        'p_provider': false,
      });
      expect(retry, {...hint, 'receipt': null});
      result(
        await call(
          '/v1/store/purchase',
          actor: u,
          body: {'intent': hint['intent']},
        ),
      );
      final consume = {
        'entitlement': hint['intent'],
        'operation': operationUuid(),
        'target': 'config-maintenance-personal',
        'revision': 7,
        'fingerprint': contentChecksum('prepared-core-state'),
        'mode': 'personal-endless',
      };
      final consumed = result(
        await call('/v1/store/consume', actor: u, body: consume),
      );
      expect(
        result(await call('/v1/store/consume', actor: u, body: consume)),
        consumed,
      );
      final identity = contentChecksum(operationUuid());
      await grant(pending, identity, owner: peer);
      await grant(pending, identity, owner: peer);
      await f.adminRpc('service_econ_reverse', {
        'p_identity': identity,
        'p_operation': operationUuid(),
      });
      await social(peer, 'accept', edge['id'] as String);
      await social(u, 'remove', edge['id'] as String);
      final blocked = await social(u, 'block', edge['peer'] as String);
      await social(
        u,
        'unblock',
        ((blocked['blocked'] as List).single as Map)['id'] as String,
      );
      await social(u, 'disable');
      expect(
        result(
          await call('/v1/push/device', actor: u, body: {'action': 'disable'}),
        )['registered'],
        false,
      );
      expect(
        (await call(
          '/v1/account/close',
          actor: u,
          body: {'confirm': true, 'operation': operationUuid()},
        )).statusCode,
        202,
      );
      expect(
        (await f.adminRpc('service_closure_request', {
          'p_owner': peer.id,
          'p_operation': operationUuid(),
        }) as Map)['state'],
        'held',
      );
    } finally {
      final state = await view(p);
      result(
        await act(p, 'rollback', {
          ...expected(state),
          'targetRevision': revision,
        }),
      );
    }
  });
  test('role or session revoked after content preflight cannot publish after replay', () async {
    for (final mode in ['role', 'session']) {
      final p = await operator('publisher'),
          pack = fixturePack(packId: operationUuid());
      var changed = false;
      final wrapped = SupabaseGateway(
        url: f.url,
        publishableKey: f.key,
        serviceKey: f.service,
        client: MockClient((request) async {
          final forwarded = http.Request(request.method, request.url)
            ..headers.addAll(request.headers)
            ..bodyBytes = request.bodyBytes
            ..followRedirects = false;
          final response = await http.Response.fromStream(
            await f.client.send(forwarded),
          );
          if (request.url.path.endsWith('/service_content_preflight') &&
              response.statusCode == 200 &&
              !changed) {
            changed = true;
            if (mode == 'role')
              await role(p, 'viewer');
            else
              await f.isolatedSql(
                "delete from auth.sessions where user_id='${p.id}'",
              );
          }
          return response;
        }),
      );
      try {
        await expectLater(
          RemoteContentApi(wrapped).publish({
            'pack': pack,
          }, VerifiedUser(p.id, session(p), ranked: true, recentProof: true)),
          throwsA(
            isA<ApiFailure>().having(
              (e) => e.code,
              'fence',
              mode == 'role' ? 'admin_forbidden' : 'revoked_session',
            ),
          ),
        );
        expect(changed, true);
        expect(
          (result(await call('/v1/content'))['packs'] as List).any(
            (x) => x['id'] == pack['id'],
          ),
          false,
        );
      } finally {
        wrapped.close();
      }
    }
  });
}
