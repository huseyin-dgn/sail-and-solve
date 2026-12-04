import 'package:backend_contracts/backend_contracts.dart';

import 'provider_verification.dart';
import 'supabase_gateway.dart';

/// Shared orchestration tested locally; deliberately NOT registered in the
/// runtime router. No local trust root or test credit capability reaches it.
final class ProviderFulfillment {
  ProviderFulfillment(this.gateway);
  final SupabaseGateway gateway;
  Future<Map<String, Object?>> rewarded(
    AdmobSsvVerifier verifier,
    String rawQuery,
  ) async {
    final values = await verifier.verify(rawQuery);
    if (!verifier.fixtureMode)
      throw const ApiFailure(503, 'live_provider_disabled');
    final nonce = values['custom_data']!;
    final intent = Map<String, Object?>.from(
      await gateway.rpc('service_econ_nonce', {'p_nonce': nonce}) as Map,
    );
    final time = DateTime.fromMillisecondsSinceEpoch(
      int.parse(values['timestamp']!),
      isUtc: true,
    );
    if (intent['kind'] != 'ad' ||
        intent['product'] != 'dev-rewarded-credit' ||
        intent['policy'] != 1 ||
        time.isBefore(DateTime.parse(intent['issuedAt'] as String)) ||
        time.isAfter(DateTime.parse(intent['expiresAt'] as String)))
      throw const ApiFailure(400, 'invalid_evidence');
    return Map<String, Object?>.from(
      await gateway.rpc('service_econ_provider_grant', {
        'p_owner': intent['owner'],
        'p_intent': intent['intent'],
        'p_identity': contentChecksum('admob-test/${values['transaction_id']}'),
        'p_provider': 'admob-test',
        'p_nonce': nonce,
      }) as Map,
    );
  }

  Future<Map<String, Object?>> play({
    required GooglePlayVerifier verifier,
    required String owner,
    required String intent,
    required String token,
  }) async {
    if (!verifier.testEnvironment)
      throw const ApiFailure(503, 'live_provider_disabled');
    final status = Map<String, Object?>.from(
      await gateway.rpc('service_econ_provider_status', {
        'p_owner': owner,
        'p_intent': intent,
      }) as Map,
    );
    if (status['kind'] != 'iap' ||
        status['product'] != 'dev-credit-pack' ||
        !{'pending', 'committed', 'finalized'}.contains(status['state']))
      throw const ApiFailure(400, 'invalid_evidence');
    PlayEvidence evidence;
    try {
      evidence = await verifier.verify(
        token: token,
        sku: 'dev.harbor.credit25',
        accountBinding: contentChecksum('play-owner/$owner'),
      );
    } on ApiFailure catch (e) {
      if (e.code != 'provider_canceled') rethrow;
      final current = Map<String, Object?>.from(
        await gateway.rpc('service_econ_provider_status', {
          'p_owner': owner,
          'p_intent': intent,
        }) as Map,
      );
      if (current['providerIdentity'] != null) {
        if (current['providerIdentity'] !=
            contentChecksum('play/${verifier.packageName}/$token'))
          throw const ApiFailure(400, 'invalid_evidence');
        return Map<String, Object?>.from(
          await reverseVerifiedIdentity(current['providerIdentity'] as String)
              as Map,
        );
      }
      return Map<String, Object?>.from(
        await gateway.rpc('service_econ_cancel_verified', {
          'p_owner': owner,
          'p_intent': intent,
        }) as Map,
      );
    }
    if (evidence.alreadyConsumed &&
        (status['providerIdentity'] != evidence.identity ||
            status['receipt'] == null))
      throw const ApiFailure(400, 'invalid_evidence');
    final receipt = Map<String, Object?>.from(
      await gateway.rpc('service_econ_provider_grant', {
        'p_owner': owner,
        'p_intent': intent,
        'p_identity': evidence.identity,
        'p_provider': 'play-test',
        'p_nonce': status['nonce'],
      }) as Map,
    );
    if (status['state'] == 'finalized')
      return {...receipt, 'state': 'finalized'};
    try {
      if (!evidence.alreadyConsumed)
        await verifier.consume(token: token, sku: 'dev.harbor.credit25');
      await gateway.rpc('service_econ_finalize', {
        'p_owner': owner,
        'p_intent': intent,
        'p_identity': evidence.identity,
      });
      return {...receipt, 'state': 'finalized'};
    } catch (_) {
      return {...receipt, 'state': 'committed', 'finalization': 'retry'};
    }
  }

  // A notification's signature/authentication must be verified by a registered
  // provider adapter first; untrusted request JSON never calls this method.
  Future<Object?> reverseVerifiedIdentity(String identity) => gateway.rpc(
    'service_econ_reverse',
    {'p_identity': identity, 'p_operation': operationUuid()},
  );
}
