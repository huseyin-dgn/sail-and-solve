import 'package:shared_preferences/shared_preferences.dart';

import '../application/local_app_store.dart';

class SharedPreferencesAppStore implements LocalAppStore {
  SharedPreferencesAppStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();
  static const key = 'sail_and_solve.app.v1';
  final SharedPreferencesAsync _preferences;
  @override
  // Let type/read errors reach AppSession's write protection. Only a genuinely
  // absent key is a fresh installation; corrupt data must not be overwritten.
  Future<String?> read() => _preferences.getString(key);

  @override
  Future<void> write(String value) => _preferences.setString(key, value);
  @override
  Future<void> remove() => _preferences.remove(key);
}
