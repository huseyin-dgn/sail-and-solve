import 'dart:convert';
import 'dart:io';

import '../test/local_fixture.dart';

/// Local development only; no financial funding or provider calls.
Future<void> main() async {
  final fixture = LocalFixture();
  try {
    final user = await fixture.createUser('security-ui');
    fixture.users.remove(user.id);
    await File('../../.local/gc34-ui-user.json').writeAsString(
      jsonEncode({
        'id': user.id,
        'email': user.email,
        'password': user.password,
      }),
    );
    stdout.writeln(
      'Prepared isolated local Auth account for closure UI; no credits granted.',
    );
  } finally {
    await fixture.close();
  }
}
