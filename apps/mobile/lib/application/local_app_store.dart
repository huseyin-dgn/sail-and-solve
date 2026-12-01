/// Only this application's non-sensitive profile and preferences are stored.
abstract interface class LocalAppStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> remove();
}
