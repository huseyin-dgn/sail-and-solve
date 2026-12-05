import 'dart:async';
import 'dart:convert';

import 'package:backend_contracts/backend_contracts.dart';
import 'package:flutter/widgets.dart';

import '../infrastructure/game_api_client.dart';
import '../infrastructure/native_notifications.dart';
import '../infrastructure/supabase_account.dart';
import 'app_session.dart';
import 'local_app_data.dart';
import 'online_account.dart';
import 'reminder_preferences.dart';

/// One device coordinator, not a polling job. Local preferences never leave
/// the device except quiet hours/language/offset for explicitly opted-in push.
final class NotificationCoordinator extends ChangeNotifier {
  NotificationCoordinator(
    this.app,
    this.platform, {
    DateTime Function()? clock,
    this.transportFactory,
  }) : clock = clock ?? DateTime.now {
    app.addListener(_appChanged);
  }
  final AppSession app;
  final NotificationPlatform platform;
  final DateTime Function() clock;
  final RankedTransport Function(SupabaseAccount)? transportFactory;
  SupabaseAccount? _account;
  StreamSubscription<String>? _tokenSub;
  Future<void> _tail = Future.value();
  bool _disposed = false,
      _loaded = false,
      _readable = false,
      _queued = false,
      _force = false,
      busy = false;
  String? _localSignature,
      _localInput,
      _remoteSignature,
      _activeMarker,
      _lastTokenHash,
      _offCheckedMarker;
  DateTime? _lastRegistered;
  String localStatus = 'off', remoteStatus = 'off';
  String? error;

  ReminderPreferences get prefs => app.preferences.reminders;
  String? get localMarker => app.isGuest && app.journeyOwnerKey != null
      ? contentChecksum(app.journeyOwnerKey!)
      : null;
  bool get localConsented =>
      localMarker != null && prefs.localOwner == localMarker;
  String get language => switch (app.preferences.language) {
    AppLanguage.turkish => 'tr',
    AppLanguage.english => 'en',
    AppLanguage.system =>
      WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'tr'
          ? 'tr'
          : 'en',
  };

  // Local fence only. Authorization always comes from verified server JWT and
  // live session, never from this locally decoded claim or its digest.
  String? get sessionMarker {
    final a = _account;
    if (a == null ||
        const {
          AccountPhase.signedOut,
          AccountPhase.expired,
          AccountPhase.recovery,
          AccountPhase.failure,
        }.contains(a.phase))
      return null;
    try {
      final session = a.client.auth.currentSession;
      if (session == null) return null;
      final pieces = session.accessToken.split('.');
      if (pieces.length != 3 || pieces[1].length > 16384) return null;
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(pieces[1]))),
      );
      final id = claims is Map ? claims['session_id'] : null;
      if (id is! String || !validUuid(id)) return null;
      return contentChecksum('${session.user.id}/$id');
    } catch (_) {
      return null;
    }
  }

  bool get remoteEligible =>
      platform.pushConfigured &&
      (transportFactory != null ||
          const String.fromEnvironment('GAME_API_URL').isNotEmpty) &&
      _account?.online == true &&
      _account?.identity?.rankedEligible == true &&
      sessionMarker != null &&
      _account?.client.auth.currentUser?.id == _account?.identity?.id;
  bool get remoteConsented =>
      sessionMarker != null && prefs.pushSession == sessionMarker;

  void loaded(bool readable) {
    _loaded = true;
    _readable = readable;
    refresh(force: true);
  }

  void attach(SupabaseAccount? account) {
    if (identical(account, _account)) return;
    _account?.removeListener(_accountChanged);
    _account = account;
    _account?.addListener(_accountChanged);
    _accountChanged();
  }

  void _accountChanged() {
    if (_disposed) return;
    if (!remoteConsented) remoteStatus = 'off';
    refresh();
    notifyListeners();
  }

  bool _unclaimed() {
    if (!_readable || !localConsented || !prefs.rewards) return false;
    try {
      return app.playerProgression.rewards.values.any((r) => !r.claimed);
    } catch (_) {
      return false;
    }
  }

  void _appChanged() {
    if (_disposed || !_loaded) return;
    // No I/O per gameplay mutation. Only the inputs relevant to notification
    // policy are compared; pending reward count/identity never leaves app.
    final signature = jsonEncode([
      prefs.toJson(),
      localMarker,
      _unclaimed(),
      language,
    ]);
    if (signature != _localInput) {
      _localInput = signature;
      refresh();
    }
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _tail.then((_) async {
      if (!_disposed) await action();
    });
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  void refresh({bool force = false}) {
    if (_disposed || !_loaded) return;
    _force = _force || force;
    if (_queued) return;
    _queued = true;
    unawaited(
      _enqueue(() async {
        _queued = false;
        final renew = _force;
        _force = false;
        try {
          await _syncLocal();
        } catch (_) {
          _localSignature = null;
          localStatus = 'unavailable';
        }
        try {
          await _syncRemote(force: renew);
        } catch (_) {
          remoteStatus = 'unavailable';
        }
        if (!_disposed) notifyListeners();
      }),
    );
  }

  Future<void> _syncLocal() async {
    if (!platform.supported) {
      localStatus = 'unsupported';
      return;
    }
    final p = prefs, marker = localMarker;
    final enabled = _readable && localConsented && (p.daily || p.rewards);
    final permission = enabled && await platform.permission(request: false);
    if (_disposed) return;
    if (marker != localMarker || p != prefs) {
      await platform.replaceReminders(const [], language);
      _localSignature = null;
      refresh();
      return;
    }
    final allowed = permission;
    final lang = language;
    final slots = allowed
        ? reminderPlan(p, clock(), hasUnclaimed: _unclaimed())
        : const <ReminderSlot>[];
    final signature = jsonEncode([
      localMarker,
      lang,
      allowed,
      for (final s in slots) [s.id, s.at.millisecondsSinceEpoch, s.kind.name],
    ]);
    if (_localSignature != signature) {
      await platform.replaceReminders(slots, lang);
      _localSignature = signature;
    }
    localStatus = enabled && !allowed
        ? 'permission_denied'
        : slots.isEmpty
        ? 'off'
        : 'scheduled';
  }

  Future<Map<String, Object?>> _request(
    SupabaseAccount account,
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final transport = transportFactory;
    if (transport != null)
      return transport(account).request(method, path, body: body);
    final api = GameApiClient(account);
    try {
      return await api.request(method, path, body: body);
    } finally {
      api.close();
    }
  }

  Future<void> _forgetNative() async {
    await _tokenSub?.cancel();
    _tokenSub = null;
    _remoteSignature = null;
    _lastRegistered = null;
    _lastTokenHash = null;
    // Keep a cleanup marker if the SDK deletion failed; a subsequent explicit
    // refresh/resume can attempt again, never in a background retry loop.
    await platform.deletePushToken();
    _activeMarker = null;
  }

  Future<void> _syncRemote({bool force = false}) async {
    if (!platform.pushConfigured || _account == null) {
      remoteStatus = 'unsupported';
      return;
    }
    final saved = prefs.pushSession;
    final current = sessionMarker;
    if (!_readable || saved == null || current != saved) {
      // Restored/reset preferences may have lost consent while this live Auth
      // session still has a leased server row. Reconcile OFF without touching
      // Firebase or asking permission; at most once per session/explicit force.
      if (_readable &&
          saved == null &&
          current != null &&
          remoteEligible &&
          _activeMarker == null &&
          (force || _offCheckedMarker != current)) {
        final account = _account!;
        _offCheckedMarker = current;
        try {
          final state = await _request(
            account,
            'POST',
            '/v1/push/device',
            body: {'action': 'disable'},
          );
          if (!_disposed &&
              identical(account, _account) &&
              sessionMarker == current) {
            if (state['registered'] != false)
              error = 'disable_pending';
            else if (error == 'disable_pending')
              error = null;
          }
        } catch (_) {
          if (!_disposed &&
              identical(account, _account) &&
              sessionMarker == current)
            error = 'disable_pending';
        }
      }
      if (saved != null || _activeMarker != null) {
        // Never delete a different account's server row with current credentials.
        // Existing session FK/lease independently fences the old registration.
        _activeMarker ??= saved;
        if (saved == null &&
            current != null &&
            _activeMarker == current &&
            remoteEligible) {
          try {
            await _request(
              _account!,
              'POST',
              '/v1/push/device',
              body: {'action': 'disable'},
            );
          } catch (_) {
            error = 'disable_pending';
          }
        }
        await _forgetNative();
        if (!_disposed &&
            _readable &&
            saved != null &&
            prefs.pushSession == saved) {
          await app.updatePreferences(
            (p) => p.copyWith(reminders: p.reminders.copyWith(clearPush: true)),
          );
        }
      }
      remoteStatus = error == 'disable_pending' ? 'disable_pending' : 'off';
      return;
    }
    if (!remoteEligible) {
      remoteStatus = 'offline';
      return;
    }
    if (_activeMarker != null && _activeMarker != saved) await _forgetNative();
    final account = _account!;
    final epoch = account.sessionEpoch;
    bool stillCurrent() =>
        !_disposed &&
        _readable &&
        identical(account, _account) &&
        account.sessionEpoch == epoch &&
        remoteEligible &&
        prefs.pushSession == saved &&
        sessionMarker == saved;
    if (!await platform.permission(request: false)) {
      if (!stillCurrent()) return;
      // OS revocation also revokes server opt-in where reachable.
      await _disableRemoteImpl();
      remoteStatus = 'permission_denied';
      return;
    }
    if (!stillCurrent()) return;
    final now = clock();
    final lang = language, offset = now.timeZoneOffset.inMinutes;
    final p = prefs;
    final signature = jsonEncode([
      saved,
      lang,
      offset,
      p.quietStart,
      p.quietEnd,
    ]);
    if (!force &&
        _remoteSignature == signature &&
        _lastRegistered != null &&
        now.difference(_lastRegistered!) >= Duration.zero &&
        now.difference(_lastRegistered!) < const Duration(hours: 12))
      return;
    final status = await _request(account, 'GET', '/v1/push');
    if (!stillCurrent()) return;
    if (status['available'] != true) {
      remoteStatus = 'unavailable';
      return;
    }
    _activeMarker = saved; // token may be generated even if a later step fails
    final token = await platform.pushToken();
    if (!stillCurrent()) {
      await _forgetNative();
      return;
    }
    _tokenSub ??= platform.tokenChanges.listen((token) {
      if (!_disposed &&
          contentChecksum(token) != _lastTokenHash &&
          remoteConsented)
        refresh(force: true);
    }, onError: (Object _) {});
    if (token == null) {
      remoteStatus = 'unavailable';
      return;
    }
    final result = await _request(
      account,
      'POST',
      '/v1/push/device',
      body: {
        'action': 'register',
        'token': token,
        'language': lang,
        'offset': offset,
        'quietStart': p.quietStart,
        'quietEnd': p.quietEnd,
      },
    );
    if (!stillCurrent()) {
      await _forgetNative();
      return;
    }
    if (result['registered'] != true || result['available'] != true)
      throw const OnlineFailure('push_unavailable');
    _remoteSignature = signature;
    _lastTokenHash = contentChecksum(token);
    _lastRegistered = now;
    remoteStatus = 'registered';
  }

  Future<void> _action(Future<void> Function() action) async {
    if (_disposed || busy || !_readable) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _enqueue(action);
    } on OnlineFailure catch (e) {
      error = e.code;
    } catch (_) {
      error = 'notification_unavailable';
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
        refresh();
      }
    }
  }

  Future<void> setLocal({bool? daily, bool? rewards}) => _action(() async {
    final marker = localMarker;
    if (marker == null || !platform.supported)
      throw const OnlineFailure('notification_unavailable');
    final enabling = daily == true || rewards == true;
    if (enabling && !await platform.permission(request: true))
      throw const OnlineFailure('permission_denied');
    if (_disposed || localMarker != marker) return;
    await app.updatePreferences((p) {
      final old = p.reminders.localOwner == marker
          ? p.reminders
          : p.reminders.copyWith(clearLocal: true);
      return p.copyWith(
        reminders: old.copyWith(
          daily: daily,
          rewards: rewards,
          localOwner: marker,
        ),
      );
    });
    await _syncLocal();
  });

  Future<void> setTimes({int? minute, int? quietStart, int? quietEnd}) =>
      _action(() async {
        if ([
          minute,
          quietStart,
          quietEnd,
        ].whereType<int>().any((v) => v < 0 || v >= 1440))
          return;
        await app.updatePreferences(
          (p) => p.copyWith(
            reminders: p.reminders.copyWith(
              minute: minute,
              quietStart: quietStart,
              quietEnd: quietEnd,
            ),
          ),
        );
        await _syncLocal();
      });

  Future<void> enableRemote() => _action(() async {
    if (!remoteEligible) throw const OnlineFailure('push_unavailable');
    if (_activeMarker != null && _activeMarker != sessionMarker)
      await _forgetNative();
    if (!remoteEligible) return;
    final account = _account!,
        marker = sessionMarker!,
        epoch = account.sessionEpoch;
    bool current() =>
        !_disposed &&
        identical(account, _account) &&
        remoteEligible &&
        sessionMarker == marker &&
        account.sessionEpoch == epoch;
    final state = await _request(account, 'GET', '/v1/push');
    if (!current()) return;
    if (state['available'] != true)
      throw const OnlineFailure('push_unavailable');
    if (!await platform.permission(request: true))
      throw const OnlineFailure('permission_denied');
    if (!current()) return;
    // Persist consent before sending registration: a lost ACK remains explicitly
    // authorized, not a hidden opt-in. The UI reports actual server confirmation.
    await app.updatePreferences(
      (p) => p.copyWith(reminders: p.reminders.copyWith(pushSession: marker)),
    );
    if (!current()) return;
    await _syncRemote(force: true);
  });

  Future<void> _disableRemoteImpl() async {
    final a = _account, marker = sessionMarker, saved = prefs.pushSession;
    final hadConsent = saved != null || _activeMarker != null;
    await app.updatePreferences(
      (p) => p.copyWith(reminders: p.reminders.copyWith(clearPush: true)),
    );
    if (_disposed) return;
    bool revoked = false;
    final attempted = a != null && remoteEligible && marker == sessionMarker;
    if (a != null && attempted) {
      try {
        final state = await _request(
          a,
          'POST',
          '/v1/push/device',
          body: {'action': 'disable'},
        );
        revoked = state['registered'] == false;
        if (revoked && marker == sessionMarker) _offCheckedMarker = marker;
      } catch (_) {
        /* local withdrawal still proceeds offline */
      }
    }
    if (hadConsent) {
      _activeMarker ??= saved;
      try {
        await _forgetNative();
      } catch (_) {
        revoked = false;
      }
    }
    remoteStatus = revoked || (!hadConsent && !attempted)
        ? 'off'
        : 'disable_pending';
    if (!revoked && (hadConsent || attempted)) error = 'disable_pending';
  }

  Future<void> disableRemote() => _action(_disableRemoteImpl);

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_appChanged);
    _account?.removeListener(_accountChanged);
    unawaited(_tokenSub?.cancel() ?? Future<void>.value());
    super.dispose();
  }
}
