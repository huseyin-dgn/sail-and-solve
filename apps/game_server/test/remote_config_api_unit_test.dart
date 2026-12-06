import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/remote_config.dart';
import 'package:game_server/remote_config_api.dart';
import 'package:game_server/remote_content_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test('public projection strict, admin actor fields trusted only after verified proof', () async {
    final owner = operationUuid(), session = operationUuid();
    var calls = 0;
    final gateway = SupabaseGateway(
      url: 'http://127.0.0.1:54321',
      publishableKey: 'unit-publishable',
      serviceKey: 'unit-service',
      client: MockClient((r) async {
        calls++;
        if (r.url.path.endsWith('/service_config_public'))
          return http.Response(
            jsonEncode({'revision': 1, 'config': RemoteConfig.defaultValues}),
            200,
          );
        expect(r.url.path, '/rest/v1/rpc/service_config_admin');
        expect(jsonDecode(r.body), {
          'p_owner': owner,
          'p_session': session,
          'p_recent': true,
          'p_action': 'stage',
          'p_args': {
            'expectedRevision': 1,
            'expectedDraft': 0,
            'config': RemoteConfig.defaultValues,
          },
        });
        return http.Response('{"role":"editor"}', 200);
      }),
    );
    addTearDown(gateway.close);
    final api = RemoteConfigApi(gateway),
        actor = VerifiedUser(owner, session, ranked: true, recentProof: true);
    final stage = {
      'action': 'stage',
      'args': {
        'expectedRevision': 1,
        'expectedDraft': 0,
        'config': RemoteConfig.defaultValues,
      },
    };
    for (final bad in <Map<String, Object?>>[
      {...stage, 'owner': owner},
      {'action': 'grant', 'args': {}},
      {
        'action': 'stage',
        'args': {
          'expectedRevision': 1,
          'expectedDraft': 0,
          'config': {...RemoteConfig.defaultValues, 'price': 0},
        },
      },
      {
        'action': 'publish',
        'args': {
          'expectedRevision': 1,
          'expectedDraft': 0,
          'role': 'publisher',
        },
      },
    ]) {
      await expectLater(
        api.admin('POST', bad, actor),
        throwsA(isA<ApiFailure>()),
      );
    }
    await expectLater(
      api.admin('POST', stage, VerifiedUser(owner, session, ranked: true)),
      throwsA(isA<ApiFailure>()),
    );
    expect(calls, 0);
    expect((await api.publicView())['revision'], 1);
    expect(await api.admin('POST', stage, actor), {'role': 'editor'});
    expect(calls, 2);
  });
  test(
    'unverified or unauthorized pack upload cannot start replay/publish',
    () async {
      var calls = 0;
      final gateway = SupabaseGateway(
        url: 'http://127.0.0.1:54321',
        publishableKey: 'unit-publishable',
        serviceKey: 'unit-service',
        client: MockClient((r) async {
          calls++;
          expect(r.url.path, '/rest/v1/rpc/service_content_preflight');
          return http.Response('{"message":"admin_forbidden"}', 400);
        }),
      );
      addTearDown(gateway.close);
      final api = RemoteContentApi(gateway),
          owner = operationUuid(),
          session = operationUuid();
      await expectLater(
        api.publish({'pack': {}}, VerifiedUser(owner, session, ranked: true)),
        throwsA(isA<ApiFailure>()),
      );
      expect(calls, 0);
      await expectLater(
        api.publish({
          'pack': {},
        }, VerifiedUser(owner, session, ranked: true, recentProof: true)),
        throwsA(isA<ApiFailure>()),
      );
      expect(calls, 1);
    },
  );
}
