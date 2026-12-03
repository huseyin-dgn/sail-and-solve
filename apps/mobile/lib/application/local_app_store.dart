/// Stores non-sensitive local profile, preferences and completed Journey results; no live game snapshots.
abstract interface class LocalAppStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> remove();
}
