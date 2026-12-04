import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/ranked_policy.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import '../../../packages/backend_contracts/test/ranked_policy_test.dart'
    show winningSubmission;
import 'local_fixture.dart';

void main() {
  final fixture = LocalFixture();
  const base = 'http://127.0.0.1:8088';
  late LocalUser a, b;
  Future<http.Response> call(
    String method,
    String path, {
    LocalUser? user,
    Map<String, Object?>? body,
  }) async {
    final r = http.Request(method, Uri.parse('$base$path'))
      ..headers.addAll({
        'Content-Type': 'application/json',
        if (user != null) 'Authorization': 'Bearer ${user.access}',
      });
    if (body != null) r.body = jsonEncode(body);
    return http.Response.fromStream(await fixture.client.send(r));
  }

  setUpAll(() async {
    a = await fixture.createUser('rank-a');
    b = await fixture.createUser('rank-b');
  });
  tearDownAll(fixture.close);
  test('real server health, auth boundary, CORS, body size and anonymous ranking rejection', () async {
    expect((await call('GET', '/health')).statusCode, 200);
    expect(
      (await call('POST', '/v1/runs/start', body: {'protocol': 1})).statusCode,
      401,
    );
    final anon = await fixture.anonymous();
    expect(
      (await call(
        'POST',
        '/v1/runs/start',
        user: anon,
        body: {'protocol': 1},
      )).statusCode,
      403,
    );
    expect(
      (await fixture.client.get(
        Uri.parse('$base/health'),
        headers: {'Origin': 'https://untrusted.invalid'},
      )).statusCode,
      403,
    );
    expect(
      (await call(
        'POST',
        '/v1/runs/start',
        user: a,
        body: {'protocol': 1, 'padding': 'x' * 262145},
      )).statusCode,
      413,
    );
  });
  test('actual two-wave replay, idempotent concurrent submit, private owner status and safe ranking', () async {
    final start = await call(
      'POST',
      '/v1/runs/start',
      user: a,
      body: {'protocol': 1},
    );
    expect(start.statusCode, 200);
    final issued = jsonDecode(start.body) as Map, run = issued['run'] as String;
    final body = winningSubmission(run, issued['seed'] as int);
    expect(body['initialFingerprint'], issued['initialFingerprint']);
    final concurrent = await Future.wait([
      call('POST', '/v1/runs/submit', user: a, body: body),
      call('POST', '/v1/runs/submit', user: a, body: body),
    ]);
    expect(concurrent.every((r) => r.statusCode == 200), isTrue);
    final retry = await call('POST', '/v1/runs/submit', user: a, body: body);
    expect(retry.statusCode, 200);
    final result = jsonDecode(retry.body) as Map;
    expect(result['verified'], isTrue);
    expect(result['score'], greaterThan(0));
    expect(
      (await call(
        'POST',
        '/v1/runs/submit',
        user: a,
        body: {...body, 'score': 999999},
      )).statusCode,
      409,
    );
    expect(
      (await call('POST', '/v1/runs/submit', user: b, body: body)).statusCode,
      400,
    );
    expect((await call('GET', '/v1/runs/$run', user: b)).statusCode, 404);
    final own =
        jsonDecode((await call('GET', '/v1/runs/$run', user: a)).body) as Map;
    expect(own['status'], 'verified');
    final board =
        jsonDecode((await call('GET', '/v1/leaderboard', user: a)).body) as Map;
    expect((board['own'] as Map)['score'], result['score']);
    for (final row in board['rows'] as List)
      expect((row as Map).keys.toSet(), {'name', 'score', 'rank'});
    expect(
      (await call('GET', '/v1/leaderboard?limit=999', user: a)).statusCode,
      400,
    );
  });
  test('forged checkpoint, incomplete transcript and client config fail without score', () async {
    final start = await call(
      'POST',
      '/v1/runs/start',
      user: b,
      body: {'protocol': 1},
    );
    expect(start.statusCode, 200);
    final issued = jsonDecode(start.body) as Map,
        body = winningSubmission(
          issued['run'] as String,
          issued['seed'] as int,
        );
    final forged = {
      ...body,
      'commands': [
        {
          ...(body['commands'] as List).first as Map,
          'kind': 'restore',
          'checkpoint': {'score': 999999},
        },
      ],
    };
    final rejected = jsonDecode(
      (await call('POST', '/v1/runs/submit', user: b, body: forged)).body,
    ) as Map;
    expect(rejected['verified'], isFalse);
    expect(rejected['pending'], isNot(true));
    expect(
      (jsonDecode((await call('GET', '/v1/leaderboard', user: b)).body)
          as Map)['own'],
      isNull,
    );
    expect(
      (await call(
        'POST',
        '/v1/runs/start',
        user: b,
        body: {'protocol': 1, 'seed': 77},
      )).statusCode,
      400,
    );
  });
  test('database global API budget persists across requests and rejects excess', () async {
    final user = await fixture.createUser('rate');
    // Seed only boundary counters in the isolated test DB; exercise real HTTP.
    // Avoid 60 network round trips making this a machine-speed benchmark.
    await fixture.isolatedSql(
      "insert into app_private.request_budgets(bucket,hits,expires_at) values('api/${user.id}',59,now()+interval '1 minute') on conflict(bucket) do update set hits=59,expires_at=now()+interval '1 minute'",
    );
    expect((await call('GET', '/v1/leaderboard', user: user)).statusCode, 200);
    expect((await call('GET', '/v1/leaderboard', user: user)).statusCode, 429);
    try {
      await fixture.isolatedSql(
        "insert into app_private.request_budgets(bucket,hits,expires_at) values('api/global',179,now()+interval '1 minute') on conflict(bucket) do update set hits=179,expires_at=now()+interval '1 minute'; delete from app_private.request_budgets where bucket='api/${user.id}'",
      );
      expect(
        (await call('GET', '/v1/leaderboard', user: user)).statusCode,
        200,
      );
      expect(
        (await call('GET', '/v1/leaderboard', user: user)).statusCode,
        429,
      );
    } finally {
      await fixture.isolatedSql(
        "delete from app_private.request_budgets where bucket='api/global'",
      );
    }
  });
  test('real DB expiry and two-slot leases fence stale replay and unknown run reuse', () async {
    final owner = await fixture.createUser('lease');
    final runs = <String>[], leases = <String>[], ops = <String>[];
    for (var n = 0; n < 3; n++) {
      final run = operationUuid();
      runs.add(run);
      leases.add(operationUuid());
      ops.add(operationUuid());
      await fixture.adminRpc('service_rank_issue', {
        'p_owner': owner.id,
        'p_run': run,
        'p_seed': n + 1,
        'p_initial': 'bounded-test-fixture',
      });
    }
    final digest = contentChecksum('test');
    Future<dynamic> claim(int n, String lease) =>
        fixture.adminRpc('service_rank_claim', {
          'p_owner': owner.id,
          'p_run': runs[n],
          'p_operation': ops[n],
          'p_digest': digest,
          'p_lease': lease,
        });
    expect((await claim(0, leases[0]))['seed'], 1);
    expect((await claim(1, leases[1]))['seed'], 2);
    expect((await claim(2, leases[2]))['pending'], isTrue);
    await fixture.isolatedSql(
      "update app_private.ranked_runs set lease_until=now()-interval '1 second' where id='${runs[0]}'; "
      "update app_private.replay_leases set expires_at=now()-interval '1 second' where token='${leases[0]}';",
    );
    final replacement = operationUuid();
    expect((await claim(0, replacement))['seed'], 1);
    await expectLater(
      fixture.adminRpc('service_rank_finish', {
        'p_owner': owner.id,
        'p_run': runs[0],
        'p_lease': leases[0],
        'p_receipt': {'verified': false, 'reason': 'test'},
      }),
      throwsStateError,
    );
    for (final n in [0, 1])
      await fixture.adminRpc('service_rank_finish', {
        'p_owner': owner.id,
        'p_run': runs[n],
        'p_lease': n == 0 ? replacement : leases[n],
        'p_receipt': {'verified': false, 'reason': 'test'},
      });
    await fixture.isolatedSql(
      "update app_private.ranked_runs set expires_at=now()-interval '1 second' where id='${runs[2]}'",
    );
    final status = jsonDecode(
      (await call('GET', '/v1/runs/${runs[2]}', user: owner)).body,
    ) as Map;
    expect(status['status'], 'expired');
    final expiredSubmit = await call(
      'POST',
      '/v1/runs/submit',
      user: owner,
      body: winningSubmission(runs[2], 3),
    );
    expect(expiredSubmit.statusCode, 400);
    expect((jsonDecode(expiredSubmit.body) as Map)['error'], 'run_expired');
    final expired = await fixture.rpc(
      'service_rank_claim',
      {},
      token: owner.access,
    );
    expect(expired.statusCode, greaterThanOrEqualTo(400));
    await expectLater(claim(2, leases[2]), throwsStateError);
    await fixture.isolatedSql(
      "delete from app_private.ranked_runs where id='${runs[2]}'",
    );
    await expectLater(claim(2, leases[2]), throwsStateError);
  });
  test('database concurrent highest and stable tie with service-only score fixtures', () async {
    final user = await fixture.createUser('highest');
    final runs = <String>[], leases = <String>[];
    final digest = contentChecksum('transaction-fixture');
    for (var i = 0; i < 3; i++) {
      final run = operationUuid(), lease = operationUuid();
      runs.add(run);
      leases.add(lease);
      await fixture.adminRpc('service_rank_issue', {
        'p_owner': user.id,
        'p_run': run,
        'p_seed': i + 1,
        'p_initial': 'transaction-fixture',
      });
      if (i < 2)
        await fixture.adminRpc('service_rank_claim', {
          'p_owner': user.id,
          'p_run': run,
          'p_operation': operationUuid(),
          'p_digest': digest,
          'p_lease': lease,
        });
    }
    Future<dynamic> finish(int i, int score) =>
        fixture.adminRpc('service_rank_finish', {
          'p_owner': user.id,
          'p_run': runs[i],
          'p_lease': leases[i],
          'p_receipt': {
            'verified': true,
            'policy': RankedPolicy.id,
            'score': score,
          },
        });
    await Future.wait([finish(0, 100), finish(1, 200)]);
    final before = jsonDecode(
      (await call('GET', '/v1/leaderboard', user: user)).body,
    ) as Map;
    expect((before['own'] as Map)['score'], 200);
    await fixture.adminRpc('service_rank_claim', {
      'p_owner': user.id,
      'p_run': runs[2],
      'p_operation': operationUuid(),
      'p_digest': digest,
      'p_lease': leases[2],
    });
    await finish(2, 200);
    final after = jsonDecode(
      (await call('GET', '/v1/leaderboard', user: user)).body,
    ) as Map;
    expect(after['own'], before['own']);
  });
}
