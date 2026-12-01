abstract final class FormRules {
  static String? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.length < 2) return 'En az 2 karakterlik bir kullanıcı adı yazın.';
    if (name.runes.length > 24)
      return 'Kullanıcı adı en fazla 24 karakter olmalı.';
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(name))
      return 'Kullanıcı adında kontrol karakteri olamaz.';
    return null;
  }

  static String? email(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Geçerli bir e-posta adresi yazın.';
  static String? password(String? value) =>
      (value?.length ?? 0) < 8 ? 'Şifre en az 8 karakter olmalı.' : null;
  static String? confirmation(String? value, String password) =>
      value == password ? null : 'Şifreler eşleşmiyor.';
}
