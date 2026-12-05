import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final class SecureAuthStorage extends LocalStorage {
  const SecureAuthStorage(
    this.key, {
    this.store = const FlutterSecureStorage(),
  });
  final String key;
  final FlutterSecureStorage store;
  @override
  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final old = preferences.getString(key);
    if (old == null) return;
    // Existing protected state wins. Never overwrite a newer session with a
    // stale plaintext copy; delete only this backend's old persistence key.
    if (await store.read(key: key) != null) {
      await preferences.remove(key);
      return;
    }
    bool valid = false;
    try {
      if (utf8.encode(old).length <= 65536) {
        final value = jsonDecode(old);
        valid =
            value is Map &&
            value['access_token'] is String &&
            (value['access_token'] as String).isNotEmpty &&
            value['refresh_token'] is String &&
            (value['refresh_token'] as String).isNotEmpty &&
            value['user'] is Map &&
            (value['user'] as Map)['id'] is String;
      }
    } catch (_) {
      /* malformed legacy session requires normal authentication */
    }
    if (!valid) {
      await preferences.remove(key);
      return;
    }
    await store.write(key: key, value: old);
    if (await store.read(key: key) != old)
      throw StateError('Protected auth migration failed');
    await preferences.remove(key);
  }

  @override
  Future<bool> hasAccessToken() async => await store.containsKey(key: key);
  @override
  Future<String?> accessToken() => store.read(key: key);
  @override
  Future<void> persistSession(String persistSessionString) =>
      store.write(key: key, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => store.delete(key: key);
}

final class SecurePkceStorage extends GotrueAsyncStorage {
  SecurePkceStorage(this.namespace);
  final String namespace;
  static const storage = FlutterSecureStorage();
  @override
  Future<String?> getItem({required String key}) =>
      storage.read(key: '$namespace.pkce.$key');
  @override
  Future<void> setItem({required String key, required String value}) =>
      storage.write(key: '$namespace.pkce.$key', value: value);
  @override
  Future<void> removeItem({required String key}) =>
      storage.delete(key: '$namespace.pkce.$key');
}
