import 'dart:io';

import 'package:game_server/api_server.dart';
import 'package:game_server/economy_api.dart';
import 'package:game_server/ranked_api.dart';
import 'package:game_server/supabase_gateway.dart';

Future<void> main() async {
  final env = Platform.environment;
  if (env['MONETIZATION_FIXTURES'] == 'true') {
    throw StateError('Fixture providers are not part of the runtime router');
  }
  final gateway = SupabaseGateway(
    url: env['SUPABASE_URL'] ?? 'http://127.0.0.1:54321',
    publishableKey: env['SUPABASE_ANON_KEY'] ?? '',
    serviceKey: env['SUPABASE_SERVICE_ROLE_KEY'] ?? '',
    issuer: env['SUPABASE_JWT_ISSUER'],
  );
  if (gateway.publishableKey.isEmpty || gateway.serviceKey.isEmpty)
    throw StateError('Missing server configuration');
  final app = GameApi(
    gateway,
    ranked: RankedApi(gateway).handle,
    economy: EconomyApi(gateway).handle,
    origins: (env['ALLOWED_ORIGINS'] ?? 'http://127.0.0.1:8767')
        .split(',')
        .toSet(),
  );
  final server = await HttpServer.bind(
    env['HOST'] ?? '127.0.0.1',
    int.parse(env['PORT'] ?? '8088'),
  );
  stdout.writeln('Sail API listening on port ${server.port}');
  await for (final request in server) {
    // A disconnected/malformed client must not terminate the listening process.
    app.handle(request).catchError((Object _) {});
  }
}
