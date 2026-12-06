import 'dart:io';

import 'package:game_server/api_server.dart';
import 'package:game_server/config_admin_panel.dart';
import 'package:game_server/economy_api.dart';
import 'package:game_server/monetization_api.dart';
import 'package:game_server/play_token_journal.dart';
import 'package:game_server/push_api.dart';
import 'package:game_server/push_token_cipher.dart';
import 'package:game_server/ranked_api.dart';
import 'package:game_server/security_events.dart';
import 'package:game_server/social_api.dart';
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
  final keyFile = env['PLAY_TOKEN_KEY_FILE'];
  final journal = keyFile == null
      ? null
      : PlayTokenJournal.fromKeyFile(gateway, keyFile);
  final pushEnabled = env['PUSH_FCM_ENABLED'] == 'true';
  if (pushEnabled &&
      !RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$')
          .hasMatch(env['FCM_PROJECT_ID'] ?? '')) {
    throw StateError('Invalid FCM project configuration');
  }
  final pushCipher = pushEnabled
      ? PushTokenCipher.fromFile(env['PUSH_TOKEN_KEY_FILE'] ?? '')
      : null;
  final host = env['HOST'] ?? '127.0.0.1';
  final port = int.parse(env['PORT'] ?? '8088');
  final adminEnabled = env['CONFIG_ADMIN_ENABLED'] == 'true';
  if (adminEnabled && (host != '127.0.0.1' || port < 1 || port > 65535)) {
    throw StateError('Config admin requires a native loopback-only listener');
  }
  final app = GameApi(
    gateway,
    adminPanel: adminEnabled
        ? ConfigAdminPanel(gateway, 'http://127.0.0.1:$port')
        : null,
    ranked: RankedApi(gateway).handle,
    social: SocialApi(gateway).handle,
    push: PushApi(gateway, cipher: pushCipher).handle,
    economy: EconomyApi(gateway).handle,
    monetization: MonetizationApi(gateway, journal: journal),
    events: SecurityEvents(write: stdout.writeln),
    origins: (env['ALLOWED_ORIGINS'] ?? 'http://127.0.0.1:8767')
        .split(',')
        .toSet(),
  );
  final server = await HttpServer.bind(host, port);
  stdout.writeln('Sail API listening on port ${server.port}');
  server.idleTimeout = const Duration(seconds: 10);
  await for (final request in server) {
    // A disconnected/malformed client must not terminate the listening process.
    app.handle(request).catchError((Object _) {});
  }
}
