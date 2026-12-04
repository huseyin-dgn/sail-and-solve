import 'dart:convert';

import 'package:http/http.dart' as http;

final class ApiFailure implements Exception {
  const ApiFailure(this.status, this.code);
  final int status;
  final String code;
  @override
  String toString() => 'ApiFailure($status,$code)';
}

final class VerifiedUser {
  const VerifiedUser(this.id, this.session, {required this.ranked});
  final String id, session;
  final bool ranked;
}

final class SupabaseGateway {
  SupabaseGateway({
    required this.url,
    required this.publishableKey,
    required this.serviceKey,
    String? issuer,
    http.Client? client,
  }) : issuer = issuer ?? '$url/auth/v1',
       client = client ?? http.Client() {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https' &&
        ![
          '127.0.0.1',
          'localhost',
          'host.docker.internal',
          'kong',
          'supabase_kong_sail-solve-gc29',
        ].contains(uri.host)) {
      throw ArgumentError('TLS required outside isolated local runtime');
    }
  }
  final String url, publishableKey, serviceKey, issuer;
  final http.Client client;
  Future<VerifiedUser> authenticate(
    String? authorization, {
    bool ranked = false,
  }) async {
    if (authorization == null ||
        !authorization.startsWith('Bearer ') ||
        authorization.length > 8192) {
      throw const ApiFailure(401, 'authentication_required');
    }
    final token = authorization.substring(7);
    // GoTrue verifies the signature and subject against the actual Auth server.
    // Decode only AFTER that verification, to additionally constrain this API's
    // expected issuer/audience/expiry and session revocation contract.
    final response = await client
        .get(
          Uri.parse('$url/auth/v1/user'),
          headers: {'apikey': publishableKey, 'Authorization': authorization},
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200)
      throw const ApiFailure(401, 'invalid_session');
    try {
      final user = jsonDecode(response.body) as Map;
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      ) as Map;
      if (claims['iss'] != issuer ||
          claims['aud'] != 'authenticated' ||
          claims['sub'] != user['id'] ||
          claims['exp'] is! num ||
          (claims['exp'] as num) * 1000 <=
              DateTime.now().toUtc().millisecondsSinceEpoch ||
          claims['session_id'] is! String)
        throw const ApiFailure(401, 'invalid_claims');
      final active = await rpc('service_session_active', {
        'p_owner': user['id'],
        'p_session': claims['session_id'],
      });
      if (active != true) throw const ApiFailure(401, 'revoked_session');
      final eligible =
          user['is_anonymous'] != true && user['email_confirmed_at'] != null;
      if (ranked && !eligible)
        throw const ApiFailure(403, 'verified_account_required');
      return VerifiedUser(
        user['id'] as String,
        claims['session_id'] as String,
        ranked: eligible,
      );
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const ApiFailure(401, 'invalid_claims');
    }
  }

  Future<Object?> rpc(
    String name,
    Map<String, Object?> data, {
    String? token,
  }) async {
    final key = token == null ? serviceKey : publishableKey;
    final response = await client
        .post(
          Uri.parse('$url/rest/v1/rpc/$name'),
          headers: {
            'apikey': key,
            'Authorization': 'Bearer ${token ?? serviceKey}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode >= 400) {
      String message = 'database_rejected';
      try {
        message =
            (jsonDecode(response.body) as Map)['message'] as String? ?? message;
      } catch (_) {}
      const allowed = [
        'revision_conflict',
        'operation_conflict',
        'operation_limit',
        'rate_limited',
        'run_expired',
        'run_unavailable',
        'invalid_payload',
        'owner_mapping_conflict',
        'authentication_required',
        'verified_account_required',
        'product_unavailable',
        'intent_unavailable',
        'intent_expired',
        'insufficient_funds',
        'account_restricted',
        'fulfillment_capacity',
        'entitlement_unavailable',
        'provider_identity_used',
        'invalid_evidence',
        'balance_limit',
      ];
      final safe = allowed.firstWhere(
        (s) => message.contains(s),
        orElse: () => 'database_rejected',
      );
      throw ApiFailure(
        safe == 'rate_limited'
            ? 429
            : safe.endsWith('conflict')
            ? 409
            : 400,
        safe,
      );
    }
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }

  Future<void> deleteAccount(VerifiedUser user) async {
    if (await rpc('service_econ_deletion_check', {'p_owner': user.id}) !=
        true) {
      throw const ApiFailure(409, 'financial_retention_review');
    }
    final response = await client
        .delete(
          Uri.parse('$url/auth/v1/admin/users/${user.id}'),
          headers: {
            'apikey': serviceKey,
            'Authorization': 'Bearer $serviceKey',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode >= 400)
      throw const ApiFailure(503, 'deletion_retry_required');
  }

  void close() => client.close();
}
