import 'dart:convert';

/// Only non-secret, data-only fields. Never grants a currency, entitlement,
/// provider capability or ranked score. A revision is not an economy version.
final class RemoteConfig {
  const RemoteConfig._(this.revision, this.values);

  static const maximumRevision = 512;
  static const defaultValues = <String, Object?>{
    'maintenance': false,
    'ranked': true,
    'social': true,
    'store': true,
    'push': true,
    'remoteContent': true,
    'minimumBuild': 1,
    'betaVisible': 39,
    'dailyCount': 3,
    'announcementTr': '',
    'announcementEn': '',
  };
  static const bundled = RemoteConfig._(0, defaultValues);
  final int revision;
  final Map<String, Object?> values;

  static Map<String, Object?> validateValues(Object? raw) {
    if (raw is! Map ||
        raw.length != defaultValues.length ||
        !defaultValues.keys.every(raw.containsKey)) {
      throw const FormatException('Invalid config fields');
    }
    for (final k in [
      'maintenance',
      'ranked',
      'social',
      'store',
      'push',
      'remoteContent',
    ]) {
      if (raw[k] is! bool) throw const FormatException('Invalid config flag');
    }
    void boundedInt(String key, int min, int max) {
      final v = raw[key];
      if (v is! int || v < min || v > max) {
        throw const FormatException('Invalid config integer');
      }
    }

    boundedInt('minimumBuild', 1, 1000000);
    boundedInt('betaVisible', 0, 39);
    boundedInt('dailyCount', 1, 12);
    for (final k in ['announcementTr', 'announcementEn']) {
      final s = raw[k];
      if (s is! String ||
          s.runes.length > 240 ||
          utf8.encode(s).length > 960 ||
          s.runes.any((r) => r < 32 || (r >= 127 && r <= 159))) {
        throw const FormatException('Invalid config announcement');
      }
    }
    return Map<String, Object?>.unmodifiable({
      for (final k in defaultValues.keys) k: raw[k],
    });
  }

  factory RemoteConfig.fromJson(Object? raw) {
    if (raw is! Map || raw.length != 2 || raw['revision'] is! int) {
      throw const FormatException('Invalid config envelope');
    }
    final revision = raw['revision'] as int;
    if (revision < 1 || revision > maximumRevision) {
      throw const FormatException('Invalid config revision');
    }
    return RemoteConfig._(revision, validateValues(raw['config']));
  }

  bool get remoteContent => values['remoteContent'] as bool;
  bool get maintenance => values['maintenance'] as bool;
  int get minimumBuild => values['minimumBuild'] as int;
  int get betaVisible => values['betaVisible'] as int;
  int get dailyCount => values['dailyCount'] as int;
  bool allows(String flag) =>
      const {'ranked', 'social', 'store', 'push'}.contains(flag) &&
      !maintenance &&
      values[flag] == true;
  String announcement(String language) =>
      values[language == 'tr' ? 'announcementTr' : 'announcementEn'] as String;
  Map<String, Object?> toJson() => {'revision': revision, 'config': values};
}
