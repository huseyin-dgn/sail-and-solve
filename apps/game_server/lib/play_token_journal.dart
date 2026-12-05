import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:pointycastle/export.dart';

import 'supabase_gateway.dart';

/// Server-only authenticated encryption for exact provider token recovery.
/// The caller supplies a 32-byte secret from a server secret manager. There is
/// intentionally no default key, client configuration or runtime enable flag.
final class PlayTokenCipher {
  PlayTokenCipher({required this.keyId, required Uint8List key})
    : _key = Uint8List.fromList(key) {
    if (key.length != 32 || !RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(keyId)) {
      throw ArgumentError('Invalid journal encryption configuration');
    }
  }

  final String keyId;
  final Uint8List _key;
  final Random _random = Random.secure();

  Uint8List _aad(String owner, String intent, String identity) {
    if (!validUuid(owner) ||
        !validUuid(intent) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(identity)) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    return Uint8List.fromList(
      utf8.encode('sail/play-token/v1/$keyId/$owner/$intent/$identity'),
    );
  }

  GCMBlockCipher _cipher(bool encrypt, Uint8List nonce, Uint8List aad) =>
      GCMBlockCipher(AESEngine())
        ..init(encrypt, AEADParameters(KeyParameter(_key), 128, nonce, aad));

  Map<String, Object?> seal({
    required String owner,
    required String intent,
    required String identity,
    required String token,
  }) {
    final bytes = Uint8List.fromList(utf8.encode(token));
    if (token.isEmpty || token.length > 4096 || bytes.length > 16384) {
      throw const ApiFailure(400, 'invalid_evidence');
    }
    final nonce = Uint8List.fromList(
      List<int>.generate(12, (_) => _random.nextInt(256)),
    );
    final ciphertext = _cipher(
      true,
      nonce,
      _aad(owner, intent, identity),
    ).process(bytes);
    return {
      'version': 1,
      'keyId': keyId,
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(ciphertext),
    };
  }

  String open({
    required String owner,
    required String intent,
    required String identity,
    required Map<String, Object?> envelope,
  }) {
    try {
      if (envelope.length != 4 ||
          envelope['version'] != 1 ||
          envelope['keyId'] != keyId ||
          envelope['nonce'] is! String ||
          envelope['ciphertext'] is! String) {
        throw const FormatException();
      }
      final nonceText = envelope['nonce'] as String;
      final dataText = envelope['ciphertext'] as String;
      if (nonceText.length != 16 || dataText.length > 21868) {
        throw const FormatException();
      }
      final nonce = base64Decode(nonceText);
      final ciphertext = base64Decode(dataText);
      if (nonce.length != 12 ||
          ciphertext.length < 17 ||
          ciphertext.length > 16400) {
        throw const FormatException();
      }
      final plaintext = _cipher(
        false,
        nonce,
        _aad(owner, intent, identity),
      ).process(ciphertext);
      final token = utf8.decode(plaintext);
      if (token.isEmpty || token.length > 4096) throw const FormatException();
      return token;
    } catch (_) {
      // Never surface ciphertext, tokens, keys or low-level crypto errors.
      throw const ApiFailure(503, 'provider_recovery_unavailable');
    }
  }
}

/// A single immutable token binding per intent and a global unique identity.
/// Call remember only AFTER provider evidence has verified account/SKU/env.
/// Neither the raw token nor ciphertext is part of a client/cloud response.
final class PlayTokenJournal {
  PlayTokenJournal(
    this.gateway, {
    required this.cipher,
    Map<String, PlayTokenCipher> previous = const {},
  }) : _readers = Map.unmodifiable({...previous, cipher.keyId: cipher});

  /// Mount a server-only secret file read-only. New bindings use current;
  /// immutable old bindings retain their key ID and remain decryptable.
  /// Retiring a referenced key requires financial retention review, never a
  /// token/identity deletion or an implicit destructive rotation.
  factory PlayTokenJournal.fromKeyFile(SupabaseGateway gateway, String path) {
    try {
      final file = File(path);
      if (file.lengthSync() > 16384) throw const FormatException();
      final config = jsonDecode(file.readAsStringSync());
      if (config is! Map ||
          config.length != 2 ||
          config['current'] is! String ||
          config['keys'] is! Map) {
        throw const FormatException();
      }
      final keys = config['keys'] as Map;
      if (keys.isEmpty || keys.length > 16) throw const FormatException();
      final readers = <String, PlayTokenCipher>{};
      for (final entry in keys.entries) {
        if (entry.key is! String || entry.value is! String) {
          throw const FormatException();
        }
        readers[entry.key as String] = PlayTokenCipher(
          keyId: entry.key as String,
          key: base64Decode(entry.value as String),
        );
      }
      final current = readers[config['current']];
      if (current == null) throw const FormatException();
      return PlayTokenJournal(gateway, cipher: current, previous: readers);
    } catch (_) {
      throw StateError('Invalid server journal key configuration');
    }
  }

  final SupabaseGateway gateway;
  final PlayTokenCipher cipher;
  final Map<String, PlayTokenCipher> _readers;

  Future<void> remember({
    required String owner,
    required String intent,
    required String identity,
    required String token,
  }) async {
    final sealed = cipher.seal(
      owner: owner,
      intent: intent,
      identity: identity,
      token: token,
    );
    final result = await gateway.rpc('service_econ_play_bind', {
      'p_owner': owner,
      'p_intent': intent,
      'p_identity': identity,
      'p_sealed': sealed,
    });
    if (result != true) {
      throw const ApiFailure(503, 'provider_recovery_unavailable');
    }
  }

  Future<String> load({required String owner, required String intent}) async {
    final result = await gateway.rpc('service_econ_play_load', {
      'p_owner': owner,
      'p_intent': intent,
    });
    if (result is! Map ||
        result['identity'] is! String ||
        result['sealed'] is! Map) {
      throw const ApiFailure(503, 'provider_recovery_unavailable');
    }
    final envelope = Map<String, Object?>.from(result['sealed'] as Map);
    final reader = _readers[envelope['keyId']];
    if (reader == null) {
      throw const ApiFailure(503, 'provider_recovery_unavailable');
    }
    return reader.open(
      owner: owner,
      intent: intent,
      identity: result['identity'] as String,
      envelope: envelope,
    );
  }
}
