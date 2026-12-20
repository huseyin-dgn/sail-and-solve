import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
// Keep the SDK compatibility export until the Material package migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../application/app_session.dart';
import '../application/audio_service.dart';
import '../application/auth_service.dart';
import '../application/cloud_sync.dart';
import '../application/endless_controller.dart';
import '../application/local_app_store.dart';
import '../application/notification_coordinator.dart';
import '../application/remote_config_controller.dart';
import '../development/physical_content_routing.dart';
import '../infrastructure/audio_gesture.dart';
import '../infrastructure/audioplayers_backend.dart';
import '../infrastructure/native_notifications.dart';
import '../infrastructure/remote_config_http.dart';
import '../infrastructure/shared_preferences_app_store.dart';
import '../infrastructure/supabase_account.dart';
import '../infrastructure/supabase_cloud.dart';
import '../infrastructure/unavailable_auth_service.dart';
import 'app_scope.dart';
import 'localization.dart';
import 'prototype/harbor_prototype_screen.dart';
import 'screens/account_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/beta_content_screen.dart';
import 'screens/cloud_save_screen.dart';
import 'screens/daily_missions_screen.dart';
import 'screens/endless_screens.dart';
import 'screens/info_screens.dart';
import 'screens/introduction_screen.dart';
import 'screens/journey_screens.dart';
import 'screens/menu_screens.dart';
import 'screens/mode_screens.dart';
import 'screens/notification_settings_screen.dart';
import 'screens/online_account_screen.dart';
import 'screens/player_statistics_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/ranked_screens.dart';
import 'screens/remote_content_screen.dart';
import 'screens/remote_status_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/store_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/components.dart';
import 'widgets/local_actions.dart';
import 'widgets/premium_ui.dart';
import 'widgets/welcome_landing.dart';

class SailAndSolveApp extends StatefulWidget {
  const SailAndSolveApp({this.store, this.splashMinimumDuration, super.key});
  final LocalAppStore? store;

  /// Injected stores normally have no decorative hold; real launch does.
  final Duration? splashMinimumDuration;
  @override
  State<SailAndSolveApp> createState() => _SailAndSolveAppState();
}

class _SailAndSolveAppState extends State<SailAndSolveApp>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AppSession _session;
  GameAudioService? _audio;
  void Function()? _removeAudioGestures;
  bool _loaded = false;
  bool _loadFailed = false;
  bool _localReady = false;
  bool _splashPresented = false;
  bool _splashStarted = false;
  Timer? _splashHold, _splashWatchdog, _splashExit;
  Timer? _splashFirstStage, _splashSecondStage;
  late final AnimationController _splashProgress;
  final _splashProbe = SplashPerformanceProbe();

  Duration get _minimumSplash =>
      widget.splashMinimumDuration ??
      (widget.store == null
          ? const Duration(milliseconds: 2500)
          : Duration.zero);
  final _navigator = GlobalKey<NavigatorState>();
  AuthService _auth = const UnavailableAuthService();
  SupabaseAccount? _account;
  CloudSync? _sync;
  NotificationCoordinator? _notifications;
  RemoteConfigHttp? _remoteHttp;
  RemoteConfigController? _remote;

  void _remoteChanged() {
    final config = _remote?.current;
    if (config != null) _session.setRemoteConfig(config);
  }

  @override
  void initState() {
    super.initState();
    _splashProbe.start();
    _splashPresented = _minimumSplash == Duration.zero;
    _splashProgress = AnimationController(
      vsync: this,
      duration: _minimumSplash,
      value: _splashPresented ? 1.0 : 0.0,
      animationBehavior: AnimationBehavior.preserve,
    );
    if (!_splashPresented) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _splashStarted || _splashPresented) return;
        // Missing/slow artwork cannot trap the player on the splash.
        _splashWatchdog = Timer(
          const Duration(milliseconds: 1500),
          () => _onSplashPresented(false),
        );
      });
    }
    WidgetsBinding.instance.addObserver(this);
    if (widget.store == null) _audio = GameAudioService(AudioplayersBackend());
    _removeAudioGestures = observeAudioGestures(() => _audio?.unlock());
    _session = AppSession(
      store: widget.store ?? SharedPreferencesAppStore(),
      audio: _audio,
    );
    if (widget.store == null) {
      _notifications = NotificationCoordinator(_session, NativeNotifications());
      final http = RemoteConfigHttp();
      if (http.configured) {
        _remoteHttp = http;
        _remote = RemoteConfigController(load: http.load)
          ..addListener(_remoteChanged);
      } else {
        http.close();
      }
    }
    _load();
    _session.addListener(_syncOwnerChanged);
    if (widget.store == null) _initializeOnline();
  }

  Future<void> _initializeOnline() async {
    try {
      final account = await SupabaseAccount.configured();
      if (!mounted) {
        account?.dispose();
        return;
      }
      setState(() {
        _account = account;
        _auth = account ?? const UnavailableAuthService();
      });
      account?.addListener(_syncOwnerChanged);
      _notifications?.attach(account);
      _syncOwnerChanged();
    } catch (_) {
      /* Online configuration/network cannot block local play. */
    }
  }

  void _syncOwnerChanged() {
    final account = _account, id = account?.identity?.id;
    if (id == null || _session.profile == null) {
      _sync?.dispose();
      _sync = null;
      return;
    }
    if (_sync?.owner == id) return;
    _sync?.dispose();
    _sync = CloudSync(
      app: _session,
      provider: SupabaseCloud(account!.client),
      owner: id,
      authorized: () => account.online && account.identity?.id == id,
      authEpoch: () => account.sessionEpoch,
    );
    if (account.online && _session.boundAccount == id) _sync!.sync();
  }

  void _onSplashPresented(bool artwork) {
    if (!mounted || _splashStarted || _splashPresented) return;
    _splashStarted = true;
    // Two discrete presentation milestones, not a per-frame animation.
    final micros = _minimumSplash.inMicroseconds;
    _splashFirstStage = Timer(Duration(microseconds: micros ~/ 3), () {
      if (mounted && !_loaded) _splashProgress.value = .33;
    });
    _splashSecondStage = Timer(Duration(microseconds: micros * 2 ~/ 3), () {
      if (mounted && !_loaded) _splashProgress.value = .66;
    });
    _splashWatchdog?.cancel();
    _splashProbe.mark(artwork ? 'artwork_frame' : 'artwork_fallback');
    _splashHold = Timer(_minimumSplash, () {
      if (!mounted) return;
      _splashPresented = true;
      _finishStartup();
    });
  }

  void _finishStartup() {
    if (!mounted || _loaded || !_localReady || !_splashPresented) return;
    if (_minimumSplash == Duration.zero) {
      _showReady();
      return;
    }
    // Hold the completed bar from its first rendered frame, not from
    // the asynchronous read callback. This also covers a late local read.
    if (_splashProgress.value == 1.0) return;
    _splashProgress.value = 1.0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _loaded || !_localReady || !_splashPresented) return;
      _splashExit ??= Timer(const Duration(milliseconds: 100), _showReady);
    });
  }

  void _showReady() {
    if (!mounted || _loaded || !_localReady || !_splashPresented) return;
    setState(() => _loaded = true);
    _splashProbe.mark('ready_state');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _splashProbe.readyFrame();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loadFailed = false;
      _localReady = false;
    });
    _splashProbe.mark('local_read_start');
    try {
      await _session.load();
      if (mounted) {
        _notifications?.loaded(true);
        setState(() => _localReady = true);
        _splashProbe.mark('local_read_complete');
        _finishStartup();
        _remote?.refresh();
      }
    } catch (_) {
      if (mounted) {
        _notifications?.loaded(false);
        setState(() => _loadFailed = true);
        _splashProbe.mark('local_read_failed');
      }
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
    _splashFirstStage?.cancel();
    _splashSecondStage?.cancel();
    _splashHold?.cancel();
    _splashWatchdog?.cancel();
    _splashExit?.cancel();
    _splashProgress.dispose();
    _splashProbe.dispose();
    _remote?.removeListener(_remoteChanged);
    _remote?.dispose();
    _remoteHttp?.close();
    _notifications?.dispose();
    _sync?.dispose();
    _session.removeListener(_syncOwnerChanged);
    _account?.removeListener(_syncOwnerChanged);
    _account?.dispose();
    _removeAudioGestures?.call();
    WidgetsBinding.instance.removeObserver(this);
    _audio?.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _audio?.background(state != AppLifecycleState.resumed);
    if (state == AppLifecycleState.resumed) _account?.refreshIdentity();
    if (state == AppLifecycleState.resumed) _sync?.sync();
    if (state == AppLifecycleState.resumed) _notifications?.refresh();
    if (state == AppLifecycleState.resumed) _remote?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded)
      return MaterialApp(
        key: const ValueKey('loading'),
        theme: PremiumTheme.data,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: resolveDeviceLocale,
        locale: _localReady
            ? preferredLocale(_session.preferences.language)
            : null,
        home: SplashScreen(
          key: const ValueKey('cinematic-splash'),
          localReady: _localReady,
          introProgress: _minimumSplash == Duration.zero
              ? null
              : _splashProgress,
          failed: _loadFailed,
          reduceAnimations:
              _localReady && _session.preferences.reduceAnimations,
          onRetry: _load,
          onArtworkPresented: _onSplashPresented,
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
              child: Listener(
                onPointerDown: (_) {
                  _audio?.unlock();
                  _audio?.play(AudioCue.button);
                },
                child: child!,
              ),
            );
          },
          onGenerateRoute: (settings) {
            _audio?.music(switch (settings.name) {
              '/journey/play' => MusicProfile.gameplay,
              '/endless/play' => MusicProfile.endless,
              '/journey' => MusicProfile.journey,
              '/' => MusicProfile.opening,
              _ => MusicProfile.menu,
            });
            final screen = switch (settings.name) {
              '/' when _session.introductionRequired => IntroductionScreen(
                onFinished: () =>
                    _navigator.currentState!.pushReplacementNamed('/'),
              ),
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
                      PhysicalContentRouting.campaign().levels
                          .where((l) => l.id.value == settings.arguments)
                          .firstOrNull
                          ?.id ??
                      EntityId('unavailable'),
                ),
              '/prototype' when kDebugMode && _session.isGuest =>
                const HarborPrototypeScreen(),
              '/help' => const HelpCenterScreen(),
              '/about' => const AboutScreen(),
              '/daily' when _session.isGuest => const DailyMissionsScreen(),
              '/online' => OnlineAccountScreen(account: _account),
              '/cloud' => CloudSaveScreen(sync: _sync),
              '/ranked' => RankedEntryScreen(account: _account),
              '/store' => StoreScreen(
                account: _account,
                endless: settings.arguments is EndlessController
                    ? settings.arguments as EndlessController
                    : null,
              ),
              '/beta' when _session.isGuest => const BetaContentScreen(),
              '/profile' when _session.isGuest => const ProfileScreen(),
              '/statistics' when _session.isGuest =>
                const PlayerStatisticsScreen(),
              '/avatars' when _session.isGuest => const AvatarSelectionScreen(),
              '/settings' => SettingsScreen(onClearAll: _clearAll),
              '/service-status' => RemoteStatusScreen(controller: _remote),
              '/remote-content' when _session.isGuest =>
                const RemoteContentScreen(),
              '/notifications' => NotificationSettingsScreen(
                service: _notifications,
              ),
              '/account' when _session.isGuest => AccountScreen(
                onLogout: _endGuest,
              ),
              _ =>
                _session.isGuest
                    ? MainMenu(onEndGuest: _endGuest)
                    : WelcomeScreen(onGuest: _startGuest),
            };
            final premium =
                screen is MainMenu ||
                screen is WelcomeScreen ||
                screen is SettingsScreen ||
                screen is ProfileScreen ||
                screen is AvatarSelectionScreen;
            return PageRouteBuilder<void>(
              settings: settings,
              transitionDuration: const Duration(milliseconds: 180),
              reverseTransitionDuration: const Duration(milliseconds: 180),
              pageBuilder: (context, animation, secondaryAnimation) => premium
                  ? Theme(data: PremiumTheme.data, child: screen)
                  : screen,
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
  Widget build(BuildContext context) => WelcomeLanding(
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
      const SizedBox(height: 10),
      SecondaryButton(
        label: context.l10n.signIn,
        icon: Icons.person_outline_rounded,
        onPressed: () => Navigator.pushNamed(context, '/login'),
      ),
      const SizedBox(height: 10),
      SecondaryButton(
        label: context.l10n.createAccount,
        icon: Icons.person_add_alt_1_rounded,
        onPressed: () => Navigator.pushNamed(context, '/register'),
      ),
    ],
  );
}
