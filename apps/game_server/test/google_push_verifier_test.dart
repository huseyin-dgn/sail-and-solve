import 'package:game_server/supabase_gateway.dart';
import 'package:test/test.dart';

import 'push_fixture.dart';

void main() {
  test('Google OIDC verifies signature, issuer, exact audience/email and time; fixed key source cached', () async {
    final f = PushFixture(), v = f.verifier();
    addTearDown(f.client.close);
    await v.verify('Bearer ${f.token()}');
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    for (final claims in <Map<String, Object?>>[
      {'aud': 'different'},
      {'email': 'attacker@example.test'},
      {'email_verified': false},
      {'iss': 'https://attacker.invalid'},
      {'exp': now - 1},
      {'iat': now + 100},
      {'exp': now + 10000},
      {'sub': ''},
    ]) {
      await expectLater(
        v.verify('Bearer ${f.token(claims: claims)}'),
        throwsA(isA<ApiFailure>()),
      );
    }
    await expectLater(
      v.verify('Bearer ${f.token(kid: 'unknown')}'),
      throwsA(isA<ApiFailure>()),
    );
    final token = f.token(), pieces = token.split('.');
    pieces[2] = '${pieces[2][0] == 'A' ? 'B' : 'A'}${pieces[2].substring(1)}';
    await expectLater(
      v.verify('Bearer ${pieces.join('.')}'),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(v.verify(null), throwsA(isA<ApiFailure>()));
    expect(f.requests, 1);
  });
}
