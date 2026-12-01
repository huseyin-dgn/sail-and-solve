enum FormIssue {
  nameTooShort,
  nameTooLong,
  nameControlCharacters,
  invalidEmail,
  shortPassword,
  passwordMismatch,
}

abstract final class FormRules {
  static FormIssue? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.length < 2) return FormIssue.nameTooShort;
    if (name.runes.length > 24) return FormIssue.nameTooLong;
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(name))
      return FormIssue.nameControlCharacters;
    return null;
  }

  static FormIssue? email(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
      ? null
      : FormIssue.invalidEmail;
  static FormIssue? password(String? value) =>
      (value?.length ?? 0) < 8 ? FormIssue.shortPassword : null;
  static FormIssue? confirmation(String? value, String password) =>
      value == password ? null : FormIssue.passwordMismatch;
}
