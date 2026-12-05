import 'dart:convert';
import 'dart:io';

import 'package:game_server/push_dispatch.dart';
import 'package:game_server/push_token_cipher.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:http/http.dart' as http;

/// Explicit operator invocation only; no background loop or public sender.
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  if (args.length != 1 ||
      !const {'--send', '--cleanup'}.contains(args.single)) {
    stderr.writeln(
      'Usage: dart run tool/push_dispatch.dart --send | --cleanup',
    );
    exitCode = 2;
    return;
  }
  final client = http.Client();
  try {
    final url = env['SUPABASE_URL'],
        anon = env['SUPABASE_ANON_KEY'],
        service = env['SUPABASE_SERVICE_ROLE_KEY'];
    if (url == null ||
        anon == null ||
        anon.isEmpty ||
        service == null ||
        service.isEmpty)
      throw StateError('configuration');
    final gateway = SupabaseGateway(
      url: url,
      publishableKey: anon,
      serviceKey: service,
    );
    try {
      if (args.single == '--cleanup') {
        final removed = await gateway.rpc('service_push_cleanup', {
          'p_limit': 100,
        });
        stdout.writeln(jsonEncode({'expiredRemoved': removed}));
        return;
      }
      if (env['PUSH_FCM_ENABLED'] != 'true') throw StateError('disabled');
      final cipher = PushTokenCipher.fromFile(env['PUSH_TOKEN_KEY_FILE'] ?? '');
      final file = File(env['FCM_ACCESS_TOKEN_FILE'] ?? '');
      if (file.lengthSync() > 8192) throw StateError('configuration');
      final sender = FcmSender(
        client,
        project: env['FCM_PROJECT_ID'] ?? '',
        accessToken: file.readAsStringSync().trim(),
      );
      final counts = await PushDispatcher(gateway, cipher, sender).run();
      stdout.writeln(jsonEncode(counts));
    } finally {
      gateway.close();
    }
  } catch (_) {
    stderr.writeln(
      'Push operation unavailable; inspect configuration privately.',
    );
    exitCode = 1;
  } finally {
    client.close();
  }
}
