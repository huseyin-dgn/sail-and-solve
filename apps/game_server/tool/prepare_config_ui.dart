import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';

import '../test/local_fixture.dart';

/// Local isolated browser fixtures, no provider/finance mutation or publication.
Future<void> main() async {
  final f = LocalFixture();
  try {
    final users = <String, Object?>{};
    for (final kind in [
      'publisher',
      'editor',
      'viewer',
      'auditor',
      'outsider',
    ]) {
      final u = await f.createUser('config-ui-$kind');
      if (kind != 'outsider')
        await f.adminRpc('service_config_role', {
          'p_owner': u.id,
          'p_role': kind,
        });
      users[kind] = {'id': u.id, 'email': u.email, 'password': u.password};
      f.users.remove(u.id);
    }
    final original = await f.adminRpc('service_config_public', {});
    final id = operationUuid();
    await File('../../.local/gc39-admin-fixture.json').writeAsString(
      jsonEncode({'users': users, 'original': original, 'packId': id}),
    );
    await File('../../.local/gc39-recipes.json').writeAsString(
      jsonEncode({
        'id': id,
        'recipes': [
          {
            'key': 'first',
            'recipe': {'seed': 3, 'cargo': 3, 'layers': 1, 'colors': 1},
          },
        ],
      }),
    );
    stdout.writeln(
      'Prepared five isolated local Auth actors/roles and a recipe; no credentials printed or content published.',
    );
  } finally {
    await f.close();
  }
}
