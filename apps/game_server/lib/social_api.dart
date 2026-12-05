import 'package:backend_contracts/backend_contracts.dart';

import 'supabase_gateway.dart';

final class SocialApi {
  const SocialApi(this.gateway);
  final SupabaseGateway gateway;

  Future<Object?> handle(
    String method,
    String path,
    Map<String, Object?> body,
    VerifiedUser user,
  ) async {
    if (!user.ranked) throw const ApiFailure(403, 'verified_account_required');
    if (path != '/v1/social' && path != '/v1/social/action') {
      throw const ApiFailure(404, 'not_found');
    }
    String action;
    String? target;
    if (method == 'GET' && path == '/v1/social' && body.isEmpty) {
      action = 'view';
    } else if (method == 'POST' && path == '/v1/social/action') {
      final raw = body['action'];
      if (raw is! String) throw const ApiFailure(400, 'invalid_payload');
      action = raw;
      if (const {'enable', 'disable', 'rotate'}.contains(action)) {
        if (body.length != 1) throw const ApiFailure(400, 'invalid_payload');
      } else if (const {
        'send',
        'accept',
        'reject',
        'cancel',
        'remove',
        'block',
        'unblock',
      }.contains(action)) {
        final value = body['target'];
        if (body.length != 2 || value is! String || !validUuid(value)) {
          throw const ApiFailure(400, 'invalid_payload');
        }
        target = value;
      } else {
        throw const ApiFailure(400, 'invalid_payload');
      }
    } else {
      throw const ApiFailure(405, 'method_not_allowed');
    }
    return gateway.rpc('service_social', {
      'p_owner': user.id,
      'p_session': user.session,
      'p_action': action,
      'p_target': target,
    });
  }
}
