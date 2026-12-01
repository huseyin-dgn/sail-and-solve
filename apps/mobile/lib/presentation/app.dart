// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../application/app_session.dart';
import '../application/local_app_store.dart';
import '../infrastructure/shared_preferences_app_store.dart';
import '../infrastructure/unavailable_auth_service.dart';
import 'app_scope.dart';
import 'screens/account_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/menu_screens.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/components.dart';
import 'widgets/harbor_illustration.dart';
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
        home: AppScreen(
          back: false,
          child: Column(
            children: [
              const GameBrand(),
              if (!_loadFailed)
                const LoadingIndicator()
              else ...[
                const Text(
                  'Yerel veriler okunamadı. Kayıtlar korunuyor; lütfen tekrar deneyin.',
                ),
                const SizedBox(height: 20),
                PrimaryButton(label: 'Tekrar dene', onPressed: _load),
              ],
            ],
          ),
        ),
      );
    return AppScope(
      session: _session,
      child: MaterialApp(
        key: const ValueKey('ready'),
        title: 'Sail & Solve',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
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
            '/profile' when _session.isGuest => const ProfileScreen(),
            '/avatars' when _session.isGuest => const AvatarSelectionScreen(),
            '/settings' when _session.isGuest => SettingsScreen(
              onClearAll: _clearAll,
            ),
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
    );
  }
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({required this.onGuest, super.key});
  final Future<void> Function() onGuest;
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    // Show the opening brand for the first frame, with no artificial delay.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => AppScreen(
    back: false,
    child: Column(
      children: [
        const GameBrand(),
        const HarborIllustration(height: 210),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          child: !_ready
              ? const SizedBox.shrink()
              : Column(
                  children: [
                    Text(
                      'Liman seni bekliyor.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          Navigator.pushNamed(context, '/onboarding'),
                      icon: const Icon(Icons.explore_outlined, size: 19),
                      label: const Text('Limanı keşfet'),
                    ),
                    const SizedBox(height: 8),
                    PrimaryButton(
                      label: 'Misafir olarak devam et',
                      icon: Icons.play_arrow_rounded,
                      onPressed: () => runLocalAction(context, widget.onGuest),
                    ),
                    const SizedBox(height: 12),
                    SecondaryButton(
                      label: 'Giriş yap',
                      onPressed: () => Navigator.pushNamed(context, '/login'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, '/register'),
                      child: const Text('Hesap oluştur'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Hesap işlemleri henüz kullanılamıyor.\nMisafir olarak keşfetmeye başlayabilirsin.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
        ),
      ],
    ),
  );
}
