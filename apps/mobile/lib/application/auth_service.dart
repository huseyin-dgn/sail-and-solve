/// Account operations stay unavailable until a real provider is supplied.
abstract interface class AuthService {
  bool get isAvailable;
  Future<void> signIn(String email, String password);
  Future<void> register(String name, String email, String password);
  Future<void> resetPassword(String email);
}
