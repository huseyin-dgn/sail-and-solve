import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/push_token_cipher.dart';

import '../test/local_fixture.dart';

/// Isolated synthetic registration only. No Firebase project, key or send call.
Future<void> main() async {
  final f = LocalFixture();
  try {
    final u = await f.createUser('push-restart');
    final claims = jsonDecode(
      utf8.decode(
        base64Url.decode(base64Url.normalize(u.access.split('.')[1])),
      ),
    ) as Map;
    final session = claims['session_id'] as String;
    final token = 'fixture:${operationUuid()}:${operationUuid()}';
    final c = PushTokenCipher(Uint8List.fromList(List.filled(32, 42)));
    final state = await f.adminRpc('service_push_device', {
      'p_owner': u.id,
      'p_session': session,
      'p_action': 'register',
      'p_config': {
        'hash': contentChecksum(token),
        'sealed': c.seal(u.id, session, token),
        'language': 'tr',
        'offset': 180,
        'quietStart': 0,
        'quietEnd': 0,
      },
    }) as Map;
    if (state['registered'] != true)
      throw StateError('Fixture registration missing');
    f.users.remove(u.id);
    await File('../../.local/gc38-push-fixture.json')
        .writeAsString(jsonEncode({'owner': u.id, 'session': session}));
    stdout.writeln(
      'Prepared encrypted synthetic registration for restart/isolated restore; no provider calls.',
    );
  } finally {
    await f.close();
  }
}
