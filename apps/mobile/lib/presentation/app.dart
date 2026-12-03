// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../application/app_session.dart';
import '../application/local_app_store.dart';
import '../development/journey_campaign.dart';
import '../infrastructure/shared_preferences_app_store.dart';
import '../infrastructure/unavailable_auth_service.dart';
import 'app_scope.dart';
import 'localization.dart';
import 'prototype/harbor_prototype_screen.dart';
import 'screens/account_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/endless_screens.dart';
import 'screens/info_screens.dart';
import 'screens/journey_screens.dart';
import 'screens/menu_screens.dart';
import 'screens/mode_screens.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/components.dart';
import 'widgets/landing_scene.dart';
import 'widgets/local_actions.dart';

class SailAndSolveApp extends StatefulWidget {
  const SailAndSolveApp({this.store, super.key});
  final LocalAppStore? store;
  @override
  State<SailAndSolveApp> createState() => _SailAndSolveAppState();
}

class _SailAndSolveAppState extends State<SailAndSolveApp> {
  late final AppSession _session;
  bool _loaded = false;
  bool _loadFailed = false;
  final _navigator = GlobalKey<NavigatorState>();
  final _auth = const UnavailableAuthService();

  @override
  void initState() {
    super.initState();
    _session = AppSession(store: widget.store ?? SharedPreferencesAppStore());
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      await _session.load();
      if (mounted) setState(() => _loaded = true);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _startGuest() async {
    await _session.startGuest();
    if (mounted)
      _navigator.currentState!.pushNamedAndRemoveUntil('/menu', (_) => false);
  }

  Future<void> _endGuest() async {
    await _session.endGuest();
    if (mounted)
      _navigator.currentState!.pushNamedAndRemoveUntil('/', (_) => false);
  }

  Future<void> _clearAll() async {
    await _session.clearAll();
    if (mounted)
      _navigator.currentState!.pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded)
      return MaterialApp(
        key: const ValueKey('loading'),
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: resolveDeviceLocale,
        home: Builder(
          builder: (context) => AppScreen(
            back: false,
            child: Column(
              children: [
                const GameBrand(),
                if (!_loadFailed)
                  const LoadingIndicator()
                else ...[
                  Text(context.l10n.loadFailure),
                  const SizedBox(height: 20),
                  PrimaryButton(label: context.l10n.retry, onPressed: _load),
                ],
              ],
            ),
          ),
        ),
      );
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) => AppScope(
        session: _session,
        child: MaterialApp(
          key: const ValueKey('ready'),
          title: 'Sail & Solve',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: preferredLocale(_session.preferences.language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeListResolutionCallback: resolveDeviceLocale,
          navigatorKey: _navigator,
          initialRoute: '/',
          builder: (context, child) {
            final media = MediaQuery.of(context);
            final reduce = AppScope.of(context).preferences.reduceAnimations;
            return MediaQuery(
              data: media.copyWith(
                disableAnimations: media.disableAnimations || reduce,
              ),
              child: child!,
            );
          },
          onGenerateRoute: (settings) {
            final screen = switch (settings.name) {
              '/login' => AuthScreen(
                kind: AuthKind.login,
                service: _auth,
                onGuest: _startGuest,
              ),
              '/register' => AuthScreen(
                kind: AuthKind.register,
                service: _auth,
                onGuest: _startGuest,
              ),
              '/reset' => AuthScreen(
                kind: AuthKind.reset,
                service: _auth,
                onGuest: _startGuest,
              ),
              '/menu' when _session.isGuest => MainMenu(onEndGuest: _endGuest),
              '/modes' when _session.isGuest => const ModeSelectionScreen(),
              '/journey' when _session.isGuest => const ModeDetailScreen(
                journey: true,
              ),
              '/endless' when _session.isGuest => const ModeDetailScreen(
                journey: false,
              ),
              '/endless-run' when _session.isGuest =>
                const EndlessEntryScreen(),
              '/chapters' when _session.isGuest => const JourneyMapScreen(),
              '/journey-level'
                  when _session.isGuest && settings.arguments is String =>
                JourneyPlayScreen(
                  app: _session,
                  levelId:
                      JourneyDevelopmentCampaign.catalog.levels
                          .where((l) => l.id.value == settings.arguments)
                          .firstOrNull
                          ?.id ??
                      EntityId('unavailable'),
                ),
              '/prototype' when _session.isGuest =>
                const HarborPrototypeScreen(),
              '/help' => const HelpCenterScreen(),
              '/about' => const AboutScreen(),
              '/profile' when _session.isGuest => const ProfileScreen(),
              '/avatars' when _session.isGuest => const AvatarSelectionScreen(),
              '/settings' => SettingsScreen(onClearAll: _clearAll),
              '/account' when _session.isGuest => AccountScreen(
                onLogout: _endGuest,
              ),
              '/onboarding' => const OnboardingScreen(),
              _ =>
                _session.isGuest
                    ? MainMenu(onEndGuest: _endGuest)
                    : WelcomeScreen(onGuest: _startGuest),
            };
            return PageRouteBuilder<void>(
              settings: settings,
              transitionDuration: const Duration(milliseconds: 180),
              reverseTransitionDuration: const Duration(milliseconds: 180),
              pageBuilder: (context, animation, secondaryAnimation) => screen,
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) =>
                      MediaQuery.disableAnimationsOf(context)
                      ? child
                      : FadeTransition(opacity: animation, child: child),
            );
          },
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({required this.onGuest, super.key});
  final Future<void> Function() onGuest;

  @override
  Widget build(BuildContext context) => HarborLanding(
    welcome: true,
    header: AppIconButton(
      label: context.l10n.settings,
      icon: Icons.settings_rounded,
      onPressed: () => Navigator.pushNamed(context, '/settings'),
    ),
    controls: [
      PrimaryButton(
        label: context.l10n.continueGuest,
        icon: Icons.play_arrow_rounded,
        onPressed: () => runLocalAction(context, onGuest),
      ),
      const SizedBox(height: 14),
      SecondaryButton(
        label: context.l10n.signIn,
        icon: Icons.person_outline_rounded,
        onPressed: () => Navigator.pushNamed(context, '/login'),
      ),
      const SizedBox(height: 14),
      SecondaryButton(
        label: context.l10n.createAccount,
        icon: Icons.person_add_alt_1_rounded,
        onPressed: () => Navigator.pushNamed(context, '/register'),
      ),
      const SizedBox(height: 12),
      SecondaryButton(
        label: context.l10n.harborGuide,
        icon: Icons.explore_outlined,
        onPressed: () => Navigator.pushNamed(context, '/onboarding'),
      ),
      const SizedBox(height: 12),
      LandingNote(context.l10n.welcomeAccountNotice),
    ],
  );
}
