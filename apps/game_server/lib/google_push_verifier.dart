import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:http/http.dart' as http;

import 'provider_verification.dart';
import 'supabase_gateway.dart';

/// Google-signed Pub/Sub OIDC; this is NOT a Supabase user JWT. Keys come only
/// from Google's fixed HTTPS endpoint. Client-supplied jku/x5u are never used.
final class GooglePushVerifier {
  GooglePushVerifier(
    this.client, {
    required this.audience,
    required this.email,
  });
  final http.Client client;
  final String audience, email;
  Map<String, String> _certs = {};
  DateTime? _loaded;
  Future<void>? _loading;
  Future<void> _load() async {
    final value = await boundedProviderJson(
      client,
      http.Request(
        'GET',
        Uri.parse('https://www.googleapis.com/oauth2/v1/certs'),
      ),
    );
    if (value.isEmpty ||
        value.length > 16 ||
        value.values.any((v) => v is! String)) {
      throw const ApiFailure(503, 'provider_unavailable');
    }
    _certs = value.cast<String, String>();
    _loaded = DateTime.now().toUtc();
  }

  Future<void> verify(String? authorization) async {
    try {
      if (audience.isEmpty ||
          email.isEmpty ||
          authorization == null ||
          !authorization.startsWith('Bearer ') ||
          authorization.length > 16384) {
        throw const FormatException();
      }
      final token = authorization.substring(7), parts = token.split('.');
      if (parts.length != 3) throw const FormatException();
      final header = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[0]))),
      );
      if (header is! Map ||
          header['alg'] != 'RS256' ||
          header['kid'] is! String ||
          header.containsKey('jku') ||
          header.containsKey('x5u') ||
          header.containsKey('crit')) {
        throw const FormatException();
      }
      if (_loaded == null ||
          DateTime.now().toUtc().difference(_loaded!) >
              const Duration(minutes: 15)) {
        final work = _loading ??= _load();
        try {
          await work;
        } finally {
          _loading = null;
        }
      }
      final pem = _certs[header['kid']];
      if (pem == null) throw const FormatException();
      final jwt = JWT.verify(
        token,
        RSAPublicKey.cert(pem),
        audience: Audience.one(audience),
      );
      final p = jwt.payload;
      final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      if (p is! Map ||
          !{
            'https://accounts.google.com',
            'accounts.google.com',
          }.contains(p['iss']) ||
          p['aud'] != audience ||
          p['email'] != email ||
          p['email_verified'] != true ||
          p['sub'] is! String ||
          (p['sub'] as String).isEmpty ||
          p['iat'] is! int ||
          p['exp'] is! int ||
          (p['iat'] as int) > now + 30 ||
          (p['iat'] as int) < now - 3630 ||
          (p['exp'] as int) <= now ||
          (p['exp'] as int) - (p['iat'] as int) > 3630) {
        throw const FormatException();
      }
    } catch (_) {
      throw const ApiFailure(401, 'invalid_provider_auth');
    }
  }
}
