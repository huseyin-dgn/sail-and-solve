import 'package:backend_contracts/backend_contracts.dart';

import 'play_token_journal.dart';
import 'provider_verification.dart';
import 'supabase_gateway.dart';

/// Shared orchestration tested locally; deliberately NOT registered in the
/// runtime router. No local trust root or test credit capability reaches it.
final class ProviderFulfillment {
  ProviderFulfillment(this.gateway, {this.playJournal});
  final SupabaseGateway gateway;
  final PlayTokenJournal? playJournal;

  /// Explicit single-intent recovery. No polling or client token read route.
  Future<Map<String, Object?>> resumePlay({
    required GooglePlayVerifier verifier,
    required String owner,
    required String intent,
  }) async {
    final journal = playJournal;
    if (!verifier.testEnvironment || journal == null) {
      throw const ApiFailure(503, 'live_provider_disabled');
    }
    final token = await journal.load(owner: owner, intent: intent);
    return play(verifier: verifier, owner: owner, intent: intent, token: token);
  }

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
    final journal = playJournal;
    if (!verifier.testEnvironment || journal == null) {
      throw const ApiFailure(503, 'live_provider_disabled');
    }
    if (token.isEmpty || token.length > 4096) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    final identity = contentChecksum('play/${verifier.packageName}/$token');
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
      if (e.code == 'provider_pending') {
        await journal.remember(
          owner: owner,
          intent: intent,
          identity: identity,
          token: token,
        );
        rethrow;
      }
      if (e.code != 'provider_canceled') rethrow;
      final current = Map<String, Object?>.from(
        await gateway.rpc('service_econ_provider_status', {
          'p_owner': owner,
          'p_intent': intent,
        }) as Map,
      );
      if (current['providerIdentity'] != null) {
        if (current['providerIdentity'] != identity)
          throw const ApiFailure(400, 'invalid_evidence');
        return Map<String, Object?>.from(
          await reverseVerifiedIdentity(current['providerIdentity'] as String)
              as Map,
        );
      }
      // A canceled token cannot cancel another pending intent of the same
      // account. Require its previously verified exact token binding.
      final bound = await journal.load(owner: owner, intent: intent);
      if (bound != token) throw const ApiFailure(400, 'invalid_evidence');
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
    // Persist authenticated ciphertext before a durable grant. A process
    // restart can then recover the exact token without asking the client.
    await journal.remember(
      owner: owner,
      intent: intent,
      identity: evidence.identity,
      token: token,
    );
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
      final current = Map<String, Object?>.from(
        await gateway.rpc('service_econ_provider_status', {
          'p_owner': owner,
          'p_intent': intent,
        }) as Map,
      );
      if ({
        'reversed',
        'review',
        'canceled',
        'rejected',
      }.contains(current['state'])) {
        return {...receipt, 'state': current['state']};
      }
      return {...receipt, 'state': 'committed', 'finalization': 'retry'};
    }
  }

  /// Explicit service-only bounded sequential batch; no polling or live provider activation.
  Future<List<Map<String, Object?>>> resumeBatch({
    required GooglePlayVerifier verifier,
    required String owner,
    int limit = 10,
  }) async {
    if (limit < 1 || limit > 10) throw const ApiFailure(400, 'invalid_payload');
    final rows = await gateway.rpc('service_recovery_page', {
      'p_owner': owner,
      'p_limit': limit,
    }) as List;
    final result = <Map<String, Object?>>[];
    for (final row in rows) {
      final id = (row as Map)['intent'] as String;
      try {
        final value = await resumePlay(
          verifier: verifier,
          owner: owner,
          intent: id,
        );
        result.add({'intent': id, 'state': value['state']});
      } on ApiFailure catch (e) {
        result.add({'intent': id, 'state': 'review', 'code': e.code});
      }
    }
    return result;
  }

  // A notification's signature/authentication must be verified by a registered
  // provider adapter first; untrusted request JSON never calls this method.
  Future<Object?> reverseVerifiedIdentity(String identity) => gateway.rpc(
    'service_econ_reverse',
    {'p_identity': identity, 'p_operation': operationUuid()},
  );
}
