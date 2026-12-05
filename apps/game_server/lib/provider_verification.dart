import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:basic_utils/basic_utils.dart';
import 'package:http/http.dart' as http;

import 'supabase_gateway.dart';

Future<Map<String, Object?>> boundedProviderJson(
  http.Client client,
  http.Request request,
) async {
  request.followRedirects = false;
  final r = await client.send(request).timeout(const Duration(seconds: 8));
  if (r.statusCode != 200) throw const ApiFailure(503, 'provider_unavailable');
  final bytes = <int>[];
  await for (final part in r.stream.timeout(const Duration(seconds: 8))) {
    if (bytes.length + part.length > 65536)
      throw const ApiFailure(400, 'invalid_evidence');
    bytes.addAll(part);
  }
  final value = jsonDecode(utf8.decode(bytes));
  if (value is! Map || !boundedJsonTree(value))
    throw const ApiFailure(400, 'invalid_evidence');
  return Map<String, Object?>.from(value);
}

abstract interface class SsvKeys {
  bool get fixture;
  Future<ECPublicKey?> key(String id);
}

final class GoogleSsvKeys implements SsvKeys {
  GoogleSsvKeys(this.client);
  final http.Client client;
  @override
  bool get fixture => false;
  final _keys = <String, ECPublicKey>{};
  DateTime? _loaded;
  Future<void>? _loading;
  Future<void> _load() async {
    final value = await boundedProviderJson(
      client,
      http.Request(
        'GET',
        Uri.parse('https://www.gstatic.com/admob/reward/verifier-keys.json'),
      ),
    );
    final entries = value['keys'];
    if (entries is! List || entries.isEmpty || entries.length > 16)
      throw const ApiFailure(503, 'provider_unavailable');
    final next = <String, ECPublicKey>{};
    for (final row in entries) {
      if (row is! Map || row['pem'] is! String || row['keyId'] is! int)
        throw const ApiFailure(400, 'invalid_evidence');
      next[row['keyId'].toString()] = CryptoUtils.ecPublicKeyFromPem(
        row['pem'] as String,
      );
    }
    _keys
      ..clear()
      ..addAll(next);
    _loaded = DateTime.now().toUtc();
  }

  @override
  Future<ECPublicKey?> key(String id) async {
    if (_loaded == null ||
        DateTime.now().toUtc().difference(_loaded!) >
            const Duration(hours: 1)) {
      final work = _loading ??= _load();
      try {
        await work;
      } finally {
        _loading = null;
      }
    }
    // Unknown keys fail closed; hourly refresh supports rotation without an
    // attacker causing an unbounded network fetch for every made-up key_id.
    return _keys[id];
  }
}

final class AdmobSsvVerifier {
  AdmobSsvVerifier({
    required this.keys,
    required this.adUnit,
    required this.fixtureMode,
  }) {
    if (keys.fixture != fixtureMode || (!fixtureMode && keys is! GoogleSsvKeys))
      throw StateError('SSV trust source mismatch');
  }
  final SsvKeys keys;
  final String adUnit;
  final bool fixtureMode;
  Future<Map<String, String>> verify(String rawQuery, {DateTime? now}) async {
    if (rawQuery.length > 8192) throw const ApiFailure(400, 'invalid_evidence');
    final match = RegExp(
      r'^(.+)&signature=([A-Za-z0-9_%=-]+)&key_id=([0-9]{1,16})$',
    ).firstMatch(rawQuery);
    if (match == null) throw const ApiFailure(400, 'invalid_evidence');
    final signed = match[1]!,
        uri = Uri.parse('https://callback.invalid/?$rawQuery');
    final all = uri.queryParametersAll;
    if (all.values.any((v) => v.length != 1) ||
        all.keys.any(
          (k) => !{
            'ad_network',
            'ad_unit',
            'custom_data',
            'reward_amount',
            'reward_item',
            'timestamp',
            'transaction_id',
            'user_id',
            'signature',
            'key_id',
          }.contains(k),
        ))
      throw const ApiFailure(400, 'invalid_evidence');
    final values = uri.queryParameters;
    final timestamp = int.tryParse(values['timestamp'] ?? ''),
        clock = (now ?? DateTime.now()).toUtc();
    if (timestamp == null ||
        timestamp > clock.millisecondsSinceEpoch + 5000 ||
        timestamp <
            clock
                .subtract(const Duration(minutes: 15))
                .millisecondsSinceEpoch ||
        values['ad_unit'] != adUnit ||
        values['reward_amount'] != '1' ||
        values['reward_item'] != 'coins' ||
        !validUuid(values['custom_data'] ?? '') ||
        (values['transaction_id']?.isEmpty ?? true) ||
        values['transaction_id']!.length > 512)
      throw const ApiFailure(400, 'invalid_evidence');
    try {
      final key = await keys.key(match[3]!);
      final bytes = base64Url.decode(
        base64Url.normalize(Uri.decodeComponent(match[2]!)),
      );
      final signature = CryptoUtils.ecSignatureFromDerBytes(bytes);
      if (key == null ||
          base64.encode(bytes) != CryptoUtils.ecSignatureToBase64(signature) ||
          !CryptoUtils.ecVerify(
            key,
            Uint8List.fromList(utf8.encode(signed)),
            signature,
            algorithm: 'SHA-256/ECDSA',
          ))
        throw const FormatException();
    } catch (_) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    return values;
  }
}

final class PlayEvidence {
  const PlayEvidence(this.identity, {required this.alreadyConsumed});
  final String identity;
  final bool alreadyConsumed;
}

/// Trusted server credential supplier only. The token is never client input.
/// Production router does not register this adapter until platform binding,
/// credential storage/reconciliation and legal readiness are available.
final class GooglePlayVerifier {
  GooglePlayVerifier({
    required this.client,
    required this.accessToken,
    required this.packageName,
    required this.testEnvironment,
  });
  final http.Client client;
  final Future<String> Function() accessToken;
  final String packageName;
  final bool testEnvironment;
  Future<PlayEvidence> verify({
    required String token,
    required String sku,
    required String accountBinding,
  }) async {
    if (token.isEmpty ||
        token.length > 4096 ||
        accountBinding.length > 64 ||
        accountBinding.isEmpty ||
        sku != 'dev.harbor.credit25')
      throw const ApiFailure(400, 'invalid_evidence');
    final u = Uri(
      scheme: 'https',
      host: 'androidpublisher.googleapis.com',
      pathSegments: [
        'androidpublisher',
        'v3',
        'applications',
        packageName,
        'purchases',
        'productsv2',
        'tokens',
        token,
      ],
    );
    final request = http.Request('GET', u)
      ..headers['Authorization'] = 'Bearer ${await accessToken()}';
    final result = await boundedProviderJson(client, request);
    final state = result['purchaseStateContext'];
    final lines = result['productLineItem'];
    if (state is! Map ||
        !{
          'PURCHASED',
          'CANCELLED',
          'PENDING',
        }.contains(state['purchaseState']) ||
        result['obfuscatedExternalAccountId'] != accountBinding ||
        (result['testPurchaseContext'] != null) != testEnvironment ||
        (testEnvironment &&
            (result['testPurchaseContext'] is! Map ||
                (result['testPurchaseContext'] as Map)['fopType'] != 'TEST')) ||
        lines is! List ||
        lines.length != 1)
      throw const ApiFailure(400, 'invalid_evidence');
    final item = lines.single;
    final offer = item is Map ? item['productOfferDetails'] : null;
    if (item is! Map ||
        item['productId'] != sku ||
        offer is! Map ||
        offer['quantity'] != 1 ||
        (offer['refundableQuantity'] != null &&
            !{0, 1}.contains(offer['refundableQuantity']))) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    // Only signal a lifecycle transition after checking account, SKU and
    // environment. For the single-unit SKU, zero refundable units means
    // there is no unrefunded unit left to fulfill.
    if (state['purchaseState'] == 'CANCELLED' ||
        (state['purchaseState'] == 'PURCHASED' &&
            offer['refundableQuantity'] == 0)) {
      throw const ApiFailure(400, 'provider_canceled');
    }
    if (state['purchaseState'] == 'PENDING') {
      throw const ApiFailure(409, 'provider_pending');
    }
    if (!{
      'CONSUMPTION_STATE_YET_TO_BE_CONSUMED',
      'CONSUMPTION_STATE_CONSUMED',
    }.contains(offer['consumptionState'])) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    return PlayEvidence(
      contentChecksum('play/$packageName/$token'),
      alreadyConsumed:
          offer['consumptionState'] == 'CONSUMPTION_STATE_CONSUMED',
    );
  }

  Future<void> consume({required String token, required String sku}) async {
    final request = http.Request(
      'POST',
      Uri(
        scheme: 'https',
        host: 'androidpublisher.googleapis.com',
        pathSegments: [
          'androidpublisher',
          'v3',
          'applications',
          packageName,
          'purchases',
          'products',
          sku,
          'tokens',
          '$token:consume',
        ],
      ),
    )..headers['Authorization'] = 'Bearer ${await accessToken()}';
    request.followRedirects = false;
    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 8));
    await response.stream.drain<void>().timeout(const Duration(seconds: 8));
    if (response.statusCode != 200 && response.statusCode != 204)
      throw const ApiFailure(503, 'finalization_retry');
  }
}

/// Fail-closed until a vetted Apple X.509/JWS verifier and real configured Apple
/// roots/appAccountToken association can be validated. Never decode-and-grant.
final class AppleVerificationUnavailable {
  Future<Never> verify(String signedTransaction) async =>
      throw const ApiFailure(503, 'apple_verification_unavailable');
}

/// RTDN/Apple notification envelope is not itself an entitlement. Unregistered
/// webhook routes stay closed until authenticated envelopes + re-verification.
abstract interface class VerifiedProviderNotifications {
  Future<void> reverifyAndReconcile(String authenticatedNotification);
}
