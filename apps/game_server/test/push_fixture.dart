import 'dart:convert';

import 'package:basic_utils/basic_utils.dart' as crypto;
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:game_server/google_push_verifier.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Generated test root is returned only by an explicit mock HTTP transport.
/// No fixed private key, public callback or runtime trust override is installed.
final class PushFixture {
  PushFixture() {
    final pair = crypto.CryptoUtils.generateRSAKeyPair();
    final private = pair.privateKey as crypto.RSAPrivateKey;
    final public = pair.publicKey as crypto.RSAPublicKey;
    key = RSAPrivateKey(crypto.CryptoUtils.encodeRSAPrivateKeyToPem(private));
    cert = crypto.X509Utils.generateSelfSignedCertificate(
      private,
      crypto.X509Utils.generateRsaCsrPem(
        {'CN': 'local-test-only'},
        private,
        public,
      ),
      1,
    );
    client = MockClient((request) async {
      if (request.url.toString() !=
          'https://www.googleapis.com/oauth2/v1/certs') {
        throw StateError('Unexpected trust URL');
      }
      requests++;
      return http.Response(jsonEncode({'fixture-key': cert}), 200);
    });
  }
  static const audience =
      'https://api.example.invalid/v1/providers/google/rtdn';
  static const email = 'fixture@project.iam.gserviceaccount.com';
  late final RSAPrivateKey key;
  late final String cert;
  late final http.Client client;
  int requests = 0;
  GooglePushVerifier verifier() =>
      GooglePushVerifier(client, audience: audience, email: email);
  String token({
    Map<String, Object?> claims = const {},
    String kid = 'fixture-key',
    JWTAlgorithm? algorithm,
  }) {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final jwt = JWT(
      {
        'iss': 'https://accounts.google.com',
        'aud': audience,
        'sub': '123456789',
        'email': email,
        'email_verified': true,
        'iat': now,
        'exp': now + 3600,
        ...claims,
      },
      header: {'kid': kid},
    );
    return jwt.sign(
      key,
      algorithm: algorithm ?? JWTAlgorithm.RS256,
      noIssueAt: true,
    );
  }
}
