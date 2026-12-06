import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/supabase_gateway.dart';

/// Explicit trusted operator role provisioning. No HTTP endpoint for grants.
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  if (args.length != 2 ||
      !validUuid(args[0]) ||
      !const {
        'viewer',
        'editor',
        'publisher',
        'auditor',
        'revoke',
      }.contains(args[1])) {
    stderr.writeln(
      'Usage: dart run tool/config_roles.dart <Auth UUID> <viewer|editor|publisher|auditor|revoke>',
    );
    exitCode = 2;
    return;
  }
  final gateway = SupabaseGateway(
    url: env['SUPABASE_URL'] ?? 'http://127.0.0.1:54321',
    publishableKey: env['SUPABASE_ANON_KEY'] ?? '',
    serviceKey: env['SUPABASE_SERVICE_ROLE_KEY'] ?? '',
  );
  try {
    if (gateway.serviceKey.isEmpty || gateway.publishableKey.isEmpty) {
      throw const FormatException();
    }
    final ok = await gateway.rpc('service_config_role', {
      'p_owner': args[0],
      'p_role': args[1],
    });
    if (ok != true) throw const FormatException();
    stdout.writeln('Role operation completed');
  } catch (_) {
    stderr.writeln('Role operation rejected');
    exitCode = 1;
  } finally {
    gateway.close();
  }
}
