import 'package:backend_contracts/backend_contracts.dart';
import 'package:backend_contracts/store_policy.dart';

import 'supabase_gateway.dart';

final class EconomyApi {
  EconomyApi(this.gateway);
  final SupabaseGateway gateway;
  Future<Object?> handle(
    String method,
    String path,
    Map<String, Object?> body,
    VerifiedUser user,
  ) async {
    final uri = Uri.parse(path), route = uri.path;
    if (method == 'GET' && route == '/v1/store/catalog')
      return StorePolicy.catalog();
    await gateway.rpc('service_econ_budget', {'p_owner': user.id});
    if (method == 'POST' && route == '/v1/ads/intents') {
      // Provider activation is deliberately absent. Never issue a payable
      // intent or expose fixture capability from the ordinary runtime.
      throw const ApiFailure(503, 'live_provider_disabled');
    }
    if (method == 'GET' && route.startsWith('/v1/ads/status/')) {
      final id = route.substring('/v1/ads/status/'.length);
      if (!validUuid(id) || uri.hasQuery) {
        throw const ApiFailure(400, 'invalid_payload');
      }
      return gateway.rpc('service_econ_ad_status', {
        'p_owner': user.id,
        'p_intent': id,
      });
    }
    if (method == 'GET' && route == '/v1/store/wallet') {
      if (uri.queryParameters.keys.any((k) => k != 'offset'))
        throw const ApiFailure(400, 'invalid_payload');
      final offset = int.tryParse(uri.queryParameters['offset'] ?? '0');
      if (offset == null || offset < 0 || offset > 1000)
        throw const ApiFailure(400, 'invalid_payload');
      return gateway.rpc('service_econ_view', {
        'p_owner': user.id,
        'p_offset': offset,
      });
    }
    if (method == 'GET' && route.startsWith('/v1/store/status/')) {
      final id = route.substring('/v1/store/status/'.length);
      if (!validUuid(id)) throw const ApiFailure(400, 'invalid_payload');
      final r = Map<String, Object?>.from(
        await gateway.rpc('service_econ_provider_status', {
          'p_owner': user.id,
          'p_intent': id,
        }) as Map,
      );
      if (r['kind'] == 'hint' &&
          r['state'] == 'pending' &&
          DateTime.parse(r['expiresAt'] as String)
              .isBefore(DateTime.now().toUtc())) {
        await gateway.rpc('service_econ_expire_unfunded', {
          'p_owner': user.id,
          'p_intent': id,
          'p_limit': 1,
        });
        r
          ..clear()
          ..addAll(
            Map<String, Object?>.from(
              await gateway.rpc('service_econ_provider_status', {
                'p_owner': user.id,
                'p_intent': id,
              }) as Map,
            ),
          );
      }
      r.remove('owner');
      r.remove('nonce');
      r.remove('providerIdentity');
      return r;
    }
    if (method == 'POST' && route == '/v1/store/intents') {
      keys(body, {'operation', 'product', 'policy'});
      if (body['operation'] is! String ||
          !validUuid(body['operation'] as String) ||
          body['policy'] != StorePolicy.version ||
          body['product'] != 'verified-hint' ||
          !StorePolicy.serverHintEnabled)
        throw const ApiFailure(400, 'product_unavailable');
      return gateway.rpc('service_econ_intent', {
        'p_owner': user.id,
        'p_operation': body['operation'],
        'p_product': body['product'],
        'p_policy': body['policy'],
      });
    }
    if (method == 'POST' && route == '/v1/store/purchase') {
      keys(body, {'intent'});
      uuid(body['intent']);
      return gateway.rpc('service_econ_purchase', {
        'p_owner': user.id,
        'p_intent': body['intent'],
      });
    }
    if (method == 'POST' && route == '/v1/store/consume') {
      keys(body, {
        'entitlement',
        'operation',
        'target',
        'revision',
        'fingerprint',
        'mode',
      });
      uuid(body['entitlement']);
      uuid(body['operation']);
      if (body['mode'] != 'personal-endless' ||
          body['target'] is! String ||
          body['revision'] is! int ||
          body['fingerprint'] is! String)
        throw const ApiFailure(400, 'invalid_payload');
      return gateway.rpc('service_econ_consume', {
        'p_owner': user.id,
        'p_entitlement': body['entitlement'],
        'p_operation': body['operation'],
        'p_target': body['target'],
        'p_revision': body['revision'],
        'p_fingerprint': body['fingerprint'],
        'p_mode': body['mode'],
      });
    }
    // No fixture grant, arbitrary amount, client-only ad reward or webhook route.
    throw const ApiFailure(404, 'not_found');
  }

  static void uuid(Object? v) {
    if (v is! String || !validUuid(v))
      throw const ApiFailure(400, 'invalid_payload');
  }

  static void keys(Map<String, Object?> b, Set<String> allowed) {
    if (b.length != allowed.length || b.keys.any((k) => !allowed.contains(k)))
      throw const ApiFailure(400, 'invalid_payload');
  }
}
