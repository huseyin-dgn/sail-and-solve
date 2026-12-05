import 'dart:convert';
import 'dart:io';

import '../../../packages/backend_contracts/test/ranked_policy_test.dart'
    show winningSubmission;
import '../test/local_fixture.dart';

/// Local-only browser fixtures; scores come from genuine authoritative replay.
Future<void> main() async {
  final f = LocalFixture();
  try {
    final users = <Map<String, Object?>>[];
    for (final label in ['a', 'b']) {
      final u = await f.createUser('social-ui-$label');
      Future<Map> call(String path, Map<String, Object?> body) async {
        final r = await f.client.post(
          Uri.parse('http://127.0.0.1:8088$path'),
          headers: {
            'Authorization': 'Bearer ${u.access}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        );
        if (r.statusCode != 200)
          throw StateError('Local authoritative replay failed');
        return jsonDecode(r.body) as Map;
      }

      final issued = await call('/v1/runs/start', {'protocol': 1});
      final receipt = await call(
        '/v1/runs/submit',
        winningSubmission(issued['run'] as String, issued['seed'] as int),
      );
      if (receipt['verified'] != true) throw StateError('Replay not verified');
      users.add({
        'id': u.id,
        'email': u.email,
        'password': u.password,
        'score': receipt['score'],
      });
      f.users.remove(u.id);
    }
    await File('../../.local/gc37-ui-users.json')
        .writeAsString(jsonEncode(users));
    stdout.writeln(
      'Prepared two local Auth accounts with genuine verified replay; credentials withheld.',
    );
  } finally {
    await f.close();
  }
}
