import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../application/auth_service.dart';
import '../application/online_account.dart';
import 'secure_auth_storage.dart';

final class SupabaseAccount extends ChangeNotifier implements AuthService {
  SupabaseAccount(this.client) {
    _subscription = client.auth.onAuthStateChange.listen(
      (event) {
        if (_activeIntent != null &&
            _activeIntent != _intent &&
            event.event != AuthChangeEvent.signedOut)
          return;
        if ([
          AuthChangeEvent.signedIn,
          AuthChangeEvent.signedOut,
          AuthChangeEvent.passwordRecovery,
        ].contains(event.event))
          sessionEpoch++;
        if (event.event == AuthChangeEvent.passwordRecovery) {
          phase = AccountPhase.recovery;
          notifyListeners();
        } else {
          unawaited(refreshIdentity());
        }
      },
      onError: (Object _) {
        phase = AccountPhase.failure;
        if (!_disposed) notifyListeners();
      },
    );
  }
  static Future<SupabaseAccount?> configured() async {
    const url = String.fromEnvironment('SUPABASE_URL'),
        key = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (url.isEmpty || key.isEmpty) return null;
    final uri = Uri.parse(url);
    if (uri.scheme != 'https' &&
        !['127.0.0.1', 'localhost', '10.0.2.2'].contains(uri.host)) {
      throw ArgumentError('HTTPS required');
    }
    await Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: FlutterAuthClientOptions(
        localStorage: kIsWeb
            ? SharedPreferencesLocalStorage(
                persistSessionKey: 'sail.auth.${uri.host}.${uri.port}',
              )
            : SecureAuthStorage('sail.auth.${uri.host}.${uri.port}'),
        authFlowType: AuthFlowType.pkce,
        autoRefreshToken: true,
        detectSessionInUriPredicate: (value) =>
            allowedAuthCallback(value, web: kIsWeb, origin: Uri.base),
        pkceAsyncStorage: kIsWeb
            ? null
            : SecurePkceStorage('sail.auth.${uri.host}.${uri.port}'),
      ),
    );
    final result = SupabaseAccount(Supabase.instance.client);
    await result.refreshIdentity();
    return result;
  }

  final SupabaseClient client;
  late final StreamSubscription<AuthState> _subscription;
  AccountPhase phase = AccountPhase.localGuest;
  AccountIdentity? identity;
  int epoch = 0;
  int sessionEpoch = 0;
  int _intent = 0;
  int? _activeIntent;
  Future<void> _authTail = Future.value();
  Future<void> _interactive(Future<void> Function() action) {
    final intent = ++_intent;
    final operation = _authTail.then((_) async {
      if (_disposed || intent != _intent)
        throw StateError('Stale account intent');
      _activeIntent = intent;
      try {
        await action();
        if (_disposed || intent != _intent) {
          await client.auth.signOut(scope: SignOutScope.local);
          throw StateError('Stale account intent');
        }
      } finally {
        _activeIntent = null;
      }
    });
    _authTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }

  bool _disposed = false;
  @override
  bool get isAvailable => !_disposed;
  bool get online => phase == AccountPhase.authenticated;
  String? get token => online ? client.auth.currentSession?.accessToken : null;
  Future<void> refreshIdentity() async {
    if (_activeIntent != null && _activeIntent != _intent) return;
    final serial = ++epoch, session = client.auth.currentSession;
    if (session == null) {
      identity = null;
      phase = AccountPhase.signedOut;
      if (!_disposed) notifyListeners();
      return;
    }
    phase = AccountPhase.loading;
    if (!_disposed) notifyListeners();
    try {
      final user = (await client.auth.getUser().timeout(
        const Duration(seconds: 8),
      )).user;
      if (_disposed ||
          serial != epoch ||
          client.auth.currentSession?.user.id != session.user.id)
        return;
      if (user == null) throw StateError('No verified identity');
      identity = AccountIdentity(
        user.id,
        anonymous: user.isAnonymous,
        confirmed: user.emailConfirmedAt != null,
      );
      phase = AccountPhase.authenticated;
    } on AuthException {
      if (_disposed || serial != epoch) return;
      identity = null;
      phase = AccountPhase.expired;
    } catch (_) {
      if (_disposed || serial != epoch) return;
      identity = AccountIdentity(
        session.user.id,
        anonymous: session.user.isAnonymous,
        confirmed: session.user.emailConfirmedAt != null,
      );
      phase = AccountPhase.cachedOffline;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> anonymous() => _interactive(() async {
    await client.auth.signInAnonymously();
    await refreshIdentity();
  });

  @override
  Future<void> signIn(String email, String password) => _interactive(() async {
    await client.auth.signInWithPassword(email: email, password: password);
    if (_activeIntent != _intent) return;
    await refreshIdentity();
  });

  @override
  Future<void> register(String name, String email, String password) =>
      _interactive(() async {
        await client.auth.signUp(
          email: email,
          password: password,
          data: {'display_name': name},
        );
        if (_activeIntent != _intent) return;
        phase = AccountPhase.confirmation;
        notifyListeners();
      });

  Future<void> linkEmail(String email, String password) => _interactive(
    () async {
      if (!online || identity?.anonymous != true)
        throw StateError('Anonymous session required');
      phase = AccountPhase.linking;
      notifyListeners();
      final owner = identity!.id;
      try {
        final response = await client.auth.updateUser(
          UserAttributes(email: email, password: password),
        );
        if (_activeIntent != _intent) return;
        if (response.user?.id != owner) throw StateError('Link changed owner');
        phase = AccountPhase.confirmation;
        notifyListeners();
      } catch (_) {
        await refreshIdentity();
        rethrow;
      }
    },
  );

  @override
  Future<void> resetPassword(String email) =>
      client.auth.resetPasswordForEmail(email);
  Future<void> updateRecoveredPassword(String password) =>
      _interactive(() async {
        if (phase != AccountPhase.recovery)
          throw StateError('Recovery session required');
        await client.auth.updateUser(UserAttributes(password: password));
        await refreshIdentity();
      });

  Future<void> signOut() async {
    ++_intent;
    ++epoch;
    ++sessionEpoch;
    identity = null;
    phase = AccountPhase.signedOut;
    notifyListeners();
    // Local logout remains possible offline; no local gameplay data is deleted.
    final operation = _authTail.then(
      (_) => client.auth.signOut(scope: SignOutScope.local),
    );
    _authTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    await operation;
  }

  @override
  void dispose() {
    _disposed = true;
    ++_intent;
    ++epoch;
    _subscription.cancel();
    super.dispose();
  }
}

bool allowedAuthCallback(Uri value, {required bool web, required Uri origin}) {
  if (value.userInfo.isNotEmpty ||
      value.fragment.isNotEmpty ||
      value.queryParametersAll.values.any((v) => v.length != 1) ||
      !(value.queryParameters.containsKey('code') ||
          value.queryParameters.containsKey('error')))
    return false;
  if (!web)
    return value.scheme == 'io.sailandsolve' &&
        value.host == 'auth-callback' &&
        (value.path.isEmpty || value.path == '/');
  return value.scheme == origin.scheme &&
      value.host == origin.host &&
      value.port == origin.port;
}
