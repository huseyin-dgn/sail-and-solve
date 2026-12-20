import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/application/app_session.dart';
import 'package:mobile/application/local_app_data.dart';
import 'package:mobile/infrastructure/shared_preferences_app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_store.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{'another.app.key': 'keep me'};
  @override
  Future<String?> getString(String key) async => values[key] as String?;
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

void main() {
  test(
    'All profile, preference and session fields survive a new controller',
    () async {
      final store = TestStore();
      final first = AppSession(store: store);
      await first.load();
      await first.startGuest();
      final id = first.profile!.id;
      await first.updateName('  Deniz  ');
      await first.updateAvatar(PlayerAvatar.compass);
      await first.updatePreferences(
        (_) => const AppPreferences(
          music: false,
          musicVolume: .25,
          effects: false,
          effectsVolume: .4,
          vibration: false,
          reduceAnimations: true,
          language: AppLanguage.english,
        ),
      );
      await first.completeOnboarding();
      first.dispose();
      final second = AppSession(store: store);
      await second.load();
      expect(second.isGuest, isTrue);
      expect(second.profile!.id, id);
      expect(second.profile!.name, 'Deniz');
      expect(second.profile!.avatar, PlayerAvatar.compass);
      expect(
        second.preferences.toJson(),
        const AppPreferences(
          music: false,
          musicVolume: .25,
          effects: false,
          effectsVolume: .4,
          vibration: false,
          reduceAnimations: true,
          language: AppLanguage.english,
        ).toJson(),
      );
      expect(second.onboardingComplete, isTrue);
      await second.endGuest();
      final third = AppSession(store: store);
      await third.load();
      expect(third.isGuest, isFalse);
      expect(third.profile!.id, id);
      expect(third.preferences.music, isFalse);
      await third.startGuest();
      expect(third.profile!.id, id);
      expect(third.profile!.name, 'Deniz');
      second.dispose();
      third.dispose();
    },
  );

  test('Settings, profile and full reset have separate effects', () async {
    final store = TestStore();
    final session = AppSession(store: store);
    await session.startGuest();
    final id = session.profile!.id;
    await session.updateName('Deniz');
    await session.completeOnboarding();
    await session.updatePreferences((p) => p.copyWith(music: false));
    await session.resetSettings();
    expect(session.preferences.toJson(), const AppPreferences().toJson());
    expect(session.profile!.id, id);
    expect(session.profile!.name, 'Deniz');
    expect(session.onboardingComplete, isTrue);
    await session.updatePreferences((p) => p.copyWith(vibration: false));
    await session.resetProfile();
    expect(session.profile!.id, isNot(id));
    expect(session.profile!.name, 'Kaptan');
    expect(session.preferences.vibration, isFalse);
    expect(session.isGuest, isTrue);
    expect(session.onboardingComplete, isTrue);
    await session.clearAll();
    expect(store.value, isNull);
    expect(session.profile, isNull);
    expect(session.isGuest, isFalse);
    expect(session.onboardingComplete, isFalse);
    expect(session.preferences.toJson(), const AppPreferences().toJson());
    session.dispose();
  });

  test('Corrupt or missing fields restore safe defaults', () {
    for (final raw in [
      null,
      '',
      '{bad',
      'null',
      '[]',
      '7',
      '{"version":99}',
      '{"version":1,"profile":[]}',
    ]) {
      final data = LocalAppData.decode(raw);
      expect(data.isGuest, isFalse);
      expect(data.profile, isNull);
      expect(data.preferences.musicVolume, .7);
    }
    final profile = PlayerProfile.create();
    final data = LocalAppData.decode(
      jsonEncode({
        'version': 1,
        'isGuest': true,
        'profile': {...profile.toJson(), 'name': 7, 'avatar': 'missing'},
        'preferences': {
          'music': 'true',
          'musicVolume': -1,
          'effectsVolume': 5,
          'language': 'unknown',
          'reduceAnimations': [],
        },
      }),
    );
    expect(data.isGuest, isTrue);
    expect(data.profile!.name, 'Kaptan');
    expect(data.profile!.avatar, PlayerAvatar.captain);
    expect(data.preferences.toJson(), const AppPreferences().toJson());
    expect(
      LocalAppData.decode('{"version":1,"isGuest":true,"profile":{"id":"bad"}}')
          .isGuest,
      isFalse,
    );
  });

  test(
    'Concurrent changes serialize; failed writes and removals preserve data',
    () async {
      final store = TestStore();
      final session = AppSession(store: store);
      await session.startGuest();
      await Future.wait([
        session.updateName('Deniz'),
        session.updateAvatar(PlayerAvatar.ship),
        session.updatePreferences((p) => p.copyWith(music: false)),
        session.updatePreferences((p) => p.copyWith(effects: false)),
      ]);
      expect(session.profile!.name, 'Deniz');
      expect(session.profile!.avatar, PlayerAvatar.ship);
      expect(session.preferences.music, isFalse);
      expect(session.preferences.effects, isFalse);
      final before = store.value;
      store.failWrite = true;
      await expectLater(session.updateName('Lost'), throwsStateError);
      await expectLater(session.clearAll(), throwsStateError);
      expect(session.profile!.name, 'Deniz');
      expect(store.value, before);
      store.failWrite = false;
      await session.updateName('Ada');
      expect(session.profile!.name, 'Ada');
      expect(() => session.updateName('a'), throwsArgumentError);
      session.dispose();
    },
  );

  test('Platform adapter reads/writes/removes only its owned key', () async {
    final prefs = _Preferences();
    final store = SharedPreferencesAppStore(preferences: prefs);
    await store.write('profile');
    expect(await store.read(), 'profile');
    expect(
      prefs.values.keys,
      containsAll(['another.app.key', SharedPreferencesAppStore.key]),
    );
    await store.remove();
    expect(prefs.values, {'another.app.key': 'keep me'});
    prefs.values[SharedPreferencesAppStore.key] = 123;
    await expectLater(store.read(), throwsA(isA<TypeError>()));
    expect(prefs.values[SharedPreferencesAppStore.key], 123);
  });

  test(
    'wrong-type platform data remains write protected until explicit clear',
    () async {
      final prefs = _Preferences();
      prefs.values[SharedPreferencesAppStore.key] = 123;
      final app = AppSession(
        store: SharedPreferencesAppStore(preferences: prefs),
      );
      addTearDown(app.dispose);
      await expectLater(app.load(), throwsA(isA<TypeError>()));
      await expectLater(app.startGuest(), throwsStateError);
      await expectLater(app.completeOnboarding(), throwsStateError);
      expect(prefs.values[SharedPreferencesAppStore.key], 123);
      expect(prefs.values['another.app.key'], 'keep me');
      await app.clearAll();
      expect(prefs.values, {'another.app.key': 'keep me'});
      await app.load();
      await app.startGuest();
      expect(app.isGuest, isTrue);
      expect(
        await SharedPreferencesAppStore(preferences: prefs).read(),
        isNotNull,
      );
    },
  );
}
