import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:pointycastle/export.dart';

import 'supabase_gateway.dart';

bool validPushToken(String value) =>
    value.length >= 32 &&
    value.length <= 2048 &&
    RegExp(r'^[A-Za-z0-9:_-]+$').hasMatch(value);

/// Separate key and AAD namespace; never reuse the financial journal key.
final class PushTokenCipher {
  PushTokenCipher(Uint8List key) : _key = Uint8List.fromList(key) {
    if (key.length != 32) throw ArgumentError('Invalid push key');
  }
  factory PushTokenCipher.fromFile(String path) {
    try {
      final file = File(path);
      if (file.lengthSync() > 128) throw const FormatException();
      return PushTokenCipher(base64Decode(file.readAsStringSync().trim()));
    } catch (_) {
      throw StateError('Invalid server push key configuration');
    }
  }
  final Uint8List _key;
  final Random _random = Random.secure();

  GCMBlockCipher _gcm(
    bool encrypt,
    Uint8List nonce,
    String owner,
    String session,
    String hash,
  ) {
    if (!validUuid(owner) ||
        !validUuid(session) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) ||
        nonce.length != 12) {
      throw const FormatException();
    }
    return GCMBlockCipher(AESEngine())..init(
      encrypt,
      AEADParameters(
        KeyParameter(_key),
        128,
        nonce,
        Uint8List.fromList(
          utf8.encode('sail/push-token/v1/$owner/$session/$hash'),
        ),
      ),
    );
  }

  Map<String, Object?> seal(String owner, String session, String token) {
    if (!validPushToken(token)) throw const ApiFailure(400, 'invalid_payload');
    final nonce = Uint8List.fromList(
      List.generate(12, (_) => _random.nextInt(256)),
    );
    final hash = contentChecksum(token);
    final encrypted = _gcm(
      true,
      nonce,
      owner,
      session,
      hash,
    ).process(Uint8List.fromList(utf8.encode(token)));
    return {
      'version': 1,
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(encrypted),
    };
  }

  String open(
    String owner,
    String session,
    String hash,
    Map<String, Object?> envelope,
  ) {
    try {
      if (envelope.length != 3 ||
          envelope['version'] != 1 ||
          envelope['nonce'] is! String ||
          envelope['ciphertext'] is! String) {
        throw const FormatException();
      }
      final n = envelope['nonce'] as String,
          c = envelope['ciphertext'] as String;
      if (n.length != 16 || c.length > 2760) throw const FormatException();
      final nonce = base64Decode(n), encrypted = base64Decode(c);
      if (encrypted.length < 48 || encrypted.length > 2064)
        throw const FormatException();
      final token = utf8.decode(
        _gcm(false, nonce, owner, session, hash).process(encrypted),
      );
      if (!validPushToken(token) || contentChecksum(token) != hash)
        throw const FormatException();
      return token;
    } catch (_) {
      throw const ApiFailure(503, 'push_unavailable');
    }
  }
}
