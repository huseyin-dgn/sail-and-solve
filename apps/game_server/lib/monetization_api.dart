import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';

import 'economy_api.dart';
import 'google_push_verifier.dart';
import 'play_token_journal.dart';
import 'provider_fulfillment.dart';
import 'provider_verification.dart';
import 'supabase_gateway.dart';

/// Runtime routes exist even when provider readiness is absent. No environment
/// toggle, client claim or callback can turn the disabled runtime into a fixture.
final class MonetizationApi {
  MonetizationApi(this.gateway, {PlayTokenJournal? journal})
    : fixture = false,
      rewarded = null,
      play = null,
      fulfillment = ProviderFulfillment(gateway, playJournal: journal),
      push = null,
      subscription = null;

  /// Isolated local API/DB acceptance only. GameApi also requires explicit
  /// fixture permission; the production entrypoint never supplies it.
  MonetizationApi.fixture(
    this.gateway, {
    this.rewarded,
    this.play,
    this.push,
    this.subscription,
    required ProviderFulfillment this.fulfillment,
  }) : fixture = true {
    if (rewarded != null && !rewarded!.fixtureMode ||
        play != null && !play!.testEnvironment) {
      throw StateError('Provider trust domain mismatch');
    }
  }

  final SupabaseGateway gateway;
  final bool fixture;
  final AdmobSsvVerifier? rewarded;
  final GooglePlayVerifier? play;
  final ProviderFulfillment? fulfillment;
  final GooglePushVerifier? push;
  final String? subscription;

  Future<Object?> handle(
    String method,
    String path,
    Map<String, Object?> body,
    VerifiedUser user,
  ) async {
    final uri = Uri.parse(path), route = uri.path;
    if (uri.hasQuery) throw const ApiFailure(400, 'invalid_payload');
    if (method == 'GET' && route == '/v1/monetization/capabilities') {
      return {
        'rewarded': rewarded != null,
        'play': play != null,
        'fixture': fixture,
        'policy': 1,
        'sku': 'dev.harbor.credit25',
      };
    }
    await gateway.rpc('service_econ_budget', {'p_owner': user.id});
    if (method == 'GET' && route.startsWith('/v1/ads/status/')) {
      final id = route.substring('/v1/ads/status/'.length);
      EconomyApi.uuid(id);
      return gateway.rpc('service_econ_ad_status', {
        'p_owner': user.id,
        'p_intent': id,
      });
    }
    if (method == 'GET' && route.startsWith('/v1/iap/status/')) {
      final id = route.substring('/v1/iap/status/'.length);
      EconomyApi.uuid(id);
      final value = Map<String, Object?>.from(
        await gateway.rpc('service_econ_provider_status', {
          'p_owner': user.id,
          'p_intent': id,
        }) as Map,
      );
      if (value['kind'] != 'iap')
        throw const ApiFailure(400, 'invalid_payload');
      return {...value}
        ..remove('nonce')
        ..remove('owner')
        ..remove('providerIdentity');
    }
    if (method == 'POST' &&
        (route == '/v1/ads/intents' || route == '/v1/iap/intents')) {
      EconomyApi.keys(body, {'operation'});
      EconomyApi.uuid(body['operation']);
      final ad = route == '/v1/ads/intents';
      if (ad ? rewarded == null : play == null) {
        throw const ApiFailure(503, 'live_provider_disabled');
      }
      final value = Map<String, Object?>.from(
        await gateway.rpc('service_econ_intent', {
          'p_owner': user.id,
          'p_operation': body['operation'],
          'p_product': ad ? 'dev-rewarded-credit' : 'dev-credit-pack',
          'p_policy': 1,
          'p_provider': true,
        }) as Map,
      );
      // Only ad presentation needs the opaque SSV nonce.
      if (!ad) value.remove('nonce');
      return {
        ...value,
        if (!ad) 'sku': 'dev.harbor.credit25',
        if (!ad) 'accountBinding': contentChecksum('play-owner/${user.id}'),
      };
    }
    if (method == 'POST' &&
        (route == '/v1/iap/verify' || route == '/v1/iap/recover')) {
      final recover = route.endsWith('/recover');
      EconomyApi.keys(body, recover ? {'intent'} : {'intent', 'token'});
      EconomyApi.uuid(body['intent']);
      if (play == null || fulfillment == null) {
        throw const ApiFailure(503, 'live_provider_disabled');
      }
      Map<String, Object?> result;
      if (recover) {
        result = await fulfillment!.resumePlay(
          verifier: play!,
          owner: user.id,
          intent: body['intent'] as String,
        );
      } else {
        final token = body['token'];
        if (token is! String || token.isEmpty || token.length > 4096) {
          throw const ApiFailure(400, 'invalid_evidence');
        }
        result = await fulfillment!.play(
          verifier: play!,
          owner: user.id,
          intent: body['intent'] as String,
          token: token,
        );
      }
      return result;
    }
    throw const ApiFailure(404, 'not_found');
  }

  Future<Object?> callback(
    String method,
    Uri uri,
    Map<String, Object?> body,
    String? authorization, {
    String? rawSsvQuery,
  }) async {
    if (uri.path == '/v1/providers/google/rtdn' && method == 'POST') {
      if (push == null ||
          play == null ||
          fulfillment == null ||
          subscription == null) {
        throw const ApiFailure(503, 'live_provider_disabled');
      }
      await push!.verify(authorization);
      if (uri.hasQuery ||
          body['subscription'] != subscription ||
          body['message'] is! Map) {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      final message = body['message'] as Map;
      final data = message['data'];
      if (data is! String ||
          data.length > 16384 ||
          message['messageId'] is! String) {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      final Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(base64Decode(data)));
      } catch (_) {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      if (decoded is! Map ||
          decoded['packageName'] != play!.packageName ||
          decoded['version'] != '1.0') {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      final one = decoded['oneTimeProductNotification'];
      final voided = decoded['voidedPurchaseNotification'];
      if ((one == null) == (voided == null) ||
          decoded.containsKey('subscriptionNotification') ||
          decoded.containsKey('testNotification')) {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      final notice = one ?? voided;
      if (notice is! Map ||
          notice['purchaseToken'] is! String ||
          (one != null &&
              (notice['sku'] != 'dev.harbor.credit25' ||
                  !{1, 2}.contains(notice['notificationType']))) ||
          (voided != null && notice['productType'] != 2)) {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      final token = notice['purchaseToken'] as String;
      if (token.isEmpty || token.length > 4096) {
        throw const ApiFailure(400, 'invalid_evidence');
      }
      final ref = Map<String, Object?>.from(
        await gateway.rpc('service_econ_play_reference', {
          'p_identity': contentChecksum('play/${play!.packageName}/$token'),
        }) as Map,
      );
      final state = Map<String, Object?>.from(
        await gateway.rpc('service_econ_provider_status', {
          'p_owner': ref['owner'],
          'p_intent': ref['intent'],
        }) as Map,
      )['state'];
      if (!{'reversed', 'review', 'canceled', 'rejected'}.contains(state)) {
        // Notification type never grants/reverses. Re-query the authoritative
        // provider and reuse exact fulfillment / reversal / review handling.
        await fulfillment!.resumePlay(
          verifier: play!,
          owner: ref['owner'] as String,
          intent: ref['intent'] as String,
        );
      }
      return {'accepted': true};
    }
    if (uri.path != '/v1/providers/admob/ssv' || method != 'GET') {
      throw const ApiFailure(404, 'not_found');
    }
    if (rewarded == null || fulfillment == null) {
      throw const ApiFailure(503, 'live_provider_disabled');
    }
    // dart:io normalizes percent-encoded unreserved characters and escape
    // casing in HttpRequest.uri. Never pretend that normalized data is the
    // signed wire query. The HTTPS ingress must forward the untouched query;
    // even a forged header cannot bypass signature/nonce/ledger validation.
    if (rawSsvQuery == null) {
      throw const ApiFailure(503, 'raw_ssv_query_required');
    }
    if (rawSsvQuery.length > 8192 ||
        Uri.parse('https://callback.invalid/?$rawSsvQuery').query !=
            uri.query) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    await fulfillment!.rewarded(rewarded!, rawSsvQuery);
    // Provider receives no owner, nonce, receipt or account balance.
    return {'accepted': true};
  }
}
