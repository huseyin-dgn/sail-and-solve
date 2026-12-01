import 'package:shared_preferences/shared_preferences.dart';

import '../application/local_app_store.dart';

class SharedPreferencesAppStore implements LocalAppStore {
  SharedPreferencesAppStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();
  static const key = 'sail_and_solve.app.v1';
  final SharedPreferencesAsync _preferences;
  @override
  Future<String?> read() async {
    try {
      return await _preferences.getString(key);
    } on TypeError {
      return null; // An incorrectly typed entry is treated as corrupt data.
    }
  }

  @override
  Future<void> write(String value) => _preferences.setString(key, value);
  @override
  Future<void> remove() => _preferences.remove(key);
}
