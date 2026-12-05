import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/supabase_gateway.dart';

/// Explicit bounded server-only operations. No provider calls, repair, polling,
/// monetary adjustment or destructive financial purge is available here.
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final gateway = SupabaseGateway(
    url: env['SUPABASE_URL'] ?? 'http://127.0.0.1:54321',
    publishableKey: env['SUPABASE_ANON_KEY'] ?? '',
    serviceKey: env['SUPABASE_SERVICE_ROLE_KEY'] ?? '',
  );
  try {
    if (gateway.serviceKey.isEmpty || args.isEmpty)
      throw const FormatException();
    final action = args.first;
    final owner = args.length > 1 ? args[1] : null;
    if (owner != null && !validUuid(owner)) throw const FormatException();
    Object? result;
    switch (action) {
      case 'report':
        result = await gateway.rpc('service_financial_report', {
          'p_after': owner,
          'p_limit': 20,
        });
      case 'approve-closure':
        if (args.length != 4 || !validUuid(args[2]))
          throw const FormatException();
        result = await gateway.rpc('service_closure_approve', {
          'p_owner': owner,
          'p_operation': args[2],
          'p_approval_ref': args[3],
        });
      case 'refund-unused-right':
        if (args.length != 5 || !validUuid(args[2]) || !validUuid(args[3]))
          throw const FormatException();
        result = await gateway.rpc('service_closure_refund_right', {
          'p_owner': owner,
          'p_entitlement': args[2],
          'p_operation': args[3],
          'p_approval_ref': args[4],
        });
      case 'closure':
        result = await gateway.rpc('service_closure_status', {
          'p_owner': owner,
        });
      case 'finish-closure':
        if (owner == null) throw const FormatException();
        result = await gateway.finishClosure(owner);
      case 'archive':
        result = await gateway.rpc('service_econ_archive', {
          'p_owner': owner,
          'p_limit': 20,
        });
      case 'expire-unfunded':
        result = await gateway.rpc('service_econ_expire_unfunded', {
          'p_owner': owner,
          'p_limit': 20,
        });
      case 'reconcile-plan':
        result = await gateway.rpc('service_recovery_page', {
          'p_owner': owner,
          'p_limit': 10,
        });
      case 'restrict':
        result = await gateway.rpc('service_financial_restrict', {
          'p_owner': owner,
        });
      case 'cleanup':
        result = await gateway.rpc('service_ephemeral_cleanup', {
          'p_limit': 50,
        });
      default:
        throw const FormatException();
    }
    stdout.writeln(jsonEncode({'action': action, 'result': result}));
  } catch (e) {
    stderr.writeln(
      jsonEncode({
        'error': e is ApiFailure ? e.code : 'invalid_admin_operation',
      }),
    );
    exitCode = 1;
  } finally {
    gateway.close();
  }
}
