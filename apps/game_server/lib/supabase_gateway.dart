import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:http/http.dart' as http;

import 'bounded_io.dart';

final class ApiFailure implements Exception {
  const ApiFailure(this.status, this.code);
  final int status;
  final String code;
  @override
  String toString() => 'ApiFailure($status,$code)';
}

final class VerifiedUser {
  const VerifiedUser(
    this.id,
    this.session, {
    required this.ranked,
    this.recentProof = false,
  });
  final String id, session;
  final bool ranked, recentProof;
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
    bool allowClosing = false,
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
    final response = await boundedHttp(
      client,
      'GET',
      Uri.parse('$url/auth/v1/user'),
      headers: {'apikey': publishableKey, 'Authorization': authorization},
    );
    if (response.statusCode != 200)
      throw const ApiFailure(401, 'invalid_session');
    try {
      final user = jsonDecode(response.body) as Map;
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      ) as Map;
      if (claims['iss'] != issuer ||
          claims['role'] != 'authenticated' ||
          claims['aud'] != 'authenticated' ||
          claims['sub'] != user['id'] ||
          claims['exp'] is! num ||
          (claims['exp'] as num) * 1000 <=
              DateTime.now().toUtc().millisecondsSinceEpoch ||
          claims['session_id'] is! String ||
          !validUuid(claims['session_id'] as String) ||
          user['id'] is! String ||
          !validUuid(user['id'] as String))
        throw const ApiFailure(401, 'invalid_claims');
      final active = await rpc('service_session_active', {
        'p_owner': user['id'],
        'p_session': claims['session_id'],
      });
      if (active != true) throw const ApiFailure(401, 'revoked_session');
      if (!allowClosing &&
          await rpc('service_account_access', {'p_owner': user['id']}) !=
              true) {
        throw const ApiFailure(403, 'account_closed');
      }
      final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      final amr = claims['amr'];
      final recent =
          amr is List &&
          amr.any(
            (v) =>
                v is Map &&
                {
                  'password',
                  'otp',
                  'totp',
                  'anonymous',
                }.contains(v['method']) &&
                v['timestamp'] is num &&
                (v['timestamp'] as num) >= now - 300 &&
                (v['timestamp'] as num) <= now + 5,
          );
      final eligible =
          user['is_anonymous'] != true && user['email_confirmed_at'] != null;
      if (ranked && !eligible)
        throw const ApiFailure(403, 'verified_account_required');
      return VerifiedUser(
        user['id'] as String,
        claims['session_id'] as String,
        ranked: eligible,
        recentProof: recent,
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
    final response = await boundedHttp(
      client,
      'POST',
      Uri.parse('$url/rest/v1/rpc/$name'),
      headers: {
        'apikey': key,
        'Authorization': 'Bearer ${token ?? serviceKey}',
        'Content-Type': 'application/json',
      },
      body: data,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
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
        'account_closed',
        'restore_quarantine',
        'financial_retention_review',
        'revoked_session',
        'social_unavailable',
        'push_unavailable',
        'config_paused',
        'admin_forbidden',
        'reauthentication_required',
      ];
      final safe = allowed.firstWhere(
        (s) => message.contains(s),
        orElse: () => 'database_rejected',
      );
      throw ApiFailure(
        safe == 'rate_limited'
            ? 429
            : safe == 'config_paused'
            ? 503
            : const {
                'admin_forbidden',
                'reauthentication_required',
              }.contains(safe)
            ? 403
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
    await closeAccount(user, operationUuid());
  }

  Future<Map<String, Object?>> closeAccount(
    VerifiedUser user,
    String operation,
  ) async {
    if (!user.recentProof)
      throw const ApiFailure(403, 'reauthentication_required');
    final status = Map<String, Object?>.from(
      await rpc('service_closure_request', {
        'p_owner': user.id,
        'p_operation': operation,
      }) as Map,
    );
    if (!{'ready', 'approved', 'closed'}.contains(status['state']))
      return status;
    return finishClosure(user.id);
  }

  /// Operator recovery after a durable request but lost Auth deletion ACK.
  Future<Map<String, Object?>> finishClosure(String owner) async {
    final status = Map<String, Object?>.from(
      await rpc('service_closure_status', {'p_owner': owner}) as Map,
    );
    if (status['state'] == 'closed') return status;
    if (!{'ready', 'approved'}.contains(status['state']))
      throw const ApiFailure(409, 'financial_retention_review');
    final response = await boundedHttp(
      client,
      'DELETE',
      Uri.parse('$url/auth/v1/admin/users/$owner'),
      headers: {'apikey': serviceKey, 'Authorization': 'Bearer $serviceKey'},
    );
    if (response.statusCode >= 400 && response.statusCode != 404)
      throw const ApiFailure(503, 'deletion_retry_required');
    return Map<String, Object?>.from(
      await rpc('service_closure_status', {'p_owner': owner}) as Map,
    );
  }

  void close() => client.close();
}
