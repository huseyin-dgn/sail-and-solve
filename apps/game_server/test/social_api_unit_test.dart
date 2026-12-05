import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/social_api.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test(
    'strict social transport only uses verified owner and session',
    () async {
      final owner = operationUuid(),
          session = operationUuid(),
          target = operationUuid();
      var calls = 0;
      final gateway = SupabaseGateway(
        url: 'http://127.0.0.1:54321',
        publishableKey: 'unit-anon',
        serviceKey: 'unit-service',
        client: MockClient((request) async {
          calls++;
          expect(request.url.path, '/rest/v1/rpc/service_social');
          expect(jsonDecode(request.body), {
            'p_owner': owner,
            'p_session': session,
            'p_action': 'send',
            'p_target': target,
          });
          return http.Response('{"enabled":true}', 200);
        }),
      );
      addTearDown(gateway.close);
      final api = SocialApi(gateway),
          actor = VerifiedUser(owner, session, ranked: true);
      for (final invalid in <Map<String, Object?>>[
        {'action': 'enable', 'owner': owner},
        {'action': 'accept'},
        {'action': 'send', 'target': 123},
        {'action': 'send', 'target': target, 'score': 99},
        {'action': 'grant', 'target': target},
        {'action': 'view'},
      ]) {
        await expectLater(
          api.handle('POST', '/v1/social/action', invalid, actor),
          throwsA(isA<ApiFailure>()),
        );
      }
      await expectLater(
        api.handle('GET', '/v1/social?owner=$owner', {}, actor),
        throwsA(isA<ApiFailure>()),
      );
      await expectLater(
        api.handle(
          'GET',
          '/v1/social',
          {},
          VerifiedUser(owner, session, ranked: false),
        ),
        throwsA(isA<ApiFailure>()),
      );
      expect(calls, 0);
      expect(
        await api.handle('POST', '/v1/social/action', {
          'action': 'send',
          'target': target,
        }, actor),
        {'enabled': true},
      );
      expect(calls, 1);
    },
  );
}
