import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:test/test.dart';

import 'local_fixture.dart';

bool rejected(dynamic response) =>
    response.statusCode >= 400 ||
    (jsonDecode(response.body) as Map)['error'] != null;
void main() {
  final fixture = LocalFixture();
  tearDownAll(fixture.close);
  String payload(
    LocalUser user,
    String profile, {
    int value = 0,
    int schema = 1,
  }) => canonicalJson({
    'schema': schema,
    'owner': user.id,
    'contentVersion': 1,
    'policyVersion': 1,
    'snapshot': {
      'schema': 1,
      'localProfile': {
        'id': profile,
        'name': 'Local test',
        'avatar': 'captain',
      },
      'localOwner': 'guest/$profile',
      'player': {'testValue': value},
      'journey': {},
      'daily': null,
      'endless': null,
    },
  });
  test('real cloud transaction, exact retry, operation collision and two-owner RLS', () async {
    final a = await fixture.createUser('cloud-a'),
        b = await fixture.createUser('cloud-b');
    final profile = operationUuid().replaceAll('-', '');
    expect(
      (await fixture.rpc('bind_local_profile', {
        'p_local_profile': profile,
      }, token: a.access)).statusCode,
      200,
    );
    final text = payload(a, profile), op = operationUuid();
    final args = {
      'p_parent': 0,
      'p_operation': op,
      'p_payload': text,
      'p_checksum': contentChecksum(text),
    };
    final first = await fixture.rpc('cloud_put', args, token: a.access);
    expect(first.statusCode, 200);
    final retry = await fixture.rpc('cloud_put', args, token: a.access);
    expect(retry.body, first.body);
    final altered = payload(a, profile, value: 99);
    expect(
      rejected(
        await fixture.rpc('cloud_put', {
          ...args,
          'p_payload': altered,
          'p_checksum': contentChecksum(altered),
        }, token: a.access),
      ),
      isTrue,
    );
    expect(
      jsonDecode((await fixture.rpc('cloud_get', {}, token: b.access)).body),
      isNull,
    );
    expect(
      (await fixture.rpc('cloud_get', {})).statusCode,
      greaterThanOrEqualTo(400),
    );
    final read = jsonDecode(
      (await fixture.rpc('cloud_get', {}, token: a.access)).body,
    ) as Map;
    expect(read['owner'], a.id);
    expect(read['revision'], 1);
    expect(read['payload'], text);
  });
  test('two concurrent devices use CAS, preserve winning copy, reject null parents and future schema', () async {
    final a = await fixture.createUser('cas'),
        profile = operationUuid().replaceAll('-', '');
    await fixture.rpc('bind_local_profile', {
      'p_local_profile': profile,
    }, token: a.access);
    final texts = [
      payload(a, profile, value: 1),
      payload(a, profile, value: 2),
    ];
    final results = await Future.wait([
      for (final text in texts)
        fixture.rpc('cloud_put', {
          'p_parent': 0,
          'p_operation': operationUuid(),
          'p_payload': text,
          'p_checksum': contentChecksum(text),
        }, token: a.access),
    ]);
    expect(results.where((r) => !rejected(r)).length, 1);
    expect(results.where(rejected).length, 1);
    final winner = jsonDecode(
      (await fixture.rpc('cloud_get', {}, token: a.access)).body,
    ) as Map;
    expect(winner['revision'], 1);
    expect(texts, contains(winner['payload']));
    for (final invalid in [
      {'p_parent': null, 'p_payload': texts.first},
      {'p_parent': 1, 'p_payload': payload(a, profile, schema: 99)},
      {
        'p_parent': 1,
        'p_payload': payload(
          LocalUser('bbbbbbbb-bbbb-4bbb-bbbb-bbbbbbbbbbbb', '', '', '', ''),
          profile,
        ),
      },
    ]) {
      final text = invalid['p_payload'] as String;
      expect(
        rejected(
          await fixture.rpc('cloud_put', {
            'p_parent': invalid['p_parent'],
            'p_operation': operationUuid(),
            'p_payload': text,
            'p_checksum': contentChecksum(text),
          }, token: a.access),
        ),
        isTrue,
      );
    }
  });
  test('exact operation receipt cap fails closed without forgetting previous retry', () async {
    final user = await fixture.createUser('cloud-limit'),
        profile = operationUuid().replaceAll('-', '');
    await fixture.rpc('bind_local_profile', {
      'p_local_profile': profile,
    }, token: user.access);
    final text = payload(user, profile), operation = operationUuid();
    final args = {
      'p_parent': 0,
      'p_operation': operation,
      'p_payload': text,
      'p_checksum': contentChecksum(text),
    };
    final saved = await fixture.rpc('cloud_put', args, token: user.access);
    expect(saved.statusCode, 200);
    await fixture.isolatedSql(
      "insert into app_private.cloud_operations(owner,operation,parent,checksum,result) "
      "select '${user.id}'::uuid,gen_random_uuid(),0,repeat('0',64),'{}'::jsonb from generate_series(1,255)",
    );
    final blocked = await fixture.rpc('cloud_put', {
      ...args,
      'p_parent': 1,
      'p_operation': operationUuid(),
    }, token: user.access);
    expect((jsonDecode(blocked.body) as Map)['error'], 'operation_limit');
    expect(
      (await fixture.rpc('cloud_put', args, token: user.access)).body,
      saved.body,
    );
    expect(
      (jsonDecode((await fixture.rpc('cloud_get', {}, token: user.access)).body)
          as Map)['revision'],
      1,
    );
  });
}
