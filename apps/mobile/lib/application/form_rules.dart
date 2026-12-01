abstract final class FormRules {
  static String? name(String? value) => (value?.trim().length ?? 0) < 2
      ? 'En az 2 karakterlik bir kullanıcı adı yazın.'
      : null;
  static String? email(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Geçerli bir e-posta adresi yazın.';
  static String? password(String? value) =>
      (value?.length ?? 0) < 8 ? 'Şifre en az 8 karakter olmalı.' : null;
  static String? confirmation(String? value, String password) =>
      value == password ? null : 'Şifreler eşleşmiyor.';
}
