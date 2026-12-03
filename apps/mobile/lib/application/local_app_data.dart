import 'dart:convert';
import 'dart:math';

import 'form_rules.dart';

enum PlayerAvatar {
  captain,
  sailor,
  anchor,
  ship,
  compass,
  lighthouse,
  container,
  crane,
}

enum AppLanguage { system, turkish, english }

class PlayerProfile {
  const PlayerProfile({
    required this.id,
    this.name = 'Kaptan',
    this.avatar = PlayerAvatar.captain,
  });
  factory PlayerProfile.create() {
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return PlayerProfile(id: id);
  }
  final String id;
  final String name;
  final PlayerAvatar avatar;
  PlayerProfile copyWith({String? name, PlayerAvatar? avatar}) => PlayerProfile(
    id: id,
    name: name ?? this.name,
    avatar: avatar ?? this.avatar,
  );
  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'avatar': avatar.name,
  };
  static PlayerProfile? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    if (id is! String || !RegExp(r'^[a-f0-9]{32}$').hasMatch(id)) return null;
    final name = value['name'];
    return PlayerProfile(
      id: id,
      name: name is String && FormRules.name(name) == null
          ? name.trim()
          : 'Kaptan',
      avatar:
          PlayerAvatar.values
              .where((a) => a.name == value['avatar'])
              .firstOrNull ??
          PlayerAvatar.captain,
    );
  }
}

class AppPreferences {
  const AppPreferences({
    this.music = true,
    this.musicVolume = .7,
    this.effects = true,
    this.effectsVolume = .7,
    this.vibration = true,
    this.reduceAnimations = false,
    this.language = AppLanguage.system,
  });
  final bool music;
  final double musicVolume;
  final bool effects;
  final double effectsVolume;
  final bool vibration;
  final bool reduceAnimations;
  final AppLanguage language;
  AppPreferences copyWith({
    bool? music,
    double? musicVolume,
    bool? effects,
    double? effectsVolume,
    bool? vibration,
    bool? reduceAnimations,
    AppLanguage? language,
  }) => AppPreferences(
    music: music ?? this.music,
    musicVolume: musicVolume ?? this.musicVolume,
    effects: effects ?? this.effects,
    effectsVolume: effectsVolume ?? this.effectsVolume,
    vibration: vibration ?? this.vibration,
    reduceAnimations: reduceAnimations ?? this.reduceAnimations,
    language: language ?? this.language,
  );
  Map<String, Object> toJson() => {
    'music': music,
    'musicVolume': musicVolume,
    'effects': effects,
    'effectsVolume': effectsVolume,
    'vibration': vibration,
    'reduceAnimations': reduceAnimations,
    'language': language.name,
  };
  factory AppPreferences.fromJson(Object? value) {
    final map = value is Map ? value : const {};
    bool flag(String key, bool fallback) =>
        map[key] is bool ? map[key] as bool : fallback;
    double volume(String key) {
      final v = map[key];
      return v is num && v.isFinite && v >= 0 && v <= 1 ? v.toDouble() : .7;
    }

    return AppPreferences(
      music: flag('music', true),
      musicVolume: volume('musicVolume'),
      effects: flag('effects', true),
      effectsVolume: volume('effectsVolume'),
      vibration: flag('vibration', true),
      reduceAnimations: flag('reduceAnimations', false),
      language:
          AppLanguage.values
              .where((l) => l.name == map['language'])
              .firstOrNull ??
          AppLanguage.system,
    );
  }
}

class LocalAppData {
  const LocalAppData({
    this.profile,
    this.isGuest = false,
    this.preferences = const AppPreferences(),
    this.onboardingComplete = false,
    this.journeyProfiles = const {},
    this.endlessProfiles = const {},
    this.extraFields = const {},
  });
  final PlayerProfile? profile;
  final bool isGuest;
  final AppPreferences preferences;
  final bool onboardingComplete;
  final Map<String, Object?> journeyProfiles;
  final Map<String, Object?> endlessProfiles;
  final Map<String, Object?> extraFields;
  LocalAppData copyWith({
    PlayerProfile? profile,
    bool? isGuest,
    AppPreferences? preferences,
    bool? onboardingComplete,
    Map<String, Object?>? journeyProfiles,
    Map<String, Object?>? endlessProfiles,
  }) => LocalAppData(
    profile: profile ?? this.profile,
    isGuest: isGuest ?? this.isGuest,
    preferences: preferences ?? this.preferences,
    onboardingComplete: onboardingComplete ?? this.onboardingComplete,
    journeyProfiles: journeyProfiles ?? this.journeyProfiles,
    endlessProfiles: endlessProfiles ?? this.endlessProfiles,
    extraFields: extraFields,
  );
  String encode() => jsonEncode({
    ...extraFields,
    'version': 1,
    'journeyProfiles': journeyProfiles,
    'endlessProfiles': endlessProfiles,
    'profile': profile?.toJson(),
    'isGuest': isGuest,
    'preferences': preferences.toJson(),
    'onboardingComplete': onboardingComplete,
  });
  factory LocalAppData.decode(String? raw) {
    if (raw == null) return const LocalAppData();
    try {
      final map = jsonDecode(raw);
      if (map is! Map || map['version'] != 1) return const LocalAppData();
      final profile = PlayerProfile.fromJson(map['profile']);
      return LocalAppData(
        extraFields: Map.unmodifiable({
          for (final e in map.entries)
            if (e.key is String &&
                !{
                  'version',
                  'profile',
                  'isGuest',
                  'preferences',
                  'onboardingComplete',
                  'journeyProfiles',
                  'endlessProfiles',
                }.contains(e.key))
              e.key as String: e.value,
        }),
        endlessProfiles: map['endlessProfiles'] is Map
            ? Map<String, Object?>.unmodifiable(
                Map<String, Object?>.from(map['endlessProfiles'] as Map),
              )
            : map['endlessProfiles'] == null
            ? const {}
            : Map.unmodifiable({'_unreadable': map['endlessProfiles']}),
        journeyProfiles: map['journeyProfiles'] is Map
            ? Map<String, Object?>.unmodifiable(
                Map<String, Object?>.from(map['journeyProfiles'] as Map),
              )
            : map['journeyProfiles'] == null
            ? const {}
            : Map.unmodifiable({'_unreadable': map['journeyProfiles']}),
        profile: profile,
        isGuest: map['isGuest'] == true && profile != null,
        preferences: AppPreferences.fromJson(map['preferences']),
        onboardingComplete: map['onboardingComplete'] == true,
      );
    } on FormatException {
      return const LocalAppData();
    }
  }
}
