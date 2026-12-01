import 'package:flutter/widgets.dart';

import '../application/form_rules.dart';
import '../application/local_app_data.dart';
import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

extension LocalizedContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension LocalizedValidation on AppLocalizations {
  String? formError(FormIssue? issue) => switch (issue) {
    null => null,
    FormIssue.nameTooShort => nameTooShort,
    FormIssue.nameTooLong => nameTooLong,
    FormIssue.nameControlCharacters => nameControlCharacters,
    FormIssue.invalidEmail => invalidEmail,
    FormIssue.shortPassword => shortPassword,
    FormIssue.passwordMismatch => passwordMismatch,
  };
}

Locale? preferredLocale(AppLanguage language) => switch (language) {
  AppLanguage.system => null,
  AppLanguage.turkish => const Locale('tr'),
  AppLanguage.english => const Locale('en'),
};

Locale resolveDeviceLocale(List<Locale>? locales, Iterable<Locale> supported) {
  for (final locale in locales ?? <Locale>[]) {
    if (locale.languageCode == 'tr' || locale.languageCode == 'en')
      return Locale(locale.languageCode);
  }
  return const Locale('en');
}
