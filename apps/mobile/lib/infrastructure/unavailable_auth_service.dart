import '../application/auth_service.dart';

class UnavailableAuthService implements AuthService {
  const UnavailableAuthService();
  @override
  bool get isAvailable => false;
  @override
  Future<void> signIn(String email, String password) async =>
      throw UnsupportedError('Hesap servisi henüz bağlı değil.');
  @override
  Future<void> register(String name, String email, String password) async =>
      throw UnsupportedError('Hesap servisi henüz bağlı değil.');
  @override
  Future<void> resetPassword(String email) async =>
      throw UnsupportedError('E-posta gönderimi henüz bağlı değil.');
}
