import 'package:backend_contracts/backend_contracts.dart';

import 'push_token_cipher.dart';
import 'supabase_gateway.dart';

final class PushApi {
  const PushApi(this.gateway, {this.cipher});
  final SupabaseGateway gateway;
  final PushTokenCipher? cipher;

  Future<Object?> handle(
    String method,
    String path,
    Map<String, Object?> body,
    VerifiedUser user,
  ) async {
    if (!user.ranked) throw const ApiFailure(403, 'verified_account_required');
    String action;
    Map<String, Object?>? config;
    if (method == 'GET' && path == '/v1/push' && body.isEmpty) {
      action = 'view';
    } else if (method == 'POST' && path == '/v1/push/device') {
      if (body['action'] == 'disable' && body.length == 1) {
        action = 'disable';
      } else if (body['action'] == 'register' && body.length == 6) {
        final token = body['token'],
            lang = body['language'],
            offset = body['offset'],
            start = body['quietStart'],
            end = body['quietEnd'];
        if (token is! String ||
            !validPushToken(token) ||
            !const {'tr', 'en'}.contains(lang) ||
            offset is! int ||
            offset < -840 ||
            offset > 840 ||
            start is! int ||
            start < 0 ||
            start > 1439 ||
            end is! int ||
            end < 0 ||
            end > 1439) {
          throw const ApiFailure(400, 'invalid_payload');
        }
        final active = cipher;
        if (active == null) throw const ApiFailure(503, 'push_unavailable');
        action = 'register';
        config = {
          'hash': contentChecksum(token),
          'sealed': active.seal(user.id, user.session, token),
          'language': lang,
          'offset': offset,
          'quietStart': start,
          'quietEnd': end,
        };
      } else {
        throw const ApiFailure(400, 'invalid_payload');
      }
    } else {
      throw const ApiFailure(404, 'not_found');
    }
    final result = await gateway.rpc('service_push_device', {
      'p_owner': user.id,
      'p_session': user.session,
      'p_action': action,
      'p_config': config,
    });
    if (result is! Map || result['registered'] is! bool) {
      throw const ApiFailure(503, 'push_unavailable');
    }
    // Explicit allowlist: even a mistaken DB projection must not return token data.
    return {
      'available': cipher != null,
      'registered': result['registered'],
      'expiresAt': result['expiresAt'],
      'quietStart': result['quietStart'],
      'quietEnd': result['quietEnd'],
    };
  }
}
