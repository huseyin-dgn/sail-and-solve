import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/remote_config.dart';

import 'supabase_gateway.dart';

final class RemoteConfigApi {
  const RemoteConfigApi(this.gateway);
  final SupabaseGateway gateway;

  Future<Map<String, Object?>> publicView() async {
    final raw = await gateway.rpc('service_config_public', {});
    // Reconstruct the public allowlist even if the database projection changes.
    try {
      return RemoteConfig.fromJson(raw).toJson();
    } on FormatException {
      throw const ApiFailure(503, 'config_unavailable');
    }
  }

  Future<Object?> admin(
    String method,
    Map<String, Object?> body,
    VerifiedUser user,
  ) async {
    if (!user.ranked) throw const ApiFailure(403, 'verified_account_required');
    String action;
    Map<String, Object?> args;
    if (method == 'GET' && body.isEmpty) {
      action = 'view';
      args = {};
    } else if (method == 'POST' &&
        body.length == 2 &&
        body['action'] is String &&
        body['args'] is Map) {
      action = body['action'] as String;
      args = Map<String, Object?>.from(body['args'] as Map);
      if (!user.recentProof) {
        throw const ApiFailure(403, 'reauthentication_required');
      }
      void invalid() => throw const ApiFailure(400, 'invalid_payload');
      bool exact(Set<String> keys) =>
          args.length == keys.length && keys.every(args.containsKey);
      bool integer(Object? v, int max) => v is int && v >= 0 && v <= max;
      if (action == 'finance') {
        if (!exact({'after'}) ||
            (args['after'] != null &&
                (args['after'] is! String ||
                    !validUuid(args['after'] as String)))) {
          invalid();
        }
      } else if (action == 'account') {
        if (!exact({'owner'}) ||
            args['owner'] is! String ||
            !validUuid(args['owner'] as String))
          invalid();
      } else {
        if (!const {'stage', 'publish', 'rollback'}.contains(action) ||
            !integer(args['expectedRevision'], RemoteConfig.maximumRevision) ||
            !integer(args['expectedDraft'], 9007199254740991))
          invalid();
        final keys = {'expectedRevision', 'expectedDraft'};
        if (action == 'stage') {
          keys.add('config');
          try {
            RemoteConfig.validateValues(args['config']);
          } on FormatException {
            invalid();
          }
        }
        if (action == 'rollback') {
          keys.add('targetRevision');
          if (!integer(args['targetRevision'], RemoteConfig.maximumRevision))
            invalid();
        }
        if (!exact(keys)) invalid();
      }
    } else {
      throw const ApiFailure(400, 'invalid_payload');
    }
    return gateway.rpc('service_config_admin', {
      'p_owner': user.id,
      'p_session': user.session,
      'p_recent': user.recentProof,
      'p_action': action,
      'p_args': args,
    });
  }
}
