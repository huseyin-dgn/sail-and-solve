import 'dart:convert';
import 'dart:io';

import '../test/local_fixture.dart';

Future<void> main() async {
  final fixture = LocalFixture(), user = await fixture.createUser('browser');
  final root = Directory('../../.local');
  File('${root.path}/ui-user.json').writeAsStringSync(
    jsonEncode({'email': user.email, 'password': user.password, 'id': user.id}),
  );
  File('${root.path}/mobile-defines.json').writeAsStringSync(
    jsonEncode({
      'SUPABASE_URL': fixture.url,
      'SUPABASE_ANON_KEY': fixture.key,
      'GAME_API_URL': 'http://127.0.0.1:8089',
    }),
  );
  File('${root.path}/api.env').writeAsStringSync(
    [
      'SUPABASE_URL=http://supabase_kong_sail-solve-gc29:8000',
      'SUPABASE_JWT_ISSUER=${fixture.url}/auth/v1',
      'SUPABASE_ANON_KEY=${fixture.key}',
      'SUPABASE_SERVICE_ROLE_KEY=${fixture.service}',
      'ALLOWED_ORIGINS=http://127.0.0.1:8767',
      'HOST=0.0.0.0',
      'PORT=8080',
      '',
    ].join('\n'),
  );
  fixture.client.close();
  stdout.writeln(
    'Local browser account and ignored configuration prepared; no credentials logged.',
  );
}
