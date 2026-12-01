// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../application/app_session.dart';
import '../infrastructure/unavailable_auth_service.dart';
import 'screens/auth_screen.dart';
import 'screens/menu_screens.dart';
import 'screens/onboarding_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/components.dart';
import 'widgets/harbor_illustration.dart';

class SailAndSolveApp extends StatefulWidget {
  const SailAndSolveApp({super.key});
  @override
  State<SailAndSolveApp> createState() => _SailAndSolveAppState();
}

class _SailAndSolveAppState extends State<SailAndSolveApp> {
  final _session = AppSession();
  final _navigator = GlobalKey<NavigatorState>();
  final _auth = const UnavailableAuthService();

  void _startGuest() {
    _session.startGuest();
    _navigator.currentState!.pushNamedAndRemoveUntil('/menu', (_) => false);
  }

  void _endGuest() {
    _session.endGuest();
    _navigator.currentState!.pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sail & Solve',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    navigatorKey: _navigator,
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
        '/onboarding' => const OnboardingScreen(),
        _ => WelcomeScreen(onGuest: _startGuest),
      };
      return PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            MediaQuery.disableAnimationsOf(context)
            ? child
            : FadeTransition(opacity: animation, child: child),
      );
    },
  );
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({required this.onGuest, super.key});
  final VoidCallback onGuest;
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
                      onPressed: widget.onGuest,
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
