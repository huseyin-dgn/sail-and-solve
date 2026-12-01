import 'package:flutter/foundation.dart';

import 'form_rules.dart';
import 'local_app_data.dart';
import 'local_app_store.dart';

class AppSession extends ChangeNotifier {
  AppSession({required LocalAppStore store}) : _store = store;
  final LocalAppStore _store;
  LocalAppData _data = const LocalAppData();
  Future<void> _tail = Future.value();
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool get isGuest => _data.isGuest;
  PlayerProfile? get profile => _data.profile;
  AppPreferences get preferences => _data.preferences;
  bool get onboardingComplete => _data.onboardingComplete;

  Future<void> load() async {
    _data = LocalAppData.decode(await _store.read());
  }

  // Serialize mutations, calculate from the latest state, and publish only
  // after storage succeeds. Failed writes never claim a successful save.
  Future<void> _update(
    LocalAppData Function(LocalAppData) change, {
    bool remove = false,
  }) {
    final operation = _tail.then((_) async {
      final next = change(_data);
      if (remove) {
        await _store.remove();
      } else {
        await _store.write(next.encode());
      }
      _data = next;
      if (!_disposed) notifyListeners();
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<void> startGuest() => _update(
    (data) => data.copyWith(
      isGuest: true,
      profile: data.profile ?? PlayerProfile.create(),
    ),
  );
  Future<void> endGuest() => _update((data) => data.copyWith(isGuest: false));
  Future<void> updateName(String name) {
    if (FormRules.name(name) != null)
      throw ArgumentError('Geçersiz kullanıcı adı');
    return _update(
      (data) =>
          data.copyWith(profile: data.profile!.copyWith(name: name.trim())),
    );
  }

  Future<void> updateAvatar(PlayerAvatar avatar) => _update(
    (data) => data.copyWith(profile: data.profile!.copyWith(avatar: avatar)),
  );
  Future<void> updatePreferences(
    AppPreferences Function(AppPreferences) change,
  ) => _update((data) => data.copyWith(preferences: change(data.preferences)));
  Future<void> completeOnboarding() =>
      _update((data) => data.copyWith(onboardingComplete: true));
  Future<void> resetSettings() =>
      _update((data) => data.copyWith(preferences: const AppPreferences()));
  Future<void> resetProfile() => _update(
    (data) => LocalAppData(
      profile: data.isGuest ? PlayerProfile.create() : null,
      isGuest: data.isGuest,
      preferences: data.preferences,
      onboardingComplete: data.onboardingComplete,
    ),
  );
  Future<void> clearAll() => _update((_) => const LocalAppData(), remove: true);
}
