import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:game_server/play_token_journal.dart';
import 'package:game_server/supabase_gateway.dart';
import 'package:test/test.dart';

void main() {
  final owner = operationUuid();
  final intent = operationUuid();
  final identity = contentChecksum('test/fixture-token');
  final key = Uint8List.fromList(List<int>.generate(32, (i) => i));
  const token = 'fixture-token-not-a-real-purchase';

  PlayTokenCipher cipher() => PlayTokenCipher(keyId: 'unit-test', key: key);

  Map<String, Object?> seal(PlayTokenCipher c) =>
      c.seal(owner: owner, intent: intent, identity: identity, token: token);

  test('random nonce and restart with the same key recover exact token', () {
    final c = cipher();
    final a = seal(c), b = seal(c);
    expect(a['nonce'], isNot(b['nonce']));
    expect(a.toString(), isNot(contains(token)));
    expect(
      cipher().open(
        owner: owner,
        intent: intent,
        identity: identity,
        envelope: a,
      ),
      token,
    );
  });

  test('authenticated ciphertext rejects tampering and owner/intent/identity substitution', () {
    final c = cipher();
    final original = seal(c);
    final text = original['ciphertext'] as String;
    final changed = '${text[0] == 'A' ? 'B' : 'A'}${text.substring(1)}';
    for (final entry in [
      (owner, intent, identity, {...original, 'ciphertext': changed}),
      (operationUuid(), intent, identity, original),
      (owner, operationUuid(), identity, original),
      (owner, intent, contentChecksum('different'), original),
      (owner, intent, identity, {...original, 'keyId': 'wrong'}),
      (owner, intent, identity, {...original, 'nonce': 'AAAAAAAAAAAAAAAA'}),
      (owner, intent, identity, {...original, 'version': 2}),
      (owner, intent, identity, {...original, 'extra': true}),
    ]) {
      expect(
        () => c.open(
          owner: entry.$1,
          intent: entry.$2,
          identity: entry.$3,
          envelope: entry.$4,
        ),
        throwsA(isA<ApiFailure>()),
      );
    }
    final wrong = PlayTokenCipher(keyId: 'unit-test', key: Uint8List(32));
    expect(
      () => wrong.open(
        owner: owner,
        intent: intent,
        identity: identity,
        envelope: original,
      ),
      throwsA(isA<ApiFailure>()),
    );
  });

  test('authentication tag corruption and malformed envelopes fail without leaking details', () {
    final c = cipher(), original = seal(cipher());
    final bytes = base64Decode(original['ciphertext'] as String);
    bytes[bytes.length - 1] ^= 1;
    for (final envelope in <Map<String, Object?>>[
      {...original, 'ciphertext': base64Encode(bytes)},
      {...original, 'ciphertext': 'not base64!'},
      {...original, 'ciphertext': 'AAAA'},
      {...original, 'nonce': 123},
    ]) {
      expect(
        () => c.open(
          owner: owner,
          intent: intent,
          identity: identity,
          envelope: envelope,
        ),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.code,
            'safe error',
            'provider_recovery_unavailable',
          ),
        ),
      );
    }
  });

  test(
    'server key file requires current key and exact 256-bit keys, no fallback',
    () {
      final dir = Directory.systemTemp.createTempSync('sail-key-contract-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/journal.json');
      final gateway = SupabaseGateway(
        url: 'http://127.0.0.1:1',
        publishableKey: '',
        serviceKey: '',
      );
      addTearDown(gateway.close);
      for (final value in [
        {
          'current': 'missing',
          'keys': {'old': base64Encode(key)},
        },
        {
          'current': 'old',
          'keys': {'old': base64Encode(Uint8List(31))},
        },
        {'current': 'old', 'keys': {}},
      ]) {
        file.writeAsStringSync(jsonEncode(value));
        expect(
          () => PlayTokenJournal.fromKeyFile(gateway, file.path),
          throwsStateError,
        );
      }
      file.writeAsStringSync(
        jsonEncode({
          'current': 'new',
          'keys': {
            'old': base64Encode(key),
            'new': base64Encode(Uint8List(32)),
          },
        }),
      );
      expect(
        PlayTokenJournal.fromKeyFile(gateway, file.path).cipher.keyId,
        'new',
      );
    },
  );

  test('invalid key length and oversized evidence rejected', () {
    expect(
      () => PlayTokenCipher(keyId: 'test', key: Uint8List(31)),
      throwsArgumentError,
    );
    expect(
      () => cipher().seal(
        owner: owner,
        intent: intent,
        identity: identity,
        token: List.filled(4097, 'x').join(),
      ),
      throwsA(isA<ApiFailure>()),
    );
  });
}
