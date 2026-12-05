import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/infrastructure/secure_auth_storage.dart';
import 'package:mobile/infrastructure/supabase_account.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'journey_progress_test.dart' as proof;
import 'test_store.dart';

final class _FailWrite extends FlutterSecureStorage {
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw StateError('Protected storage unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('closure must first resolve owner-bound local paid operations without erasing offline progress', () async {
    final app = await proof.owner(TestStore());
    addTearDown(app.dispose);
    final before = app.playerProgression.toJson();
    expect(app.hasPendingAccountOperations('account-a'), false);
    await app.updateOnlineLocal(
      (m) => {
        ...m,
        'iapPending': {
          'account-a': {'operation': 'fixture'},
        },
      },
      localOwner: app.journeyOwnerKey!,
      epoch: app.ownerEpoch,
    );
    expect(app.hasPendingAccountOperations('account-a'), true);
    expect(app.hasPendingAccountOperations('account-b'), false);
    expect(app.playerProgression.toJson(), before);
  });
  const key = 'sail.auth.localhost.54321', other = 'sail.auth.other.54321';
  final legacy = jsonEncode({
    'access_token': 'fixture-access',
    'refresh_token': 'fixture-refresh',
    'user': {'id': 'fixture-owner'},
  });
  test('legacy session moves only after verified protected write, keeping gameplay and other accounts intact', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      key: legacy,
      other: 'other-session',
      'sail_and_solve.app.v1': 'personal-save',
    });
    const storage = SecureAuthStorage(key);
    await storage.initialize();
    expect(await storage.accessToken(), legacy);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(key), false);
    expect(prefs.getString(other), 'other-session');
    expect(prefs.getString('sail_and_solve.app.v1'), 'personal-save');
    await storage.initialize();
    expect(await storage.accessToken(), legacy);
    await storage.removePersistedSession();
    expect(await storage.hasAccessToken(), false);
  });
  test('existing protected session wins; corrupt legacy requires authentication without a plaintext fallback', () async {
    FlutterSecureStorage.setMockInitialValues({key: 'newer-session'});
    SharedPreferences.setMockInitialValues({key: legacy});
    await const SecureAuthStorage(key).initialize();
    expect(await const SecureAuthStorage(key).accessToken(), 'newer-session');
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({key: 'malformed'});
    await const SecureAuthStorage(key).initialize();
    expect(await const SecureAuthStorage(key).hasAccessToken(), false);
    expect((await SharedPreferences.getInstance()).containsKey(key), false);
  });
  test('failed protected write preserves migration input for retry and never returns plaintext as the active session', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({key: legacy});
    final storage = SecureAuthStorage(key, store: _FailWrite());
    await expectLater(storage.initialize(), throwsStateError);
    expect((await SharedPreferences.getInstance()).getString(key), legacy);
    expect(await storage.hasAccessToken(), false);
  });
  test('PKCE secrets use the protected backend namespace and can be removed independently', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final a = SecurePkceStorage('first'), b = SecurePkceStorage('second');
    await a.setItem(key: 'verifier', value: 'fixture-pkce');
    expect(await a.getItem(key: 'verifier'), 'fixture-pkce');
    expect(await b.getItem(key: 'verifier'), null);
    await a.removeItem(key: 'verifier');
    expect(await a.getItem(key: 'verifier'), null);
  });
  test('auth callbacks require the expected native target or exact web origin and PKCE query', () {
    final origin = Uri.parse('https://game.example.test/');
    expect(
      allowedAuthCallback(
        Uri.parse('io.sailandsolve://auth-callback?code=fixture'),
        web: false,
        origin: origin,
      ),
      true,
    );
    expect(
      allowedAuthCallback(
        Uri.parse('evil://auth-callback?code=fixture'),
        web: false,
        origin: origin,
      ),
      false,
    );
    expect(
      allowedAuthCallback(
        Uri.parse('https://game.example.test/?code=fixture'),
        web: true,
        origin: origin,
      ),
      true,
    );
    for (final bad in [
      'https://evil.example.test/?code=fixture',
      'http://game.example.test/?code=fixture',
      'https://game.example.test/?code=a&code=b',
      'https://game.example.test/#access_token=fixture',
    ]) {
      expect(
        allowedAuthCallback(Uri.parse(bad), web: true, origin: origin),
        false,
      );
    }
  });
}
