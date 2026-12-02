// Direct debug entry point for visual QA; the normal app reaches this screen via
// guest menu -> Journey -> chapter selection. No progression or account is seeded.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'presentation/app.dart';
import 'presentation/localization.dart';
import 'presentation/prototype/harbor_prototype_screen.dart';
import 'presentation/theme/app_theme.dart';

void main() => runApp(
  MaterialApp(
    title: 'Sail & Solve - Harbor prototype',
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const HarborPrototypeScreen(),
    routes: {'/menu': (_) => const SailAndSolveApp()},
  ),
);
