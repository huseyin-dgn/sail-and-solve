/// Device preferences only. Never copied into a cloud snapshot or used as
/// authoritative reward state. Session/owner digests are local consent fences.
final class ReminderPreferences {
  const ReminderPreferences({
    this.daily = false,
    this.rewards = false,
    this.minute = 18 * 60,
    this.quietStart = 22 * 60,
    this.quietEnd = 8 * 60,
    this.localOwner,
    this.pushSession,
  });
  final bool daily, rewards;
  final int minute, quietStart, quietEnd;
  final String? localOwner, pushSession;

  ReminderPreferences copyWith({
    bool? daily,
    bool? rewards,
    int? minute,
    int? quietStart,
    int? quietEnd,
    String? localOwner,
    String? pushSession,
    bool clearPush = false,
    bool clearLocal = false,
  }) => ReminderPreferences(
    daily: clearLocal ? false : daily ?? this.daily,
    rewards: clearLocal ? false : rewards ?? this.rewards,
    minute: minute ?? this.minute,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    localOwner: clearLocal ? null : localOwner ?? this.localOwner,
    pushSession: clearPush ? null : pushSession ?? this.pushSession,
  );
  Map<String, Object?> toJson() => {
    'daily': daily,
    'rewards': rewards,
    'minute': minute,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    if (localOwner != null) 'localOwner': localOwner,
    if (pushSession != null) 'pushSession': pushSession,
  };
  factory ReminderPreferences.fromJson(Object? raw) {
    final map = raw is Map ? raw : const {};
    int minute(String key, int fallback) {
      final v = map[key];
      return v is int && v >= 0 && v < 1440 ? v : fallback;
    }

    String? digest(String key) {
      final v = map[key];
      return v is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(v) ? v : null;
    }

    final owner = digest('localOwner');
    return ReminderPreferences(
      daily: owner != null && map['daily'] == true,
      rewards: owner != null && map['rewards'] == true,
      minute: minute('minute', 1080),
      quietStart: minute('quietStart', 1320),
      quietEnd: minute('quietEnd', 480),
      localOwner: owner,
      pushSession: digest('pushSession'),
    );
  }
}

enum ReminderKind { daily, rewards, combined }

final class ReminderSlot {
  const ReminderSlot(this.id, this.at, this.kind);
  final int id;
  final DateTime at;
  final ReminderKind kind;
}

bool inQuietHours(int minute, int start, int end) => start == end
    ? false
    : start < end
    ? minute >= start && minute < end
    : minute >= start || minute < end;

/// At most seven one-shot notifications. A reward is never granted or claimed
/// by a notification. Local calendar construction avoids adding 24h across DST.
List<ReminderSlot> reminderPlan(
  ReminderPreferences prefs,
  DateTime now, {
  required bool hasUnclaimed,
}) {
  if (!prefs.daily && !(prefs.rewards && hasUnclaimed)) return const [];
  final local = now.toLocal();
  final slots = <ReminderSlot>[];
  final count = prefs.daily ? 7 : 1;
  for (var day = -1; day <= 8 && slots.length < count; day++) {
    var at = DateTime(
      local.year,
      local.month,
      local.day + day,
      prefs.minute ~/ 60,
      prefs.minute % 60,
    );
    final m = at.hour * 60 + at.minute;
    if (inQuietHours(m, prefs.quietStart, prefs.quietEnd)) {
      final overnight =
          prefs.quietStart > prefs.quietEnd && m >= prefs.quietStart;
      at = DateTime(
        at.year,
        at.month,
        at.day + (overnight ? 1 : 0),
        prefs.quietEnd ~/ 60,
        prefs.quietEnd % 60,
      );
    }
    if (!at.isAfter(local) ||
        inQuietHours(
          at.hour * 60 + at.minute,
          prefs.quietStart,
          prefs.quietEnd,
        ) ||
        slots.any((s) => s.at == at))
      continue;
    final reward = prefs.rewards && hasUnclaimed && slots.isEmpty;
    slots.add(
      ReminderSlot(
        38001 + slots.length,
        at,
        prefs.daily
            ? (reward ? ReminderKind.combined : ReminderKind.daily)
            : ReminderKind.rewards,
      ),
    );
  }
  return List.unmodifiable(slots);
}
